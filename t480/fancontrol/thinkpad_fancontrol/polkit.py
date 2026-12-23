"""PolicyKit authorization helper over system D-Bus."""

from __future__ import annotations

from typing import Callable

import dbus

ACTION_SET_MODE = "org.thinkpad.fancontrol.set-mode"
ACTION_SET_LEVEL = "org.thinkpad.fancontrol.set-level"
ACTION_SET_DISENGAGED = "org.thinkpad.fancontrol.set-disengaged"
ACTION_RELOAD_CONFIG = "org.thinkpad.fancontrol.reload-config"

POLKIT_BUS_NAME = "org.freedesktop.PolicyKit1"
POLKIT_OBJ_PATH = "/org/freedesktop/PolicyKit1/Authority"
POLKIT_INTERFACE = "org.freedesktop.PolicyKit1.Authority"

# AllowUserInteraction flag lets KDE's polkit agent prompt when auth_admin_keep is required.
POLKIT_FLAG_ALLOW_USER_INTERACTION = dbus.UInt32(1)


class PolkitAuthorizer:
    """Verify caller privileges via PolicyKit without blocking the GLib main loop."""

    def __init__(self, system_bus: dbus.SystemBus | None = None) -> None:
        self._bus = system_bus

    def check_authorization_async(
        self,
        sender: str,
        action_id: str,
        on_authorized: Callable[[], None],
        on_denied: Callable[[str], None],
        allow_user_interaction: bool = True,
    ) -> None:
        """Asynchronously authorize a D-Bus sender for `action_id`."""
        bus = self._bus or dbus.SystemBus()
        authority = bus.get_object(POLKIT_BUS_NAME, POLKIT_OBJ_PATH)
        iface = dbus.Interface(authority, POLKIT_INTERFACE)

        subject = (
            "system-bus-name",
            {"name": dbus.String(sender)},
        )
        details = dbus.Dictionary({}, signature="ss")
        flags = POLKIT_FLAG_ALLOW_USER_INTERACTION if allow_user_interaction else dbus.UInt32(0)

        def _handle_reply(result: tuple[bool, bool, dict[str, str]]) -> None:
            is_authorized = bool(result[0])
            if is_authorized:
                on_authorized()
            else:
                on_denied(f"Authorization denied by PolicyKit for action {action_id}")

        def _handle_error(err: dbus.DBusException) -> None:
            on_denied(f"PolicyKit check failed for {action_id}: {err}")

        iface.CheckAuthorization(
            subject,
            dbus.String(action_id),
            details,
            flags,
            dbus.String(""),
            timeout=60.0,
            reply_handler=_handle_reply,
            error_handler=_handle_error,
        )
