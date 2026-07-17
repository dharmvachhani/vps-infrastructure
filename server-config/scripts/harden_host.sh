#!/usr/bin/env bash
set -euo pipefail

# Host-level hardening: brute-force protection + automatic security updates.
# Idempotent. Run as root (setup.sh calls this).

echo "[harden_host] Installing fail2ban + unattended-upgrades"
export DEBIAN_FRONTEND=noninteractive
apt-get update -y
apt-get install -y fail2ban unattended-upgrades

# ---- fail2ban: protect SSH from brute force ----
JAIL="/etc/fail2ban/jail.d/sshd.local"
echo "[harden_host] Writing $JAIL"
cat > "$JAIL" <<'EOF'
[sshd]
enabled  = true
port     = ssh
backend  = systemd
maxretry = 5
findtime = 10m
bantime  = 1h
EOF

echo "[harden_host] Enabling fail2ban"
systemctl enable fail2ban >/dev/null 2>&1 || true
systemctl restart fail2ban || true

# ---- unattended-upgrades: apply security updates automatically ----
echo "[harden_host] Enabling automatic security updates"
cat > /etc/apt/apt.conf.d/20auto-upgrades <<'EOF'
APT::Periodic::Update-Package-Lists "1";
APT::Periodic::Unattended-Upgrade "1";
EOF
systemctl enable unattended-upgrades >/dev/null 2>&1 || true
systemctl restart unattended-upgrades || true

echo "[harden_host] Done"
echo "[harden_host]   fail2ban status: fail2ban-client status sshd"
