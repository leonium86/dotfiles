import QtQuick
import org.thinkpad.fancontrol 1.0

Item {
    id: bridge

    property alias activePolling: client.activePolling
    property alias fastIntervalMs: client.fastIntervalMs

    readonly property bool daemonRunning: client.daemonRunning
    readonly property bool fanControlEnabled: client.fanControlEnabled
    readonly property string mode: client.mode
    readonly property string effectiveCurve: client.effectiveCurve
    readonly property string fanStatus: client.fanStatus
    readonly property string fanLevel: client.fanLevel
    readonly property string targetLevel: client.targetLevel
    readonly property string manualLevel: client.manualLevel
    readonly property int fanRpm: client.fanRpm
    readonly property real cpuTempC: client.cpuTempC
    readonly property real packageTempC: client.packageTempC
    readonly property real pchTempC: client.pchTempC
    readonly property real acpiTempC: client.acpiTempC
    readonly property real wifiTempC: client.wifiTempC
    readonly property var coreTempsC: client.coreTempsC
    readonly property bool emergencyActive: client.emergencyActive
    readonly property string statusMessage: client.statusMessage
    readonly property string lastError: client.lastError
    readonly property string commandError: client.commandError
    readonly property bool busy: client.busy

    function refresh() {
        client.refresh()
    }

    function setMode(newMode) {
        client.setMode(newMode)
    }

    function setManualLevel(newLevel) {
        client.setManualLevel(newLevel)
    }

    function restoreAuto() {
        client.restoreAuto()
    }

    FanControlClient {
        id: client
    }
}
