#!/usr/bin/env bash
# Checks that the resolver does what the website promises.
# Usage: ./test.sh [server-ip]   (default: this machine, ports from project.env)
set -uo pipefail
cd "$(dirname "$0")"
set -a; source ../project.env; set +a
IP=${1:-127.0.0.1}
P=${DNS_PORT}; HP=${HTTPS_PORT}
[[ $# -gt 0 ]] && { P=53; HP=443; }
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
r=$(q "check.$DOMAIN"); [[ -n "$r" && "$r" != "0.0.0.0" ]] && ok "check.$DOMAIN -> $r" || bad "check.$DOMAIN" "$r"
echo "Abuse protection"
r=$(dig -p "$P" @"$IP" ANY google.com | grep -o 'status: [A-Z]*'); [[ "$r" != *NOERROR* ]] && ok "ANY refused ($r)" || bad "ANY refused" "$r"
echo "Encrypted DNS"
r=$(dig +short +tls -p 853 @"$IP" google.com 2>&1 | tail -1); [[ "$r" =~ ^[0-9.]+$ ]] && ok "DNS-over-TLS" || bad "DNS-over-TLS" "$r"
r=$(curl -s -k --max-time 8 --resolve "dns.$DOMAIN:$HP:$IP" --doh-insecure \
     --doh-url "https://dns.$DOMAIN:$HP/dns-query" "https://check.$DOMAIN:$HP/" --connect-to "check.$DOMAIN:$HP:$IP:$HP")
[[ "$r" == *'"protected":true'* ]] && ok "DoH works and check page answers through it" || bad "DoH + check page" "$r"
r=$(curl -s -k --max-time 5 --resolve "dns.$DOMAIN:$HP:$IP" -o /dev/null -w '%{http_code}' "https://dns.$DOMAIN:$HP/control/status")
[[ "$r" != "200" ]] && ok "admin UI not reachable through the public name ($r)" || bad "admin hidden" "$r"
exit $fail
