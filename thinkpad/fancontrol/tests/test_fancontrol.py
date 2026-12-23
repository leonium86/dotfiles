"""Unit tests for ThinkPad fan control logic and hardware parsing."""

from __future__ import annotations

import json
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from thinkpad_fancontrol.config import (
    CurveController,
    DaemonConfig,
    load_config,
    load_state,
    save_state,
)
from thinkpad_fancontrol.daemon import FanControlEngine
from thinkpad_fancontrol.sensors import ThinkPadHardware


def _make_fake_thinkpad(root: Path, fan_control: str = "Y", fan_level: str = "auto", cpu_mc: int = 48000, pch_mc: int = 42000, acpi_mc: int = 46000, wifi_mc: int = 44000, rpm: int = 0) -> ThinkPadHardware:
    fan_proc = root / "fan"
    fan_param = root / "fan_control"
    hwmon = root / "hwmon"
    hwmon.mkdir(parents=True, exist_ok=True)

    fan_proc.write_text(f"status:\t\tenabled\nspeed:\t\t{rpm}\nlevel:\t\t{fan_level}\n", encoding="utf-8")
    fan_param.write_text(f"{fan_control}\n", encoding="utf-8")

    # coretemp
    ct = hwmon / "hwmon8"
    ct.mkdir()
    (ct / "name").write_text("coretemp\n", encoding="utf-8")
    (ct / "temp1_label").write_text("Package id 0\n", encoding="utf-8")
    (ct / "temp1_input").write_text(f"{cpu_mc}\n", encoding="utf-8")
    for idx in range(4):
        (ct / f"temp{idx + 2}_label").write_text(f"Core {idx}\n", encoding="utf-8")
        (ct / f"temp{idx + 2}_input").write_text(f"{cpu_mc - idx * 1000}\n", encoding="utf-8")

    # pch_skylake
    pch = hwmon / "hwmon6"
    pch.mkdir()
    (pch / "name").write_text("pch_skylake\n", encoding="utf-8")
    (pch / "temp1_input").write_text(f"{pch_mc}\n", encoding="utf-8")

    # acpitz
    ac = hwmon / "hwmon1"
    ac.mkdir()
    (ac / "name").write_text("acpitz\n", encoding="utf-8")
    (ac / "temp1_input").write_text(f"{acpi_mc}\n", encoding="utf-8")

    # iwlwifi_1
    wf = hwmon / "hwmon9"
    wf.mkdir()
    (wf / "name").write_text("iwlwifi_1\n", encoding="utf-8")
    (wf / "temp1_input").write_text(f"{wifi_mc}\n", encoding="utf-8")

    # thinkpad
    tp = hwmon / "hwmon7"
    tp.mkdir()
    (tp / "name").write_text("thinkpad\n", encoding="utf-8")
    (tp / "fan1_input").write_text(f"{rpm}\n", encoding="utf-8")

    return ThinkPadHardware(fan_proc_path=fan_proc, fan_param_path=fan_param, hwmon_root=hwmon)


class TestThinkPadFanControl(unittest.TestCase):
    def test_defaults_to_standard_ec_auto(self) -> None:
        cfg = load_config(Path(__file__).resolve().parent.parent / "system" / "config" / "config.json")
        self.assertEqual(cfg.default_mode, "auto")
        self.assertFalse(cfg.restore_manual_on_boot)
        self.assertEqual(cfg.emergency_temp_c, 85.0)
        self.assertEqual(cfg.emergency_recover_c, 77.0)

    def test_auto_mode_is_zero_write(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            root = Path(td)
            hw = _make_fake_thinkpad(root, fan_control="Y", fan_level="auto")
            writes: list[str] = []
            orig_write = hw.write_fan_level
            hw.write_fan_level = lambda lvl: (writes.append(lvl), orig_write(lvl))  # type: ignore[method-assign]

            engine = FanControlEngine(hw, DaemonConfig(), state_path=root / "state.json")
            status = engine.step()
            self.assertEqual(status.mode, "auto")
            self.assertEqual(status.fan_level, "auto")
            self.assertEqual(writes, [])

            # Suspend/resume in auto mode must also perform zero writes
            engine.prepare_for_sleep(True)
            engine.prepare_for_sleep(False)
            self.assertEqual(writes, [])

    def test_sensor_discovery_and_wifi_excluded_from_control(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            hw = _make_fake_thinkpad(Path(td), cpu_mc=50000, pch_mc=43000, acpi_mc=46000, wifi_mc=79000, rpm=2800)
            snap = hw.read_thermals()
            self.assertEqual(snap.package_temp_c, 50.0)
            self.assertEqual(snap.cpu_temp_c, 50.0)
            self.assertEqual(snap.core_temps_c, [50.0, 49.0, 48.0, 47.0])
            self.assertEqual(snap.pch_temp_c, 43.0)
            self.assertEqual(snap.acpi_temp_c, 46.0)
            self.assertEqual(snap.wifi_temp_c, 79.0)
            self.assertEqual(snap.hwmon_fan_rpm, 2800)
            self.assertEqual(snap.control_temp_c, 50.0)

    def test_emergency_fallback_and_recovery(self) -> None:
        ctrl = CurveController(DaemonConfig())
        self.assertEqual(ctrl.evaluate("balanced", 50.0, 0.0), "1")
        self.assertEqual(ctrl.evaluate("balanced", 85.0, 2.0), "auto")
        self.assertTrue(ctrl.emergency_active)
        # Stays in EC auto until <= 77 C
        self.assertEqual(ctrl.evaluate("balanced", 79.0, 10.0), "auto")
        self.assertTrue(ctrl.emergency_active)
        self.assertEqual(ctrl.evaluate("balanced", 77.0, 20.0), "5")
        self.assertFalse(ctrl.emergency_active)

    def test_hysteresis_and_dwell(self) -> None:
        cfg = DaemonConfig(hysteresis_c=3.0, min_dwell_s=5.0)
        ctrl = CurveController(cfg)
        self.assertEqual(ctrl.evaluate("balanced", 64.0, 0.0), "3")
        # Immediate ramp-up allowed without dwell
        self.assertEqual(ctrl.evaluate("balanced", 71.0, 1.0), "4")
        # Drop below threshold but inside dwell -> stays at 4
        self.assertEqual(ctrl.evaluate("balanced", 67.0, 3.0), "4")
        # After dwell -> steps down to 3
        self.assertEqual(ctrl.evaluate("balanced", 67.0, 6.5), "3")

    def test_suspend_restores_auto_when_custom_mode(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            root = Path(td)
            hw = _make_fake_thinkpad(root, fan_control="Y", fan_level="auto", cpu_mc=58000)
            writes: list[str] = []
            orig_write = hw.write_fan_level

            def fake_write(lvl: str) -> None:
                writes.append(lvl)
                (root / "fan").write_text(f"status:\t\tenabled\nspeed:\t\t2500\nlevel:\t\t{lvl}\n", encoding="utf-8")

            hw.write_fan_level = fake_write  # type: ignore[method-assign]
            _ = orig_write

            engine = FanControlEngine(hw, DaemonConfig(), state_path=root / "state.json")
            engine.set_mode("balanced")
            self.assertEqual(writes[-1], "2")

            engine.prepare_for_sleep(True)
            self.assertEqual(writes[-1], "auto")

            engine.prepare_for_sleep(False)
            self.assertEqual(writes[-1], "2")

    def test_manual_mode_not_restored_on_boot(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            state = Path(td) / "state.json"
            save_state(state, "manual", "0")
            mode, manual_level = load_state(state, DaemonConfig())
            self.assertEqual(mode, "auto")
            self.assertEqual(manual_level, "0")

    def test_legacy_follow_power_profile_falls_back_to_auto(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            state = Path(td) / "state.json"
            state.write_text(json.dumps({"mode": "follow-power-profile", "manual_level": "auto"}), encoding="utf-8")
            mode, _ = load_state(state, DaemonConfig())
            self.assertEqual(mode, "auto")

    def test_sensor_failure_triggers_failsafe(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            root = Path(td)
            hw = _make_fake_thinkpad(root, fan_control="Y", fan_level="auto", cpu_mc=50000)
            engine = FanControlEngine(hw, DaemonConfig(max_sensor_failures=3), state_path=root / "state.json")
            engine.set_mode("balanced")
            # Remove all temp files to simulate sensor failure
            for p in (root / "hwmon").rglob("temp*_input"):
                p.unlink()
            for _ in range(3):
                status = engine.step()
            self.assertTrue(status.emergency_active)
            self.assertEqual(status.target_level, "auto")


if __name__ == "__main__":
    unittest.main()
