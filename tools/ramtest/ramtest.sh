#!/bin/bash
# Run memtester in parallel on most of the free RAM.
# Usage (inside tmux): sudo bash ~/ramtest.sh <label>
label=${1:-run}
dir=/var/tmp/ramtest/$label
mkdir -p "$dir"

avail=$(awk '/MemAvailable/ {print int($2/1048576)}' /proc/meminfo)   # GiB free
n=16
size=$(( (avail - 12) / n ))                 # leave 12 GiB for the system
echo "$label: testing $n x ${size}G = $((n*size))G" | tee "$dir/info.txt"
dmidecode -t memory | grep -E "Locator|Part Number|Serial Number" >> "$dir/info.txt"

for i in $(seq 1 $n); do memtester ${size}G 2 > "$dir/$i.log" 2>&1 & done
wait
echo "Finished. Copies with errors:"; grep -il fail "$dir"/*.log || echo "none"
