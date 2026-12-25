import QtQuick
import QtTest
import Quickshell

// Offscreen screenshot preview: transient rail thumbnail, hover swell and expiry.
ShellRoot {
    FloatingWindow {
        visible: true
        implicitWidth: 1920
        implicitHeight: 52
        color: "#191919"
        TestCase {
            id: test
            anchors.fill: parent
            visible: true
            property bool saved: false
            readonly property string directory: Quickshell.env("GHOST_SCREENSHOT_DIR") || ""
            readonly property string imagePath: Quickshell.env("GHOST_SCREENSHOT_TEST_IMAGE") || ""

            Rail {
                id: rail
                width: 1920
                screenName: "test"
                previewMode: true
            }
            ScreenshotPreview {
                id: standalone
                x: 20
                y: 14
                width: 40
                height: 24
            }
            function railPreview() {
                return findChild(rail, "rail-screenshot-preview");
            }
            function capture(name) {
                if (!directory)
                    return;
                saved = false;
                rail.grabToImage(result => saved = result.saveToFile(directory + "/" + name + ".png"));
                tryCompare(test, "saved", true, 2000);
            }
            function test_preview() {
                try {
                    check();
                } catch (error) {
                    console.error("FAIL! screenshot preview: " + error.message + " " + error.stack);
                    throw error;
                }
            }
            function check() {
                compare(imagePath.length > 0, true);
                Desk.dismissScreenshot();
                Desk.screenshotTimeout = 10000;
                wait(100);

                // Standalone component: fade/settle in, swell on hover, click emits.
                compare(standalone.shown, false);
                compare(standalone.visible, false);
                let opened = 0;
                standalone.openRequested.connect(() => opened++);
                standalone.path = imagePath;
                tryCompare(standalone, "opacity", 1, 600);
                compare(standalone.displayPath, imagePath);
                wait(260);
                verify(Math.abs(standalone.scale - 1) < .02);
                mouseMove(standalone, standalone.width / 2, standalone.height / 2);
                tryCompare(standalone, "hovered", true, 300);
                wait(260);
                verify(standalone.scale > 1.08);
                mouseClick(standalone, standalone.width / 2, standalone.height / 2);
                compare(opened, 1);
                mouseMove(rail, 4, rail.height - 4);
                standalone.path = "";
                wait(50);
                tryCompare(standalone, "opacity", 0, 800);
                compare(standalone.visible, false);

                // Rail integration: only the capture's monitor shows it.
                Desk.showScreenshot(imagePath, "test");
                const preview = railPreview();
                tryCompare(preview, "opacity", 1, 600);
                compare(preview.path, imagePath);
                compare(preview.visible, true);
                compare(preview.width, 40);
                wait(260);
                const origin = preview.mapToItem(rail, 0, 0);
                fuzzyCompare(origin.x, 1639, .01);
                fuzzyCompare(origin.y, 3.5, .01);
                capture("screenshot-preview-rest");

                mouseMove(preview, preview.width / 2, preview.height / 2);
                tryCompare(preview, "hovered", true, 300);
                wait(260);
                verify(preview.scale > 1.08);
                capture("screenshot-preview-hover");
                mouseMove(rail, 4, rail.height - 4);

                Desk.showScreenshot(imagePath, "other");
                tryCompare(preview, "opacity", 0, 700);
                compare(Desk.screenshotPath, imagePath);

                // The preview clears itself ten seconds after the latest capture.
                Desk.screenshotTimeout = 450;
                Desk.showScreenshot(imagePath, "test");
                tryCompare(preview, "opacity", 1, 600);
                tryCompare(Desk, "screenshotPath", "", 1500);
                compare(Desk.screenshotScreen, "");
                tryVerify(() => preview.opacity < .02, 1000);
                compare(preview.visible, false);
                console.info("PASS: screenshot preview appears for its screen, animates and expires");
            }
        }
    }
}
