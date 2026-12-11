# protonpass

**Automatic, encrypted daily backups of your Proton Pass vaults on a Linux server.**

A systemd user timer runs `bin/proton-pass-backup` once a day. It uses Proton's official
[`pass-cli`](https://protonpass.github.io/pass-cli/) and writes into `~/backups/proton-pass/<YYYY-MM-DD>/`:

| File | What it is | How to open |
|---|---|---|
| `proton-pass-archive.html` | Proton's own offline archive (all vaults, attachments) | Open in any browser, enter the backup password |
| `items.json.gpg` | Every item as JSON, for importing elsewhere | `gpg -d items.json.gpg > items.json` |

- Both files are encrypted with **your** backup password; plaintext never touches the disk.
- Runs with a **read-only** personal access token; renews it before it expires and grants it new vaults.
- **Checks every backup:** decrypts it to prove the password works, compares item counts between the two files,
  and warns if the count drops by more than 20 % (accidental mass delete?).
- Keeps the last 14 days locally. A run missed while the server was off happens at next boot.
- Optional **Telegram alerts** on any failure or warning.

## Requirements

Linux with systemd, `jq`, `gpg`, `curl`, and a Proton account with Proton Pass.

## Setup

```bash
# 1. Proton's CLI
curl -fsSL https://proton.me/download/pass-cli/install.sh -o /tmp/pass-install.sh
PROTON_PASS_CLI_INSTALL_DIR=$HOME/.local/bin bash /tmp/pass-install.sh

# 2. Script + daily timer (00:30 UTC; to change it, edit systemd/proton-pass-backup.timer and re-run ./install.sh)
git clone https://github.com/maamoonxviii/protonpass && cd protonpass
./install.sh
sudo loginctl enable-linger "$USER"     # once, so the timer also runs while you're logged out

# 3. Backup password (never stored in Proton Pass itself, see "Keep in mind")
C=~/.config/proton-pass-backup
( umask 077; read -rsp 'backup password: ' P; printf '%s' "$P" > $C/backup-password ); echo

# 4. Sign in (prints a link valid for 10 minutes; approve it in a browser)
export PROTON_PASS_KEY_PROVIDER=fs PROTON_PASS_SESSION_DIR=$C/admin-session
~/.local/bin/pass-cli login

# 5. Read-only token for the job, with access to your vault(s)
~/.local/bin/pass-cli pat create --name proton-pass-backup --expiration 1y --output json > $C/pat.json
~/.local/bin/pass-cli pat access grant --personal-access-token-name proton-pass-backup --vault-name "<your vault>" --role viewer

# 6. Test
systemctl --user start proton-pass-backup.service && tail $C/backup.log
```

New vaults are picked up automatically on the next run.

### Optional: Telegram alerts

```bash
echo '<bot token from @BotFather>' > ~/.config/proton-pass-backup/telegram-bot-token
echo '<your chat id>'              > ~/.config/proton-pass-backup/telegram-chat-id
```

The token is handed to `curl` on stdin, so it never shows up in the process list.

### Optional: settings

`~/.config/proton-pass-backup/config`, plain `KEY=value` lines, one per line (the file is read, never executed):

| Key | Default | |
|---|---|---|
| `OUT_ROOT` | `~/backups/proton-pass` | where the dated folders go |
| `KEEP_DAYS` | `14` | local days to keep |
| `PAT_NAME` | `proton-pass-backup` | the token name from step 5 |
| `DRIVE_COPY_LOG` | empty | see below |

### Optional: an off-site copy that is checked

Any job that copies `~/backups/proton-pass` somewhere else can report success by appending `OK <date>` to a log.
Point `DRIVE_COPY_LOG` at that log and the next backup run warns if last night's copy is missing. Example with
[rclone](https://rclone.org) to Google Drive, in a root cron file:

```
# /etc/cron.d/proton-pass-offsite
0 2 * * * root rclone copy /home/<user>/backups/proton-pass <remote>:proton-pass --exclude ".incoming-*/**" --exclude latest >> /var/log/proton-pass-offsite.log 2>&1 && echo "OK $(date -u +\%F)" >> /var/log/proton-pass-offsite.log
```

```
DRIVE_COPY_LOG=/var/log/proton-pass-offsite.log
```

## If the Proton sign-in ends

The run warns you. Repeat step 4; backups keep running on the token in the meantime.

## Restoring

- From the server: `~/backups/proton-pass/latest/`.
- From an off-site copy: download a dated `proton-pass-archive.html`, open it in a desktop browser and enter the
  backup password. Or `gpg -d items.json.gpg` for the raw data.

## Keep in mind

Write the backup password down **outside** Proton Pass (and the credentials for your off-site storage).
If you lose access to your Proton account, a password stored only in Proton Pass locks you out of its own backups.

## License

MIT. See [LICENSE](LICENSE).
