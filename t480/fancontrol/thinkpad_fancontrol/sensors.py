"""Hardware inspection and ThinkPad T480 ACPI / hwmon sensor I/O."""

from __future__ import annotations

from dataclasses import dataclass, field
from pathlib import Path

from .config import VALID_FAN_LEVELS

DEFAULT_FAN_PROC_PATH = Path("/proc/acpi/ibm/fan")
DEFAULT_FAN_PARAM_PATH = Path("/sys/module/thinkpad_acpi/parameters/fan_control")
DEFAULT_HWMON_ROOT = Path("/sys/class/hwmon")

MIN_PLAUSIBLE_TEMP_C = -20.0
MAX_PLAUSIBLE_TEMP_C = 130.0


class FanControlError(RuntimeError):
    """Raised when reading or writing ThinkPad fan controls fails."""


@dataclass(frozen=True)
class FanState:
    """Snapshot parsed from /proc/acpi/ibm/fan and thinkpad_acpi parameter."""

    fan_control_enabled: bool
    status: str
    speed_rpm: int
    level: str


@dataclass(frozen=True)
class ThermalSnapshot:
    """Temperature and fan RPM readings from Linux hwmon sysfs."""

    cpu_temp_c: float | None
    package_temp_c: float | None
    pch_temp_c: float | None
    acpi_temp_c: float | None = None
    wifi_temp_c: float | None = None
    core_temps_c: list[float] = field(default_factory=list)
    hwmon_fan_rpm: int | None = None

    @property
    def control_temp_c(self) -> float | None:
        """Primary thermal control input: max of CPU, PCH, and ACPI zone temps.

        Wi-Fi temperature is intentionally excluded so radio warmth does not spin
        the CPU fan unnecessarily.
        """
        candidates = [t for t in (self.cpu_temp_c, self.pch_temp_c, self.acpi_temp_c) if t is not None]
        return max(candidates) if candidates else None


class ThinkPadHardware:
    """Abstraction over /proc/acpi/ibm/fan and /sys/class/hwmon."""

    def __init__(
        self,
        fan_proc_path: Path = DEFAULT_FAN_PROC_PATH,
        fan_param_path: Path = DEFAULT_FAN_PARAM_PATH,
        hwmon_root: Path = DEFAULT_HWMON_ROOT,
    ) -> None:
        self.fan_proc_path = fan_proc_path
        self.fan_param_path = fan_param_path
        self.hwmon_root = hwmon_root

    def is_fan_control_enabled(self) -> bool:
        """Return True iff thinkpad_acpi module parameter fan_control=1/Y."""
        try:
            raw = self.fan_param_path.read_text(encoding="utf-8").strip().upper()
        except OSError:
            return False
        return raw in {"Y", "1", "TRUE"}

    def read_fan_state(self) -> FanState:
        """Parse /proc/acpi/ibm/fan safely."""
        enabled = self.is_fan_control_enabled()
        if not self.fan_proc_path.exists():
            raise FanControlError(f"{self.fan_proc_path} not found (thinkpad_acpi not loaded?)")

        status = "unknown"
        speed_rpm = 0
        level = "unknown"

        try:
            text = self.fan_proc_path.read_text(encoding="utf-8")
        except OSError as exc:
            raise FanControlError(f"Failed to read {self.fan_proc_path}: {exc}") from exc

        for line in text.splitlines():
            if ":" not in line:
                continue
            key, value = line.split(":", 1)
            key = key.strip().lower()
            value = value.strip()
            if key == "status":
                status = value
            elif key == "speed":
                try:
                    speed_rpm = int(value)
                except ValueError:
                    speed_rpm = 0
            elif key == "level":
                level = value
            elif key == "commands":
                break

        return FanState(
            fan_control_enabled=enabled,
            status=status,
            speed_rpm=speed_rpm,
            level=level,
        )

    def write_fan_level(self, level: str) -> None:
        """Write a validated level to /proc/acpi/ibm/fan."""
        if level not in VALID_FAN_LEVELS:
            raise ValueError(f"Unsupported fan level: {level!r}")
        if not self.fan_proc_path.exists():
            raise FanControlError(f"{self.fan_proc_path} not found")
        if not self.is_fan_control_enabled():
            raise FanControlError(
                "thinkpad_acpi fan_control=1 is not enabled (/sys/module/thinkpad_acpi/parameters/fan_control is N)"
            )

        try:
            with self.fan_proc_path.open("w", encoding="utf-8") as handle:
                handle.write(f"level {level}\n")
                handle.flush()
        except OSError as exc:
            raise FanControlError(f"Failed writing 'level {level}' to {self.fan_proc_path}: {exc}") from exc

    def read_thermals(self) -> ThermalSnapshot:
        """Discover T480 hwmon sensors dynamically by name."""
        package_temp_c: float | None = None
        core_temps: list[float] = []
        pch_temp_c: float | None = None
        acpi_temp_c: float | None = None
        wifi_temp_c: float | None = None
        hwmon_fan_rpm: int | None = None

        if not self.hwmon_root.exists():
            return ThermalSnapshot(None, None, None)

        for device_dir in sorted(self.hwmon_root.iterdir(), key=lambda p: p.name):
            name_file = device_dir / "name"
            if not name_file.exists():
                continue
            try:
                sensor_name = name_file.read_text(encoding="utf-8").strip().lower()
            except OSError:
                continue

            if sensor_name == "coretemp":
                package_temp_c, core_temps = self._read_coretemp(device_dir)
            elif sensor_name.startswith("pch_"):
                pch_temp_c = self._read_temp_c(device_dir / "temp1_input")
            elif sensor_name == "acpitz" and acpi_temp_c is None:
                acpi_temp_c = self._read_temp_c(device_dir / "temp1_input")
            elif sensor_name.startswith("iwlwifi") and wifi_temp_c is None:
                wifi_temp_c = self._read_temp_c(device_dir / "temp1_input")
            elif sensor_name == "thinkpad":
                hwmon_fan_rpm = self._read_int(device_dir / "fan1_input")

        all_cpu = [t for t in ([package_temp_c] if package_temp_c is not None else []) + core_temps]
        cpu_temp_c = max(all_cpu) if all_cpu else None

        return ThermalSnapshot(
            cpu_temp_c=cpu_temp_c,
            package_temp_c=package_temp_c,
            pch_temp_c=pch_temp_c,
            acpi_temp_c=acpi_temp_c,
            wifi_temp_c=wifi_temp_c,
            core_temps_c=core_temps,
            hwmon_fan_rpm=hwmon_fan_rpm,
        )

    def _read_coretemp(self, device_dir: Path) -> tuple[float | None, list[float]]:
        package_temp_c: float | None = None
        core_temps: list[float] = []

        inputs = sorted(device_dir.glob("temp*_input"), key=lambda p: p.name)
        for input_path in inputs:
            temp_c = self._read_temp_c(input_path)
            if temp_c is None:
                continue

            prefix = input_path.name.removesuffix("_input")
            label_path = device_dir / f"{prefix}_label"
            label = ""
            if label_path.exists():
                try:
                    label = label_path.read_text(encoding="utf-8").strip().lower()
                except OSError:
                    label = ""

            if "package" in label:
                package_temp_c = temp_c
            else:
                core_temps.append(temp_c)

        return package_temp_c, core_temps

    @staticmethod
    def _read_temp_c(path: Path) -> float | None:
        raw = ThinkPadHardware._read_int(path)
        if raw is None:
            return None
        temp_c = raw / 1000.0
        if MIN_PLAUSIBLE_TEMP_C <= temp_c <= MAX_PLAUSIBLE_TEMP_C:
            return round(temp_c, 1)
        return None

    @staticmethod
    def _read_int(path: Path) -> int | None:
        try:
            return int(path.read_text(encoding="utf-8").strip())
        except (OSError, ValueError):
            return None
