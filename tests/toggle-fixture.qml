import QtQuick
import QtTest
import Quickshell

ShellRoot {
    FloatingWindow {
        visible: true
        implicitWidth: 320
        implicitHeight: 160
        color: "#151515"

        G2Surface {
            id: card
            anchors.centerIn: parent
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

        Item {
            id: host
            property bool on: false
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

                mouseClick(toggle);
                compare(toggle.checked, false);
                wait(300);
                compare(toggle.turn, 90);
                verify(Math.abs(box.rotation - 90) < 0.01);
                verify(box.color.r < 0.35);

                mouseClick(toggle);
                wait(300);
                compare(toggle.turn, 135);
                console.info("PASS: toggle rotates clockwise with bezier curve and whitens");
            }
        }
    }
}
