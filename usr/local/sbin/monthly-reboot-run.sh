#!/bin/bash
#
# Run the scheduled reboot.
# This script:
# - performs a one-time override reboot if an override is active
# - skips one regular reboot if it was intentionally brought forward
# - logs all actions
# - restores the default monthly schedule after an override
#

set -e

OVERRIDE_FILE="/etc/systemd/system/monthly-reboot.timer.d/next-reboot.conf"
SKIP_FILE="/var/lib/monthly-reboot/skip-next-regular.epoch"

log_monthly_reboot() {
    logger -t monthly-reboot "$1"
}

format_epoch() {
    date -d "@$1" '+%d/%m/%Y at %H:%M'
}

mkdir -p /var/lib/monthly-reboot

NOW_EPOCH="$(date +%s)"

# Case 1: a one-time override exists.
if [ -f "$OVERRIDE_FILE" ]; then
    log_monthly_reboot "One-time override reboot triggered for $(format_epoch "$NOW_EPOCH")"

    rm -f "$OVERRIDE_FILE"
    rmdir --ignore-fail-on-non-empty /etc/systemd/system/monthly-reboot.timer.d 2>/dev/null || true
    systemctl daemon-reload

    log_monthly_reboot "Removed one-time override and restored the default monthly schedule"

    /usr/bin/systemctl --no-block reboot
    exit 0
fi

# Case 2: skip one regular reboot if it was intentionally brought forward.
if [ -f "$SKIP_FILE" ]; then
    SKIP_EPOCH="$(cat "$SKIP_FILE")"

    if [ $((NOW_EPOCH - SKIP_EPOCH)) -ge -300 ] && [ $((NOW_EPOCH - SKIP_EPOCH)) -le 300 ]; then
        log_monthly_reboot "Skipped regular reboot scheduled for $(format_epoch "$SKIP_EPOCH") because it was brought forward"
        rm -f "$SKIP_FILE"
        exit 0
    fi
fi

# Case 3: normal regular reboot.
log_monthly_reboot "Regular scheduled reboot triggered for $(format_epoch "$NOW_EPOCH")"
/usr/bin/systemctl --no-block reboot
