"""ThinkPad X220 fan control daemon with thermal failsafe, D-Bus IPC, and PowerProfiles sync."""

from __future__ import annotations

import logging
import signal
import sys
import time
from dataclasses import dataclass
from pathlib import Path
from typing import Any, Callable

import dbus
import dbus.mainloop.glib
import dbus.service
from gi.repository import GLib

from .config import (
    DEFAULT_CONFIG_PATH,
    DEFAULT_STATE_PATH,
    POWER_PROFILE_TO_CURVE,
    VALID_FAN_LEVELS,
    VALID_MODES,
    CurveController,
    DaemonConfig,
    load_config,
    load_state,
    save_state,
)
from .polkit import (
    ACTION_RELOAD_CONFIG,
    ACTION_SET_DISENGAGED,
    ACTION_SET_LEVEL,
    ACTION_SET_MODE,
    PolkitAuthorizer,
)
from .sensors import FanControlError, FanState, ThermalSnapshot, ThinkPadHardware

try:
    import systemd.daemon as _sd_daemon
except ImportError:  # pragma: no cover
    _sd_daemon = None

DBUS_BUS_NAME = "org.thinkpad.FanControl"
DBUS_OBJECT_PATH = "/org/thinkpad/FanControl"
DBUS_INTERFACE = "org.thinkpad.FanControl"

POWER_PROFILES_BUS = "net.hadess.PowerProfiles"
POWER_PROFILES_PATH = "/net/hadess/PowerProfiles"
POWER_PROFILES_IFACE = "net.hadess.PowerProfiles"

LOGIN1_BUS = "org.freedesktop.login1"
LOGIN1_PATH = "/org/freedesktop/login1"
LOGIN1_IFACE = "org.freedesktop.login1.Manager"

LOG = logging.getLogger("thinkpad-fancontrol")


@dataclass
class EngineStatus:
    """Complete daemon status snapshot exposed over D-Bus and CLI."""

    mode: str
    effective_curve: str
    power_profile: str
    fan_control_enabled: bool
    fan_status: str
    fan_level: str
    target_level: str
    manual_level: str
    fan_rpm: int
    cpu_temp_c: float | None
    package_temp_c: float | None
    pch_temp_c: float | None
    core_temps_c: list[float]
    emergency_active: bool
    status_message: str
    last_error: str

    def to_dbus_dict(self) -> dbus.Dictionary:
        """Convert to D-Bus a{sv} dictionary."""
        return dbus.Dictionary(
            {
                "Mode": dbus.String(self.mode),
                "EffectiveCurve": dbus.String(self.effective_curve),
                "PowerProfile": dbus.String(self.power_profile),
                "FanControlEnabled": dbus.Boolean(self.fan_control_enabled),
                "FanStatus": dbus.String(self.fan_status),
                "FanLevel": dbus.String(self.fan_level),
                "TargetLevel": dbus.String(self.target_level),
                "ManualLevel": dbus.String(self.manual_level),
                "FanRpm": dbus.Int32(self.fan_rpm),
                "CpuTempC": dbus.Double(-1.0 if self.cpu_temp_c is None else self.cpu_temp_c),
                "PackageTempC": dbus.Double(-1.0 if self.package_temp_c is None else self.package_temp_c),
                "PchTempC": dbus.Double(-1.0 if self.pch_temp_c is None else self.pch_temp_c),
                "CoreTempsC": dbus.Array([dbus.Double(t) for t in self.core_temps_c], signature="d"),
                "EmergencyActive": dbus.Boolean(self.emergency_active),
                "StatusMessage": dbus.String(self.status_message),
                "LastError": dbus.String(self.last_error),
            },
            signature="sv",
        )


class FanControlEngine:
    """Core state machine and safety controller, independent of GLib/D-Bus."""

    def __init__(
        self,
        hardware: ThinkPadHardware,
        config: DaemonConfig,
        state_path: Path = DEFAULT_STATE_PATH,
        config_path: Path = DEFAULT_CONFIG_PATH,
        monotonic_fn: Callable[[], float] = time.monotonic,
    ) -> None:
        self.hardware = hardware
        self.config = config
        self.state_path = state_path
        self.config_path = config_path
        self._monotonic = monotonic_fn
        self.controller = CurveController(config)

        mode, manual_level = load_state(state_path, config)
        self.mode: str = mode
        self.manual_level: str = manual_level
        self.power_profile: str = "balanced"
        self.target_level: str = "auto"
        self.consecutive_sensor_failures: int = 0
        self.sleeping: bool = False
        self.last_error: str = ""
        self.last_status: EngineStatus | None = None

    def set_power_profile(self, profile: str) -> None:
        """Update cached PowerProfiles active profile."""
        if profile:
            self.power_profile = profile

    def effective_curve_name(self) -> str:
        """Return active curve name when running in curve or follow-power-profile mode."""
        if self.mode in ("quiet", "balanced", "performance"):
            return self.mode
        if self.mode == "follow-power-profile":
            return POWER_PROFILE_TO_CURVE.get(self.power_profile, "balanced")
        return ""

    def set_mode(self, mode: str) -> EngineStatus:
        """Switch operating mode and evaluate immediately."""
        if mode not in VALID_MODES:
            raise ValueError(f"Invalid mode {mode!r}; expected one of {', '.join(VALID_MODES)}")
        if mode != "auto" and mode != "follow-power-profile" and not self.hardware.is_fan_control_enabled():
            raise FanControlError(
                "thinkpad_acpi fan_control=1 is not enabled; only 'auto' / monitoring is available"
            )

        self.mode = mode
        self.sleeping = False
        self.controller.reset()
        self.last_error = ""
        self._persist_state()
        return self.step()

    def set_manual_level(self, level: str) -> EngineStatus:
        """Switch to manual mode at `level` (guarded by thermal emergency fallback)."""
        if level not in VALID_FAN_LEVELS:
            raise ValueError(f"Invalid fan level {level!r}; expected one of {', '.join(VALID_FAN_LEVELS)}")
        if level != "auto" and not self.hardware.is_fan_control_enabled():
            raise FanControlError(
                "thinkpad_acpi fan_control=1 is not enabled; cannot set manual fan level"
            )

        if level == "auto":
            self.mode = "auto"
            self.manual_level = "auto"
        else:
            self.mode = "manual"
            self.manual_level = level
        self.sleeping = False
        self.controller.reset()
        self.last_error = ""
        self._persist_state()
        return self.step()

    def prepare_for_sleep(self, going_to_sleep: bool) -> EngineStatus | None:
        """Handle systemd-logind PrepareForSleep transitions safely.

        Before suspend, hand thermal control back to firmware EC auto mode and
        suppress curve writes until resume. On wake, reset dwell/hysteresis
        state and force-reapply the configured fan level in case the EC reset.
        """
        if going_to_sleep:
            self.sleeping = True
            self.restore_auto_safe()
            return None

        self.sleeping = False
        self.controller.reset()
        self.last_error = ""
        return self.step(force_write=True)

    def reload_config(self, config: DaemonConfig | None = None) -> EngineStatus:
        """Reload configuration safely, preserving the prior config on error."""
        new_config = config if config is not None else load_config(self.config_path)
        prev_emergency = self.controller.emergency_active
        new_controller = CurveController(new_config)
        new_controller.emergency_active = prev_emergency

        self.config = new_config
        self.controller = new_controller
        self.last_error = ""
        return self.step()

    def restore_auto_safe(self) -> None:
        """Best-effort restore of hardware automatic fan control on shutdown or failure."""
        if self.hardware.is_fan_control_enabled():
            try:
                self.hardware.write_fan_level("auto")
                self.target_level = "auto"
            except Exception as exc:  # pragma: no cover - defensive cleanup
                LOG.warning("Failed to restore fan level to auto during cleanup: %s", exc)

    def step(self, force_write: bool = False) -> EngineStatus:
        """Poll sensors, enforce safety constraints, and apply target fan level if needed."""
        now = self._monotonic()
        thermals = self.hardware.read_thermals()
        control_temp = thermals.control_temp_c

        try:
            fan_state = self.hardware.read_fan_state()
        except FanControlError as exc:
            fan_state = FanState(
                fan_control_enabled=self.hardware.is_fan_control_enabled(),
                status="unavailable",
                speed_rpm=thermals.hwmon_fan_rpm or 0,
                level="unknown",
            )
            self.last_error = str(exc)

        if control_temp is None:
            self.consecutive_sensor_failures += 1
        else:
            self.consecutive_sensor_failures = 0

        sensor_failsafe = self.consecutive_sensor_failures >= self.config.max_sensor_failures
        emergency = self.controller.check_emergency(control_temp)

        target_level, status_msg = self._compute_target(
            fan_state=fan_state,
            control_temp=control_temp,
            now=now,
            sensor_failsafe=sensor_failsafe,
            emergency=emergency,
        )
        self.target_level = target_level

        if fan_state.fan_control_enabled:
            if fan_state.level != target_level or force_write:
                try:
                    self.hardware.write_fan_level(target_level)
                    # Refresh fan state so reported level reflects the applied change.
                    fan_state = self.hardware.read_fan_state()
                    self.last_error = ""
                except FanControlError as exc:
                    self.last_error = str(exc)
                    LOG.warning("Fan write error: %s", exc)

        rpm = fan_state.speed_rpm if fan_state.speed_rpm > 0 else (thermals.hwmon_fan_rpm or 0)
        status = EngineStatus(
            mode=self.mode,
            effective_curve=self.effective_curve_name(),
            power_profile=self.power_profile,
            fan_control_enabled=fan_state.fan_control_enabled,
            fan_status=fan_state.status,
            fan_level=fan_state.level,
            target_level=target_level,
            manual_level=self.manual_level,
            fan_rpm=rpm,
            cpu_temp_c=thermals.cpu_temp_c,
            package_temp_c=thermals.package_temp_c,
            pch_temp_c=thermals.pch_temp_c,
            core_temps_c=thermals.core_temps_c,
            emergency_active=emergency or sensor_failsafe,
            status_message=status_msg,
            last_error=self.last_error,
        )
        self.last_status = status
        return status

    def _compute_target(
        self,
        fan_state: FanState,
        control_temp: float | None,
        now: float,
        sensor_failsafe: bool,
        emergency: bool,
    ) -> tuple[str, str]:
        if not fan_state.fan_control_enabled:
            return (
                fan_state.level if fan_state.level != "unknown" else "auto",
                "thinkpad_acpi fan_control=1 is disabled; monitor-only mode",
            )

        if sensor_failsafe:
            return (
                "auto",
                "Thermal sensor read failure; restored EC auto fan control",
            )

        if emergency:
            return (
                "auto",
                f"Emergency thermal fallback active (>= {self.config.emergency_temp_c:.0f} C); EC auto control",
            )

        if self.sleeping:
            return "auto", "System preparing for sleep; EC auto fan control"

        if self.mode == "auto":
            return "auto", "Firmware EC auto control active"

        if self.mode == "manual":
            return self.manual_level, f"Manual fan level {self.manual_level}"

        curve_name = self.effective_curve_name()
        if control_temp is None:
            return "auto", "Waiting for valid temperature reading"

        level = self.controller.evaluate(curve_name, control_temp, now)
        if self.mode == "follow-power-profile":
            return level, f"Following power profile '{self.power_profile}' ({curve_name} curve)"
        return level, f"{curve_name.capitalize()} fan curve active"

    def _persist_state(self) -> None:
        try:
            save_state(self.state_path, self.mode, self.manual_level)
        except OSError as exc:
            LOG.warning("Failed to persist state to %s: %s", self.state_path, exc)


class FanControlDBusService(dbus.service.Object):
    """System D-Bus object exposing org.thinkpad.FanControl."""

    def __init__(
        self,
        bus: dbus.connection.Connection,
        engine: FanControlEngine,
        authorizer: PolkitAuthorizer,
        on_reload: Callable[[], EngineStatus] | None = None,
    ) -> None:
        bus_name = dbus.service.BusName(DBUS_BUS_NAME, bus=bus)
        super().__init__(bus_name, DBUS_OBJECT_PATH)
        self.engine = engine
        self.authorizer = authorizer
        self._on_reload = on_reload

    @dbus.service.method(DBUS_INTERFACE, in_signature="", out_signature="a{sv}")
    def GetStatus(self) -> dbus.Dictionary:
        """Return latest daemon and thermal status."""
        status = self.engine.last_status or self.engine.step()
        return status.to_dbus_dict()

    @dbus.service.method(
        DBUS_INTERFACE,
        in_signature="s",
        out_signature="b",
        sender_keyword="sender",
        async_callbacks=("reply_cb", "error_cb"),
    )
    def SetMode(
        self,
        mode: str,
        sender: str,
        reply_cb: Callable[[dbus.Boolean], None],
        error_cb: Callable[[Exception], None],
    ) -> None:
        """Switch fan control mode after PolicyKit authorization."""
        mode_str = str(mode)
        if mode_str not in VALID_MODES:
            error_cb(
                dbus.exceptions.DBusException(
                    f"Invalid mode {mode_str!r}",
                    name=f"{DBUS_INTERFACE}.Error.InvalidArgument",
                )
            )
            return

        def _authorized() -> None:
            try:
                status = self.engine.set_mode(mode_str)
            except Exception as exc:
                error_cb(dbus.exceptions.DBusException(str(exc), name=f"{DBUS_INTERFACE}.Error.Failed"))
                return
            self.StatusChanged(status.to_dbus_dict())
            reply_cb(dbus.Boolean(True))

        def _denied(reason: str) -> None:
            error_cb(dbus.exceptions.DBusException(reason, name=f"{DBUS_INTERFACE}.Error.Unauthorized"))

        self.authorizer.check_authorization_async(sender, ACTION_SET_MODE, _authorized, _denied)

    @dbus.service.method(
        DBUS_INTERFACE,
        in_signature="s",
        out_signature="b",
        sender_keyword="sender",
        async_callbacks=("reply_cb", "error_cb"),
    )
    def SetManualLevel(
        self,
        level: str,
        sender: str,
        reply_cb: Callable[[dbus.Boolean], None],
        error_cb: Callable[[Exception], None],
    ) -> None:
        """Set manual fan level after PolicyKit authorization."""
        level_str = str(level)
        if level_str not in VALID_FAN_LEVELS:
            error_cb(
                dbus.exceptions.DBusException(
                    f"Invalid fan level {level_str!r}",
                    name=f"{DBUS_INTERFACE}.Error.InvalidArgument",
                )
            )
            return

        action = ACTION_SET_DISENGAGED if level_str == "disengaged" else ACTION_SET_LEVEL

        def _authorized() -> None:
            try:
                status = self.engine.set_manual_level(level_str)
            except Exception as exc:
                error_cb(dbus.exceptions.DBusException(str(exc), name=f"{DBUS_INTERFACE}.Error.Failed"))
                return
            self.StatusChanged(status.to_dbus_dict())
            reply_cb(dbus.Boolean(True))

        def _denied(reason: str) -> None:
            error_cb(dbus.exceptions.DBusException(reason, name=f"{DBUS_INTERFACE}.Error.Unauthorized"))

        self.authorizer.check_authorization_async(sender, action, _authorized, _denied)

    @dbus.service.method(
        DBUS_INTERFACE,
        in_signature="",
        out_signature="b",
        sender_keyword="sender",
        async_callbacks=("reply_cb", "error_cb"),
    )
    def RestoreAuto(
        self,
        sender: str,
        reply_cb: Callable[[dbus.Boolean], None],
        error_cb: Callable[[Exception], None],
    ) -> None:
        """Restore firmware EC automatic fan control."""
        def _authorized() -> None:
            try:
                status = self.engine.set_mode("auto")
            except Exception as exc:
                error_cb(dbus.exceptions.DBusException(str(exc), name=f"{DBUS_INTERFACE}.Error.Failed"))
                return
            self.StatusChanged(status.to_dbus_dict())
            reply_cb(dbus.Boolean(True))

        def _denied(reason: str) -> None:
            error_cb(dbus.exceptions.DBusException(reason, name=f"{DBUS_INTERFACE}.Error.Unauthorized"))

        self.authorizer.check_authorization_async(sender, ACTION_SET_MODE, _authorized, _denied)

    @dbus.service.method(
        DBUS_INTERFACE,
        in_signature="",
        out_signature="b",
        sender_keyword="sender",
        async_callbacks=("reply_cb", "error_cb"),
    )
    def ReloadConfig(
        self,
        sender: str,
        reply_cb: Callable[[dbus.Boolean], None],
        error_cb: Callable[[Exception], None],
    ) -> None:
        """Reload daemon configuration from disk after PolicyKit authorization."""
        def _authorized() -> None:
            try:
                status = self._on_reload() if self._on_reload is not None else self.engine.reload_config()
            except Exception as exc:
                error_cb(dbus.exceptions.DBusException(str(exc), name=f"{DBUS_INTERFACE}.Error.Failed"))
                return
            self.StatusChanged(status.to_dbus_dict())
            reply_cb(dbus.Boolean(True))

        def _denied(reason: str) -> None:
            error_cb(dbus.exceptions.DBusException(reason, name=f"{DBUS_INTERFACE}.Error.Unauthorized"))

        self.authorizer.check_authorization_async(sender, ACTION_RELOAD_CONFIG, _authorized, _denied)

    @dbus.service.signal(DBUS_INTERFACE, signature="a{sv}")
    def StatusChanged(self, status: dbus.Dictionary) -> None:
        """Emitted when mode, target level, or emergency status changes."""


def _read_active_power_profile(bus: dbus.SystemBus) -> str:
    try:
        proxy = bus.get_object(POWER_PROFILES_BUS, POWER_PROFILES_PATH)
        props = dbus.Interface(proxy, "org.freedesktop.DBus.Properties")
        return str(props.Get(POWER_PROFILES_IFACE, "ActiveProfile"))
    except dbus.DBusException:
        return "balanced"


def run_daemon(
    config_path: Path = DEFAULT_CONFIG_PATH,
    state_path: Path = DEFAULT_STATE_PATH,
) -> int:
    """Run the systemd/D-Bus ThinkPad fan control daemon."""
    logging.basicConfig(
        level=logging.INFO,
        format="%(levelname)s %(name)s: %(message)s",
    )

    dbus.mainloop.glib.DBusGMainLoop(set_as_default=True)
    bus = dbus.SystemBus()

    config = load_config(config_path)
    hardware = ThinkPadHardware()
    engine = FanControlEngine(
        hardware=hardware,
        config=config,
        state_path=state_path,
        config_path=config_path,
    )
    engine.set_power_profile(_read_active_power_profile(bus))

    authorizer = PolkitAuthorizer(system_bus=bus)
    loop = GLib.MainLoop()
    last_emitted_key: tuple[Any, ...] | None = None
    poll_source_id: int | None = None

    def _emit_status(status: EngineStatus, force: bool = False) -> None:
        nonlocal last_emitted_key
        key = (
            status.mode,
            status.effective_curve,
            status.power_profile,
            status.fan_level,
            status.target_level,
            status.emergency_active,
            status.fan_control_enabled,
        )
        if force or key != last_emitted_key:
            last_emitted_key = key
            service.StatusChanged(status.to_dbus_dict())

    def _on_power_profile_changed(
        iface: str,
        changed: dict[str, Any],
        _invalidated: list[str],
    ) -> None:
        if iface != POWER_PROFILES_IFACE or "ActiveProfile" not in changed:
            return
        new_profile = str(changed["ActiveProfile"])
        LOG.info("Power profile changed to %s", new_profile)
        engine.set_power_profile(new_profile)
        _emit_status(engine.step(), force=True)

    bus.add_signal_receiver(
        _on_power_profile_changed,
        dbus_interface="org.freedesktop.DBus.Properties",
        signal_name="PropertiesChanged",
        bus_name=POWER_PROFILES_BUS,
        path=POWER_PROFILES_PATH,
    )

    def _on_name_owner_changed(name: str, _old: str, new_owner: str) -> None:
        if name == POWER_PROFILES_BUS and new_owner:
            engine.set_power_profile(_read_active_power_profile(bus))

    bus.add_signal_receiver(
        _on_name_owner_changed,
        dbus_interface="org.freedesktop.DBus",
        signal_name="NameOwnerChanged",
        arg0=POWER_PROFILES_BUS,
    )

    def _on_prepare_for_sleep(start: dbus.Boolean | bool) -> None:
        if bool(start):
            LOG.info("System preparing for sleep; restoring EC auto fan control")
            engine.prepare_for_sleep(True)
            return

        engine.set_power_profile(_read_active_power_profile(bus))
        status = engine.prepare_for_sleep(False)
        if status is not None:
            LOG.info(
                "System resumed from sleep; re-applied mode=%s level=%s (cpu=%.1fC)",
                status.mode,
                status.fan_level,
                status.cpu_temp_c if status.cpu_temp_c is not None else -1.0,
            )
            _emit_status(status, force=True)

    bus.add_signal_receiver(
        _on_prepare_for_sleep,
        dbus_interface=LOGIN1_IFACE,
        signal_name="PrepareForSleep",
        bus_name=LOGIN1_BUS,
        path=LOGIN1_PATH,
    )

    def _poll_tick() -> bool:
        _emit_status(engine.step())

        if _sd_daemon is not None:
            _sd_daemon.notify("WATCHDOG=1")
        return True

    def _reschedule_poll() -> None:
        nonlocal poll_source_id
        if poll_source_id is not None:
            GLib.source_remove(poll_source_id)
        poll_source_id = GLib.timeout_add(int(engine.config.poll_interval_s * 1000), _poll_tick)

    def _reload_config_and_emit() -> EngineStatus:
        status = engine.reload_config()
        _reschedule_poll()
        LOG.info(
            "Reloaded config from %s (poll=%.1fs, hysteresis=%.1fC, dwell=%.1fs)",
            config_path,
            engine.config.poll_interval_s,
            engine.config.hysteresis_c,
            engine.config.min_dwell_s,
        )
        return status

    service = FanControlDBusService(
        bus=bus,
        engine=engine,
        authorizer=authorizer,
        on_reload=_reload_config_and_emit,
    )

    def _on_sighup(*_args: Any) -> bool:
        try:
            status = _reload_config_and_emit()
            _emit_status(status, force=True)
        except Exception as exc:
            LOG.warning("Failed to reload config from %s: %s", config_path, exc)
        return True

    def _shutdown(*_args: Any) -> bool:
        LOG.info("Stopping daemon; restoring EC auto fan control")
        engine.restore_auto_safe()
        loop.quit()
        return False

    GLib.unix_signal_add(GLib.PRIORITY_HIGH, signal.SIGTERM, _shutdown)
    GLib.unix_signal_add(GLib.PRIORITY_HIGH, signal.SIGINT, _shutdown)
    GLib.unix_signal_add(GLib.PRIORITY_DEFAULT, signal.SIGHUP, _on_sighup)

    try:
        initial = engine.step()
        LOG.info(
            "Started thinkpad-fancontrol (mode=%s, fan_control=%s, level=%s, rpm=%s, cpu=%.1fC)",
            initial.mode,
            initial.fan_control_enabled,
            initial.fan_level,
            initial.fan_rpm,
            initial.cpu_temp_c if initial.cpu_temp_c is not None else -1.0,
        )
        if _sd_daemon is not None:
            _sd_daemon.notify("READY=1")

        _reschedule_poll()
        loop.run()
    except Exception:
        LOG.exception("Unhandled daemon exception; restoring EC auto fan control")
        engine.restore_auto_safe()
        return 1
    finally:
        engine.restore_auto_safe()

    return 0


def main() -> int:
    """CLI entrypoint for thinkpad-fand."""
    return run_daemon()


if __name__ == "__main__":
    sys.exit(main())
