#!/usr/bin/env python3
"""Checks blocklist/bd-gambling.txt.

1. Every line is a comment, a pattern (/regex/) or an exact rule (||domain^).
2. Patterns use only syntax that AdGuard Home's Go regexp engine accepts.
3. No duplicates.
4. Lists, for each pattern, the top-1M sites it matches that HaGeZi's
   gambling list does not already block. A person reads this list on every
   pull request: a normal site in it means the pattern must be stricter.
   It is written to $GITHUB_STEP_SUMMARY when run in GitHub Actions.

Usage: check-blocklist.py [--top TOP_CSV] [--hagezi HAGEZI_LIST]
Without the files it downloads them (Tranco top 1M, HaGeZi gambling).
"""
import argparse
import io
import os
import pathlib
import re
import sys
import urllib.request
import zipfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
LIST = ROOT / "blocklist" / "bd-gambling.txt"
TRANCO = "https://tranco-list.eu/top-1m.csv.zip"
HAGEZI = "https://adguardteam.github.io/HostlistsRegistry/assets/filter_47.txt"

EXACT = re.compile(r"^\|\|([a-z0-9-]+(\.[a-z0-9-]+)+)\^$")
# Go's regexp (RE2) has no lookaround or backreferences.
NOT_RE2 = re.compile(r"\(\?[=!<]|\\[1-9]")


def fetch(url):
    with urllib.request.urlopen(url, timeout=120) as r:
        return r.read()


def load_top(path):
    if path:
        text = pathlib.Path(path).read_text()
    else:
        z = zipfile.ZipFile(io.BytesIO(fetch(TRANCO)))
        text = z.read(z.namelist()[0]).decode()
    return [line.split(",", 1)[1].strip() for line in text.splitlines() if "," in line]


def load_domains(text):
    out = set()
    for line in text.splitlines():
        m = EXACT.match(line.strip())
        if m:
            out.add(m.group(1))
    return out


def covered(host, known):
    parts = host.split(".")
    return any(".".join(parts[i:]) in known for i in range(len(parts) - 1))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--top")
    ap.add_argument("--hagezi")
    args = ap.parse_args()

    errors, patterns, exact, seen = [], [], set(), set()
    for n, raw in enumerate(LIST.read_text().splitlines(), 1):
        line = raw.strip()
        if not line or line.startswith("!"):
            continue
        if line in seen:
            errors.append(f"line {n}: duplicate {line}")
        seen.add(line)
        if line.startswith("/") and line.endswith("/") and len(line) > 2:
            body = line[1:-1]
            if NOT_RE2.search(body):
                errors.append(f"line {n}: lookaround/backreference not supported: {line}")
                continue
            try:
                patterns.append((line, re.compile(body)))
            except re.error as e:
                errors.append(f"line {n}: bad pattern {line}: {e}")
        elif EXACT.match(line):
            exact.add(EXACT.match(line).group(1))
        else:
            errors.append(f"line {n}: not a pattern or ||domain^ rule: {line}")

    hagezi_text = pathlib.Path(args.hagezi).read_text() if args.hagezi else fetch(HAGEZI).decode()
    known = load_domains(hagezi_text) | exact

    top = load_top(args.top)
    report = ["| Pattern | Top-1M matches | Not in HaGeZi (check these) |", "|---|---|---|"]
    extra = 0
    for rule, rx in patterns:
        hits = [h for h in top if rx.search(h)]
        unknown = [h for h in hits if not covered(h, known)]
        extra += len(unknown)
        report.append(f"| `{rule.replace('|', '\\|')}` | {len(hits)} | {' '.join(unknown) or '-'} |")
    report.append(f"\n{extra} top-1M sites blocked by this list that HaGeZi gambling misses.")
    text = "\n".join(report)
    print(text)
    summary = os.environ.get("GITHUB_STEP_SUMMARY")
    if summary:
        with open(summary, "a") as f:
            f.write("## Blocklist matches\n\n" + text + "\n")

    if errors:
        print("\nProblems:", *errors, sep="\n  ")
        sys.exit(1)
    print(f"\nOK: {len(patterns)} patterns, {len(exact)} exact domains.")


if __name__ == "__main__":
    main()
