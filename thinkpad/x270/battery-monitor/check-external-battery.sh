#!/usr/bin/env bash

# ==============================================================================
# ThinkPad External Battery Safety Cutoff Monitor
# Watches BAT1 (External). When <= 30% on battery, pops up an URGENT modal
# warning window with sound and guidance to prevent sudden hard shutdown.
# ==============================================================================

BAT1_DIR="/sys/class/power_supply/BAT1"
BAT0_DIR="/sys/class/power_supply/BAT0"
AC_DIR="/sys/class/power_supply/AC"

LAST_ALERT_TIME=0
ALERT_COOLDOWN=120  # Re-alert every 2 minutes if still on battery below threshold
THRESHOLD=30

play_alert_sound() {
    for s in \
        /usr/share/sounds/ocean/stereo/dialog-error-critical.oga \
        /usr/share/sounds/ocean/stereo/alarm-clock-elapsed.oga \
        /usr/share/sounds/freedesktop/stereo/dialog-warning.oga; do
        if [ -f "$s" ]; then
            pw-play "$s" 2>/dev/null || paplay "$s" 2>/dev/null || canberra-gtk-play -f "$s" 2>/dev/null &
            return
        fi
    done
}

show_urgent_popup() {
    local cap="$1"
    local internal_cap="Unknown"
    if [ -f "$BAT0_DIR/capacity" ]; then
        internal_cap="$(cat "$BAT0_DIR/capacity" 2>/dev/null)%"
    fi

    play_alert_sound

    local title="⚠️ CRITICAL ALERT: EXTERNAL BATTERY AT ${cap}%"
    local message="<h2 align=\"center\" style=\"color: #e74c3c;\">⚠️ CRITICAL BATTERY ALERT: EXTERNAL BATTERY AT ${cap}%</h2>
<hr>
<p>Your <b>External Battery (BAT1)</b> has dropped to <b>${cap}%</b> and entered the critical shutdown hazard zone.</p>

<p><b style=\"color: #e74c3c;\">⚠️ WHAT WILL HAPPEN IF YOU IGNORE THIS:</b><br>
Due to aging and severe internal cell degradation, this battery's voltage catastrophically collapses when reaching around <b>15%</b>.<br>
When this occurs, the hardware protection circuit will <b>INSTANTLY CUT POWER TO YOUR LAPTOP WITH ZERO WARNING</b>.<br>
This will cause <b>IMMEDIATE DATA LOSS</b> and ungraceful shutdown (corrupted unsaved files, broken applications, etc.).</p>

<p><b>⚡ IMMEDIATE ACTIONS REQUIRED (Choose one now):</b></p>
<ol>
  <li><b>EJECT EXTERNAL BATTERY:</b> Slide the external battery release latches on the bottom and remove the pack. Thanks to ThinkPad PowerBridge, your laptop will seamlessly switch to the healthy Internal Battery (currently at <b>${internal_cap}</b>) without turning off!</li>
  <li><b>CONNECT AC CHARGER:</b> Plug in your power adapter immediately to charge both batteries.</li>
  <li><b>SAVE ALL WORK:</b> Save all open documents and shut down safely if no charger is available.</li>
</ol>"

    # Desktop notification fallback
    notify-send -u critical -i battery-caution "$title" "External battery at ${cap}%! Eject battery or connect charger to prevent sudden shutdown." 2>/dev/null &

    # Dedicated Personal Dialog Window (kdialog for KDE Plasma, fallback to zenity)
    if command -v kdialog >/dev/null 2>&1; then
        kdialog --title "$title" --error "$message" --ok-label "I Understand (Save Work / Eject Bat)" 2>/dev/null
    elif command -v zenity >/dev/null 2>&1; then
        zenity --error --title="$title" --text="$message" --width=520 2>/dev/null
    fi
}

# Allow testing with --test flag
if [ "${1:-}" = "--test" ]; then
    echo "Triggering test urgent popup..."
    show_urgent_popup "30"
    exit 0
fi

echo "External Battery Safety Monitor active. Monitoring BAT1..."

while true; do
    # Check if BAT1 is present
    if [ -f "$BAT1_DIR/present" ] && [ "$(cat "$BAT1_DIR/present" 2>/dev/null)" = "1" ]; then
        ac_online=$(cat "$AC_DIR/online" 2>/dev/null || echo 0)
        bat1_cap=$(cat "$BAT1_DIR/capacity" 2>/dev/null || echo 100)

        # Trigger when running on battery AND capacity <= THRESHOLD
        if [ "$ac_online" -eq 0 ] && [ "$bat1_cap" -le "$THRESHOLD" ]; then
            now=$(date +%s)
            time_diff=$(( now - LAST_ALERT_TIME ))

            if [ "$time_diff" -ge "$ALERT_COOLDOWN" ]; then
                LAST_ALERT_TIME=$(date +%s)
                show_urgent_popup "$bat1_cap"
                # Record time when user dismissed popup so cooldown starts from acknowledgment
                LAST_ALERT_TIME=$(date +%s)
            fi
        else
            # Reset cooldown if plugged into AC or above threshold
            if [ "$ac_online" -eq 1 ] || [ "$bat1_cap" -gt "$THRESHOLD" ]; then
                LAST_ALERT_TIME=0
            fi
        fi
    else
        # BAT1 not present (e.g. ejected)
        LAST_ALERT_TIME=0
    fi

    sleep 10
done
