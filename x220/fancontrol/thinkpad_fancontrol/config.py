"""Configuration, fan curves, hysteresis controller, and state persistence."""

from __future__ import annotations

import json
import math
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any

VALID_MODES = (
    "follow-power-profile",
    "auto",
    "quiet",
    "balanced",
    "performance",
    "manual",
)

VALID_CURVE_MODES = ("quiet", "balanced", "performance")

VALID_FAN_LEVELS = (
    "0",
    "1",
    "2",
    "3",
    "4",
    "5",
    "6",
    "7",
    "auto",
    "disengaged",
)

POWER_PROFILE_TO_CURVE = {
    "power-saver": "quiet",
    "balanced": "balanced",
    "performance": "performance",
}

DEFAULT_CURVES: dict[str, list[tuple[float, str]]] = {
    "quiet": [
        (-math.inf, "0"),
        (50.0, "1"),
        (58.0, "2"),
        (65.0, "3"),
        (71.0, "4"),
        (75.0, "5"),
    ],
    "balanced": [
        (-math.inf, "0"),
        (45.0, "1"),
        (52.0, "2"),
        (60.0, "3"),
        (67.0, "4"),
        (73.0, "5"),
        (77.0, "6"),
    ],
    "performance": [
        (-math.inf, "1"),
        (42.0, "2"),
        (50.0, "3"),
        (55.0, "4"),
        (61.0, "5"),
        (67.0, "6"),
        (73.0, "7"),
    ],
}

DEFAULT_CONFIG_PATH = Path("/etc/thinkpad-fancontrol/config.json")
DEFAULT_STATE_PATH = Path("/var/lib/thinkpad-fancontrol/state.json")

# Hard upper ceiling so misconfiguration cannot disable thermal protection.
MAX_ALLOWED_EMERGENCY_TEMP_C = 85.0
MIN_ALLOWED_EMERGENCY_TEMP_C = 65.0


@dataclass(frozen=True)
class CurveStep:
    """Single step on a temperature-to-fan-level curve."""

    temp_c: float
    level: str


@dataclass
class DaemonConfig:
    """Validated daemon configuration."""

    poll_interval_s: float = 2.0
    hysteresis_c: float = 3.0
    min_dwell_s: float = 4.0
    emergency_temp_c: float = 80.0
    emergency_recover_c: float = 73.0
    max_sensor_failures: int = 3
    default_mode: str = "follow-power-profile"
    restore_manual_on_boot: bool = False
    curves: dict[str, list[CurveStep]] = field(default_factory=dict)

    def __post_init__(self) -> None:
        self.poll_interval_s = max(0.5, min(10.0, float(self.poll_interval_s)))
        self.hysteresis_c = max(0.5, min(10.0, float(self.hysteresis_c)))
        self.min_dwell_s = max(0.0, min(30.0, float(self.min_dwell_s)))
        self.emergency_temp_c = max(
            MIN_ALLOWED_EMERGENCY_TEMP_C,
            min(MAX_ALLOWED_EMERGENCY_TEMP_C, float(self.emergency_temp_c)),
        )
        self.emergency_recover_c = min(
            self.emergency_temp_c - 3.0,
            max(40.0, float(self.emergency_recover_c)),
        )
        self.max_sensor_failures = max(1, min(10, int(self.max_sensor_failures)))
        if self.default_mode not in VALID_MODES or self.default_mode == "manual":
            self.default_mode = "follow-power-profile"

        if not self.curves:
            self.curves = {
                name: [CurveStep(temp_c=t, level=lvl) for t, lvl in steps]
                for name, steps in DEFAULT_CURVES.items()
            }
        else:
            normalized: dict[str, list[CurveStep]] = {}
            for name in VALID_CURVE_MODES:
                raw_steps = self.curves.get(name)
                if raw_steps:
                    normalized[name] = _normalize_steps(raw_steps)
                else:
                    normalized[name] = [
                        CurveStep(temp_c=t, level=lvl) for t, lvl in DEFAULT_CURVES[name]
                    ]
            self.curves = normalized


def _normalize_steps(raw_steps: list[CurveStep | dict[str, Any] | tuple[float, str]]) -> list[CurveStep]:
    """Validate and sort curve steps, ensuring a base step covers low temps."""
    parsed: list[CurveStep] = []
    for item in raw_steps:
        if isinstance(item, CurveStep):
            temp_c, level = item.temp_c, item.level
        elif isinstance(item, dict):
            temp_c = -math.inf if item.get("temp_c") is None else float(item["temp_c"])
            level = str(item["level"])
        else:
            temp_c = float(item[0])
            level = str(item[1])
        if level not in VALID_FAN_LEVELS:
            raise ValueError(f"Invalid fan level in curve: {level!r}")
        parsed.append(CurveStep(temp_c=temp_c, level=level))

    if not parsed:
        raise ValueError("Curve must contain at least one step")

    parsed.sort(key=lambda s: s.temp_c)
    if not math.isinf(parsed[0].temp_c) or parsed[0].temp_c > 0:
        parsed[0] = CurveStep(temp_c=-math.inf, level=parsed[0].level)
    return parsed


def load_config(path: Path = DEFAULT_CONFIG_PATH) -> DaemonConfig:
    """Load JSON config if present, falling back to safe defaults."""
    if not path.exists():
        return DaemonConfig()

    data = json.loads(path.read_text(encoding="utf-8"))
    raw_curves = data.get("curves") or {}
    curves: dict[str, list[CurveStep]] = {}
    for name in VALID_CURVE_MODES:
        if name in raw_curves:
            curves[name] = _normalize_steps(raw_curves[name])

    return DaemonConfig(
        poll_interval_s=data.get("poll_interval_s", 2.0),
        hysteresis_c=data.get("hysteresis_c", 3.0),
        min_dwell_s=data.get("min_dwell_s", 4.0),
        emergency_temp_c=data.get("emergency_temp_c", 80.0),
        emergency_recover_c=data.get("emergency_recover_c", 73.0),
        max_sensor_failures=data.get("max_sensor_failures", 3),
        default_mode=data.get("default_mode", "follow-power-profile"),
        restore_manual_on_boot=bool(data.get("restore_manual_on_boot", False)),
        curves=curves,
    )


def load_state(path: Path = DEFAULT_STATE_PATH, config: DaemonConfig | None = None) -> tuple[str, str]:
    """Load persisted (mode, manual_level) safely."""
    cfg = config or DaemonConfig()
    default = (cfg.default_mode, "auto")
    if not path.exists():
        return default

    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError):
        return default

    mode = str(data.get("mode", cfg.default_mode))
    manual_level = str(data.get("manual_level", "auto"))

    if mode not in VALID_MODES:
        mode = cfg.default_mode
    if manual_level not in VALID_FAN_LEVELS:
        manual_level = "auto"

    # Avoid booting silently into manual fan level 0 unless explicitly requested.
    if mode == "manual" and not cfg.restore_manual_on_boot:
        mode = cfg.default_mode

    return mode, manual_level


def save_state(path: Path, mode: str, manual_level: str) -> None:
    """Atomically persist runtime mode and manual level."""
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp_path = path.with_suffix(".tmp")
    payload = {"mode": mode, "manual_level": manual_level}
    tmp_path.write_text(json.dumps(payload, indent=2) + "\n", encoding="utf-8")
    tmp_path.replace(path)


class CurveController:
    """Stateful fan curve evaluator with hysteresis and minimum dwell time."""

    def __init__(self, config: DaemonConfig) -> None:
        self.config = config
        self._active_curve: str = ""
        self._current_index: int = 0
        self._last_change_ts: float = -math.inf
        self.emergency_active: bool = False

    def reset(self) -> None:
        """Reset step tracking when switching modes or curves."""
        self._active_curve = ""
        self._current_index = 0
        self._last_change_ts = -math.inf

    def check_emergency(self, temp_c: float | None) -> bool:
        """Update and return whether thermal emergency fallback is active."""
        if temp_c is None:
            return self.emergency_active

        if temp_c >= self.config.emergency_temp_c:
            self.emergency_active = True
        elif self.emergency_active and temp_c <= self.config.emergency_recover_c:
            self.emergency_active = False
        return self.emergency_active

    def evaluate(self, curve_name: str, temp_c: float, now_monotonic: float) -> str:
        """Return target fan level for `curve_name` at `temp_c`."""
        if self.check_emergency(temp_c):
            return "auto"

        steps = self.config.curves[curve_name]

        # Initialize immediately on first evaluation or curve switch.
        if curve_name != self._active_curve:
            self._active_curve = curve_name
            self._current_index = self._highest_matching_index(steps, temp_c)
            self._last_change_ts = now_monotonic
            return steps[self._current_index].level

        target_up = self._highest_matching_index(steps, temp_c)
        if target_up > self._current_index:
            # Always ramp UP immediately without dwell delay for thermal safety.
            self._current_index = target_up
            self._last_change_ts = now_monotonic
            return steps[self._current_index].level

        if self._current_index > 0:
            step_down_threshold = steps[self._current_index].temp_c - self.config.hysteresis_c
            if temp_c <= step_down_threshold:
                if (now_monotonic - self._last_change_ts) >= self.config.min_dwell_s:
                    new_idx = self._step_down_index(steps, temp_c)
                    if new_idx < self._current_index:
                        self._current_index = new_idx
                        self._last_change_ts = now_monotonic

        return steps[self._current_index].level

    @staticmethod
    def _highest_matching_index(steps: list[CurveStep], temp_c: float) -> int:
        idx = 0
        for i, step in enumerate(steps):
            if temp_c >= step.temp_c:
                idx = i
        return idx

    def _step_down_index(self, steps: list[CurveStep], temp_c: float) -> int:
        idx = self._current_index
        while idx > 0 and temp_c <= (steps[idx].temp_c - self.config.hysteresis_c):
            idx -= 1
        return idx
