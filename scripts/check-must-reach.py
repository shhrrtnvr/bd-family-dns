#!/usr/bin/env python3
"""Tests that every site in checks/must-reach.txt opens through the live server.

A site fails if our server answers 0.0.0.0 (blocked) or gives no address
while Cloudflare's 1.1.1.1 does. For each failure it names the blocklist
rule that matches, so the fix is clear. Exit code 1 if anything failed; the
report goes to stdout (and $GITHUB_STEP_SUMMARY in GitHub Actions).

Usage: check-must-reach.py SERVER_IP
"""
import os
import pathlib
import re
import subprocess
import sys
import time
import urllib.request
from concurrent.futures import ThreadPoolExecutor

ROOT = pathlib.Path(__file__).resolve().parent.parent
SITES = ROOT / "checks" / "must-reach.txt"
TEMPLATE = ROOT / "server" / "AdGuardHome.yaml.template"
OURS = ROOT / "blocklist" / "bd-gambling.txt"


def ask(server, name):
    out = subprocess.run(["dig", "+short", "+time=3", "+tries=2", f"@{server}", name, "A"],
                         capture_output=True, text=True).stdout.split()
    return [a for a in out if re.fullmatch(r"[\d.]+", a)]


def lists():
    """(name, text) of every blocklist the server loads."""
    t = TEMPLATE.read_text()
    for url, name in re.findall(r"url: (\S+)\n\s+name: (.+)", t):
        if "BD_LIST_URL" in url:
            yield name, OURS.read_text()
            continue
        try:
            with urllib.request.urlopen(url, timeout=60) as r:
                yield name, r.read().decode("utf-8", "replace")
        except Exception as e:
            yield name, f"! could not download: {e}"


def rules_for(host, blocks):
    """Lines in the lists that block host (exact, parent domain or /regex/)."""
    parts = host.split(".")
    names = {".".join(parts[i:]) for i in range(len(parts) - 1)}
    found = []
    for name, text in blocks:
        for line in text.splitlines():
            line = line.strip()
            if line.startswith("/") and line.endswith("/") and len(line) > 2:
                try:
                    hit = re.search(line[1:-1], host)
                except re.error:
                    hit = None
            else:
                m = re.fullmatch(r"(?:\|\||0\.0\.0\.0\s+)([a-z0-9.-]+)\^?", line)
                hit = m and m.group(1) in names
            if hit:
                found.append(f"{name}: `{line}`")
    return found


def main():
    server = sys.argv[1]
    sites = [l.strip() for l in SITES.read_text().splitlines() if l.strip() and not l.startswith("#")]
    with ThreadPoolExecutor(16) as ex:
        ours = dict(zip(sites, ex.map(lambda s: ask(server, s), sites)))
    # Some sites' own DNS servers are slow; ask again before calling it a failure.
    for _ in range(3):
        slow = [s for s in sites if not ours[s]]
        if not slow:
            break
        time.sleep(20)
        for s in slow:
            ours[s] = ask(server, s)
    bad = []
    for s in sites:
        if "0.0.0.0" in ours[s]:
            bad.append((s, "blocked"))
        elif not ours[s] and ask("1.1.1.1", s):
            bad.append((s, "no answer from our server (1.1.1.1 answers)"))

    report = [f"Checked {len(sites)} important sites through {server}: {len(bad)} failed."]
    if bad:
        blocks = list(lists())
        for s, why in bad:
            report.append(f"\n- **{s}**: {why}")
            report += [f"  - {r}" for r in rules_for(s, blocks)] if why == "blocked" else []
        report.append("\nFix: if the rule is in our list, delete it. Otherwise add "
                      "`\"@@||site^$important\"` under user_rules in "
                      "server/AdGuardHome.yaml.template (allows that one site).")
    text = "\n".join(report)
    print(text)
    if os.environ.get("GITHUB_STEP_SUMMARY"):
        with open(os.environ["GITHUB_STEP_SUMMARY"], "a") as f:
            f.write(text + "\n")
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
