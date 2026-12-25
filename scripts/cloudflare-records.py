#!/usr/bin/env python3
"""Creates the public DNS records (proxy off) for DOMAIN, dns.DOMAIN and
www.DOMAIN with the Cloudflare token in project.env. Only adds missing
records; reports any existing record that points elsewhere and leaves it.
Never creates check.DOMAIN: that name must exist only inside our resolver."""
import json, pathlib, re, sys, urllib.request

env = dict(re.findall(r'(?m)^([A-Z0-9_]+)=(.*)$', (pathlib.Path(__file__).parent.parent / "project.env").read_text()))
dom, tok = env["DOMAIN"], env["CLOUDFLARE_API_TOKEN"]
want = [("A", env["SERVER_IPV4"])] + ([("AAAA", env["SERVER_IPV6"])] if env.get("SERVER_IPV6") else [])

def call(path, method="GET", body=None):
    r = urllib.request.Request("https://api.cloudflare.com/client/v4" + path, method=method,
        data=json.dumps(body).encode() if body else None,
        headers={"Authorization": "Bearer " + tok, "Content-Type": "application/json"})
    return json.load(urllib.request.urlopen(r, timeout=20))["result"]

# The zone is the longest suffix of DOMAIN that the token can see.
parts = dom.split(".")
zone = next(z for i in range(len(parts) - 1) for z in call(f"/zones?name={'.'.join(parts[i:])}"))
ok = True
for name in (dom, "dns." + dom, "www." + dom):
    for typ, ip in want:
        have = call(f"/zones/{zone['id']}/dns_records?name={name}&type={typ}")
        if not have:
            call(f"/zones/{zone['id']}/dns_records", "POST", {"type": typ, "name": name, "content": ip, "proxied": False, "ttl": 300})
            print("added", typ, name, ip)
        elif any(r["content"] == ip and not r["proxied"] for r in have):
            print("already there", typ, name)
        else:
            ok = False; print("LEFT ALONE, points elsewhere or proxied:", typ, name, [(r["content"], r["proxied"]) for r in have])
if call(f"/zones/{zone['id']}/dns_records?name=check.{dom}"):
    ok = False; print("WARNING: a public check." + dom + " record exists; delete it")
sys.exit(0 if ok else 1)
