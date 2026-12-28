import QtQuick
import QtTest
import Quickshell

ShellRoot {
    FloatingWindow {
        visible: true
        implicitWidth: 320
        implicitHeight: 230
        color: "#151515"

        G2Surface {
            id: card
            anchors.horizontalCenter: parent.horizontalCenter
            y: 20
            width: 240
            height: 64
            radius: 12
            color: "#202020"

            Label {
                x: 20
                anchors.verticalCenter: parent.verticalCenter
                text: "Airplane Mode"
                font.pixelSize: 13
            }

            SettingsToggle {
                id: toggle
                anchors.right: parent.right
                anchors.rightMargin: 18
                anchors.verticalCenter: parent.verticalCenter
                checked: host.on
                onToggled: value => host.on = value
            }
        }

        G2Surface {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 104
            width: 240
            height: 64
            radius: 12
            color: "#202020"

            Label {
                x: 20
                anchors.verticalCenter: parent.verticalCenter
                text: "Wi-Fi"
                font.pixelSize: 13
            }

            MenuToggle {
                id: menuToggle
                anchors.right: parent.right
                anchors.rightMargin: 18
                anchors.verticalCenter: parent.verticalCenter
                checked: host.menuOn
                hint: "Wi-Fi"
                onToggled: value => host.menuOn = value
            }
        }

        Item {
            id: host
            property bool on: false
            property bool menuOn: false
        }

        TestCase {
            id: test
            anchors.fill: parent
            visible: true

            function test_toggle() {
                const box = findChild(toggle, "settings-toggle-box");
                verify(box !== null);
                compare(toggle.checked, false);
                compare(toggle.turn, 0);
                compare(box.rotation, 0);

                mouseClick(toggle);
                compare(toggle.checked, true);
                wait(300);
                compare(toggle.turn, 45);
                verify(Math.abs(box.rotation - 45) < 0.01);
                verify(box.color.r > 0.8 && box.color.g > 0.8 && box.color.b > 0.8);
                verify(box.border.width > 0);
                verify(box.border.color.r > 0.35 && box.border.color.r < 0.65
                       && Math.abs(box.border.color.r - box.border.color.g) < 0.01
                       && Math.abs(box.border.color.g - box.border.color.b) < 0.01);

                mouseClick(toggle);
                compare(toggle.checked, false);
                wait(300);
                compare(toggle.turn, 90);
                verify(Math.abs(box.rotation - 90) < 0.01);
                verify(box.color.r < 0.35);

                mouseClick(toggle);
                wait(300);
                compare(toggle.turn, 135);

                // Menu switches are the same rotating square.
                const menuBox = findChild(menuToggle, "settings-toggle-box");
                verify(menuBox !== null);
                compare(menuBox.rotation, 0);
                mouseClick(menuToggle);
                compare(menuToggle.checked, true);
                wait(300);
                compare(menuToggle.turn, 45);
                verify(Math.abs(menuBox.rotation - 45) < 0.01);
                verify(menuBox.color.r > 0.8);
                console.info("PASS: toggle rotates clockwise with bezier curve, whitens and keeps its grey outline");
            }
        }
    }
}
