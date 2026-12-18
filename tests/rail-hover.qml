import QtQuick
import QtTest
import Quickshell

// Offscreen rail hover: plates fade and spring in, press, stay lit while open.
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
            function plateOf(key, fill) {
                const plate = findChild(key, "rail-hover-plate");
                return fill ? findChild(plate, "rail-hover-plate-fill") : plate;
            }
            function capture(name) {
                if (!directory)
                    return;
                saved = false;
                rail.grabToImage(result => saved = result.saveToFile(directory + "/" + name + ".png"));
                tryCompare(test, "saved", true, 2000);
            }
            function test_hover() {
                try {
                    check();
                } catch (error) {
                    console.error("FAIL! hover: " + error.message + " " + error.stack);
                    throw error;
                }
            }
            function check() {
                wait(200);
                const network = findChild(rail, "rail-element-network");
                const volume = findChild(rail, "rail-element-volume");
                const power = findChild(rail, "rail-element-power");
                const plate = plateOf(network);
                const fill = plateOf(network, true);
                const wifiDot = findChild(network, "rail-network-dot");
                // At rest nothing is drawn and the glyph sits at its normal size.
                compare(plate.lit, false);
                compare(fill.opacity, 0);
                compare(wifiDot.scale, 1);
                compare(wifiDot.color, "#d9d9d9");

                // Hovering fades the plate in; the lit disc swells to the key and brightens.
                mouseMove(network, network.width / 2, network.height / 2);
                tryCompare(plate, "lit", true);
                tryCompare(fill, "opacity", .11, 600);
                wait(320);
                verify(fill.scale > .99);
                // The disc has no plate room at 26px, so it swells to the key instead.
                verify(Math.abs(wifiDot.scale - 1.13) < .005);
                compare(wifiDot.color, "#ffffff");
                capture("rail-hover-network");

                // A press deepens and squeezes the plate, then springs back on release.
                mousePress(network, network.width / 2, network.height / 2);
                tryCompare(plate, "squeeze", 1, 300);
                tryCompare(fill, "opacity", .17, 400);
                verify(fill.scale < .96);
                verify(Math.abs(wifiDot.scale - 1) < .005);
                capture("rail-hover-pressed");
                mouseRelease(network, network.width / 2, network.height / 2);
                tryCompare(fill, "opacity", .11, 600);
                // Letting go opened its panel, and the open item stays lit without the pointer.
                tryCompare(Desk, "panel", "network");
                compare(plate.active, true);
                mouseMove(volume, volume.width / 2, volume.height / 2);
                tryCompare(plateOf(volume), "lit", true);
                wait(400);
                compare(plate.lit, true);
                verify(fill.opacity > .09);
                capture("rail-hover-open");
                Desk.close();
                tryVerify(() => !plate.lit, 900);
                tryVerify(() => fill.opacity < .01, 900);

                // Moving to a neighbour hands the plate over.
                tryCompare(plateOf(volume), "lit", true);
                tryCompare(plateOf(volume, true), "opacity", .11, 600);
                capture("rail-hover-volume");

                // Leaving the cluster clears it entirely.
                mouseMove(power, power.width / 2, power.height / 2);
                tryCompare(plateOf(power), "lit", true);
                tryVerify(() => !plateOf(volume).lit, 600);
                mouseMove(rail, 5, rail.height - 4);
                tryVerify(() => !plateOf(power).lit, 600);
                tryVerify(() => plateOf(power, true).opacity < .01, 900);
                // An externally opened panel lights its key with the pointer elsewhere.
                Desk.panel = "bluetooth";
                Desk.panelScreen = "test";
                tryCompare(plateOf(findChild(rail, "rail-element-bluetooth")), "lit", true);
                Desk.panel = "";
                Desk.panelScreen = "";
                console.info("PASS: hover plates fade, lift, press and hold open panels");
            }
        }
    }
}
