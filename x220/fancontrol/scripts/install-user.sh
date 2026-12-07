#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd -- "$SCRIPT_DIR/.." && pwd)"
PLASMOIDS_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/plasma/plasmoids"
QML_PLUGIN_SRC="$PROJECT_DIR/plasma/qml_plugin"
QML_PLUGIN_BUILD="$QML_PLUGIN_SRC/build"
QML_USER_DIR="$HOME/.local/lib64/qt6/qml"
ENV_D_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/environment.d"
ENV_D_FILE="$ENV_D_DIR/90-thinkpad-fancontrol.conf"

for cmd in cmake; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "Error: '$cmd' is required to build the Qt6 QML D-Bus plugin." >&2
    exit 1
  fi
done

echo "Building Qt6 QML D-Bus plugin..."
cmake -S "$QML_PLUGIN_SRC" -B "$QML_PLUGIN_BUILD" -DCMAKE_INSTALL_PREFIX="$QML_USER_DIR"
cmake --build "$QML_PLUGIN_BUILD" -j"$(nproc)"
cmake --install "$QML_PLUGIN_BUILD"

mkdir -p "$ENV_D_DIR"
printf 'QML_IMPORT_PATH=%s${QML_IMPORT_PATH:+:$QML_IMPORT_PATH}\n' "$QML_USER_DIR" > "$ENV_D_FILE"
echo "Configured $ENV_D_FILE"

if command -v systemctl >/dev/null 2>&1 && systemctl --user show-environment >/dev/null 2>&1; then
  current_qml_path="$(systemctl --user show-environment | sed -n 's/^QML_IMPORT_PATH=//p' | head -n1)"
  case ":$current_qml_path:" in
    *":$QML_USER_DIR:"*) ;;
    *)
      if [[ -n "$current_qml_path" ]]; then
        systemctl --user set-environment "QML_IMPORT_PATH=$QML_USER_DIR:$current_qml_path"
      else
        systemctl --user set-environment "QML_IMPORT_PATH=$QML_USER_DIR"
      fi
      ;;
  esac
fi

mkdir -p "$PLASMOIDS_DIR"

for pkg in org.thinkpad.plasma.batteryfan org.thinkpad.plasma.fancompanion; do
  src="$PROJECT_DIR/plasma/$pkg"
  dest="$PLASMOIDS_DIR/$pkg"
  rm -rf "$dest"
  cp -rL "$src" "$dest"
  echo "Installed plasmoid: $dest"
done

if command -v kpackagetool6 >/dev/null 2>&1; then
  for pkg in org.thinkpad.plasma.batteryfan org.thinkpad.plasma.fancompanion; do
    kpackagetool6 -t Plasma/Applet --show "$pkg" >/dev/null
    echo "Verified KPackage: $pkg"
  done
fi

cat <<'EOF'

User-level Plasma widgets and Qt6 QML D-Bus plugin installed.
Next steps:
1. Restart Plasma Shell so the System Tray loads the updated QML & D-Bus plugin:
     systemctl --user restart plasma-plasmashell.service
   (or log out and log back in)
2. Right-click the System Tray -> "Configure System Tray..." -> "Entries":
   - Option A (Unified popup, recommended):
       Set "Power, Battery & ThinkPad Fan" to "Always shown" (or "Shown when relevant")
       and optionally set built-in "Power and Battery" to "Disabled".
   - Option B (Companion icon alongside built-in Power & Battery):
       Keep "Power and Battery" enabled and set "ThinkPad X220 Fan Monitor" to "Always shown".
EOF
