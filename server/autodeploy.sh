#!/usr/bin/env bash
# Runs every 5 minutes on the server (familydns-autodeploy.timer). Deploys the
# newest commit on main once GitHub Actions has passed it, and goes back to the
# previous commit if the checks fail on the server. Needs no GitHub secret:
# the repo and its check results are public.
set -uo pipefail
cd "$(dirname "$0")/.."
exec 9>/tmp/familydns-deploy.lock
flock -n 9 || exit 0
REPO=shhrrtnvr/bd-family-dns
log() { echo "$(date '+%d %b %H:%M:%S') $*"; }

git fetch -q origin main || { log "fetch failed"; exit 0; }
# Newest commit that changes more than the blocklist. The daily list job's
# commits get no CI run, and the server reads the list from GitHub anyway.
NEW=$(git log -1 --format=%H origin/main -- . ':!blocklist')
OLD=$(cat .deployed 2>/dev/null || true)
[[ $NEW == "$OLD" ]] && exit 0

# Only a commit whose "Server" workflow passed, with its image built.
CI=$(curl -fsS "https://api.github.com/repos/$REPO/commits/$NEW/check-runs?check_name=build-and-test" \
  | python3 -c 'import json,sys; r=json.load(sys.stdin)["check_runs"]; print(r[0]["status"]+"/"+str(r[0]["conclusion"]) if r else "none")') \
  || { log "could not read CI result"; exit 0; }
case $CI in
  completed/success) ;;
  completed/*) [[ $(cat .skipped 2>/dev/null) == "$NEW" ]] || { log "skip ${NEW:0:7}: CI $CI"; echo "$NEW" > .skipped; }; exit 0 ;;
  *) exit 0 ;;
esac

deploy() {
  git checkout -q --detach "$1" && CADDY_IMAGE=ghcr.io/${REPO}-caddy:sha-$1 server/deploy.sh
}
log "deploying ${NEW:0:7}"
if deploy "$NEW" > /tmp/familydns-deploy.out 2>&1; then
  echo "$NEW" > .deployed
  log "deployed ${NEW:0:7}, all checks passed"
else
  log "FAILED ${NEW:0:7}; last lines:"; tail -n 15 /tmp/familydns-deploy.out
  echo "$NEW" > .skipped
  if [[ -n $OLD ]]; then
    deploy "$OLD" > /tmp/familydns-rollback.out 2>&1 && log "rolled back to ${OLD:0:7}" || log "ROLLBACK FAILED, see /tmp/familydns-rollback.out"
  fi
fi
