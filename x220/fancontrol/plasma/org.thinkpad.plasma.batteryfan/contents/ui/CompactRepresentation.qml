import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.plasma.private.battery as BatteryPrivate
import org.kde.plasma.workspace.components as WorkspaceComponents

MouseArea {
    id: compactRoot

    required property var batteryModel
    required property var powerProfiles
    required property bool showPercentage

    signal activated()
    signal hovered()

    onContainsMouseChanged: {
        if (containsMouse) {
            compactRoot.hovered()
        }
    }

    readonly property string profileIconSuffix: {
        if (!powerProfiles || !powerProfiles.isPowerProfileDaemonInstalled) return ""
        switch (powerProfiles.activeProfile) {
        case "power-saver": return "powersave"
        case "performance": return "performance"
        default: return ""
        }
    }

    Layout.minimumWidth: Kirigami.Units.iconSizes.small
    Layout.minimumHeight: Kirigami.Units.iconSizes.small

    hoverEnabled: true
    acceptedButtons: Qt.LeftButton
    onClicked: compactRoot.activated()

    WorkspaceComponents.BatteryIcon {
        anchors.centerIn: parent
        width: Math.min(parent.width, parent.height)
        height: width
        hasBattery: compactRoot.batteryModel.hasBatteries
        percent: compactRoot.batteryModel.percent
        pluggedIn: compactRoot.batteryModel.pluggedIn
        isSomehowFullyCharged: compactRoot.batteryModel.state === BatteryPrivate.BatteryControlModel.FullyCharged
        powerProfileIconName: compactRoot.profileIconSuffix
        active: compactRoot.containsMouse
    }

    Rectangle {
        visible: compactRoot.showPercentage && compactRoot.batteryModel.hasBatteries
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        width: pctLabel.implicitWidth + 4
        height: pctLabel.implicitHeight
        radius: 2
        color: Kirigami.Theme.backgroundColor
        opacity: 0.9

        PlasmaComponents3.Label {
            id: pctLabel
            anchors.centerIn: parent
            text: compactRoot.batteryModel.percent + "%"
            font.pixelSize: Math.max(8, Math.round(compactRoot.height * 0.28))
        }
    }
}
