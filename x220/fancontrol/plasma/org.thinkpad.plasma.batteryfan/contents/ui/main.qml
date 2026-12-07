import QtQuick
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.plasma.private.battery as BatteryPrivate
import org.kde.plasma.private.batterymonitor as BatteryMonitorPrivate

PlasmoidItem {
    id: root

    BatteryPrivate.BatteryControlModel {
        id: batteryModelObj
    }

    BatteryMonitorPrivate.PowerProfilesControl {
        id: powerProfilesObj
    }

    BatteryMonitorPrivate.InhibitionControl {
        id: inhibitionControlObj
    }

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
    toolTipMainText: batteryModelObj.hasBatteries
                     ? ("Battery " + batteryModelObj.percent + "%" + (batteryModelObj.pluggedIn ? " (Charging)" : ""))
                     : "Power & ThinkPad Fan"
    toolTipSubText: {
        const parts = []
        if (powerProfilesObj.isPowerProfileDaemonInstalled && powerProfilesObj.activeProfile) {
            parts.push("Profile: " + powerProfilesObj.activeProfile)
        }
        if (Plasmoid.configuration.showFanInfoInTooltip) {
            const tempStr = fanBridgeObj.cpuTempC >= 0 ? (Math.round(fanBridgeObj.cpuTempC) + "°C") : "--"
            parts.push("Fan: " + fanBridgeObj.fanRpm + " RPM (Lv " + fanBridgeObj.fanLevel + ", " + tempStr + ")")
        }
        return parts.join(" · ")
    }

    compactRepresentation: CompactRepresentation {
        batteryModel: batteryModelObj
        powerProfiles: powerProfilesObj
        showPercentage: Plasmoid.configuration.showPercentage
        onActivated: root.expanded = !root.expanded
        onHovered: fanBridgeObj.refresh()
    }

    fullRepresentation: PopupDialog {
        batteryModel: batteryModelObj
        powerProfiles: powerProfilesObj
        inhibitionControl: inhibitionControlObj
        fanBridge: fanBridgeObj
    }
}
