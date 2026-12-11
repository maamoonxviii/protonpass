#!/usr/bin/env bash
# Install / re-link the Proton Pass daily backup for the current user.
# Links the script and service from this repo, so `git pull` updates them. The timer is copied:
# after changing systemd/proton-pass-backup.timer, run this again.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
mkdir -p ~/.local/bin ~/.config/systemd/user ~/.config/proton-pass-backup
chmod 700 ~/.config/proton-pass-backup
ln -sfn "$here/bin/proton-pass-backup" ~/.local/bin/proton-pass-backup
ln -sfn "$here/systemd/proton-pass-backup.service" ~/.config/systemd/user/proton-pass-backup.service
cp "$here/systemd/proton-pass-backup.timer" ~/.config/systemd/user/proton-pass-backup.timer
systemctl --user daemon-reload
systemctl --user enable --now proton-pass-backup.timer
command -v ~/.local/bin/pass-cli >/dev/null || echo "Next: install pass-cli (see README)."
systemctl --user list-timers proton-pass-backup.timer --no-pager
