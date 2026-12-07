import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.extras as PlasmaExtras
import org.kde.plasma.private.battery as BatteryPrivate
import org.kde.plasma.workspace.components as WorkspaceComponents

PlasmaExtras.Representation {
    id: popup

    required property var batteryModel
    required property var powerProfiles
    required property var inhibitionControl
    required property var fanBridge

    Layout.minimumWidth: Kirigami.Units.gridUnit * 22
    Layout.minimumHeight: Kirigami.Units.gridUnit * 20
    Layout.preferredWidth: Kirigami.Units.gridUnit * 24

    function formatRemaining(msec) {
        if (!msec || msec <= 0) return ""
        const totalMinutes = Math.round(msec / 60000)
        const hours = Math.floor(totalMinutes / 60)
        const mins = totalMinutes % 60
        if (hours > 0) return hours + "h " + mins + "m remaining"
        return mins + "m remaining"
    }

    function chargeStateLabel(chargeState, pluggedIn) {
        switch (chargeState) {
        case BatteryPrivate.BatteryControlModel.Charging: return "Charging"
        case BatteryPrivate.BatteryControlModel.Discharging: return "Discharging"
        case BatteryPrivate.BatteryControlModel.FullyCharged: return "Fully Charged"
        default: return pluggedIn ? "Plugged In" : "Not Charging"
        }
    }

    header: PlasmaExtras.PlasmoidHeading {
        RowLayout {
            anchors.fill: parent
            spacing: Kirigami.Units.smallSpacing

            WorkspaceComponents.BatteryIcon {
                Layout.preferredWidth: Kirigami.Units.iconSizes.medium
                Layout.preferredHeight: Kirigami.Units.iconSizes.medium
                hasBattery: popup.batteryModel.hasBatteries
                percent: popup.batteryModel.percent
                pluggedIn: popup.batteryModel.pluggedIn
                isSomehowFullyCharged: popup.batteryModel.state === BatteryPrivate.BatteryControlModel.FullyCharged
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                Kirigami.Heading {
                    Layout.fillWidth: true
                    level: 4
                    text: popup.batteryModel.hasBatteries
                          ? ("Battery: " + popup.batteryModel.percent + "% · " + popup.chargeStateLabel(popup.batteryModel.state, popup.batteryModel.pluggedIn))
                          : "Power & ThinkPad Fan"
                }

                PlasmaComponents3.Label {
                    Layout.fillWidth: true
                    visible: text.length > 0
                    text: popup.formatRemaining(popup.batteryModel.smoothedRemainingMsec)
                    font: Kirigami.Theme.smallFont
                    opacity: 0.75
                }
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Kirigami.Units.smallSpacing
        spacing: Kirigami.Units.mediumSpacing

        // Per-battery breakdown (supports X220 primary + slice battery)
        Repeater {
            model: popup.batteryModel
            delegate: RowLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing

                WorkspaceComponents.BatteryIcon {
                    Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                    Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
                    hasBattery: true
                    percent: model.Percent
                    pluggedIn: model.PluggedIn
                    batteryType: model.Type
                    isSomehowFullyCharged: model.ChargeState === BatteryPrivate.BatteryControlModel.FullyCharged
                }

                PlasmaComponents3.Label {
                    Layout.fillWidth: true
                    text: model.PrettyName || "Battery"
                    elide: Text.ElideRight
                }

                PlasmaComponents3.Label {
                    text: model.Percent + "%" + (model.Capacity > 0 ? " (Health " + model.Capacity + "%)" : "")
                    font: Kirigami.Theme.smallFont
                    opacity: 0.8
                }
            }
        }

        Kirigami.Separator {
            Layout.fillWidth: true
            visible: popup.batteryModel.count > 0 && powerProfileSection.visible
        }

        PowerProfileSection {
            id: powerProfileSection
            Layout.fillWidth: true
            powerProfiles: popup.powerProfiles
        }

        Kirigami.Separator {
            Layout.fillWidth: true
        }

        ThinkPadFanSection {
            Layout.fillWidth: true
            fanBridge: popup.fanBridge
        }

        Kirigami.Separator {
            Layout.fillWidth: true
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            PlasmaComponents3.CheckBox {
                Layout.fillWidth: true
                text: "Manually block sleep and screen locking"
                checked: popup.inhibitionControl.isManuallyInhibited
                onToggled: {
                    if (checked) {
                        popup.inhibitionControl.inhibit("Blocked from Power & ThinkPad Fan tray")
                    } else {
                        popup.inhibitionControl.uninhibit()
                    }
                }
            }
        }
    }
}
