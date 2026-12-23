# LibreOffice (`libreoffice/`)

Configures **LibreOffice** with a custom **Microsoft 365 Dark** Fluent-inspired theme, Tabbed Ribbon UI, Microsoft Office default file formats, metric-matched fonts, and Google Drive (`rclone`) save optimizations.

## Usage

Run automatically by `./install.sh` (skip with `--no-libreoffice`), or standalone:

```bash
./libreoffice/setup-libreoffice.sh                # Install packages/fonts + theme + settings
./libreoffice/setup-libreoffice.sh --no-packages  # Skip distro package installs
./libreoffice/setup-libreoffice.sh --no-fonts     # Skip metric-matched MS Office fonts
./libreoffice/setup-libreoffice.sh --dry-run      # Preview actions without making changes
./libreoffice/setup-libreoffice.sh --help         # Show usage help
```

> Close LibreOffice before running the script (it overwrites `registrymodifications.xcu` on exit). The script checks for `soffice.bin` and warns instead of overwriting live state.

## What's Included

| Path | Purpose |
| :--- | :--- |
| `setup-libreoffice.sh` | Installs packages/fonts (if missing), builds & registers the theme `.oxt`, and patches `registrymodifications.xcu` |
| `theme/` | Plain XML sources for `Microsoft365Dark.oxt` (`Theme.xcu`, `description.xml`, `META-INF/manifest.xml`, `pkg-description/pkg-description.en`) |

## Applied Settings

### Theme & Interface
- **UI theme:** `Microsoft 365 Dark` (`LibreOfficeTheme = 1`, `ApplicationAppearance = 2`) — charcoal canvas (`#141414`), dark frame (`#1f1f1f`), elevated ribbon surface (`#292929`), Fluent brand blue accents (`#0f6cbd`), Excel green cell focus (`#107c41`), and crisp white document/sheet cells (`UseOnlyWhiteDocBackground = true`).
- **Ribbon layout:** Tabbed (`notebookbar.ui`) across Writer, Calc, Impress, and Draw with a neutral dark ribbon (`NotebookbarColorTransparency = 255`).
- **Icons:** Auto-selects the best installed Colibre pack (`colibre_dark_svg` → `colibre_dark` → `colibre_svg` → `colibre`).

### Microsoft Office Defaults
- **Default save formats** (`WarnAlienFormat = false`):
  - Writer → `Office Open XML Text` (`.docx`, Word 2010–365)
  - Calc → `Calc Office Open XML` (`.xlsx`, Excel 2010–365)
  - Impress → `Impress MS PowerPoint 2007 XML` (`.pptx`, PowerPoint 2007–365)
- **Writer default font:** `Calibri` (11 pt body/list, 14 pt headings; `Caption` and `Index` also `Calibri`). Installs `Carlito`, `Caladea`, and `Liberation` fonts for exact metric compatibility on Linux.
- **Calc formula syntax:** `Excel A1` (`Grammar = 2`, e.g. `=Sheet2!A1`).
- **Recovery & backups:** Local AutoRecovery every **5 minutes** (`UserAutoSaveEnabled = false`) and local `.bak` backups (`CreateBackup = true`) stored in `~/.config/libreoffice/4/user/backup`.

### Google Drive (`rclone`) Compatibility
- `UseDocumentOOoLockFile = false` — stops LibreOffice from uploading `.~lock.*#` files into `~/GoogleDrive` (keeps `UseDocumentSystemFileLocking = true` for local locking).
- `TempFileNextToLocalFile = false` — puts temporary save files in the local temp directory instead of inside `~/GoogleDrive`.
- Avoid editing the exact same Drive file on two devices at once when `.~lock.*#` files are disabled.

## Customizing or Reverting

- **Switch theme or toggle dark page canvas:** Open **Tools → Options → LibreOffice → Appearance** (uncheck **Use white document background** for dark pages).
- **Restore previous config:** Existing `registrymodifications.xcu` files are backed up next to the original with a `.bak.<timestamp>` suffix before patching.
- **Remove theme extension:**
  ```bash
  unopkg remove local.libreoffice.Microsoft365Dark
  ```
