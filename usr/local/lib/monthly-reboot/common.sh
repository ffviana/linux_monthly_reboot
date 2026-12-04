#!/bin/bash
#
# Shared helper functions for the monthly reboot mechanism.
#

STATE_DIR="/var/lib/monthly-reboot"
TIMER_NAME="monthly-reboot.timer"
OVERRIDE_DIR="/etc/systemd/system/monthly-reboot.timer.d"
OVERRIDE_FILE="${OVERRIDE_DIR}/next-reboot.conf"
SKIP_FILE="${STATE_DIR}/skip-next-regular.epoch"

log_monthly_reboot() {
    logger -t monthly-reboot "$1"
}

format_epoch() {
    date -d "@$1" '+%d/%m/%Y at %H:%M'
}

get_timer_next_epoch() {
    local raw
    raw="$(systemctl show -p NextElapseUSecRealtime --value "$TIMER_NAME" 2>/dev/null)"

    if [ -z "$raw" ] || [ "$raw" = "n/a" ]; then
        return 1
    fi

    date -d "$raw" +%s
}

# Return the next regular reboot date (first Sunday at 03:00) strictly after the given epoch.
get_next_regular_after_epoch() {
    python3 - "$1" <<'PY'
import sys
from datetime import datetime, timedelta

ref_epoch = int(sys.argv[1])
ref = datetime.fromtimestamp(ref_epoch)

# Start from the first day of the current month at 03:00.
year = ref.year
month = ref.month

while True:
    d = datetime(year, month, 1, 3, 0, 0)

    # weekday(): Monday=0 ... Sunday=6
    days_until_sunday = (6 - d.weekday()) % 7
    first_sunday = d + timedelta(days=days_until_sunday)

    if first_sunday.timestamp() > ref_epoch:
        print(int(first_sunday.timestamp()))
        break

    # Move to next month.
    if month == 12:
        year += 1
        month = 1
    else:
        month += 1
PY
}

# Return the next effective reboot date:
# - if an override exists, that override is the next reboot
# - if the next regular reboot is marked to be skipped, return the one after it
# - otherwise return the timer's next run
get_effective_next_reboot_epoch() {
    local timer_next
    timer_next="$(get_timer_next_epoch)" || return 1

    # If a one-time override exists, the timer's next run is already the effective reboot.
    if [ -f "$OVERRIDE_FILE" ]; then
        echo "$timer_next"
        return 0
    fi

    # If the next regular reboot should be skipped, return the following regular reboot.
    if [ -f "$SKIP_FILE" ]; then
        local skip_epoch
        skip_epoch="$(cat "$SKIP_FILE")"

        if [ "$timer_next" -eq "$skip_epoch" ]; then
            get_next_regular_after_epoch "$skip_epoch"
            return 0
        fi
    fi

    echo "$timer_next"
}

clear_override() {
    if [ -f "$OVERRIDE_FILE" ]; then
        rm -f "$OVERRIDE_FILE"
        rmdir --ignore-fail-on-non-empty "$OVERRIDE_DIR" 2>/dev/null || true
        systemctl daemon-reload
    fi
}

clear_skip_marker() {
    rm -f "$SKIP_FILE"
}
