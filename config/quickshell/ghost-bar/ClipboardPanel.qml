import QtQuick
import QtQuick.Controls as Controls
import QtCore
import Quickshell
import Quickshell.Io
import "ClipboardModel.js" as Model

Item {
    id: root

    property bool previewMode: false
    readonly property bool fixtureMode: Quickshell.env("GHOST_CLIPBOARD_FIXTURE") === "1"
    readonly property string stateDir: Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state"
    readonly property string pinDir: stateDir + "/ghost/clipboard-pins"

    // Geometry: a smaller window with full-size type and a tight footer strip.
    implicitWidth: 440
    readonly property int rowHeight: 42
    readonly property int rowGap: 4
    readonly property int rowStride: rowHeight + rowGap
    readonly property int maxRows: 5
    readonly property int emptyHeight: 80
    readonly property int topPadding: 10
    readonly property int bottomPadding: 8
    readonly property int searchHeight: 38
    readonly property int searchGap: 8
    readonly property int footerGap: 6
    readonly property int footerHeight: 30
    readonly property int motionDuration: 180

    property var pins: []
    property var history: []
    property var fixtureHistory: [
        { id: "41", preview: "https://github.com/dsksnkz/ghOSt", image: false },
        { id: "40", preview: "Add ghost command to fish, it's only in bash now.", image: false },
        { id: "39", preview: "[[ binary data 244 KiB png 701x718 ]]", image: true },
        { id: "38", preview: "git commit -m \"Polish Spotlight launcher and clipboard manager\"", image: false },
        { id: "37", preview: "The quick brown fox jumps over the lazy dog.", image: false },
        { id: "36", preview: "https://fonts.google.com/icons", image: false },
        { id: "35", preview: "sudo pacman -Syu", image: false }
    ]
    property var fixturePins: [
        { key: "ghost-pin", path: "/tmp/ghost-pin", preview: "Add ghost command to fish, it's only in bash now.", image: false }
    ]
    property string query: ""
    property bool pinsView: false
    property bool searchOpen: false
    property int currentIndex: 0
    property string lastAction: ""
    property string error: ""
    property bool loaded: false

    readonly property var entries: Model.visible(pins, history, pinsView, query)
    readonly property int listHeight: entries.length ? Math.min(entries.length, maxRows) * rowStride - rowGap : emptyHeight
    readonly property int listY: searchOpen ? topPadding + searchHeight + searchGap : topPadding
    readonly property int footerY: listY + listHeight + footerGap
    implicitHeight: footerY + footerHeight + bottomPadding
    Behavior on implicitHeight {
        NumberAnimation {
            duration: Theme.reducedMotion ? 0 : 150
            easing.type: Easing.OutCubic
        }
    }

    signal closeRequested

    Settings {
        id: store
        location: "file://" + root.stateDir + "/ghost/clipboard.ini"
        property string pins: "[]"
    }

    Component.onCompleted: {
        if (fixtureMode)
            loadFixture();
        else {
            reloadPins();
            refresh();
        }
    }

    function loadFixture() {
        history = fixtureHistory.map(entry => ({
            id: String(entry.id),
            preview: entry.preview,
            image: !!entry.image,
            pin: false
        }));
        pins = fixturePins.map(pin => ({
            key: String(pin.key),
            path: String(pin.path || ("fixture-" + pin.key)),
            preview: pin.preview,
            image: !!pin.image
        }));
    }

    function reloadPins() {
        pins = Model.parsePins(store.pins);
    }

    function refresh() {
        if (fixtureMode || listProcess.running)
            return;
        listProcess.running = true;
    }

    function status() {
        return JSON.stringify({
            entries: entries.length,
            history: history.length,
            pins: pins.length,
            selected: currentIndex,
            query: query,
            pinsView: pinsView,
            searchOpen: searchOpen,
            lastAction: lastAction,
            error: error,
            height: height,
            listY: list.y,
            listHeight: list.height,
            footerY: footer.y
        });
    }

    function beginSession() {
        error = "";
        lastAction = "";
        query = "";
        searchOpen = false;
        pinsView = false;
        currentIndex = 0;
        if (fixtureMode)
            loadFixture();
        else {
            reloadPins();
            refresh();
        }
        if (list)
            list.contentY = 0;
        forceActiveFocus();
    }

    function entryAt(index) {
        return index >= 0 && index < entries.length ? entries[index] : null;
    }

    function ensureVisible(index) {
        if (!list || index < 0 || list.height <= 0)
            return;
        const rowTop = index * rowStride;
        const rowBottom = rowTop + rowHeight;
        let target = list.contentY;
        if (rowTop < target)
            target = rowTop;
        else if (rowBottom > target + list.height)
            target = rowBottom - list.height;
        target = Math.max(0, Math.min(Math.max(0, list.contentHeight - list.height), target));
        if (Theme.reducedMotion)
            list.contentY = target;
        else {
            scrollAnimation.to = target;
            scrollAnimation.restart();
        }
    }

    function clampSelection() {
        const count = entries.length;
        if (!count) {
            currentIndex = -1;
            if (list)
                list.contentY = 0;
            return;
        }
        const next = Math.max(0, Math.min(count - 1, currentIndex < 0 ? 0 : currentIndex));
        if (next !== currentIndex)
            currentIndex = next;
        ensureVisible(currentIndex);
    }

    function move(delta) {
        if (!entries.length)
            return;
        currentIndex = Math.max(0, Math.min(entries.length - 1, currentIndex + delta));
        ensureVisible(currentIndex);
    }

    function copyEntry(entry) {
        if (!entry)
            return;
        error = "";
        if (fixtureMode) {
            lastAction = "copy:" + entry.id;
            if (!previewMode)
                closeRequested();
            return;
        }
        copyProcess.pendingId = String(entry.id);
        copyProcess.command = Model.copyCommand(entry);
        copyProcess.running = true;
    }

    function copySelected() {
        copyEntry(entryAt(currentIndex));
    }

    function deleteEntry(entry) {
        if (!entry)
            return;
        error = "";
        if (entry.pin) {
            unpinKey(entry.key);
            return;
        }
        if (fixtureMode) {
            history = history.filter(item => String(item.id) !== String(entry.id));
            lastAction = "delete:" + entry.id;
            clampSelection();
            return;
        }
        history = history.filter(item => String(item.id) !== String(entry.id));
        deleteProcess.pendingId = String(entry.id);
        deleteProcess.command = Model.deleteCommand(entry);
        deleteProcess.running = true;
        clampSelection();
    }

    function deleteSelected() {
        deleteEntry(entryAt(currentIndex));
    }

    function togglePin(entry) {
        if (!entry)
            return;
        error = "";
        const existing = pins.find(pin => Model.sameContent(pin, entry));
        if (existing) {
            unpinKey(existing.key);
            return;
        }
        if (fixtureMode) {
            const key = "fixture-" + (pins.length + 1) + "-" + Date.now().toString(36);
            pins = [...pins, {
                    key: key,
                    path: pinDir + "/" + key,
                    preview: entry.preview,
                    image: !!entry.image
                }];
            lastAction = "pin:" + key;
            clampSelection();
            return;
        }
        const key = Date.now().toString(36) + "-" + Math.floor(Math.random() * 1000000).toString(36);
        const path = pinDir + "/" + key;
        pinWriter.pending = {
            key: key,
            path: path,
            preview: entry.preview,
            image: !!entry.image
        };
        pinWriter.command = Model.pinCommand(entry, pinDir, path);
        pinWriter.running = true;
    }

    function togglePinSelected() {
        togglePin(entryAt(currentIndex));
    }

    function unpinKey(key) {
        const found = pins.find(pin => pin.key === key);
        if (!found)
            return;
        pins = pins.filter(pin => pin.key !== key);
        lastAction = "unpin:" + key;
        if (!fixtureMode) {
            store.pins = JSON.stringify(pins);
            removeProcess.command = Model.removeCommand(found.path);
            removeProcess.running = true;
        }
        clampSelection();
    }

    function togglePinsView() {
        pinsView = !pinsView;
        currentIndex = 0;
        if (list)
            list.contentY = 0;
        clampSelection();
    }

    function openSearch() {
        if (searchOpen)
            return;
        searchOpen = true;
        Qt.callLater(() => {
            searchField.forceActiveFocus();
            searchField.selectAll();
        });
    }

    function closeSearch() {
        if (searchOpen)
            query = "";
        searchOpen = false;
        forceActiveFocus();
    }

    function handleSearchKey(event) {
        if (event.key === Qt.Key_Escape) {
            closeSearch();
            event.accepted = true;
        } else if (event.key === Qt.Key_Up) {
            move(-1);
            event.accepted = true;
        } else if (event.key === Qt.Key_Down) {
            move(1);
            event.accepted = true;
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            copySelected();
            event.accepted = true;
        }
    }

    function navigateKey(event) {
        if (event.key === Qt.Key_Escape) {
            closeRequested();
            event.accepted = true;
        } else if (event.key === Qt.Key_Up) {
            move(-1);
            event.accepted = true;
        } else if (event.key === Qt.Key_Down) {
            move(1);
            event.accepted = true;
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            copySelected();
            event.accepted = true;
        } else if (event.key === Qt.Key_Backspace || event.key === Qt.Key_Delete) {
            deleteSelected();
            event.accepted = true;
        } else if (event.key === Qt.Key_Slash) {
            openSearch();
            event.accepted = true;
        } else if (event.key === Qt.Key_P) {
            togglePinSelected();
            event.accepted = true;
        } else if (event.key === Qt.Key_Right || event.key === Qt.Key_Left) {
            if (event.key === Qt.Key_Right || pinsView)
                togglePinsView();
            event.accepted = true;
        }
    }

    onEntriesChanged: clampSelection()
    onQueryChanged: {
        currentIndex = 0;
        if (list)
            list.contentY = 0;
        clampSelection();
    }

    focus: true
    Keys.priority: Keys.AfterItem
    Keys.onPressed: event => navigateKey(event)

    NumberAnimation {
        id: scrollAnimation
        target: list
        property: "contentY"
        duration: root.motionDuration
        easing.type: Easing.BezierSpline
        easing.bezierCurve: [0.2, 0.75, 0.25, 1, 1, 1]
    }

    Process {
        id: listProcess
        command: ["cliphist", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.history = Model.parseList(text);
                root.loaded = true;
                root.clampSelection();
            }
        }
        onExited: root.loaded = true
    }

    Process {
        id: copyProcess
        property string pendingId: ""
        onExited: code => {
            if (code === 0) {
                root.error = "";
                root.lastAction = "copy:" + pendingId;
                if (!root.previewMode)
                    root.closeRequested();
            } else
                root.error = "Could not copy clipboard entry";
            pendingId = "";
        }
    }

    Process {
        id: deleteProcess
        property string pendingId: ""
        onExited: code => {
            if (code !== 0)
                root.error = "Could not delete clipboard entry";
            pendingId = "";
            root.refresh();
        }
    }

    Process {
        id: pinWriter
        property var pending: null
        onExited: code => {
            if (code === 0 && pending) {
                root.pins = [...root.pins, pending];
                store.pins = JSON.stringify(root.pins);
                root.lastAction = "pin:" + pending.key;
                root.error = "";
            } else if (code !== 0)
                root.error = "Could not pin clipboard entry";
            pending = null;
            root.refresh();
            root.clampSelection();
        }
    }

    Process {
        id: removeProcess
        onExited: code => {
            if (code !== 0)
                root.error = "Could not remove pinned entry";
        }
    }

    G2Surface {
        id: searchBar
        visible: root.searchOpen
        x: 12
        y: root.topPadding
        width: parent.width - 24
        height: root.searchHeight
        radius: 12
        smoothing: 0.6
        color: "#252525"
        Icon {
            x: 14
            anchors.verticalCenter: parent.verticalCenter
            width: 18
            height: 18
            name: "search"
            ink: "#858585"
        }
        Controls.TextField {
            id: searchField
            objectName: "clipboard-search-field"
            x: 42
            width: parent.width - 58
            height: parent.height
            padding: 0
            text: root.query
            color: Theme.text
            placeholderText: "Search clipboard"
            placeholderTextColor: "#858585"
            font.family: Theme.textFont
            font.pixelSize: 14
            selectByMouse: true
            selectionColor: Theme.text
            selectedTextColor: Theme.base
            background: Item {}
            Accessible.name: "Search clipboard entries"
            Keys.priority: Keys.BeforeItem
            Keys.onPressed: event => root.handleSearchKey(event)
            onTextEdited: root.query = text
        }
    }

    ListView {
        id: list
        objectName: "clipboard-list"
        x: 0
        y: root.listY
        width: parent.width
        height: root.listHeight
        visible: root.entries.length > 0
        clip: true
        spacing: root.rowGap
        model: root.entries
        currentIndex: root.currentIndex
        boundsBehavior: Flickable.StopAtBounds
        highlightFollowsCurrentItem: false
        keyNavigationEnabled: false
        onMovementStarted: scrollAnimation.stop()

        delegate: Item {
            id: row
            required property var modelData
            required property int index
            readonly property bool selected: row.index === root.currentIndex
            width: list.width
            height: root.rowHeight

            G2Surface {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                radius: 12
                smoothing: 0.6
                color: row.selected ? "#2b2b2b" : (rowMouse.containsMouse ? "#222222" : "transparent")
                border.width: row.selected ? 1 : 0
                border.color: "#555555"
            }

            MouseArea {
                id: rowMouse
                anchors.fill: parent
                hoverEnabled: true
                onEntered: root.currentIndex = row.index
                onClicked: {
                    root.currentIndex = row.index;
                    root.copyEntry(row.modelData);
                }
            }

            Label {
                x: 22
                width: 22
                anchors.verticalCenter: parent.verticalCenter
                horizontalAlignment: Text.AlignRight
                text: String(row.index + 1)
                color: row.selected ? Theme.text : Theme.muted
                font.pixelSize: 12
            }

            Label {
                objectName: "clipboard-row-text"
                x: 54
                width: parent.width - 54 - 76
                anchors.verticalCenter: parent.verticalCenter
                text: Model.label(row.modelData)
                color: row.selected ? Theme.text : "#d8d8d8"
                font.pixelSize: 14
                elide: Text.ElideRight
            }

            Icon {
                id: returnIcon
                x: parent.width - 64
                anchors.verticalCenter: parent.verticalCenter
                width: 18
                height: 18
                visible: row.selected
                name: "return"
                ink: Theme.text
            }

            Icon {
                id: pinIcon
                x: parent.width - 38
                anchors.verticalCenter: parent.verticalCenter
                width: 18
                height: 18
                name: "pin"
                ink: Theme.text
                opacity: row.modelData.pin ? 1 : 0.28
            }

            MouseArea {
                x: row.width - 50
                width: 40
                height: parent.height
                hoverEnabled: true
                onClicked: root.togglePin(row.modelData)
                onWheel: wheel => wheel.accepted = false
            }
        }
    }

    Label {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: list.verticalCenter
        visible: root.entries.length === 0
        text: root.query !== "" ? "No matching clipboard entries" : root.pinsView ? "No pinned items" : "Clipboard is empty"
        color: Theme.muted
        font.pixelSize: 13
    }

    Item {
        id: footer
        x: 0
        y: root.footerY
        width: parent.width
        height: root.footerHeight

        Rectangle {
            x: 12
            y: 0
            width: parent.width - 24
            height: 1
            color: Theme.line
            opacity: 0.7
        }

        Row {
            anchors.centerIn: parent
            spacing: 14

            Row {
                spacing: 4
                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 14
                    height: 14
                    name: "return"
                    ink: Theme.text
                }
                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Copy"
                    color: Theme.muted
                    font.pixelSize: 11
                }
            }
            Row {
                spacing: 4
                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 14
                    height: 14
                    name: "backspace"
                    ink: Theme.text
                }
                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Delete"
                    color: Theme.muted
                    font.pixelSize: 11
                }
            }
            Row {
                spacing: 4
                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "/"
                    color: Theme.text
                    font.pixelSize: 11
                }
                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Search"
                    color: Theme.muted
                    font.pixelSize: 11
                }
            }
            Row {
                spacing: 4
                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "p"
                    color: Theme.text
                    font.pixelSize: 11
                }
                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Pin"
                    color: Theme.muted
                    font.pixelSize: 11
                }
            }
            Row {
                spacing: 4
                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 14
                    height: 14
                    name: "arrow-forward"
                    ink: Theme.text
                }
                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.pinsView ? "show all" : "show pins"
                    color: Theme.muted
                    font.pixelSize: 11
                }
            }
        }
    }
}
