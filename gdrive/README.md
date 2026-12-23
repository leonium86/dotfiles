# Google Drive (`gdrive/`)

Credential-free `rclone` mount setup that mounts `gdrive:` at `~/GoogleDrive` and adds sidebar bookmarks in **Nautilus (GTK)** and **Dolphin (KDE)**. No OAuth tokens or secrets are stored in this repository.

## Usage

Run automatically by `./install.sh` (skip with `--no-gdrive`), or standalone:

```bash
./gdrive/setup-gdrive.sh            # Install units, bookmarks & check auth
./gdrive/setup-gdrive.sh --dry-run  # Preview actions without making changes
./gdrive/setup-gdrive.sh --help     # Show usage help
```

## What's Included

| File | Purpose |
| :--- | :--- |
| `setup-gdrive.sh` | Installs systemd user units, adds GTK/Dolphin bookmarks, and checks `gdrive:` auth |
| `rclone-gdrive.service` | Mounts `gdrive:` → `~/GoogleDrive` with `--vfs-cache-mode full` (5G max cache, 24h max age, 15s poll interval) |
| `rclone-gdrive.path` | Watches `~/.config/rclone/rclone.conf` and auto-starts the mount once you authenticate |

`rclone-gdrive.service` uses `ConditionPathExists=%h/.config/rclone/rclone.conf` so it never crash-loops before login.

## Signing In & Managing the Mount

```bash
# Authenticate (only needed once per machine)
rclone config create gdrive drive scope=drive

# Status & manual control
systemctl --user status rclone-gdrive.service rclone-gdrive.path
systemctl --user restart rclone-gdrive.service
journalctl --user -u rclone-gdrive.service -n 30
```

## Notes

- **LibreOffice compatibility:** [`libreoffice/setup-libreoffice.sh`](../libreoffice/README.md) disables `.~lock.*#` files in Drive and keeps temp files local so saves don't clutter Drive Trash or trigger stuck lock errors.
- **Native Google Docs:** Files created as native Google Docs/Sheets appear with size `0` (`-1` in `rclone lsf`). Edit those in the browser or save a `.docx`/`.xlsx` copy if working in LibreOffice. Real `.docx`/`.xlsx` files save directly with no issues.
- **Rate limits (optional):** rclone's shared Google Drive `client_id` can hit `403 RATE_LIMIT_EXCEEDED` slowdowns. Creating your own Google Cloud Desktop OAuth `client_id`/`client_secret` (see [rclone docs](https://rclone.org/drive/#making-your-own-client-id)) and applying it locally avoids global rate limits—never commit credentials here.
