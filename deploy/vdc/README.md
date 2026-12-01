# lamor.fer.hr on Srce VDC

The production site runs on a virtual server in Srce's VDC service (requested 30 Nov 2026 by L. Petrović through vdc.srce.hr). GitHub stays the source: Pages CMS and local pushes go to `main`, and GitHub Pages keeps serving a preview at https://unizgfer-lamor.github.io/lamor-web/.

| | |
|---|---|
| Server | `lamor.fer.hr`, Ubuntu 26.04, 1 vCPU, 1.6 GB RAM, 2 GB swap, 95 GB disk |
| Addresses | IPv4 `31.147.205.160`; IPv6 `2001:b68:d:2004:2003:0:2:1a3` (not reachable from outside as of 1 Dec 2026, so no AAAA record yet) |
| Access | `ssh lpetrovic@31.147.205.160`, keys only. Web console: vdc.srce.hr (CARNET network or VPN), Service Broker → Resources |
| Renewal | Srce approves VDC resources for one year and emails a reminder a month before expiry; an unrenewed server is shut down |
| Backups | Srce backs up the whole VM every night |

## How a change goes live

`lamor-deploy.timer` runs `/usr/local/bin/lamor-deploy` (this folder's `lamor-deploy.sh`) as user `lamorweb` every 3 minutes. It fetches `origin/main` from the public repository and, when the commit is new, runs `git lfs pull`, `npm ci`, `npm run build` with `BASE_PATH=/` and `SITE_URL=https://lamor.fer.hr`, and `scripts/check-dist.mjs`. If all pass, it moves `dist` to `/srv/lamor-web/releases/<sha>` and points the `current` symlink at it. A failed build leaves the live site as it was. The server holds no GitHub credentials and GitHub holds none for the server.

Caddy serves `/srv/lamor-web/current` with `404.html` for missing pages.

## Common tasks

```bash
journalctl -u lamor-deploy -n 50                  # last builds
sudo systemctl start lamor-deploy                 # deploy now instead of waiting
sudo -u lamorweb lamor-deploy --force             # rebuild the live commit
ls -t /srv/lamor-web/releases                     # rollback: newest first
sudo -u lamorweb ln -sfn /srv/lamor-web/releases/<sha> /srv/lamor-web/current
```

To change the server setup, edit the files here and run `sudo bash setup.sh` from a copy of this folder on the server; the script can be run again safely.

## Switching lamor.fer.hr to this server

1. FER IT (UITI) replaces the record `lamor.fer.hr CNAME www.fer.hr` with `lamor.fer.hr A 31.147.205.160` and removes the redirect on FER's web server.
2. When `dig +short lamor.fer.hr` returns `31.147.205.160`, edit `/etc/caddy/Caddyfile` as its comments say (drop the `:80` block, enable the `lamor.fer.hr` block) and run `sudo systemctl reload caddy`. Caddy gets a Let's Encrypt certificate and redirects HTTP to HTTPS. Copy the change back into `Caddyfile` here.

## Maintenance

Ubuntu and Caddy update themselves through unattended-upgrades and reboot at 04:30 when a kernel update needs it. The firewall (ufw) allows only 22, 80 and 443. Node.js is Ubuntu's package (22.x, which `package.json` allows) and is used only for the build. Under Srce's rules the lab answers for the server's security and must fix an incident within 3 working days.
