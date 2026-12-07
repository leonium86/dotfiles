import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.extras as PlasmaExtras
import org.kde.plasma.plasmoid

PlasmoidItem {
    id: root

    FanBridge {
        id: fanBridgeObj
        activePolling: root.expanded
    }

    onExpandedChanged: {
        if (root.expanded) {
            fanBridgeObj.refresh()
        }
    }

    Plasmoid.status: PlasmaCore.Types.ActiveStatus
    toolTipMainText: "ThinkPad X220 Fan"
    toolTipSubText: {
        const tempStr = fanBridgeObj.cpuTempC >= 0 ? (Math.round(fanBridgeObj.cpuTempC) + "°C") : "--"
        return fanBridgeObj.fanRpm + " RPM · Lv " + fanBridgeObj.fanLevel + " · CPU " + tempStr + " · Mode: " + fanBridgeObj.mode
    }

    compactRepresentation: MouseArea {
        Layout.minimumWidth: Kirigami.Units.iconSizes.small
        Layout.minimumHeight: Kirigami.Units.iconSizes.small
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton
        onClicked: root.expanded = !root.expanded
        onContainsMouseChanged: {
            if (containsMouse) {
                fanBridgeObj.refresh()
            }
        }

        Kirigami.Icon {
            anchors.centerIn: parent
            width: Math.min(parent.width, parent.height)
            height: width
            source: fanBridgeObj.emergencyActive ? "temperature-warm-symbolic" : "speedometer-symbolic"
            active: parent.containsMouse
        }
    }

    fullRepresentation: PlasmaExtras.Representation {
        Layout.minimumWidth: Kirigami.Units.gridUnit * 20
        Layout.preferredWidth: Kirigami.Units.gridUnit * 22

        header: PlasmaExtras.PlasmoidHeading {
            RowLayout {
                anchors.fill: parent
                spacing: Kirigami.Units.smallSpacing

                Kirigami.Icon {
                    Layout.preferredWidth: Kirigami.Units.iconSizes.medium
                    Layout.preferredHeight: Kirigami.Units.iconSizes.medium
                    source: fanBridgeObj.emergencyActive ? "temperature-warm-symbolic" : "speedometer-symbolic"
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    Kirigami.Heading {
                        Layout.fillWidth: true
                        level: 4
                        text: "ThinkPad X220 Fan"
                    }

                    PlasmaComponents3.Label {
                        Layout.fillWidth: true
                        text: "Power profile: " + fanBridgeObj.powerProfile
                        font: Kirigami.Theme.smallFont
                        opacity: 0.75
                    }
                }
            }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Kirigami.Units.smallSpacing

            ThinkPadFanSection {
                Layout.fillWidth: true
                fanBridge: fanBridgeObj
            }
        }
    }
}
