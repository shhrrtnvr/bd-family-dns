#!/usr/bin/env bash
# Checks that the resolver does what the website promises.
# Usage: ./test.sh [server-ip]   (default: this machine; ports from project.env)
set -uo pipefail
cd "$(dirname "$0")"
set -a; source ../project.env; set +a
IP=${1:-127.0.0.1}
P=${DNS_PORT}; HP=${HTTPS_PORT}
fail=0
q() { dig +short +time=3 +tries=2 -p "$P" @"$IP" "$@" | tail -1; }
ok()  { printf '  ok    %s\n' "$1"; }
bad() { printf '  FAIL  %s (got: %s)\n' "$1" "$2"; fail=1; }
expect_blocked() { local r; r=$(q "$1"); [[ "$r" == "0.0.0.0" ]] && ok "blocks $1" || bad "blocks $1" "$r"; }
expect_open()    { local r; r=$(q "$1"); [[ -n "$r" && "$r" != "0.0.0.0" ]] && ok "allows $1" || bad "allows $1" "$r"; }
expect_cname()   { local r; r=$(dig +short -p "$P" @"$IP" "$1" | head -3 | tr '\n' ' ')
                   [[ "$r" == *"$2"* ]] && ok "$1 -> $2" || bad "$1 -> $2" "$r"; }

echo "Normal sites"
for d in google.com facebook.com bkash.com prothomalo.com onlinebetaalplatform.nl mostplayer.com; do expect_open "$d"; done
echo "Adult"
for d in pornhub.com xvideos.com xnxx.com; do expect_blocked "$d"; done
echo "Betting (global and Bangladesh mirrors)"
for d in 1xbet.com babu88q.com krikya11.live jeetbuzz66.me 1xbet-bangladesh.mobi bdkrikya8.xyz baji.live; do expect_blocked "$d"; done
echo "Ads, scams, bypass"
for d in pagead2.googlesyndication.com googlesyndication.com; do expect_blocked "$d"; done
expect_blocked mask.icloud.com
echo "Safe search"
expect_cname www.google.com forcesafesearch.google.com
expect_cname www.bing.com strict.bing.com
r=$(dig +short -p "$P" @"$IP" www.youtube.com | head -3 | tr '\n' ' ')
[[ "$r" == *restrict* ]] && ok "YouTube restricted ($r)" || bad "YouTube restricted" "$r"
echo "Protection check name"
r=$(q "check.$DOMAIN"); [[ "$r" == "$SERVER_IPV4" ]] && ok "check.$DOMAIN -> $r" || bad "check.$DOMAIN" "$r"
echo "Abuse protection"
r=$(dig -p "$P" @"$IP" ANY google.com | grep -o 'status: [A-Z]*'); [[ "$r" != *NOERROR* ]] && ok "ANY refused ($r)" || bad "ANY refused" "$r"
echo "Encrypted DNS"
r=$(dig +short +tls -p 853 @"$IP" google.com 2>&1 | tail -1); [[ "$r" =~ ^[0-9.]+$ ]] && ok "DNS-over-TLS" || bad "DNS-over-TLS" "$r"
# A real DNS-over-HTTPS query (as iPhones and browsers send it) for a blocked name.
doh() { local wire; wire=$(python3 -c 'import base64,struct,sys; n=b"".join(bytes([len(x)])+x.encode() for x in sys.argv[1].split("."))+b"\0"; print(base64.urlsafe_b64encode(struct.pack(">6H",0,256,1,0,0,0)+n+struct.pack(">HH",1,1)).decode().rstrip("="))' "$1")
        curl -s -k --max-time 8 --resolve "dns.$DOMAIN:$HP:$IP" -H 'accept: application/dns-message' "https://dns.$DOMAIN:$HP/dns-query?dns=$wire" \
        | python3 -c 'import sys,struct; d=sys.stdin.buffer.read(); print(".".join(map(str,d[-4:])) if len(d)>12 and struct.unpack(">H",d[6:8])[0] else "no answer ("+str(len(d))+" bytes)")'; }
r=$(doh pornhub.com); [[ "$r" == 0.0.0.0 ]] && ok "DNS-over-HTTPS blocks pornhub.com" || bad "DNS-over-HTTPS" "$r"
r=$(curl -s -k --max-time 8 --resolve "check.$DOMAIN:$HP:$IP" "https://check.$DOMAIN:$HP/")
[[ "$r" == *'"protected":true'* ]] && ok "check page answers" || bad "check page" "$r"
r=$(curl -s -k --max-time 5 --resolve "dns.$DOMAIN:$HP:$IP" -o /dev/null -w '%{http_code}' "https://dns.$DOMAIN:$HP/control/status")
[[ "$r" != "200" ]] && ok "admin UI not reachable through the public name ($r)" || bad "admin hidden" "$r"
exit $fail
