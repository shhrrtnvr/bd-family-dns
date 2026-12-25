#!/usr/bin/env bash
# Brings the server up, or updates it. Run on the VPS from the repo folder
# after filling in project.env (TLS_MODE=cloudflare). Safe to run again.
# server/autodeploy.sh runs it for each new commit that passed GitHub Actions.
set -euo pipefail
cd "$(dirname "$0")"
set -a; source ../project.env; set +a

# Tools the scripts use (envsubst, dig).
if ! command -v envsubst >/dev/null || ! command -v dig >/dev/null; then
  sudo apt-get update -q >/dev/null
  sudo apt-get install -y -q gettext-base bind9-dnsutils >/dev/null
fi

# Small servers (1 GB): loading the blocklists briefly needs more memory.
if [[ $(free -m | awk '/^Mem:/{print $2}') -lt 2000 && -z "$(swapon --show)" ]]; then
  sudo fallocate -l 2G /swapfile
  sudo chmod 600 /swapfile
  sudo mkswap /swapfile >/dev/null
  sudo swapon /swapfile
  grep -q '^/swapfile' /etc/fstab || echo '/swapfile none swap sw 0 0' | sudo tee -a /etc/fstab >/dev/null
fi

# Docker, on a fresh Ubuntu server.
if ! command -v docker >/dev/null; then
  curl -fsSL https://get.docker.com | sudo sh
  sudo usermod -aG docker "$USER"
  echo "Docker installed. Log out and in again, then run this script again."
  exit 0
fi

# Oracle Cloud's Ubuntu image rejects everything but SSH in iptables.
# (The VCN security list must allow the same ports; see docs/SERVER.md.)
if sudo iptables -S INPUT | grep -q -- '-j REJECT'; then
  for rule in "udp --dport 53" "tcp --dport 53" "tcp --dport 80" "tcp --dport 443" "udp --dport 443" "tcp --dport 853"; do
    sudo iptables -C INPUT -p $rule -j ACCEPT 2>/dev/null || sudo iptables -I INPUT 5 -p $rule -j ACCEPT
  done
  sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -q iptables-persistent >/dev/null
  sudo netfilter-persistent save >/dev/null
fi

# Ubuntu's own DNS stub sits on port 53; the resolver needs it.
# ss shows it as 127.0.0.53%lo:53 (and 127.0.0.54:53) on Ubuntu 24.04.
if [[ $DNS_PORT == 53 ]] && systemctl is-active -q systemd-resolved && ss -lntu | grep -qE '127\.0\.0\.5[34](%[a-z0-9]+)?:53 '; then
  sudo sed -i 's/^#\?DNSStubListener=.*/DNSStubListener=no/' /etc/systemd/resolved.conf
  sudo ln -sf /run/systemd/resolve/resolv.conf /etc/resolv.conf
  sudo systemctl restart systemd-resolved
fi

# Oracle Always Free: keep CPU above the idle line (see systemd/keep-warm.service).
if [[ -n ${KEEP_WARM_LOAD:-} ]]; then
  command -v stress-ng >/dev/null || sudo apt-get install -y -q stress-ng >/dev/null
  unit=$(sed -e "s/@LOAD@/${KEEP_WARM_LOAD}/" -e "s#@DIR@#$PWD#" systemd/keep-warm.service)
  if [[ "$unit" != "$(cat /etc/systemd/system/keep-warm.service 2>/dev/null)" ]]; then
    echo "$unit" | sudo tee /etc/systemd/system/keep-warm.service >/dev/null
    sudo systemctl daemon-reload
    sudo systemctl enable -q keep-warm && sudo systemctl restart keep-warm
  fi
fi

mkdir -p data/adguard/conf data/adguard/work data/caddy
./render-config.sh
# CI builds the image itself and sets SKIP_PULL; the server pulls it.
[[ -n ${SKIP_PULL:-} ]] || docker compose pull -q
docker compose up -d --no-build caddy

echo "Waiting for the certificate..."
for _ in $(seq 60); do
  docker compose exec -T caddy sh -c "find /data/caddy/certificates -path '*wildcard_.${DOMAIN}/*.crt'" | grep -q crt && break
  sleep 5
done
./render-config.sh
# Restart only when its config changed; compose itself recreates it when the
# image or compose settings change.
if [[ -e data/adguard/restart-needed ]]; then
  docker compose up -d --no-build --force-recreate adguardhome
  rm -f data/adguard/restart-needed
else
  docker compose up -d --no-build adguardhome
fi
../scripts/build-site.sh

# AdGuard Home reads the certificate at start. Caddy renews 30 days early,
# so a weekly restart (Monday 04:30 Dhaka, ~2 s of DNS downtime) is enough.
CRON="30 22 * * 0 cd $PWD && docker compose restart adguardhome >/dev/null"
( { crontab -l 2>/dev/null || true; } | grep -v 'restart adguardhome' || true; echo "$CRON" ) | crontab -

# Wait until the resolver answers and its lists are loaded: it answers
# before the lists finish downloading. One name per kind of list.
blocked() { [[ $(dig +short +time=2 +tries=1 -p "$DNS_PORT" @127.0.0.1 "$1" | tail -1) == 0.0.0.0 ]]; }
for _ in $(seq 80); do
  blocked pornhub.com && blocked 1xbet-bangladesh.mobi && blocked googlesyndication.com && break
  sleep 3
done
./test.sh "$SERVER_IPV4"
