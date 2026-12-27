import QtQuick
import QtTest
import Quickshell

ShellRoot {
    FloatingWindow {
        visible: true
        implicitWidth: 440
        implicitHeight: 360
        color: "#191919"
        TestCase {
            id: test
            anchors.fill: parent
            visible: true
            property int closes: 0
            ClipboardPanel {
                id: panel
                width: parent.width
                height: implicitHeight
                previewMode: false
                fixtureHistory: [
                    { id: "2", preview: "second entry", image: false },
                    { id: "1", preview: "first entry", image: false },
                    { id: "3", preview: "third line\nwith wrap", image: false },
                    { id: "4", preview: "[[ binary data 12 KiB png 640x480 ]]", image: true }
                ]
                fixturePins: [
                    { key: "p1", path: "/tmp/p1", preview: "pinned note", image: false }
                ]
                onCloseRequested: test.closes++
            }
            function test_clipboard() {
                wait(50);
                panel.beginSession();
                wait(220);
                compare(panel.entries.length, 5);
                compare(panel.width, 440);
                verify(panel.rowHeight >= 42);
                verify(panel.footerHeight >= 30);
                const rowText = findChild(panel, "clipboard-row-text");
                verify(rowText !== null);
                compare(rowText.font.pixelSize, 14);
                const searchText = findChild(panel, "clipboard-search-field");
                verify(searchText !== null);
                compare(searchText.font.pixelSize, 14);
                verify(panel.entries[0].pin);
                compare(panel.entries[0].preview, "pinned note");
                compare(panel.currentIndex, 0);
                compare(panel.pins.length, 1);
                compare(panel.height, panel.footerY + panel.footerHeight + panel.bottomPadding);
                compare(panel.listHeight, Math.min(panel.entries.length, panel.maxRows) * panel.rowStride - panel.rowGap);
                verify(panel.footerY > panel.listY + panel.listHeight);

                keyClick(Qt.Key_P);
                compare(panel.pins.length, 0);
                verify(panel.lastAction.indexOf("unpin:") === 0);
                compare(panel.entries.length, 4);

                keyClick(Qt.Key_Down);
                compare(panel.currentIndex, 1);
                keyClick(Qt.Key_Up);
                compare(panel.currentIndex, 0);

                keyClick(Qt.Key_Down);
                keyClick(Qt.Key_P);
                compare(panel.pins.length, 1);
                verify(panel.lastAction.indexOf("pin:") === 0);
                compare(panel.entries.length, 4);

                keyClick(Qt.Key_Right);
                verify(panel.pinsView);
                compare(panel.entries.length, 1);
                verify(panel.entries[0].pin);
                keyClick(Qt.Key_Left);
                verify(!panel.pinsView);
                compare(panel.entries.length, 4);

                keyClick(Qt.Key_Slash);
                verify(panel.searchOpen);
                wait(220);
                compare(panel.listY, panel.topPadding + panel.searchHeight + panel.searchGap);
                panel.query = "image";
                compare(panel.entries.length, 1);
                verify(panel.entries[0].image);
                panel.query = "zzz";
                compare(panel.entries.length, 0);
                compare(panel.currentIndex, -1);
                panel.query = "";
                compare(panel.entries.length, 4);
                keyClick(Qt.Key_Escape);
                wait(30);
                verify(!panel.searchOpen);
                compare(panel.query, "");

                panel.currentIndex = 1;
                verify(!panel.entries[1].pin);
                const before = panel.entries.length;
                keyClick(Qt.Key_Backspace);
                compare(panel.entries.length, before - 1);
                verify(panel.lastAction.indexOf("delete:") === 0);

                panel.currentIndex = 0;
                const closesBefore = test.closes;
                keyClick(Qt.Key_Return);
                verify(panel.lastAction.indexOf("copy:") === 0);
                compare(test.closes, closesBefore + 1);

                panel.beginSession();
                wait(80);
                compare(panel.query, "");
                compare(panel.searchOpen, false);
                compare(panel.pinsView, false);
                compare(panel.currentIndex, 0);
                compare(panel.entries.length, 5);
                keyClick(Qt.Key_Escape);
                compare(test.closes, closesBefore + 2);
                console.info("PASS: clipboard fixture rows, pins, search, delete, copy and Escape");
            }
        }
    }
}
