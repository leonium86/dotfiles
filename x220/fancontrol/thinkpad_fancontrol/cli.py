"""CLI and QML bridge client (thinkpad-fanctl) for org.thinkpad.FanControl."""

from __future__ import annotations

import argparse
import json
import sys
from typing import Any

import dbus

from .config import VALID_FAN_LEVELS, VALID_MODES
from .sensors import FanControlError, ThinkPadHardware

DBUS_BUS_NAME = "org.thinkpad.FanControl"
DBUS_OBJECT_PATH = "/org/thinkpad/FanControl"
DBUS_INTERFACE = "org.thinkpad.FanControl"

POWER_PROFILES_BUS = "net.hadess.PowerProfiles"
POWER_PROFILES_PATH = "/net/hadess/PowerProfiles"
POWER_PROFILES_IFACE = "net.hadess.PowerProfiles"


def _dbus_to_python(value: Any) -> Any:
    if isinstance(value, dbus.Boolean):
        return bool(value)
    if isinstance(value, (dbus.Int16, dbus.Int32, dbus.Int64, dbus.UInt16, dbus.UInt32, dbus.UInt64)):
        return int(value)
    if isinstance(value, dbus.Double):
        return float(value)
    if isinstance(value, dbus.String):
        return str(value)
    if isinstance(value, dbus.Array):
        return [_dbus_to_python(item) for item in value]
    if isinstance(value, dbus.Dictionary):
        return {str(k): _dbus_to_python(v) for k, v in value.items()}
    return value


def _read_power_profile(bus: dbus.SystemBus) -> str:
    try:
        proxy = bus.get_object(POWER_PROFILES_BUS, POWER_PROFILES_PATH)
        props = dbus.Interface(proxy, "org.freedesktop.DBus.Properties")
        return str(props.Get(POWER_PROFILES_IFACE, "ActiveProfile"))
    except dbus.DBusException:
        return "unknown"


def read_status_payload(hardware: ThinkPadHardware | None = None) -> dict[str, Any]:
    """Read status from the D-Bus daemon, falling back to local sysfs read-only inspection."""
    hw = hardware or ThinkPadHardware()
    try:
        bus = dbus.SystemBus()
        proxy = bus.get_object(DBUS_BUS_NAME, DBUS_OBJECT_PATH)
        iface = dbus.Interface(proxy, DBUS_INTERFACE)
        raw = _dbus_to_python(iface.GetStatus())
        return {
            "daemon_running": True,
            "mode": raw.get("Mode", "auto"),
            "effective_curve": raw.get("EffectiveCurve", ""),
            "power_profile": raw.get("PowerProfile", "unknown"),
            "fan_control_enabled": raw.get("FanControlEnabled", False),
            "fan_status": raw.get("FanStatus", "unknown"),
            "fan_level": raw.get("FanLevel", "unknown"),
            "target_level": raw.get("TargetLevel", "auto"),
            "manual_level": raw.get("ManualLevel", "auto"),
            "fan_rpm": raw.get("FanRpm", 0),
            "cpu_temp_c": None if raw.get("CpuTempC", -1.0) < 0 else raw["CpuTempC"],
            "package_temp_c": None if raw.get("PackageTempC", -1.0) < 0 else raw["PackageTempC"],
            "pch_temp_c": None if raw.get("PchTempC", -1.0) < 0 else raw["PchTempC"],
            "core_temps_c": raw.get("CoreTempsC", []),
            "emergency_active": raw.get("EmergencyActive", False),
            "status_message": raw.get("StatusMessage", ""),
            "last_error": raw.get("LastError", ""),
        }
    except dbus.DBusException:
        # Daemon is not running; provide safe read-only hardware snapshot.
        thermals = hw.read_thermals()
        try:
            fan_state = hw.read_fan_state()
            fan_enabled = fan_state.fan_control_enabled
            fan_status = fan_state.status
            fan_level = fan_state.level
            fan_rpm = fan_state.speed_rpm
        except FanControlError as exc:
            fan_enabled = hw.is_fan_control_enabled()
            fan_status = "unavailable"
            fan_level = "unknown"
            fan_rpm = thermals.hwmon_fan_rpm or 0
            err_msg = str(exc)
        else:
            err_msg = ""

        try:
            power_profile = _read_power_profile(dbus.SystemBus())
        except dbus.DBusException:
            power_profile = "unknown"

        msg = "thinkpad-fancontrol service is not running (read-only view)"
        if not fan_enabled:
            msg = "thinkpad-fancontrol service inactive; fan_control=1 not enabled"

        return {
            "daemon_running": False,
            "mode": "auto",
            "effective_curve": "",
            "power_profile": power_profile,
            "fan_control_enabled": fan_enabled,
            "fan_status": fan_status,
            "fan_level": fan_level,
            "target_level": fan_level,
            "manual_level": "auto",
            "fan_rpm": fan_rpm if fan_rpm > 0 else (thermals.hwmon_fan_rpm or 0),
            "cpu_temp_c": thermals.cpu_temp_c,
            "package_temp_c": thermals.package_temp_c,
            "pch_temp_c": thermals.pch_temp_c,
            "core_temps_c": thermals.core_temps_c,
            "emergency_active": False,
            "status_message": msg,
            "last_error": err_msg,
        }


def _call_daemon(method: str, *args: str) -> None:
    bus = dbus.SystemBus()
    proxy = bus.get_object(DBUS_BUS_NAME, DBUS_OBJECT_PATH)
    iface = dbus.Interface(proxy, DBUS_INTERFACE)
    getattr(iface, method)(*args, timeout=60.0)


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        prog="thinkpad-fanctl",
        description="Inspect and control ThinkPad X220 fan daemon over D-Bus",
    )
    sub = parser.add_subparsers(dest="command", required=True)

    p_status = sub.add_parser("status", help="Show current fan and thermal status")
    p_status.add_argument("--json", action="store_true", help="Output JSON")

    p_mode = sub.add_parser("set-mode", help="Set fan control mode")
    p_mode.add_argument("mode", choices=VALID_MODES)

    p_level = sub.add_parser("set-level", help="Set manual fan level")
    p_level.add_argument("level", choices=VALID_FAN_LEVELS)

    sub.add_parser("auto", help="Restore firmware EC auto fan control")
    sub.add_parser("reload", help="Reload daemon configuration from disk")
    return parser


def main(argv: list[str] | None = None) -> int:
    parser = build_parser()
    args = parser.parse_args(argv)

    if args.command == "status":
        payload = read_status_payload()
        if args.json:
            print(json.dumps(payload))
        else:
            print(f"Daemon running:      {payload['daemon_running']}")
            print(f"fan_control=1:       {payload['fan_control_enabled']}")
            print(f"Mode:                {payload['mode']}")
            if payload["effective_curve"]:
                print(f"Effective curve:     {payload['effective_curve']}")
            print(f"Power profile:       {payload['power_profile']}")
            print(f"Fan level / RPM:     {payload['fan_level']} / {payload['fan_rpm']} RPM")
            print(f"CPU / PCH temp:      {payload['cpu_temp_c']} C / {payload['pch_temp_c']} C")
            print(f"Status:              {payload['status_message']}")
            if payload["last_error"]:
                print(f"Last error:          {payload['last_error']}")
        return 0

    try:
        if args.command == "set-mode":
            _call_daemon("SetMode", args.mode)
        elif args.command == "set-level":
            _call_daemon("SetManualLevel", args.level)
        elif args.command == "auto":
            _call_daemon("RestoreAuto")
        elif args.command == "reload":
            _call_daemon("ReloadConfig")
    except dbus.DBusException as exc:
        print(f"Error: {exc.get_dbus_message() or exc}", file=sys.stderr)
        return 1

    return 0


if __name__ == "__main__":
    sys.exit(main())
