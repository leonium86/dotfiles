import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import org.kde.plasma.components as PlasmaComponents3

KCM.SimpleKCM {
    property alias cfg_showPercentage: showPercentageCheck.checked
    property bool cfg_showPercentageDefault: false
    property alias cfg_showFanInfoInTooltip: showFanTooltipCheck.checked
    property bool cfg_showFanInfoInTooltipDefault: true

    Kirigami.FormLayout {
        PlasmaComponents3.CheckBox {
            id: showPercentageCheck
            Kirigami.FormData.label: "Battery icon:"
            text: "Show percentage badge"
        }

        PlasmaComponents3.CheckBox {
            id: showFanTooltipCheck
            Kirigami.FormData.label: "Tray tooltip:"
            text: "Show fan RPM and CPU temperature"
        }
    }
}
