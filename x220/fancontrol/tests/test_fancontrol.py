"""Unit tests for ThinkPad X220 fan control config, sensors, curves, and safety engine."""

from __future__ import annotations

import json
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from thinkpad_fancontrol.cli import read_status_payload
from thinkpad_fancontrol.config import (
    CurveController,
    DaemonConfig,
    load_config,
    load_state,
    save_state,
)
from thinkpad_fancontrol.daemon import FanControlEngine
from thinkpad_fancontrol.sensors import FanControlError, ThinkPadHardware


class FakeHardwareEnv:
    """Temporary fake sysfs/procfs tree mirroring ThinkPad X220 hwmon & ibm/fan."""

    def __init__(self, tmp_dir: Path, fan_control_enabled: bool = True) -> None:
        self.root = tmp_dir
        self.fan_proc = self.root / "fan"
        self.fan_param = self.root / "fan_control"
        self.hwmon_root = self.root / "hwmon"
        self.hwmon_root.mkdir(parents=True, exist_ok=True)

        self.set_fan_control_enabled(fan_control_enabled)
        self.set_fan_state(status="enabled", speed=3200, level="auto")

        # Create hwmon devices in arbitrary numbering to test dynamic discovery.
        self.acpitz = self.hwmon_root / "hwmon1"
        self.acpitz.mkdir()
        (self.acpitz / "name").write_text("acpitz\n", encoding="utf-8")

        self.thinkpad = self.hwmon_root / "hwmon3"
        self.thinkpad.mkdir()
        (self.thinkpad / "name").write_text("thinkpad\n", encoding="utf-8")
        (self.thinkpad / "fan1_input").write_text("3200\n", encoding="utf-8")

        self.coretemp = self.hwmon_root / "hwmon4"
        self.coretemp.mkdir()
        (self.coretemp / "name").write_text("coretemp\n", encoding="utf-8")
        (self.coretemp / "temp1_label").write_text("Package id 0\n", encoding="utf-8")
        (self.coretemp / "temp2_label").write_text("Core 0\n", encoding="utf-8")
        (self.coretemp / "temp3_label").write_text("Core 1\n", encoding="utf-8")

        self.set_temps(pkg_c=48.0, core0_c=47.0, core1_c=46.0, pch_c=44.0)

        self.hw = ThinkPadHardware(
            fan_proc_path=self.fan_proc,
            fan_param_path=self.fan_param,
            hwmon_root=self.hwmon_root,
        )

    def set_fan_control_enabled(self, enabled: bool) -> None:
        self.fan_param.write_text("Y\n" if enabled else "N\n", encoding="utf-8")

    def set_fan_state(self, status: str, speed: int, level: str) -> None:
        self.fan_proc.write_text(
            f"status:\t\t{status}\nspeed:\t\t{speed}\nlevel:\t\t{level}\n",
            encoding="utf-8",
        )

    def set_temps(self, pkg_c: float, core0_c: float, core1_c: float, pch_c: float) -> None:
        (self.coretemp / "temp1_input").write_text(f"{int(pkg_c * 1000)}\n", encoding="utf-8")
        (self.coretemp / "temp2_input").write_text(f"{int(core0_c * 1000)}\n", encoding="utf-8")
        (self.coretemp / "temp3_input").write_text(f"{int(core1_c * 1000)}\n", encoding="utf-8")
        (self.acpitz / "temp1_input").write_text(f"{int(pch_c * 1000)}\n", encoding="utf-8")

    def written_level(self) -> str:
        raw = self.fan_proc.read_text(encoding="utf-8").strip()
        if raw.startswith("level "):
            return raw.split(" ", 1)[1].strip()
        return self.hw.read_fan_state().level


class FanControlTests(unittest.TestCase):
    def test_curve_hysteresis_and_dwell(self) -> None:
        cfg = DaemonConfig(hysteresis_c=3.0, min_dwell_s=4.0, emergency_temp_c=80.0, emergency_recover_c=73.0)
        ctrl = CurveController(cfg)

        # Balanced: <45 -> 0, >=45 -> 1, >=52 -> 2, >=60 -> 3
        self.assertEqual(ctrl.evaluate("balanced", 44.0, 0.0), "0")
        self.assertEqual(ctrl.evaluate("balanced", 53.0, 1.0), "2")
        # Cooling slightly (50C > 52-3=49C) must stay at level 2.
        self.assertEqual(ctrl.evaluate("balanced", 50.0, 2.0), "2")
        # Below hysteresis threshold (49C) before dwell expires (2.0-1.0 < 4.0) stays at 2.
        self.assertEqual(ctrl.evaluate("balanced", 48.0, 2.0), "2")
        # After dwell expires, steps down to level 1.
        self.assertEqual(ctrl.evaluate("balanced", 48.0, 6.0), "1")
        # Immediate step UP never waits for dwell.
        self.assertEqual(ctrl.evaluate("balanced", 61.0, 6.5), "3")

    def test_emergency_thermal_fallback_and_recovery(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            env = FakeHardwareEnv(Path(tmp), fan_control_enabled=True)
            clock = [10.0]
            cfg = DaemonConfig(emergency_temp_c=80.0, emergency_recover_c=73.0)
            engine = FanControlEngine(
                hardware=env.hw,
                config=cfg,
                state_path=Path(tmp) / "state.json",
                monotonic_fn=lambda: clock[0],
            )

            # Manual level 0 should be overridden at >= 80C.
            status = engine.set_manual_level("0")
            self.assertEqual(status.target_level, "0")
            self.assertEqual(env.written_level(), "0")

            env.set_fan_state("enabled", 0, "0")
            env.set_temps(pkg_c=80.5, core0_c=80.5, core1_c=78.0, pch_c=65.0)
            clock[0] = 12.0
            status = engine.step()
            self.assertTrue(status.emergency_active)
            self.assertEqual(status.target_level, "auto")
            self.assertEqual(env.written_level(), "auto")

            # Remains in emergency auto until <= 73C.
            env.set_fan_state("enabled", 3800, "auto")
            env.set_temps(pkg_c=75.0, core0_c=75.0, core1_c=72.0, pch_c=60.0)
            clock[0] = 14.0
            status = engine.step()
            self.assertTrue(status.emergency_active)
            self.assertEqual(status.target_level, "auto")

            # Recovers below 73C.
            env.set_temps(pkg_c=72.0, core0_c=71.0, core1_c=70.0, pch_c=58.0)
            clock[0] = 16.0
            status = engine.step()
            self.assertFalse(status.emergency_active)
            self.assertEqual(status.target_level, "0")

    def test_sensor_failure_triggers_auto_failsafe(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            env = FakeHardwareEnv(Path(tmp), fan_control_enabled=True)
            cfg = DaemonConfig(max_sensor_failures=2)
            engine = FanControlEngine(
                hardware=env.hw,
                config=cfg,
                state_path=Path(tmp) / "state.json",
            )
            engine.set_manual_level("1")
            env.set_fan_state("enabled", 2000, "1")

            # Corrupt/remove sensor files.
            for p in list(env.coretemp.glob("temp*_input")) + list(env.acpitz.glob("temp*_input")):
                p.unlink()

            s1 = engine.step()
            self.assertFalse(s1.emergency_active)
            s2 = engine.step()
            self.assertTrue(s2.emergency_active)
            self.assertEqual(s2.target_level, "auto")
            self.assertEqual(env.written_level(), "auto")

    def test_follow_power_profile_pairing(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            env = FakeHardwareEnv(Path(tmp), fan_control_enabled=True)
            engine = FanControlEngine(
                hardware=env.hw,
                config=DaemonConfig(),
                state_path=Path(tmp) / "state.json",
            )
            env.set_temps(pkg_c=46.0, core0_c=46.0, core1_c=44.0, pch_c=40.0)

            engine.set_power_profile("power-saver")
            s_quiet = engine.step()
            self.assertEqual(s_quiet.effective_curve, "quiet")
            self.assertEqual(s_quiet.target_level, "0")  # Quiet keeps 0 under 50C

            engine.set_power_profile("balanced")
            s_bal = engine.step()
            self.assertEqual(s_bal.effective_curve, "balanced")
            self.assertEqual(s_bal.target_level, "1")  # Balanced enables 1 at >=45C

            engine.set_power_profile("performance")
            s_perf = engine.step()
            self.assertEqual(s_perf.effective_curve, "performance")
            self.assertEqual(s_perf.target_level, "2")  # Performance enables 2 at >=42C

    def test_fan_control_disabled_is_safe_monitor_only(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            env = FakeHardwareEnv(Path(tmp), fan_control_enabled=False)
            engine = FanControlEngine(
                hardware=env.hw,
                config=DaemonConfig(),
                state_path=Path(tmp) / "state.json",
            )
            status = engine.step()
            self.assertFalse(status.fan_control_enabled)
            self.assertEqual(status.fan_rpm, 3200)
            self.assertEqual(status.cpu_temp_c, 48.0)
            with self.assertRaises(FanControlError):
                engine.set_manual_level("3")
            with self.assertRaises(FanControlError):
                engine.set_mode("quiet")

    def test_state_persistence_avoids_booting_into_manual_zero(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            state_file = Path(tmp) / "state.json"
            save_state(state_file, mode="manual", manual_level="0")
            mode, manual_level = load_state(state_file, DaemonConfig(restore_manual_on_boot=False))
            self.assertEqual(mode, "follow-power-profile")
            self.assertEqual(manual_level, "0")

            mode2, _ = load_state(state_file, DaemonConfig(restore_manual_on_boot=True))
            self.assertEqual(mode2, "manual")

    def test_config_json_clamps_unsafe_emergency_temp(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            cfg_path = Path(tmp) / "config.json"
            cfg_path.write_text(json.dumps({"emergency_temp_c": 120.0}), encoding="utf-8")
            cfg = load_config(cfg_path)
            self.assertEqual(cfg.emergency_temp_c, 85.0)

    def test_cli_offline_status_payload(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            env = FakeHardwareEnv(Path(tmp), fan_control_enabled=True)
            payload = read_status_payload(hardware=env.hw)
            self.assertIn("fan_rpm", payload)
            self.assertIn("cpu_temp_c", payload)
            self.assertIn("fan_control_enabled", payload)

    def test_prepare_for_sleep_restores_auto_and_reapplies_on_wake(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            env = FakeHardwareEnv(Path(tmp), fan_control_enabled=True)
            clock = [10.0]
            engine = FanControlEngine(
                hardware=env.hw,
                config=DaemonConfig(min_dwell_s=10.0),
                state_path=Path(tmp) / "state.json",
                monotonic_fn=lambda: clock[0],
            )
            env.set_temps(pkg_c=60.0, core0_c=60.0, core1_c=58.0, pch_c=50.0)
            engine.set_mode("balanced")
            self.assertEqual(env.written_level(), "3")
            env.set_fan_state("enabled", 3500, "3")

            # Entering sleep must restore EC auto and block poll ticks from reverting it.
            self.assertIsNone(engine.prepare_for_sleep(True))
            self.assertEqual(env.written_level(), "auto")
            env.set_fan_state("enabled", 3200, "auto")

            clock[0] = 11.0
            sleep_step = engine.step()
            self.assertEqual(sleep_step.target_level, "auto")
            self.assertEqual(env.written_level(), "auto")

            # On wake (cooler temp after sleep), controller resets dwell and force-reapplies level.
            env.set_temps(pkg_c=46.0, core0_c=46.0, core1_c=45.0, pch_c=40.0)
            clock[0] = 12.0
            wake_status = engine.prepare_for_sleep(False)
            self.assertIsNotNone(wake_status)
            assert wake_status is not None
            self.assertEqual(wake_status.target_level, "1")
            self.assertEqual(env.written_level(), "1")

    def test_prepare_for_sleep_reapplies_manual_level_even_if_ec_reports_stale(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            env = FakeHardwareEnv(Path(tmp), fan_control_enabled=True)
            engine = FanControlEngine(
                hardware=env.hw,
                config=DaemonConfig(),
                state_path=Path(tmp) / "state.json",
            )
            engine.set_manual_level("5")
            env.set_fan_state("enabled", 3800, "5")

            engine.prepare_for_sleep(True)
            self.assertEqual(env.written_level(), "auto")

            # Simulate EC resetting or reporting stale state without an explicit change.
            env.set_fan_state("enabled", 3800, "5")
            # Clear procfs line by writing sentinel so force_write can be verified.
            env.fan_proc.write_text("status:\t\tenabled\nspeed:\t\t3800\nlevel:\t\t5\n", encoding="utf-8")

            wake_status = engine.prepare_for_sleep(False)
            self.assertIsNotNone(wake_status)
            assert wake_status is not None
            self.assertEqual(wake_status.target_level, "5")
            self.assertEqual(env.written_level(), "5")

    def test_reload_config_preserves_previous_on_invalid_json(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            env = FakeHardwareEnv(Path(tmp), fan_control_enabled=True)
            cfg_path = Path(tmp) / "config.json"
            cfg_path.write_text(json.dumps({"hysteresis_c": 4.0}), encoding="utf-8")
            engine = FanControlEngine(
                hardware=env.hw,
                config=load_config(cfg_path),
                state_path=Path(tmp) / "state.json",
                config_path=cfg_path,
            )
            self.assertEqual(engine.config.hysteresis_c, 4.0)

            cfg_path.write_text("{bad json", encoding="utf-8")
            with self.assertRaises(json.JSONDecodeError):
                engine.reload_config()
            self.assertEqual(engine.config.hysteresis_c, 4.0)


if __name__ == "__main__":
    unittest.main(verbosity=2)
