import QtQuick
import QtTest
import Quickshell

// Offscreen rail hover: layered plates, battery pill and power in the right tray.
ShellRoot {
    FloatingWindow {
        visible: true
        implicitWidth: 1920
        implicitHeight: 52
        TestCase {
            id: test
            visible: true
            anchors.fill: parent
            property bool saved: false
            readonly property string directory: Quickshell.env("GHOST_RAIL_HOVER_DIR") || ""
            Rail {
                id: rail
                width: 1920
                screenName: "test"
                previewMode: true
            }
            function plateOf(key) {
                return findChild(key, "rail-hover-plate");
            }
            function capture(name) {
                if (!directory)
                    return;
                saved = false;
                rail.grabToImage(result => saved = result.saveToFile(directory + "/" + name + ".png"));
                tryCompare(test, "saved", true, 2000);
            }
            function test_hover() {
                try { check(); }
                catch (error) {
                    console.error("FAIL! hover: " + error.message + " " + error.stack);
                    throw error;
                }
            }
            function check() {
                wait(200);
                const tray = findChild(rail, "rail-right-tray");
                const network = findChild(rail, "rail-element-network");
                const bluetooth = findChild(rail, "rail-element-bluetooth");
                const volume = findChild(rail, "rail-element-volume");
                const battery = findChild(rail, "rail-element-battery");
                const power = findChild(rail, "rail-element-power");
                const networkHover = plateOf(network);
                const bluetoothHover = plateOf(bluetooth);
                const volumeHover = plateOf(volume);
                const batteryHover = plateOf(battery);
                const powerHover = plateOf(power);
                const volumeFill = findChild(volumeHover, "rail-hover-plate-fill");
                const networkPlate = findChild(network, "rail-network-plate");
                const bluetoothPlate = findChild(bluetooth, "rail-bluetooth-plate");
                const batteryPill = findChild(battery, "rail-battery-pill");
                verify(tray !== null && tray.visible);
                compare(tray.color, "#2f2f2f");
                compare(tray.border.color, "#454545");
                // Light plates carry Wi-Fi and Bluetooth; the pill carries the percentage.
                verify(networkPlate !== null && bluetoothPlate !== null && batteryPill !== null);
                compare(networkPlate.color, "#c8c8c8");
                compare(bluetoothPlate.color, "#c8c8c8");
                compare(batteryPill.color, "#303030");
                compare(networkPlate.width, 22);
                compare(networkPlate.height, 22);
                compare(batteryPill.width, 46);
                compare(batteryPill.height, 22);
                compare(networkHover.lit, false);
                compare(findChild(networkHover, "rail-hover-plate-fill").visible, false);
                verify(Math.abs(networkPlate.scale - 1) < .001);
                compare(volumeFill.opacity, 0);
                capture("rail-hover-rest");

                // Hovering a light plate brightens it and lifts it out of the tray.
                mouseMove(network, network.width / 2, network.height / 2);
                tryCompare(networkHover, "lit", true);
                tryCompare(networkPlate, "color", "#ffffff", 600);
                wait(300);
                verify(networkPlate.scale > 1.04);
                capture("rail-hover-network");

                // A press squeezes the plate back down, then relaxes on release.
                mousePress(network, network.width / 2, network.height / 2);
                tryCompare(networkHover, "squeeze", 1, 300);
                verify(networkPlate.scale < 1.01);
                capture("rail-hover-pressed");
                mouseRelease(network, network.width / 2, network.height / 2);
                tryCompare(Desk, "panel", "network");
                compare(networkHover.active, true);
                tryVerify(() => networkPlate.scale > 1.04, 600);

                // The volume key uses the flat plate inside the tray, and the open
                // Wi-Fi key stays lit without the pointer.
                mouseMove(volume, volume.width / 2, volume.height / 2);
                tryCompare(volumeHover, "lit", true);
                tryCompare(volumeFill, "opacity", .11, 600);
                compare(networkHover.lit, true);
                tryCompare(networkPlate, "color", "#ffffff", 600);
                wait(280);
                verify(volumeFill.scale > .99);
                capture("rail-hover-volume");
                capture("rail-hover-open");
                Desk.close();
                tryVerify(() => !volumeHover.active, 900);
                tryVerify(() => !networkHover.lit, 900);
                tryCompare(networkPlate, "color", "#c8c8c8", 600);
                // The pointer is still on volume, so its hover plate stays lit.
                verify(volumeHover.lit);
                verify(volumeFill.opacity > .09);

                // The battery pill lifts one grey step while hovered.
                mouseMove(battery, battery.width / 2, battery.height / 2);
                tryCompare(batteryHover, "lit", true);
                tryCompare(batteryPill, "color", "#3d3d3d", 600);
                tryVerify(() => !volumeHover.lit, 600);
                tryVerify(() => volumeFill.opacity < .01, 900);
                capture("rail-hover-battery");

                // Moving to power hands the hover over and leaving clears it.
                mouseMove(power, power.width / 2, power.height / 2);
                tryCompare(powerHover, "lit", true);
                tryVerify(() => !batteryHover.lit, 600);
                mouseMove(rail, 5, rail.height - 4);
                tryVerify(() => !powerHover.lit, 600);

                // An externally opened panel lights its key with the pointer elsewhere.
                Desk.panel = "bluetooth";
                Desk.panelScreen = "test";
                tryCompare(bluetoothHover, "lit", true);
                tryCompare(bluetoothPlate, "color", "#ffffff", 600);
                Desk.panel = "";
                Desk.panelScreen = "";
                console.info("PASS: right tray plates, pill and hover states paint and settle");
            }
        }
    }
}
