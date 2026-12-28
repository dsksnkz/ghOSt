import QtQuick
import QtTest
import Quickshell

// Offscreen Wi-Fi menu: connected row ink/disc and the connecting spinner.
ShellRoot {
    FloatingWindow {
        visible: true
        implicitWidth: 430
        implicitHeight: 590
        color: "#151515"
        TestCase {
            id: test
            visible: true
            anchors.fill: parent
            property bool saved: false
            NetworkMenu {
                id: menu
                anchors.fill: parent
                previewMode: true
                previewWifiEnabled: true
                speed: ({down: 48.2, up: 11.6})
                networks: [
                    {name: "Studio", connected: true, rate: 866, dbm: -42},
                    {name: "Studio 5G", connected: false, known: true, rate: 1200, dbm: -51},
                    {name: "Corner Cafe", connected: false, known: false, secured: true, rate: 144, dbm: -63}
                ]
            }
            function capture(name) {
                const directory = Quickshell.env("GHOST_NETWORK_CAPTURE_DIR") || "";
                if (!directory)
                    return;
                saved = false;
                menu.grabToImage(result => saved = result.saveToFile(directory + "/" + name + ".png"));
                tryCompare(test, "saved", true, 2000);
            }
            function test_network_rows() {
                try { check(); }
                catch (error) { console.error("FAIL! network rows: " + error.message + " " + error.stack); throw error; }
            }
            function check() {
                const active = findChild(menu, "network-row-Studio");
                const idle = findChild(menu, "network-row-Corner Cafe");
                verify(active !== null && idle !== null);
                const disc = findChild(active, "network-row-disc");
                const activeIcon = findChild(active, "network-row-icon");
                const idleIcon = findChild(idle, "network-row-icon");
                verify(disc.visible);
                compare(disc.color, "#ffffff");
                verify(activeIcon.black);
                verify(!idleIcon.black);
                verify(!findChild(idle, "network-row-disc").visible);
                capture("wifi-connected");

                // Opening a known network enters a visible connecting state.
                const pending = findChild(menu, "network-row-Studio 5G");
                menu.open(menu.networks[1]);
                compare(menu.connectingName, "Studio 5G");
                tryVerify(() => findChild(pending, "network-connecting-status").visible, 300);
                const spinner = findChild(pending, "network-connecting-spinner");
                compare(findChild(pending, "network-connecting-label").text, "Connecting…");
                verify(spinner.visible);
                const before = spinner.rotation;
                wait(160);
                verify(Math.abs(spinner.rotation - before) > 1);
                verify(findChild(active, "network-row-disc").visible);
                verify(findChild(active, "network-row-icon").black);
                capture("wifi-connecting");
                menu.finishConnecting();
                compare(menu.connectingName, "");
                tryVerify(() => !findChild(pending, "network-connecting-status").visible, 300);
                console.info("PASS: connected Wi-Fi row is black on a white disc and connecting animates");
            }
        }
    }
}
