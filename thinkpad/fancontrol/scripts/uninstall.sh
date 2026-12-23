#!/usr/bin/env bash
set -euo pipefail

MODE="auto"
PURGE=0

for arg in "$@"; do
  case "$arg" in
    --user) MODE="user" ;;
    --system) MODE="system" ;;
    --all) MODE="all" ;;
    --purge) PURGE=1 ;;
    -h|--help)
      echo "Usage: $0 [--user|--system|--all] [--purge]"
      exit 0
      ;;
    *)
      echo "Usage: $0 [--user|--system|--all] [--purge]" >&2
      exit 2
      ;;
  esac
done

if [[ "$MODE" == "auto" ]]; then
  if [[ "${EUID:-$(id -u)}" -eq 0 ]]; then
    MODE="all"
  else
    MODE="user"
  fi
fi

uninstall_user() {
  local target_home="${HOME}"
  if [[ -n "${SUDO_USER:-}" ]]; then
    target_home="$(getent passwd "$SUDO_USER" | cut -d: -f6)"
  fi
  local plasmoids_dir="$target_home/.local/share/plasma/plasmoids"
  for pkg in org.thinkpad.plasma.fan org.thinkpad.plasma.t480fan; do
    if [[ -d "$plasmoids_dir/$pkg" ]]; then
      rm -rf "$plasmoids_dir/$pkg"
      echo "Removed plasmoid: $plasmoids_dir/$pkg"
    fi
  done

  local qml_user_dir="$target_home/.local/lib64/qt6/qml"
  if [[ -d "$qml_user_dir/org/thinkpad/fancontrol" ]]; then
    rm -rf "$qml_user_dir/org/thinkpad/fancontrol"
    rmdir -p "$qml_user_dir/org/thinkpad" 2>/dev/null || true
    echo "Removed QML plugin: $qml_user_dir/org/thinkpad/fancontrol"
  fi

  local env_file="$target_home/.config/environment.d/90-thinkpad-fancontrol.conf"
  if [[ -f "$env_file" ]]; then
    rm -f "$env_file"
    echo "Removed environment config: $env_file"
  fi

  if [[ "${EUID:-$(id -u)}" -ne 0 ]] && command -v systemctl >/dev/null 2>&1 && systemctl --user show-environment >/dev/null 2>&1; then
    local cur_qml
    cur_qml="$(systemctl --user show-environment | sed -n 's/^QML_IMPORT_PATH=//p' | head -n1)"
    if [[ "$cur_qml" == "$qml_user_dir" ]]; then
      systemctl --user unset-environment QML_IMPORT_PATH || true
    elif [[ -n "$cur_qml" ]]; then
      local updated_qml
      updated_qml="$(printf '%s' "$cur_qml" | tr ':' '\n' | grep -Fxv "$qml_user_dir" | paste -sd: - || true)"
      if [[ -n "$updated_qml" ]]; then
        systemctl --user set-environment "QML_IMPORT_PATH=$updated_qml" || true
      else
        systemctl --user unset-environment QML_IMPORT_PATH || true
      fi
    fi
  fi
}

uninstall_system() {
  if [[ "${EUID:-$(id -u)}" -ne 0 ]]; then
    echo "Error: --system/--all uninstall requires root (use sudo)." >&2
    exit 1
  fi

  systemctl disable --now thinkpad-fancontrol.service >/dev/null 2>&1 || true

  if [[ -w /proc/acpi/ibm/fan ]] && grep -qiE '^(Y|1)$' /sys/module/thinkpad_acpi/parameters/fan_control 2>/dev/null; then
    printf 'level auto\n' > /proc/acpi/ibm/fan || true
    echo "Restored EC auto fan control."
  fi

  rm -f \
    /etc/systemd/system/thinkpad-fancontrol.service \
    /usr/share/polkit-1/actions/org.thinkpad.FanControl.policy \
    /etc/dbus-1/system.d/org.thinkpad.FanControl.conf \
    /etc/modprobe.d/thinkpad_acpi.conf \
    /usr/local/bin/thinkpad-fand \
    /usr/local/bin/thinkpad-fanctl
  rm -rf /usr/local/lib/thinkpad-fancontrol /usr/local/share/doc/thinkpad-fancontrol /usr/local/share/doc/thinkpad-t480-fancontrol

  if [[ "$PURGE" -eq 1 ]]; then
    rm -rf /etc/thinkpad-fancontrol /var/lib/thinkpad-fancontrol
  fi

  systemctl daemon-reload
  systemctl reload dbus.service >/dev/null 2>&1 || systemctl reload dbus-broker.service >/dev/null 2>&1 || true
  echo "System components removed."
}

case "$MODE" in
  user)   uninstall_user ;;
  system) uninstall_system ;;
  all)    uninstall_user; uninstall_system ;;
esac
