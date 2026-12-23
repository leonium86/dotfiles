import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

ColumnLayout {
    id: root

    required property var fanBridge

    readonly property var modeItems: [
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
            parts.push("C" + i + " " + root.tempText(Number(cores[i])))
        }
        return parts.join(" · ")
    }

    function extraSensorsText() {
        const parts = []
        if (fanBridge.pchTempC >= 0) {
            parts.push("PCH " + root.tempText(fanBridge.pchTempC))
        }
        if (fanBridge.acpiTempC >= 0) {
            parts.push("ACPI " + root.tempText(fanBridge.acpiTempC))
        }
        if (fanBridge.wifiTempC >= 0) {
            parts.push("Wi-Fi " + root.tempText(fanBridge.wifiTempC))
        }
        return parts.join(" · ")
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
            text: "Fan & Temperatures"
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
                source: fanBridge.cpuTempC >= 80 ? "temperature-warm-symbolic" : "temperature-normal-symbolic"
            }
            PlasmaComponents3.Label {
                text: "CPU: " + root.tempText(fanBridge.cpuTempC)
                font: Kirigami.Theme.smallFont
            }
        }

        Item { Layout.fillWidth: true }

        PlasmaComponents3.Label {
            text: fanBridge.mode === "auto"
                  ? "Standard EC Auto"
                  : (fanBridge.effectiveCurve ? ("Curve: " + fanBridge.effectiveCurve) : ("Mode: " + fanBridge.mode))
            font: Kirigami.Theme.smallFont
            opacity: 0.78
        }
    }

    PlasmaComponents3.Label {
        Layout.fillWidth: true
        visible: text.length > 0
        text: root.coreSummaryText()
        font: Kirigami.Theme.smallFont
        opacity: 0.75
        elide: Text.ElideRight
    }

    PlasmaComponents3.Label {
        Layout.fillWidth: true
        visible: text.length > 0
        text: root.extraSensorsText()
        font: Kirigami.Theme.smallFont
        opacity: 0.72
        elide: Text.ElideRight
    }

    GridLayout {
        Layout.fillWidth: true
        columns: 2
        columnSpacing: Kirigami.Units.smallSpacing
        rowSpacing: Kirigami.Units.smallSpacing

        Repeater {
            model: root.modeItems
            delegate: PlasmaComponents3.Button {
                required property var modelData
                Layout.fillWidth: true
                enabled: root.controlsEditable || (fanBridge.daemonRunning && modelData.id === "auto" && !fanBridge.busy)
                checkable: true
                checked: fanBridge.mode === modelData.id
                text: modelData.label
                onClicked: {
                    if (fanBridge.mode !== modelData.id) {
                        fanBridge.setMode(modelData.id)
                    }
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
                PlasmaComponents3.ToolTip.text: "Restore standard EC auto control"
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
