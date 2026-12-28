import QtQuick
import QtTest
import Quickshell

ShellRoot {
    FloatingWindow {
        visible: true
        implicitWidth: 1920
        implicitHeight: 1080
        color: "#000000"
        TestCase {
            id: test
            visible: true
            anchors.fill: parent
            property bool saved: false
            SwitcherScene {
                id: scene
                anchors.fill: parent
                previewMode: true
                fixtureWindows: ({
                    1: [{at: [6, 50], size: [1000, 800], focusHistoryID: 0, source: null},
                        {at: [1012, 50], size: [900, 800], focusHistoryID: 1, source: null}],
                    "special:ai": [{at: [200, 100], size: [860, 620], source: null}]
                })
                property var picks: []
                property int closes: 0
                onChosen: workspace => picks = picks.concat([workspace])
                property var magics: []
                onMagicChosen: special => magics = magics.concat([special])
                onClosed: closes++
            }
            Component.onCompleted: {
                const wallpaper = Quickshell.env("GHOST_SWITCHER_WALLPAPER") || "";
                if (wallpaper)
                    scene.previewWallpaper = "file://" + wallpaper;
            }
            function reopen() {
                scene.open = false;
                wait(250);
                scene.open = true;
                tryCompare(scene, "reveal", 1, 1500);
            }
            function test_switcher() {
                try { check(); }
                catch (error) { console.error("FAIL! switcher: " + error.message + " " + error.stack); throw error; }
            }
            function check() {
                compare(scene.shown, false);
                scene.open = true;
                wait(250);
                verify(scene.shown);
                compare(scene.selected, 1);
                const centre = findChild(scene, "switcher-card-1");
                const next = findChild(scene, "switcher-card-2");
                const previous = findChild(scene, "switcher-card-5");
                tryCompare(scene, "reveal", 1, 1500);
                // Side desktops sit beside the centre one, tilted and smaller.
                fuzzyCompare(centre.scale, 658 / 1920, .001);
                fuzzyCompare(next.scale, 658 / 1920 * .78, .001);
                fuzzyCompare(previous.scale, 658 / 1920 * .78, .001);
                verify(next.scale < centre.scale);
                fuzzyCompare(next.x - centre.x, 520, .01);
                fuzzyCompare(centre.x - previous.x, 520, .01);
                fuzzyCompare(scene.backdropBlur, .85, .001);
                const blur = findChild(scene, "switcher-backdrop-blur");
                verify(blur && blur.blurEnabled);
                fuzzyCompare(blur.blur, .85, .001);
                verify(centre.z > next.z);
                compare(next.y, centre.y);
                compare(findChild(scene, "switcher-card-3").visible, false);
                verify(findChild(scene, "switcher-title").visible);
                compare(findChild(scene, "switcher-magic-heading").text, "Magic Workspaces");
                verify(findChild(scene, "switcher-magic-ai") !== null);
                verify(findChild(scene, "switcher-magic-music") !== null);
                const directory = Quickshell.env("GHOST_SWITCHER_CAPTURE_DIR");
                if (directory) {
                    scene.grabToImage(result => saved = result.saveToFile(directory + "/switcher.png"));
                    tryCompare(test, "saved", true, 2000);
                }
                // The cards themselves must travel, not just the selection.
                keyClick(Qt.Key_Tab);
                compare(scene.selected, 2);
                tryCompare(scene, "position", scene.target, 1500);
                fuzzyCompare(findChild(scene, "switcher-card-2").offset, 0, .001);
                fuzzyCompare(findChild(scene, "switcher-card-2").scale, 658 / 1920, .001);
                keyClick(Qt.Key_Backtab);
                keyClick(Qt.Key_Left);
                compare(scene.selected, 5);
                keyClick(Qt.Key_Right);
                compare(scene.selected, 1);
                wait(250);
                scene.scroll(60);
                compare(scene.selected, 1);
                scene.scroll(60);
                compare(scene.selected, 5);
                scene.scroll(-120);
                compare(scene.selected, 1);
                wait(450);
                keyClick(Qt.Key_Escape);
                compare(scene.closes, 1);
                compare(scene.picks.length, 0);
                reopen();
                keyClick(Qt.Key_Right);
                keyClick(Qt.Key_Return);
                compare(scene.picks.join(), "2");
                tryCompare(scene, "expansion", 1, 1000);
                tryCompare(scene, "closes", 2, 1000);
                compare(scene.shown, false);
                reopen();
                compare(scene.position, scene.target);
                scene.scroll(-120);
                tryCompare(scene, "position", scene.target, 1500);
                scene.scroll(120);
                tryCompare(scene, "position", scene.target, 1500);
                // Letting go of Super never changes desktop; only Enter or a click does.
                keyPress(Qt.Key_Super_L);
                keyRelease(Qt.Key_Super_L);
                keyClick(Qt.Key_Right);
                keyPress(Qt.Key_Super_L);
                keyRelease(Qt.Key_Super_L);
                compare(scene.picks.join(), "2");
                verify(scene.shown);
                keyClick(Qt.Key_Return);
                compare(scene.picks.join(), "2,2");
                tryCompare(scene, "closes", 3, 1000);
                reopen();
                compare(scene.expansion, 0);
                const side = findChild(scene, "switcher-card-5");
                fuzzyCompare(side.scale, 658 / 1920 * .78, .001);
                mouseClick(side, side.width / 2, side.height / 2);
                compare(scene.picks.join(), "2,2,5");
                // Choosing fades the overview away; nothing zooms.
                verify(side.chosen);
                tryVerify(() => scene.expansion > .2, 300);
                verify(side.scale <= 658 / 1920 + .001);
                verify(side.opacity < 1);
                tryCompare(scene, "closes", 4, 1000);
                reopen();
                const music = findChild(scene, "switcher-magic-music");
                mouseClick(music, music.width / 2, music.height / 2);
                compare(scene.magics.join(), "music");
                reopen();
                keyClick(Qt.Key_Down);
                keyClick(Qt.Key_Return);
                compare(scene.magics.join(), "music,ai");
                scene.open = false;
                tryCompare(scene, "shown", false, 1500);
                // Exercise nested window delegates and changing workspace models,
                // not only empty wallpaper cards (the original regression gap).
                Theme.reducedMotion = true;
                for (let attempt = 0; attempt < 30; attempt++) {
                    scene.fixtureRing = attempt % 2 ? [1, 2, 3, 4, 5] : [1, 2, 3, 4, 5, 7];
                    scene.open = true;
                    tryCompare(scene, "shown", true, 1000);
                    compare(scene.windowsFor(1).length, 2);
                    verify(findChild(scene, "switcher-card-1") !== null);
                    scene.open = false;
                    tryCompare(scene, "shown", false, 1000);
                }
                console.info("PASS: blurred switcher, smaller side cards, wrap, keyboard, click, cancel and expansion");
            }
        }
    }
}
