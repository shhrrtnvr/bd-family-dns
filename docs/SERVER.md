# Setting up the server (free, on Oracle Cloud)

Oracle Cloud's Always Free tier gives a server with a fixed public address at
no cost, with no time limit. Pick Singapore as the home region at sign-up; it
cannot be changed later. Sign-up asks for a card to check identity; Always
Free resources are never charged.

1. Create the server: Compute → Instances → Create. Image: Ubuntu 24.04.
   Shape: Ampere A1 (ARM), 1 OCPU and 6 GB is plenty; the free tier allows up
   to 4 OCPU and 24 GB. If Singapore says "out of capacity", try again later
   or pick VM.Standard.E2.1.Micro (AMD, also free). Add your SSH key.
2. Reserve the address: Networking → IP Management → Reserved public IPs,
   and attach it to the server, so it never changes.
3. Open the ports: in the server's subnet security list, add ingress rules
   from 0.0.0.0/0 for UDP 53, TCP 53, TCP 80, TCP 443, UDP 443 and TCP 853.
   (deploy.sh opens the same ports in the server's own firewall.)
4. Turn on IPv6 if you want it (VCN → enable IPv6, then give the server an
   IPv6 address), and put it in SERVER_IPV6.
5. In Cloudflare DNS for the domain, add records with the proxy OFF (grey
   cloud):
   - family → server IPv4 (and IPv6)
   - dns.family → server IPv4 (and IPv6)
   - www.family → server IPv4
   Never add a public record for check.family: it must exist only inside our
   resolver.
   `scripts/cloudflare-records.py` adds them from the server once project.env
   has the token (step 7); it never changes an existing record.
6. Create a Cloudflare API token with "Zone → DNS → Edit" on that domain
   only. Caddy uses it to get the certificate.
7. On the server: clone the repo into ~/bd-family-dns, copy
   project.env.example to project.env, fill in DOMAIN, the addresses,
   TLS_MODE=cloudflare, the token and a strong admin password. Then
   run `server/deploy.sh` (twice the first time: it installs Docker and asks
   you to log in again).
8. deploy.sh ends by running test.sh against the public address. All checks
   must pass.
9. Turn on automatic deploys:
   `sudo cp server/systemd/familydns-autodeploy.* /etc/systemd/system/ &&
   sudo systemctl enable --now familydns-autodeploy.timer`

## How changes reach the server

1. A push to main starts the "Server" workflow on GitHub. It builds the Caddy
   image, installs everything on a fresh Ubuntu machine with deploy.sh
   (test certificates) and runs test.sh. Pull requests get the same check.
2. If it passes, the image is published as
   `ghcr.io/shhrrtnvr/bd-family-dns-caddy:sha-<commit>`.
3. Every 5 minutes the server's autodeploy.sh looks for a newer passed
   commit, deploys it with deploy.sh and runs test.sh against its public
   address. If that fails it goes back to the previous commit.
4. The log is ~/familydns-deploy.log on the server. GitHub holds no key to
   the server; the server only reads public data.

Oracle may reclaim an Always Free server whose CPU (95th percentile),
network (and on ARM, memory) stay under 20% for 7 days. A small family
resolver stays far under that, so set KEEP_WARM_LOAD=40 in project.env:
deploy.sh then runs prime-number work for 10 minutes in every hour
(keep-warm.service, lowest priority, so the resolver always comes first).
It skips the burst by itself once the resolver and web server used three
bursts' worth of CPU in the previous hour (`journalctl -u keep-warm`).
Check it in Oracle's own metric (Compute → Instance → Metrics → CPU
utilization), not inside the server: on the small AMD shape much of the CPU
time shows as "steal" inside.
