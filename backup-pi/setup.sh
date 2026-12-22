#!/usr/bin/env bash
set -euo pipefail

# Packages to install:
packages=(
	wireguard-tools
	smartmontools
	hdparm
	gpiod
	restic
	unattended-upgrades
)

# Max ram for logs
LOG_MAX_STORAGE=20M

# Max time before restart
RESTART_TIME=15s

# Check for root user status:
if [[ $EUID -ne 0 ]]; then
	echo "Not root user, run with sudo: sudo bash setup.sh" >&2
	exit 1
fi


apt-get update
apt-get full-upgrade -y
apt-get install -y "${packages[@]}"


mkdir -p /etc/systemd/journald.conf.d
cat > /etc/systemd/journald.conf.d/backup-pi.conf << EOF
[Journal]
Storage=volatile
RuntimeMaxUse=${LOG_MAX_STORAGE}
EOF

mkdir -p /etc/systemd/system.conf.d
cat > /etc/systemd/system.conf.d/99-watchdog.conf << EOF
[Manager]
RuntimeWatchdogSec=${RESTART_TIME}
EOF

systemctl restart systemd-journald

echo "Restart required, restarting pi now..."

sleep 5

reboot
