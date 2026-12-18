# linux_monthly_reboot

Scheduled monthly reboot of the shared analysis computer, built on a systemd timer.

- **Default schedule:** first Sunday of every month at 03:00. If the machine was off then, the reboot runs after the next boot (`Persistent=true`).
- **One-time override:** the next reboot can be moved to a custom date. The default schedule comes back automatically after it runs.
- **Bringing a reboot forward:** if the custom date is *before* the next regular reboot, that regular reboot is skipped, so the machine doesn't reboot twice in a short time.

## Repository layout

Files are stored at the same path they have on the system, minus the leading `/`:

| Repo path | Live path | Role |
|---|---|---|
| `etc/systemd/system/monthly-reboot.timer` | `/etc/systemd/system/` | When to reboot |
| `etc/systemd/system/monthly-reboot.service` | `/etc/systemd/system/` | What the timer runs |
| `usr/local/sbin/monthly-reboot-run.sh` | `/usr/local/sbin/` | Does the reboot (or skips it) |
| `usr/local/sbin/set-next-monthly-reboot` | `/usr/local/sbin/` | Set a one-time reboot date |
| `usr/local/sbin/clear-next-monthly-reboot` | `/usr/local/sbin/` | Cancel the override |
| `usr/local/lib/monthly-reboot/common.sh` | `/usr/local/lib/monthly-reboot/` | Shared helpers |
| `install.sh` | — | Deploys the repo to the system |

Files created at runtime, **not** kept in the repo:

| Path | Exists when |
|---|---|
| `/etc/systemd/system/monthly-reboot.timer.d/next-reboot.conf` | A one-time override is active |
| `/var/lib/monthly-reboot/skip-next-regular.epoch` | An override was set *earlier* than the next regular reboot. Holds that regular reboot's time (Unix epoch) so it gets skipped. Deleted once it's used. |

## Usage

```bash
# When is the next reboot?
systemctl list-timers monthly-reboot.timer --all

# Move the next reboot to a specific date (must be before the following regular reboot)
sudo set-next-monthly-reboot "2027-01-20 22:00:00"

# Cancel it and go back to the default schedule
sudo clear-next-monthly-reboot
```

## Logs

All scripts log to the system journal with the tag `monthly-reboot`:

```bash
journalctl -t monthly-reboot                  # messages from the scripts
journalctl -u monthly-reboot.service          # service runs (and errors)
journalctl -u monthly-reboot.timer            # timer start/stop events
journalctl --list-boots                       # confirm reboots actually happened
```

If messages from before the last reboot are missing, the journal is probably not persistent. Fix it with:

```bash
sudo mkdir -p /var/log/journal
sudo systemctl restart systemd-journald
```

## Making changes

Edit the files in this repo, never the live copies, then:

```bash
./install.sh diff     # review what will change on the system
sudo ./install.sh     # deploy
git commit -am "..."  # record it
```

`install.sh` copies the files (it doesn't symlink them), so editing the repo changes nothing on the system until you deploy. It doesn't touch an active override or skip marker.

If someone edited a live file directly, `./install.sh diff` shows it. Pull the live files into the repo with `./install.sh import`, review with `git diff`, and commit; otherwise the next deploy overwrites the live edit.

## tools/ramtest/: RAM test from Linux (not deployed by install.sh)

`ramtest.sh` runs 16 parallel memtester copies over almost all free RAM (keeps 12 GiB for the system).
Run it with the machine idle, inside tmux: `sudo bash tools/ramtest/ramtest.sh <label>`.
Logs go to `/var/tmp/ramtest/<label>/`; `info.txt` records the installed DIMMs.

Check a run:

    grep -c Done /var/tmp/ramtest/<label>/*.log      # each file should show 1
    grep -al FAILURE /var/tmp/ramtest/<label>/*.log  # any file listed = errors

Dec 2026: bit-61 errors traced to the stick originally in slot A2 (removed; neurinho runs on 7 sticks, 224 GB, DDR4-2666).
Summary per run in `tools/ramtest/results_2026-12.txt`; raw logs not kept.
Notes: dmidecode serials can be stale after swapping identical sticks, so track sticks by physical label.
After any RAM change the BIOS stops at a "memory changed" prompt (press F1).
