import QtQuick
import QtTest
import Quickshell
import "PanelMotion.js" as Motion

ShellRoot {
    FloatingWindow {
        visible: true
        implicitWidth: 560
        implicitHeight: 430
        color: "#101010"
        TestCase {
            id: test
            anchors.fill: parent
            visible: true
            property bool saved: false
            QtObject {
                id: popup
                property string page: "launcher"
                property real reveal: 0
                property bool opened: true
            }
            PanelContent {
                id: panel
                popup: popup
                previewMode: true
                width: 560
                height: implicitHeight
                // Window top plus the lead under the rail; content slides inside it.
                y: Motion.topMargin(popup.page, popup.reveal, implicitHeight) + Motion.windowLead(popup.page)
            }
            function test_motion() {
                try { checkMotion(); }
                catch (error) { console.error("FAIL! motion: " + error + " " + error.stack); throw error; }
            }
            function checkMotion() {
                compare(Motion.duration("launcher", false, 220), 150);
                compare(Motion.duration("launcher", true, 220), 0);
                // The launcher surface never resizes while results animate:
                // its window stays at the full expanded height and the visible
                // content (and input mask) grows inside it.
                compare(Motion.windowHeight("launcher", 76), 304);
                compare(Motion.windowHeight("launcher", 304), 304);
                compare(Motion.windowHeight("audio", 136), 136);
                compare(Motion.duration("audio", false, 220), 220);
                wait(100);
                compare(panel.height, 76);
                compare(Motion.topMargin("launcher", 0, 76), 0);
                compare(Motion.topMargin("clipboard", 0, 76), 0);
                compare(Motion.windowLead("launcher"), 0);
                compare(Motion.windowLead("clipboard"), 0);
                compare(Motion.duration("clipboard", false, 220), 150);
                compare(Motion.duration("clipboard", true, 220), 0);
                compare(Motion.slideOffset("clipboard", .4, 620), 0);
                panel.launcherAction("query", "> echo ghOSt");
                wait(250);
                const height = panel.height;
                compare(height, 136);
                // Spotlight: the layered window stays centered on the bar and
                // fades in place; results only extend the surface downward.
                panel.launcherAction("query", "");
                popup.reveal = 0;
                wait(250);
                compare(panel.height, 76);
                for (const amount of [0, .25, .6, 1]) {
                    popup.reveal = amount;
                    wait(30);
                    compare(panel.opacity, amount);
                    compare(panel.transform[0].y, 0);
                    const start = panel.mapToItem(test, 0, 0);
                    const end = panel.mapToItem(test, panel.width, panel.height);
                    compare(end.x - start.x, 560);
                    compare(end.y - start.y, 76);
                    compare(start.y, 0);
                    const directory = Quickshell.env("GHOST_MOTION_CAPTURE_DIR");
                    if (directory && amount > 0) {
                        saved = false;
                        test.grabToImage(result => saved = result.saveToFile(directory + "/fade-" + amount + ".png"));
                        tryCompare(test, "saved", true, 2000);
                    }
                }
                panel.launcherAction("query", "> echo ghOSt");
                popup.reveal = 1;
                compare(panel.opacity, 1);
                wait(250);
                compare(panel.height, 136);
                compare(panel.mapToItem(test, 0, 0).y, 0);
                compare(Motion.topMargin("launcher", .3, 136), 0);
                popup.page = "none";
                popup.reveal = .5;
                // Other popups slide and fade; nothing scales.
                compare(panel.transform[0].y, -4);
                compare(panel.opacity, .5);
                compare(Motion.topMargin("calendar", .5, height), 68);
                compare(Motion.topMargin("audio", .5, height), 54);
                // Media: the window stays still; only content slides, by fractional offsets.
                for (const amount of [0, .37, 1])
                    compare(Motion.topMargin("media", amount, 262), 0);
                compare(Motion.windowLead("media"), 54);
                compare(Motion.windowLead("audio"), 0);
                compare(Motion.slideOffset("media", 0, 262), -316);
                compare(Motion.slideOffset("media", 1, 262), 0);
                fuzzyCompare(Motion.slideOffset("media", .37, 262), -199.08, .001);
                compare(Motion.slideOffset("audio", .37, 262), 0);
                popup.page = "media";
                popup.reveal = .37;
                wait(30);
                compare(panel.opacity, 1);
                compare(panel.transform[0].y, Motion.slideOffset("media", .37, panel.height));
                popup.reveal = 1;
                compare(panel.transform[0].y, 0);
                for (const amount of [0, .5, 1])
                    compare(Motion.topMargin("launcher", amount, height), 0);
                compare(Motion.windowLead("launcher"), 0);
                console.info("PASS: launcher fades in place and expands downward from the bar; media slide and other popup motion retained");
            }
        }
    }
}
