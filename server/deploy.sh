#!/usr/bin/env bash
# Brings the server up, or updates it. Run on the VPS from the repo folder
# after filling in project.env (TLS_MODE=cloudflare). Safe to run again.
set -euo pipefail
cd "$(dirname "$0")"
set -a; source ../project.env; set +a

# Ubuntu's own DNS stub sits on port 53; the resolver needs it.
if systemctl is-active -q systemd-resolved && ss -lun | grep -q '127.0.0.53:53'; then
  sudo sed -i 's/^#\?DNSStubListener=.*/DNSStubListener=no/' /etc/systemd/resolved.conf
  sudo ln -sf /run/systemd/resolve/resolv.conf /etc/resolv.conf
  sudo systemctl restart systemd-resolved
fi

mkdir -p data/adguard/conf data/adguard/work data/caddy
./render-config.sh
docker compose up -d --build caddy

echo "Waiting for the certificate..."
for _ in $(seq 60); do
  docker compose exec -T caddy sh -c "find /data/caddy/certificates -path '*wildcard_.${DOMAIN}/*.crt'" | grep -q crt && break
  sleep 5
done
./render-config.sh
docker compose up -d --force-recreate adguardhome
../scripts/build-site.sh

# AdGuard Home reads the certificate at start. Caddy renews 30 days early,
# so a weekly restart (Monday 04:30 Dhaka, ~2 s of DNS downtime) is enough.
CRON="30 22 * * 0 cd $PWD && docker compose restart adguardhome >/dev/null"
( crontab -l 2>/dev/null | grep -v 'restart adguardhome'; echo "$CRON" ) | crontab -

sleep 15
./test.sh "$SERVER_IPV4"
