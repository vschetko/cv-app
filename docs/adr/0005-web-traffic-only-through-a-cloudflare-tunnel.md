# Web traffic reaches the server only through a Cloudflare Tunnel

Visitors reach the app only through a Cloudflare Tunnel. A `cloudflared` container, run as a Kamal accessory, opens outbound connections from the server to Cloudflare, and Cloudflare sends visitor traffic back through them to kamal-proxy on Docker's internal network. kamal-proxy publishes no ports and terminates no TLS: Cloudflare serves HTTPS to visitors and the tunnel encrypts the hop to the server. The only open port on the server is SSH. `shchetkov.dev` is a CNAME to the tunnel, so the server's IP address is not in DNS. The tunnel's routing rule (`shchetkov.dev` → `http://kamal-proxy:80`) is kept in Cloudflare's dashboard and written down in `docs/design.md`; the tunnel token is a secret like the master key.

## Considered Options

- **Allow ports 80 and 443 only from Cloudflare's IP ranges** (in Docker's `DOCKER-USER` iptables chain, because Docker bypasses ufw for published ports), with a Cloudflare Origin Certificate in kamal-proxy and SSL mode Full (strict). This was the plan until 2026-12-05. Cloudflare changes its ranges rarely and without a guaranteed notice period, and a range the server doesn't know about silently drops some visitors (Cloudflare error 522). A daily check could only warn, not prevent it, and needs a scheduled workflow that GitHub disables after 60 days without activity. It also needed a firewall script, a systemd service, IPv4 and IPv6 rule sets and a certificate.
- **Let the server update the allowlist itself** on a timer: no human involved, but the firewall would change unreviewed from a download, and a failed update goes unnoticed.
- **A locally managed tunnel** (routing rules in a config file in the repo): rules reviewed in git, but it needs a credentials file as an extra secret, a CLI login to create the tunnel and a mounted file in the accessory. Worth switching to if the number of Services grows.

## Consequences

If `cloudflared` stops, the site is down until Kamal restarts it; it keeps several connections to different Cloudflare data centres. Leaving Cloudflare would mean publishing ports and getting certificates again. `cloudflared` is pinned to an exact version and updated by hand, because Dependabot does not read `config/deploy.yml`. Each future Service (ADR 0001) is one more public hostname on the same tunnel, pointing at kamal-proxy, which routes by hostname. Deploys are unaffected: Kamal and the Deploy workflow still reach the server over SSH.
