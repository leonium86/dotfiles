"""End-to-end D-Bus integration tests using an isolated dbus-daemon process."""

from __future__ import annotations

import json
import shutil
import subprocess
import sys
import tempfile
import threading
import unittest
from pathlib import Path
from typing import Any, Callable

import dbus
import dbus.mainloop.glib
from gi.repository import GLib

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from tests.test_fancontrol import FakeHardwareEnv
from thinkpad_fancontrol.config import DaemonConfig, load_config
from thinkpad_fancontrol.daemon import (
    DBUS_BUS_NAME,
    DBUS_INTERFACE,
    DBUS_OBJECT_PATH,
    FanControlDBusService,
    FanControlEngine,
)
from thinkpad_fancontrol.polkit import (
    ACTION_RELOAD_CONFIG,
    ACTION_SET_DISENGAGED,
    ACTION_SET_LEVEL,
    ACTION_SET_MODE,
)


class MockPolkitAuthorizer:
    """Deterministic PolicyKit stand-in for isolated D-Bus integration tests."""

    def __init__(self, denied_actions: set[str] | None = None) -> None:
        self.denied_actions = set(denied_actions or set())
        self.calls: list[tuple[str, str]] = []

    def check_authorization_async(
        self,
        sender: str,
        action_id: str,
        on_authorized: Callable[[], None],
        on_denied: Callable[[str], None],
        allow_user_interaction: bool = True,
    ) -> None:
        del allow_user_interaction
        self.calls.append((str(sender), str(action_id)))
        if action_id in self.denied_actions:
            on_denied(f"Denied in test: {action_id}")
        else:
            on_authorized()


@unittest.skipUnless(shutil.which("dbus-daemon"), "dbus-daemon is required for D-Bus integration tests")
class DBusIntegrationTests(unittest.TestCase):
    """Verify GetStatus, SetMode, SetManualLevel, RestoreAuto, ReloadConfig, and StatusChanged."""

    def setUp(self) -> None:
        dbus.mainloop.glib.DBusGMainLoop(set_as_default=True)
        dbus.mainloop.glib.threads_init()

        self._tmp = tempfile.TemporaryDirectory()
        self.tmp_path = Path(self._tmp.name)
        self.env = FakeHardwareEnv(self.tmp_path, fan_control_enabled=True)
        self.env.set_temps(pkg_c=53.0, core0_c=53.0, core1_c=51.0, pch_c=45.0)

        self.config_path = self.tmp_path / "config.json"
        self.config_path.write_text(
            json.dumps(
                {
                    "poll_interval_s": 2.0,
                    "hysteresis_c": 3.0,
                    "min_dwell_s": 4.0,
                    "curves": {
                        "quiet": [
                            {"temp_c": None, "level": "0"},
                            {"temp_c": 50.0, "level": "1"},
                        ]
                    },
                }
            ),
            encoding="utf-8",
        )
        self.state_path = self.tmp_path / "state.json"

        self.dbus_proc = subprocess.Popen(
            ["dbus-daemon", "--session", "--nofork", "--nopidfile", "--print-address=1"],
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
        )
        assert self.dbus_proc.stdout is not None
        self.bus_address = self.dbus_proc.stdout.readline().strip()
        if not self.bus_address:
            stderr = self.dbus_proc.stderr.read() if self.dbus_proc.stderr else ""
            self.fail(f"Failed to start isolated dbus-daemon: {stderr}")

        self.server_bus = dbus.bus.BusConnection(self.bus_address)
        self.client_bus = dbus.bus.BusConnection(self.bus_address)

        self.engine = FanControlEngine(
            hardware=self.env.hw,
            config=load_config(self.config_path),
            state_path=self.state_path,
            config_path=self.config_path,
        )
        self.engine.step()

        self.authorizer = MockPolkitAuthorizer(denied_actions={ACTION_SET_DISENGAGED})
        self.service = FanControlDBusService(
            bus=self.server_bus,
            engine=self.engine,
            authorizer=self.authorizer,
        )

        self.signals_received: list[dict[str, Any]] = []
        self.signal_cond = threading.Condition()

        def _on_status_changed(payload: dict[str, Any]) -> None:
            with self.signal_cond:
                self.signals_received.append({str(k): v for k, v in payload.items()})
                self.signal_cond.notify_all()

        self.client_bus.add_signal_receiver(
            _on_status_changed,
            dbus_interface=DBUS_INTERFACE,
            signal_name="StatusChanged",
            bus_name=DBUS_BUS_NAME,
            path=DBUS_OBJECT_PATH,
        )

        self.loop = GLib.MainLoop()
        self.loop_thread = threading.Thread(target=self.loop.run, daemon=True)
        self.loop_thread.start()

        proxy = self.client_bus.get_object(DBUS_BUS_NAME, DBUS_OBJECT_PATH)
        self.iface = dbus.Interface(proxy, DBUS_INTERFACE)

    def _call_expecting_signal(self, call_fn: Callable[[], Any]) -> dict[str, Any]:
        with self.signal_cond:
            prev_len = len(self.signals_received)
        self.assertTrue(bool(call_fn()))
        with self.signal_cond:
            received = self.signal_cond.wait_for(lambda: len(self.signals_received) > prev_len, timeout=3.0)
            self.assertTrue(received, "Timed out waiting for StatusChanged signal")
            return self.signals_received[-1]

    def tearDown(self) -> None:
        if hasattr(self, "loop") and self.loop.is_running():
            GLib.idle_add(self.loop.quit)
            self.loop_thread.join(timeout=3.0)
        for bus_attr in ("client_bus", "server_bus"):
            conn = getattr(self, bus_attr, None)
            if conn is not None:
                conn.close()
        if hasattr(self, "dbus_proc") and self.dbus_proc.poll() is None:
            self.dbus_proc.terminate()
            self.dbus_proc.wait(timeout=3.0)
        self._tmp.cleanup()

    def test_dbus_end_to_end_control_signals_and_reload(self) -> None:
        initial = self.iface.GetStatus()
        self.assertEqual(str(initial["Mode"]), "follow-power-profile")
        self.assertEqual(int(initial["FanRpm"]), 3200)

        # SetMode -> quiet (at 53C quiet curve selects level 1)
        sig = self._call_expecting_signal(lambda: self.iface.SetMode("quiet"))
        self.assertEqual(str(sig["Mode"]), "quiet")
        self.assertEqual(str(sig["TargetLevel"]), "1")
        self.assertEqual(self.env.written_level(), "1")
        self.env.set_fan_state("enabled", 2100, "1")

        # SetManualLevel -> 5
        sig = self._call_expecting_signal(lambda: self.iface.SetManualLevel("5"))
        self.assertEqual(str(sig["Mode"]), "manual")
        self.assertEqual(str(sig["ManualLevel"]), "5")
        self.assertEqual(self.env.written_level(), "5")

        # Denied PolicyKit action (disengaged) raises Unauthorized without mutating state
        with self.assertRaises(dbus.DBusException) as ctx:
            self.iface.SetManualLevel("disengaged")
        self.assertIn("Unauthorized", str(ctx.exception.get_dbus_name()))
        self.assertEqual(self.engine.manual_level, "5")

        # Switch back to quiet, update config.json, and invoke ReloadConfig over D-Bus
        sig = self._call_expecting_signal(lambda: self.iface.SetMode("quiet"))
        self.assertEqual(str(sig["Mode"]), "quiet")
        self.config_path.write_text(
            json.dumps(
                {
                    "curves": {
                        "quiet": [
                            {"temp_c": None, "level": "0"},
                            {"temp_c": 50.0, "level": "3"},
                        ]
                    }
                }
            ),
            encoding="utf-8",
        )
        sig = self._call_expecting_signal(lambda: self.iface.ReloadConfig())
        self.assertEqual(str(sig["TargetLevel"]), "3")
        self.assertEqual(self.env.written_level(), "3")

        # RestoreAuto -> auto
        sig = self._call_expecting_signal(lambda: self.iface.RestoreAuto())
        self.assertEqual(str(sig["Mode"]), "auto")
        self.assertEqual(self.env.written_level(), "auto")

        # Verify expected PolicyKit actions were checked
        actions = [a for _, a in self.authorizer.calls]
        self.assertIn(ACTION_SET_MODE, actions)
        self.assertIn(ACTION_SET_LEVEL, actions)
        self.assertIn(ACTION_SET_DISENGAGED, actions)
        self.assertIn(ACTION_RELOAD_CONFIG, actions)


if __name__ == "__main__":
    unittest.main(verbosity=2)
