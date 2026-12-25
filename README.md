# Family DNS for Bangladesh

Free, honest family protection: blocks adult, betting (including Bangladeshi
betting mirrors), scam sites and ads, and forces SafeSearch and YouTube
Restricted Mode. Set up in one minute on a phone, or five on a home router.
No hardware, no app, no fees.

- `server/`: AdGuard Home and Caddy (Docker). `deploy.sh` sets up a VPS,
  `test.sh` checks everything the website promises.
  Every commit on main is tested by GitHub Actions and then deployed by
  the server itself (`autodeploy.sh`); see docs/SERVER.md.
- `blocklist/`: the public Bangladesh betting list. Pull requests welcome.
- `site/`: the Bangla website. Static files; `scripts/build-site.sh` fills
  in addresses and builds the iPhone profile.
- `docs/PLAN.md`: what is done and what comes next.

## Run it on your machine

1. `cp project.env.example project.env`, then set DNS_PORT=5354,
   HTTP_PORT=8080, HTTPS_PORT=8443, ADMIN_BIND=127.0.0.1:3010.
2. `cd server && ./render-config.sh && docker compose up -d --build caddy`
3. `./render-config.sh && docker compose up -d adguardhome`
4. `../scripts/build-site.sh && ./test.sh`
5. Open https://localhost:8443 is not enough for the check button: map
   the domain to 127.0.0.1 in your browser or hosts file.
