import QtQuick
import Quickshell

// Small interactive preview of the new rotating square toggle.
ShellRoot {
    FloatingWindow {
        id: preview
        visible: true
        implicitWidth: 292
        implicitHeight: 104
        color: "#101010"

        G2Surface {
            anchors.fill: parent
            anchors.margins: 8
            radius: 14
            smoothing: 0.6
            color: "#202020"
            border.width: 1
            border.color: "#343434"

            SvgIcon {
                x: 18
                anchors.verticalCenter: parent.verticalCenter
                width: 22
                height: 22
                name: "network"
            }

            Label {
                x: 54
                anchors.verticalCenter: parent.verticalCenter
                text: "Airplane Mode"
                font.pixelSize: 13
            }

            SettingsToggle {
                id: demo
                anchors.right: parent.right
                anchors.rightMargin: 20
                anchors.verticalCenter: parent.verticalCenter
                checked: preview.on
                onToggled: value => preview.on = value
            }
        }

        property bool on: false
    }
}
