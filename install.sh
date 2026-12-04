#!/bin/bash
#
# Deploy the files in this repo to their live locations.
#
#   sudo ./install.sh     copy files into place, reload systemd, enable the timer
#   ./install.sh diff     show how the live system differs from the repo
#   ./install.sh import   copy the live files into the repo (after a live edit)
#

set -e
cd "$(dirname "$0")"

# repo path (= live path without the leading /) : file mode
FILES=(
    usr/local/lib/monthly-reboot/common.sh:644
    usr/local/sbin/set-next-monthly-reboot:755
    usr/local/sbin/clear-next-monthly-reboot:755
    usr/local/sbin/monthly-reboot-run.sh:755
    etc/systemd/system/monthly-reboot.service:644
    etc/systemd/system/monthly-reboot.timer:644
)

if [ "$1" = "diff" ]; then
    for entry in "${FILES[@]}"; do
        f="${entry%%:*}"
        diff -u --label "live: /$f" --label "repo: $f" "/$f" "$f" || true
    done
    exit 0
fi

if [ "$1" = "import" ]; then
    for entry in "${FILES[@]}"; do
        f="${entry%%:*}"
        cp "/$f" "$f"
    done
    git status --short
    exit 0
fi

for entry in "${FILES[@]}"; do
    f="${entry%%:*}"
    install -D -o root -g root -m "${entry##*:}" "$f" "/$f"
done

mkdir -p /var/lib/monthly-reboot

systemctl daemon-reload
systemctl enable --now monthly-reboot.timer
systemctl list-timers monthly-reboot.timer --all
