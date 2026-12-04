#!/bin/bash
#
# Run the scheduled reboot.
# This script:
# - performs a one-time override reboot if an override is active, then restores the default schedule
# - skips one regular reboot if it was intentionally brought forward
# - never reboots a machine that booted less than an hour ago (catch-up runs after downtime)
# - logs all actions
#

set -e

OVERRIDE_FILE="/etc/systemd/system/monthly-reboot.timer.d/next-reboot.conf"
SKIP_FILE="/var/lib/monthly-reboot/skip-next-regular.epoch"
MIN_UPTIME=3600

log_monthly_reboot() {
    logger -t monthly-reboot "$1"
}

format_epoch() {
    date -d "@$1" '+%d/%m/%Y at %H:%M'
}

mkdir -p /var/lib/monthly-reboot

NOW_EPOCH="$(date +%s)"
UPTIME="$(cut -d. -f1 /proc/uptime)"
REASON="Regular scheduled reboot"

# Case 1: a one-time override exists. It only applies to this run, so remove it now.
if [ -f "$OVERRIDE_FILE" ]; then
    rm -f "$OVERRIDE_FILE"
    rmdir --ignore-fail-on-non-empty /etc/systemd/system/monthly-reboot.timer.d 2>/dev/null || true
    systemctl daemon-reload
    log_monthly_reboot "Removed one-time override and restored the default monthly schedule"
    REASON="One-time override reboot"

# Case 2: a regular run with a skip marker. The marker only applies to this run, so remove it now.
elif [ -f "$SKIP_FILE" ]; then
    SKIP_EPOCH="$(cat "$SKIP_FILE")"
    rm -f "$SKIP_FILE"

    if [ $((NOW_EPOCH - SKIP_EPOCH)) -ge -300 ] && [ $((NOW_EPOCH - SKIP_EPOCH)) -le 300 ]; then
        log_monthly_reboot "Skipped regular reboot scheduled for $(format_epoch "$SKIP_EPOCH") because it was brought forward"
        exit 0
    fi

    log_monthly_reboot "Removed stale skip marker for $(format_epoch "$SKIP_EPOCH")"
fi

# A run soon after boot is systemd catching up on a time the machine missed (Persistent=true).
# The machine has just booted, so rebooting again is pointless.
if [ "$UPTIME" -lt "$MIN_UPTIME" ]; then
    log_monthly_reboot "$REASON not done: the machine booted only $((UPTIME / 60)) min ago"
    exit 0
fi

log_monthly_reboot "$REASON triggered for $(format_epoch "$NOW_EPOCH")"
/usr/bin/systemctl --no-block reboot
