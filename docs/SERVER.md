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
6. Create a Cloudflare API token with "Zone → DNS → Edit" on that domain
   only. Caddy uses it to get the certificate.
7. On the server: clone the repo, copy project.env.example to project.env,
   fill in DOMAIN=family.alphasolvent.com, the addresses, TLS_MODE=cloudflare,
   the token, an email and a strong admin password. Then run
   `server/deploy.sh` (twice the first time: it installs Docker and asks you
   to log in again).
8. deploy.sh ends by running test.sh against the public address. All checks
   must pass.

The admin page is only on the server itself. To open it:
`ssh -L 3000:127.0.0.1:3000 <server>` then http://localhost:3000.
