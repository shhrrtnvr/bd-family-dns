#!/usr/bin/env bash
# Renders AdGuardHome.yaml from project.env. Turns DNS-over-TLS on once
# Caddy has a certificate. Safe to run again at any time.
set -euo pipefail
cd "$(dirname "$0")"
set -a; source ../project.env; set +a

mkdir -p data/adguard/conf data/adguard/work data/caddy

# bcrypt uses a random salt, so a new hash every run would look like a config
# change and restart the resolver. Keep the hash until the password changes.
PW_ID=$(printf %s "$ADMIN_PASSWORD" | sha256sum | cut -d' ' -f1)
if [[ -f data/adguard/admin.hash && $(head -1 data/adguard/admin.hash) == "$PW_ID" ]]; then
  ADMIN_HASH=$(sed -n 2p data/adguard/admin.hash)
else
  ADMIN_HASH=$(docker run --rm caddy:2 caddy hash-password --plaintext "$ADMIN_PASSWORD")
  (umask 077; printf '%s\n%s\n' "$PW_ID" "$ADMIN_HASH" > data/adguard/admin.hash)
fi

REWRITES="    - domain: check.${DOMAIN}
      answer: ${SERVER_IPV4}
      enabled: true"
if [[ -n "${SERVER_IPV6:-}" ]]; then
  REWRITES+="
    - domain: check.${DOMAIN}
      answer: ${SERVER_IPV6}
      enabled: true"
fi

# Caddy keeps certificates under data/caddy/certificates/<issuer>/<name>/.
CERT_REL=""
if docker compose ps --status running caddy 2>/dev/null | grep -q caddy; then
  CERT_REL=$(docker compose exec -T caddy sh -c \
    "find /data/caddy/certificates -path '*wildcard_.${DOMAIN}/*.crt' | head -1" || true)
fi
if [[ -n "$CERT_REL" ]]; then
  TLS_ENABLED=true
  CERT_PATH="/certs/${CERT_REL#/data/}"
  KEY_PATH="${CERT_PATH%.crt}.key"
else
  echo "No certificate yet: DNS-over-TLS stays off until the next run." >&2
  TLS_ENABLED=false; CERT_PATH='""'; KEY_PATH='""'
fi

export ADMIN_HASH REWRITES TLS_ENABLED CERT_PATH KEY_PATH
envsubst '${DOMAIN} ${DNS_PORT} ${RATELIMIT} ${ADMIN_BIND} ${ADMIN_HASH} ${BD_LIST_URL} ${REWRITES} ${TLS_ENABLED} ${CERT_PATH} ${KEY_PATH}' \
  < AdGuardHome.yaml.template > data/adguard/conf/.AdGuardHome.yaml.new
# AdGuard Home (root in its container) rewrites and owns the file; replacing
# it by rename works whatever its owner. It holds the admin password hash.
# AdGuard Home rewrites the file in its own format, so compare with the hash
# of what we rendered last time. Only a real change restarts the resolver
# (a restart reloads every list, minutes on a small server).
NEW=data/adguard/conf/.AdGuardHome.yaml.new
HASH=$(sha256sum "$NEW" | cut -d' ' -f1)
if [[ $HASH == "$(cat data/adguard/rendered.sha256 2>/dev/null)" && -e data/adguard/conf/AdGuardHome.yaml ]]; then
  rm -f "$NEW"
  echo "AdGuardHome.yaml unchanged (TLS: $TLS_ENABLED)"
else
  chmod 600 "$NEW"
  mv -f "$NEW" data/adguard/conf/AdGuardHome.yaml
  echo "$HASH" > data/adguard/rendered.sha256
  touch data/adguard/restart-needed
  echo "Wrote data/adguard/conf/AdGuardHome.yaml (TLS: $TLS_ENABLED)"
fi
