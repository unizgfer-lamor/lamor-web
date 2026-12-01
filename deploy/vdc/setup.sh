#!/usr/bin/env bash
# One-time (idempotent) setup of the lamor.fer.hr server on Srce VDC (Ubuntu 26.04).
# Run as root from a checkout of this folder:  sudo bash setup.sh
set -euo pipefail
cd "$(dirname "$0")"

SITE_USER=lamorweb
SITE_HOME=/srv/lamor-web
REPO_URL=https://github.com/unizgfer-lamor/lamor-web.git

timedatectl set-timezone Europe/Zagreb

# SSH: keys only. sshd keeps the first value it reads, and 10- sorts before cloud-init's 50-.
cat > /etc/ssh/sshd_config.d/10-lamor.conf <<'CONF'
PasswordAuthentication no
KbdInteractiveAuthentication no
PermitRootLogin no
CONF
sshd -t && systemctl reload ssh

# Packages. Caddy comes from its official repository because it faces the internet;
# Node from Ubuntu (only used to build, never exposed).
apt-get update -q
apt-get install -y -q git git-lfs nodejs npm ufw unattended-upgrades curl gnupg debian-keyring debian-archive-keyring apt-transport-https
if [ ! -f /etc/apt/sources.list.d/caddy-stable.list ]; then
  curl -1sLf https://dl.cloudsmith.io/public/caddy/stable/gpg.key | gpg --dearmor --yes -o /usr/share/keyrings/caddy-stable-archive-keyring.gpg
  curl -1sLf https://dl.cloudsmith.io/public/caddy/stable/debian.deb.txt > /etc/apt/sources.list.d/caddy-stable.list
  apt-get update -q
fi
apt-get install -y -q caddy

# Automatic updates, including Caddy, with a reboot at night when the kernel needs one.
cat > /etc/apt/apt.conf.d/52lamor-unattended <<'CONF'
Unattended-Upgrade::Origins-Pattern { "site=dl.cloudsmith.io,component=main"; };
Unattended-Upgrade::Automatic-Reboot "true";
Unattended-Upgrade::Automatic-Reboot-Time "04:30";
CONF
cat > /etc/apt/apt.conf.d/20auto-upgrades <<'CONF'
APT::Periodic::Update-Package-Lists "1";
APT::Periodic::Unattended-Upgrade "1";
CONF

# Firewall: SSH and web only.
ufw default deny incoming
ufw default allow outgoing
ufw allow 22/tcp
ufw allow 80/tcp
ufw allow 443/tcp
ufw allow 443/udp
ufw --force enable

# Site user, checkout and deploy units.
id "$SITE_USER" >/dev/null 2>&1 || useradd --system --home-dir "$SITE_HOME" --create-home --shell /usr/sbin/nologin "$SITE_USER"
chmod 755 "$SITE_HOME"
install -d -o "$SITE_USER" -g "$SITE_USER" -m 755 "$SITE_HOME/releases"
if [ ! -d "$SITE_HOME/repo/.git" ]; then
  sudo -u "$SITE_USER" git clone --quiet "$REPO_URL" "$SITE_HOME/repo"
  sudo -u "$SITE_USER" git -C "$SITE_HOME/repo" lfs install --local
fi
install -m 755 lamor-deploy.sh /usr/local/bin/lamor-deploy
install -m 644 lamor-deploy.service lamor-deploy.timer /etc/systemd/system/
install -m 644 Caddyfile /etc/caddy/Caddyfile
systemctl daemon-reload
systemctl enable --now lamor-deploy.timer
caddy validate --config /etc/caddy/Caddyfile --adapter caddyfile
systemctl reload-or-restart caddy

echo "Setup done. First build: sudo systemctl start lamor-deploy.service && journalctl -fu lamor-deploy"
