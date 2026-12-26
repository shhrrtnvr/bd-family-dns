#!/usr/bin/env python3
"""Finds new mirror domains of the betting brands in bd-gambling.txt.

Betting brands move to new domains all the time, and their old and main
domains redirect or link to the new ones. Every day this script:

1. Opens each brand's main site (brandname.com for each plain /brandname/
   pattern, plus every exact ||domain^ in the list) and follows redirects.
2. Collects the hosts it was sent to, and the hosts linked from the page
   (mirror lists, "alternative link" buttons).
3. Keeps a host only if it is not blocked yet (by our list or HaGeZi
   gambling), is not in the top 1 million websites, and its own page reads
   like a betting site.
4. Adds the survivors under "Found automatically" in bd-gambling.txt.

Each run adds at most MAX_NEW domains. A wrong one is undone by deleting its
line (or reverting that day's commit).

Usage: discover-betting.py [--top TOP_CSV] [--hagezi HAGEZI_LIST] [--dry-run]
"""
import argparse
import concurrent.futures as cf
import html
import pathlib
import re
import sys
import urllib.parse
import urllib.request

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
check = __import__("check-blocklist")

LIST = check.LIST
SECTION = "! ===== Found automatically ====="
MAX_NEW = 50
UA = ("Mozilla/5.0 (Linux; Android 14; SM-A155F) AppleWebKit/537.36 "
      "(KHTML, like Gecko) Chrome/130.0 Mobile Safari/537.36")

# Words a betting site uses and a normal site rarely does. A page needs at
# least ENOUGH different ones.
WORDS = [
    "casino", "sportsbook", "betting", "jackpot", "roulette", "baccarat",
    "poker", "slots", "aviator", "teen patti", "crash game", "live casino",
    "free spins", "welcome bonus", "deposit bonus", "cricket betting",
    "ক্যাসিনো", "বেটিং", "বাজি", "জ্যাকপট", "স্লট",
    # Chinese (Asian betting networks advertise to Bangladesh too). Written
    # simplified; traditional pages are converted first, see TRAD.
    "博彩", "赌场", "赌博", "投注", "百家乐", "老虎机", "真人娱乐", "体育博彩",
]
# Traditional -> simplified for the characters above, so one word counts once.
TRAD = str.maketrans("賭場樂機娛體", "赌场乐机娱体")
ENOUGH = 3

HOST = re.compile(r"^[a-z0-9-]+(\.[a-z0-9-]+)+$")
LINK = re.compile(r"""(?:href|src|action|content|location(?:\.href)?)\s*[=:]\s*["']?(?:\d+;\s*url=)?(https?://[^"'\s<>)]+)""", re.I)


def fetch(url):
    """Returns (list of hosts visited, final page text) or None."""
    req = urllib.request.Request(url, headers={"User-Agent": UA, "Accept-Language": "bn-BD,bn;q=0.9,en;q=0.8"})
    hosts = [urllib.parse.urlsplit(url).hostname]

    class Track(urllib.request.HTTPRedirectHandler):
        def redirect_request(self, req, fp, code, msg, headers, newurl):
            hosts.append(urllib.parse.urlsplit(newurl).hostname)
            return super().redirect_request(req, fp, code, msg, headers, newurl)

    try:
        with urllib.request.build_opener(Track).open(req, timeout=15) as r:
            body = r.read(1_500_000).decode("utf-8", "replace")
    except Exception:
        return None
    return [h for h in hosts if h], body


def clean(host):
    host = (host or "").lower().strip(".")
    if host.startswith("www."):
        host = host[4:]
    return host if HOST.match(host) else None


def evidence(page):
    """Betting words in the text a visitor reads (not in links or file names)."""
    text = re.sub(r"(?is)<(script|style)\b.*?</\1>|<[^>]+>", " ", page)
    text = html.unescape(text).lower().translate(TRAD)
    return {w for w in WORDS if w in text}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--top")
    ap.add_argument("--hagezi")
    ap.add_argument("--dry-run", action="store_true")
    a = ap.parse_args()

    text = LIST.read_text()
    patterns = [re.compile(l.strip()[1:-1]) for l in text.splitlines()
                if l.strip().startswith("/") and l.strip().endswith("/")]
    ours = check.load_domains(text)
    hagezi = check.load_domains(pathlib.Path(a.hagezi).read_text() if a.hagezi
                                else check.fetch(check.HAGEZI).decode())
    top = set(check.load_top(a.top))

    def blocked(h):
        return any(p.search(h) for p in patterns) or check.covered(h, ours) or check.covered(h, hagezi)

    def popular(h):
        return check.covered(h, top)

    brands = [l.strip()[1:-1] for l in text.splitlines() if re.fullmatch(r"/[a-z0-9]+/", l.strip())]
    seeds = sorted({f"{b}.com" for b in brands} | ours)

    with cf.ThreadPoolExecutor(16) as ex:
        pages = dict(zip(seeds, ex.map(lambda d: fetch(f"https://{d}/"), seeds)))

    # host -> where we saw it
    found = {}
    for seed, got in pages.items():
        if not got:
            continue
        visited, body = got
        for h in visited[1:]:
            found.setdefault(clean(h), f"{seed} redirects to it")
        for url in LINK.findall(body):
            found.setdefault(clean(urllib.parse.urlsplit(html.unescape(url)).hostname), f"linked from {seed}")
    found.pop(None, None)
    cands = sorted(h for h in found if not blocked(h) and not popular(h))
    print(f"{len(seeds)} brand sites, {sum(1 for p in pages.values() if p)} answered, "
          f"{len(found)} hosts seen, {len(cands)} new and not popular")

    with cf.ThreadPoolExecutor(16) as ex:
        checks = dict(zip(cands, ex.map(lambda h: fetch(f"https://{h}/"), cands)))

    new = []
    for h in cands:
        got = checks[h]
        # Judge the host by its own page, and the page it ends on must not be
        # a popular site (a mirror that redirects to google.com is no mirror).
        if not got or popular(clean(got[0][-1]) or h):
            continue
        words = evidence(got[1])
        if len(words) >= ENOUGH:
            new.append(h)
            print(f"  + {h}  ({found[h]}; page says: {', '.join(sorted(words))})")
    new = new[:MAX_NEW]

    if not new or a.dry_run:
        print("nothing added" if not new else "dry run, nothing written")
        return
    lines = text.rstrip("\n").splitlines()
    if SECTION not in lines:
        lines += ["", SECTION,
                  "! Added by the daily job (scripts/discover-betting.py): mirrors that",
                  "! the brands' own sites send people to. Delete a line if it is wrong."]
    lines += [f"||{h}^" for h in new]
    LIST.write_text("\n".join(lines) + "\n")
    print(f"added {len(new)}")


if __name__ == "__main__":
    main()
