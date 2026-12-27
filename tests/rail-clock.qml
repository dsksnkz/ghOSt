import QtQuick
import QtTest
import Quickshell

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
            Rail { id: rail; width: 1920; screenName: "test"; previewMode: true }
            function test_clock() {
                wait(150);
                const clock = findChild(rail, "rail-clock-control");
                const label = findChild(rail, "rail-clock-text");
                compare(label.text, "09:21");
                compare(label.font.family, Theme.font);
                compare(label.font.pixelSize, 20);
                compare(label.font.weight, Font.Normal);
                compare(clock.children.filter(child => child.text !== undefined && child.text.length > 0).length, 1);
                // Pressing a top bar element shows no grey box and no shrink.
                mousePress(clock, clock.width / 2, clock.height / 2);
                compare(findChild(clock, "key-hover-feedback").opacity, 0);
                compare(clock.scale, 1);
                compare(clock.color, "#00000000");
                mouseRelease(clock, clock.width / 2, clock.height / 2);
                Desk.close();
                const reveal = findChild(rail, "rail-music-reveal");
                compare(reveal.width, 0);
                compare(reveal.visible, false);
                const directory = Quickshell.env("GHOST_RAIL_CAPTURE_DIR");
                if (directory) {
                    rail.grabToImage(result => saved = result.saveToFile(directory + "/rail.png"));
                    tryCompare(test, "saved", true, 1500);
                }
                rail.fixtureMedia = true;
                tryCompare(reveal, "width", 220, 1500);
                verify(reveal.visible);
                if (directory) {
                    saved = false;
                    rail.grabToImage(result => saved = result.saveToFile(directory + "/rail-media.png"));
                    tryCompare(test, "saved", true, 1500);
                }
                rail.fixtureMedia = false;
                tryCompare(reveal, "width", 0, 1500);
                for (const width of [1920, 1366]) {
                    rail.width = width;
                    wait(30);
                    const state = rail.spacingStatus();
                    compare(state.rightIcons.length, 3);
                    for (const icon of state.rightIcons)
                        compare(icon.height, 16);
                    verify(findChild(rail, "rail-element-volume").visible);
                    verify(findChild(rail, "rail-element-network").visible);
                    verify(findChild(rail, "rail-element-bluetooth").visible);
                    verify(Math.abs(state.clockCenterX - width / 2) < 0.01);
                    Desk.close();
                    mouseClick(clock, clock.width / 2, clock.height / 2);
                    compare(Desk.panel, "calendar");
                    Desk.close();
                }
                // Airplane mode fades the clock and flies the plane left to right into its slot.
                const indicator = findChild(rail, "rail-airplane-indicator");
                const plane = findChild(rail, "rail-airplane-icon");
                verify(indicator !== null && plane !== null);
                const restingX = (indicator.width - plane.width) / 2;
                Desk.airplaneMode = true;
                tryVerify(() => plane.x < restingX - 5, 250);
                tryVerify(() => Math.abs(plane.x - restingX) < 0.5, 2500);
                tryVerify(() => clock.opacity < 0.01, 2500);
                tryVerify(() => indicator.opacity > 0.99, 2500);
                Desk.airplaneMode = false;
                tryVerify(() => clock.opacity > 0.99, 2500);
                tryVerify(() => !indicator.visible, 2500);
                console.info("PASS: center contains only clock, exact centering at two widths and calendar click retained");
            }
        }
    }
}
