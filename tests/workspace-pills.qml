import QtQuick
import QtTest
import Quickshell

// Offscreen check of both rail desktop styles; fixture only, no dispatch.
ShellRoot {
    FloatingWindow {
        visible: true
        implicitWidth: 320
        implicitHeight: 80
        color: "#191919"
        TestCase {
            id: test
            visible: true
            anchors.fill: parent
            property bool saved: false
            readonly property string directory: Quickshell.env("GHOST_PILLS_CAPTURE_DIR") || ""
            Workspaces {
                id: wheel
                x: 10
                y: 10
                fixtureWorkspace: 3
                fixtureWindows: []
            }
            function style(name) {
                Settings.state = {
                    preferences: {
                        workspaceStyle: name,
                        reducedMotion: false,
                        widgets: {}
                    }
                };
                wait(80);
            }
            function capture(name) {
                if (!directory)
                    return;
                saved = false;
                wheel.grabToImage(result => saved = result.saveToFile(directory + "/" + name + ".png"));
                tryCompare(test, "saved", true, 2000);
            }
            function test_pills() {
                try {
                    check();
                } catch (error) {
                    console.error("FAIL! pills: " + error.message + " " + error.stack);
                    throw error;
                }
            }
            function check() {
                const canvas = findChild(wheel, "workspace-pills");
                const digits = findChild(wheel, "workspace-digits");
                style("numbers");
                compare(canvas.visible, false);
                compare(digits.visible, true);
                capture("numbers-rest");
                style("pills");
                compare(canvas.visible, true);
                compare(digits.visible, false);
                wait(300);
                // Settled on desktop 3: the third of five dots, centred on the slot.
                compare(wheel.position, 2);
                compare(wheel.pillAt(49.5), 2);
                compare(wheel.pillAt(9.5), 0);
                compare(wheel.pillAt(-20), -1);
                compare(wheel.pillCentreY, 14.5);
                capture("pills-rest");
                // Halfway to the next dot the drop stretches; nothing shows at rest.
                wheel.fixturePose(2.5);
                wait(120);
                capture("pills-mid");
                wheel.fixturePose(3);
                // A click selects the desktop under the nearest dot instead of stepping,
                // and travels straight down the row rather than through the wrap.
                mouseClick(wheel, 9.5, 14.5);
                tryCompare(wheel, "fixtureWorkspace", 1);
                compare(wheel.travel, -1);
                tryCompare(wheel, "position", 0, 3000);
                compare(wheel.pillAt(9.5), 0);
                // Landing flattens the drop for a moment.
                verify(wheel.settle > 0);
                // A click to the far end crosses the row in one run.
                mouseClick(wheel, 89.5, 14.5);
                tryCompare(wheel, "fixtureWorkspace", 5);
                compare(wheel.travel, 1);
                tryCompare(wheel, "position", 4, 3000);
                // Scrolling off the last dot steps through the ring and crosses over.
                wheel.scroll(-120);
                tryCompare(wheel, "fixtureWorkspace", 1);
                compare(wheel.travel, 1);
                tryCompare(wheel, "position", 0, 3000);
                // Past desktop 5 the five-dot window slides: 1 is hidden and 2–6 remain.
                wheel.fixtureWorkspace = 6;
                wait(80);
                verify(wheel.windowEnd > 5 && wheel.windowEnd < 6);
                tryCompare(wheel, "windowEnd", 6, 3000);
                compare(wheel.position, 4);
                compare(wheel.workspaceRing.join(","), "2,3,4,5,6");
                compare(wheel.pillAt(9.5), 0);
                compare(wheel.pillAt(89.5), 4);
                // Returning to 5 slides the window back the other way.
                wheel.fixtureWorkspace = 5;
                wait(80);
                verify(wheel.windowEnd > 5 && wheel.windowEnd < 6);
                tryCompare(wheel, "windowEnd", 5, 3000);
                compare(wheel.workspaceRing.join(","), "1,2,3,4,5");
                style("numbers");
                compare(canvas.visible, false);
                compare(digits.visible, true);
                console.info("PASS: pills style shows dots, maps clicks to desks and returns to numbers");
            }
        }
    }
}
