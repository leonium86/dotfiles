import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

ColumnLayout {
    id: root

    required property var fanBridge

    readonly property var modeItems: [
        { id: "follow-power-profile", label: "Follow Power" },
        { id: "auto", label: "EC Auto" },
        { id: "quiet", label: "Quiet" },
        { id: "balanced", label: "Balanced" },
        { id: "performance", label: "Performance" }
    ]

    readonly property bool controlsEditable: fanBridge.daemonRunning && fanBridge.fanControlEnabled && !fanBridge.busy
    readonly property int numericLevel: {
        const parsed = parseInt(fanBridge.fanLevel, 10)
        return isNaN(parsed) ? 0 : Math.max(0, Math.min(7, parsed))
    }
    readonly property int previewLevel: levelSlider.pressed
                                        ? Math.round(levelSlider.value)
                                        : root.numericLevel

    function tempText(t) {
        return t >= 0 ? Math.round(t) + "°C" : "--"
    }

    function coreSummaryText() {
        const parts = []
        if (fanBridge.packageTempC >= 0) {
            parts.push("Pkg " + root.tempText(fanBridge.packageTempC))
        }
        const cores = fanBridge.coreTempsC || []
        for (let i = 0; i < cores.length; i++) {
            parts.push("Core " + i + " " + root.tempText(Number(cores[i])))
        }
        return parts.join(" · ")
    }

    function followPowerLabel() {
        if (fanBridge.mode !== "follow-power-profile" || !fanBridge.effectiveCurve) {
            return ""
        }
        return fanBridge.powerProfile + " → " + fanBridge.effectiveCurve
    }

    spacing: Kirigami.Units.smallSpacing

    RowLayout {
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing

        Kirigami.Icon {
            Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
            Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
            source: fanBridge.emergencyActive ? "temperature-warm-symbolic" : "speedometer-symbolic"
        }

        PlasmaComponents3.Label {
            Layout.fillWidth: true
            text: "ThinkPad Fan Control"
            font.weight: Font.DemiBold
        }

        PlasmaComponents3.Label {
            text: fanBridge.fanRpm + " RPM · Lv " + fanBridge.fanLevel
            font: Kirigami.Theme.smallFont
            opacity: 0.85
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Kirigami.Units.mediumSpacing

        RowLayout {
            spacing: Kirigami.Units.smallSpacing
            Kirigami.Icon {
                Layout.preferredWidth: Kirigami.Units.iconSizes.small
                Layout.preferredHeight: Kirigami.Units.iconSizes.small
                source: fanBridge.cpuTempC >= 75 ? "temperature-warm-symbolic" : "temperature-normal-symbolic"
            }
            PlasmaComponents3.Label {
                text: "CPU: " + root.tempText(fanBridge.cpuTempC)
                font: Kirigami.Theme.smallFont
            }
        }

        PlasmaComponents3.Label {
            text: "PCH: " + root.tempText(fanBridge.pchTempC)
            font: Kirigami.Theme.smallFont
            opacity: 0.85
        }

        Item { Layout.fillWidth: true }

        PlasmaComponents3.Label {
            visible: fanBridge.effectiveCurve.length > 0
            text: fanBridge.mode === "follow-power-profile"
                  ? ("Follow: " + root.followPowerLabel())
                  : ("Curve: " + fanBridge.effectiveCurve)
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            font.weight: fanBridge.mode === "follow-power-profile" ? Font.Medium : Font.Normal
            opacity: fanBridge.mode === "follow-power-profile" ? 0.95 : 0.75
        }
    }

    PlasmaComponents3.Label {
        Layout.fillWidth: true
        visible: text.length > 0
        text: root.coreSummaryText()
        font: Kirigami.Theme.smallFont
        opacity: 0.72
        elide: Text.ElideRight
    }

    GridLayout {
        Layout.fillWidth: true
        columns: 3
        columnSpacing: Kirigami.Units.smallSpacing
        rowSpacing: Kirigami.Units.smallSpacing

        Repeater {
            model: root.modeItems
            delegate: PlasmaComponents3.Button {
                required property var modelData
                readonly property bool isMappedCurve: fanBridge.mode === "follow-power-profile"
                                                    && modelData.id === fanBridge.effectiveCurve
                Layout.fillWidth: true
                enabled: root.controlsEditable || (fanBridge.daemonRunning && modelData.id === "auto" && !fanBridge.busy)
                checkable: true
                checked: fanBridge.mode === modelData.id
                highlighted: isMappedCurve
                text: isMappedCurve ? (modelData.label + " •") : modelData.label
                onClicked: {
                    if (fanBridge.mode !== modelData.id) {
                        fanBridge.setMode(modelData.id)
                    }
                }
            }
        }

        PlasmaComponents3.Button {
            Layout.fillWidth: true
            enabled: root.controlsEditable
            checkable: true
            checked: fanBridge.mode === "manual" && fanBridge.fanLevel === "disengaged"
            text: "Max (Disengaged)"
            onClicked: fanBridge.setManualLevel("disengaged")
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 2

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            PlasmaComponents3.Label {
                text: "Manual:"
                font: Kirigami.Theme.smallFont
                opacity: root.controlsEditable ? 1.0 : 0.6
            }

            PlasmaComponents3.Slider {
                id: levelSlider
                Layout.fillWidth: true
                enabled: root.controlsEditable
                from: 0
                to: 7
                stepSize: 1
                snapMode: PlasmaComponents3.Slider.SnapAlways
                value: root.numericLevel
                onMoved: {
                    // Visual preview only; commit on release or click
                }
                onPressedChanged: {
                    if (!pressed && root.controlsEditable) {
                        fanBridge.setManualLevel(String(Math.round(value)))
                    }
                }
            }

            PlasmaComponents3.Label {
                Layout.minimumWidth: Kirigami.Units.gridUnit * 2
                horizontalAlignment: Text.AlignRight
                text: levelSlider.pressed ? String(Math.round(levelSlider.value)) : fanBridge.fanLevel
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                font.weight: levelSlider.pressed ? Font.DemiBold : Font.Normal
            }

            PlasmaComponents3.ToolButton {
                enabled: fanBridge.daemonRunning && !fanBridge.busy
                icon.name: "view-refresh"
                PlasmaComponents3.ToolTip.text: "Restore firmware EC auto control"
                PlasmaComponents3.ToolTip.visible: hovered
                onClicked: fanBridge.restoreAuto()
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: Kirigami.Units.gridUnit * 3
            Layout.rightMargin: Kirigami.Units.gridUnit * 4
            spacing: 0

            Repeater {
                model: 8
                delegate: PlasmaComponents3.Label {
                    required property int index
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: String(index)
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                    font.weight: root.previewLevel === index ? Font.DemiBold : Font.Normal
                    opacity: root.previewLevel === index ? 1.0 : 0.5
                }
            }
        }
    }

    Kirigami.InlineMessage {
        Layout.fillWidth: true
        visible: fanBridge.emergencyActive
                 || !fanBridge.daemonRunning
                 || !fanBridge.fanControlEnabled
                 || Boolean(fanBridge.commandError)
                 || Boolean(fanBridge.lastError)
        type: (fanBridge.emergencyActive || fanBridge.commandError)
              ? Kirigami.MessageType.Warning
              : Kirigami.MessageType.Information
        text: {
            if (fanBridge.commandError) return fanBridge.commandError
            if (fanBridge.lastError) return fanBridge.lastError
            if (fanBridge.emergencyActive) return fanBridge.statusMessage
            if (!fanBridge.daemonRunning) return "Daemon inactive (monitoring only). Run install-system.sh with sudo to enable active fan control."
            if (!fanBridge.fanControlEnabled) return "thinkpad_acpi fan_control=1 is not enabled yet. Install modprobe config and reload thinkpad_acpi."
            return fanBridge.statusMessage
        }
    }
}
