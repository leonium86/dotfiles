import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3

ColumnLayout {
    id: root

    required property var powerProfiles

    readonly property var profileOrder: ["power-saver", "balanced", "performance"]
    readonly property var availableProfiles: {
        const raw = powerProfiles ? powerProfiles.profiles : []
        if (!raw || raw.length === 0) return []
        return profileOrder.filter(p => raw.indexOf(p) !== -1)
    }
    readonly property int activeIndex: availableProfiles.indexOf(powerProfiles ? powerProfiles.activeProfile : "")

    function labelFor(profile) {
        switch (profile) {
        case "power-saver": return "Power Save"
        case "balanced": return "Balanced"
        case "performance": return "Performance"
        default: return profile
        }
    }

    function iconFor(profile) {
        switch (profile) {
        case "power-saver": return "battery-profile-powersave-symbolic"
        case "balanced": return "battery-profile-balanced-symbolic"
        case "performance": return "battery-profile-performance-symbolic"
        default: return "preferences-system-power"
        }
    }

    spacing: Kirigami.Units.smallSpacing
    visible: Boolean(powerProfiles && powerProfiles.isPowerProfileDaemonInstalled && availableProfiles.length > 0)

    RowLayout {
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing

        Kirigami.Icon {
            Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
            Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
            source: iconFor(powerProfiles.activeProfile)
        }

        PlasmaComponents3.Label {
            Layout.fillWidth: true
            text: "Power Profile"
            font.weight: Font.DemiBold
        }

        PlasmaComponents3.Label {
            text: labelFor(powerProfiles.activeProfile)
            opacity: 0.75
            font: Kirigami.Theme.smallFont
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing

        Repeater {
            model: root.availableProfiles
            delegate: PlasmaComponents3.Button {
                required property string modelData
                Layout.fillWidth: true
                checkable: true
                checked: powerProfiles.activeProfile === modelData
                text: root.labelFor(modelData)
                icon.name: root.iconFor(modelData)
                onClicked: {
                    if (powerProfiles.activeProfile !== modelData) {
                        powerProfiles.setProfile(modelData)
                    }
                }
            }
        }
    }

    Kirigami.InlineMessage {
        Layout.fillWidth: true
        visible: Boolean(powerProfiles.profileError) || Boolean(powerProfiles.inhibitionReason) || Boolean(powerProfiles.degradationReason)
        type: powerProfiles.profileError ? Kirigami.MessageType.Error : Kirigami.MessageType.Information
        text: powerProfiles.profileError
              || powerProfiles.inhibitionReason
              || powerProfiles.degradationReason
              || ""
    }
}
