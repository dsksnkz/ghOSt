import QtQuick
import QtQuick.Controls as Controls
import QtCore
import Quickshell
import "LauncherSearch.js" as Search

Item {
    id: launcher
    property bool previewMode: false
    property alias query: search.text
    property string lastRequest: ""
    // Shared geometry keeps scrolling, row rendering and the outline aligned.
    readonly property int searchHeight: 44
    readonly property int resultsGap: 12
    readonly property int rowHeight: 48
    readonly property int rowGap: 8
    readonly property int rowStride: rowHeight + rowGap
    readonly property int maxRows: 4
    readonly property int emptyHeight: 48
    readonly property int appIconSize: 32
    readonly property int motionDuration: 220
    readonly property var motionCurve: [0.2, 0.75, 0.25, 1, 1, 1]
    readonly property var pins: Search.readPins(preferences.pinnedIds)
    readonly property var searchCatalogue: Search.prepare(DesktopEntries.applications.values)
    readonly property bool commandMode: Search.commandMode(query)
    property var iconCache: ({})
    function appIcon(entry) {
        if (!entry?.icon)
            return "";
        const key = entry.id + "\u001f" + entry.icon;
        if (iconCache[key] === undefined)
            iconCache[key] = Quickshell.iconPath(entry.icon, true);
        return iconCache[key];
    }
    // Spotlight behaviour: opening shows only the bar; results expand below
    // once the query has content. Nothing is listed on an empty query.
    readonly property bool resultsVisible: query.trim().length > 0
    readonly property var results: {
        if (!commandMode)
            return Search.rankedPrepared(searchCatalogue, query, pins);
        const entry = Search.commandEntry(query);
        return entry ? [entry] : [];
    }
    readonly property int resultsHeight: results.length ? Math.min(results.length, maxRows) * rowStride - rowGap : emptyHeight
    implicitHeight: searchHeight + (resultsVisible ? resultsGap + resultsHeight : 0)
    Behavior on implicitHeight {
        NumberAnimation {
            duration: Theme.reducedMotion ? 0 : 150
            easing.type: Easing.OutCubic
        }
    }
    signal closeRequested
    function navigateKey(event) {
        if (event.key === Qt.Key_Escape) {
            clearRequest();
            keyboardScroll.stop();
            closeRequested();
            event.accepted = true;
        } else if (event.key === Qt.Key_Down || event.key === Qt.Key_Up) {
            move(event.key === Qt.Key_Down ? 1 : -1);
            event.accepted = true;
        }
    }
    Keys.priority: Keys.BeforeItem
    Keys.onPressed: event => navigateKey(event)

    function focusSearch() {
        search.forceActiveFocus();
    }
    function clearRequest() {
        query = "";
        lastRequest = "";
    }
    function resetSelection() {
        keyboardScroll.stop();
        list.currentIndex = results.length ? 0 : -1;
        list.contentY = list.originY;
    }
    function beginSession() {
        clearRequest();
        resetSelection();
        focusSearch();
    }
    function scrollTargetForIndex(index) {
        const rowTop = list.originY + index * rowStride;
        const rowBottom = rowTop + rowHeight;
        const maximumOffset = list.originY + Math.max(0, list.contentHeight - list.height);
        let targetOffset = list.contentY;

        if (rowTop < targetOffset)
            targetOffset = rowTop;
        else if (rowBottom > targetOffset + list.height)
            targetOffset = rowBottom - list.height;

        return Math.max(list.originY, Math.min(maximumOffset, targetOffset));
    }
    function move(delta) {
        if (!resultsVisible || !results.length)
            return;

        list.currentIndex = Math.max(0, Math.min(results.length - 1, list.currentIndex + delta));
        const targetOffset = scrollTargetForIndex(list.currentIndex);
        // Retarget from the current frame when keys repeat; never snap the
        // viewport with positionViewAtIndex while the outline is animating.
        keyboardScroll.stop();
        if (Theme.reducedMotion)
            list.contentY = targetOffset;
        else {
            keyboardScroll.to = targetOffset;
            keyboardScroll.start();
        }
    }
    function pin(entry) {
        if (!entry || entry.terminalCommand)
            return;

        const nextPins = pins.includes(entry.id)
            ? pins.filter(id => id !== entry.id)
            : [...pins, entry.id];
        preferences.pinnedIds = JSON.stringify(nextPins);
    }
    function launch(entry) {
        if (!entry || !resultsVisible)
            return;
        lastRequest = entry.id;
        if (previewMode)
            return;
        if (entry.terminalCommand)
            Desk.launch(Search.commandArgs(entry.terminalCommand));
        else
            entry.execute();
        Desk.close();
    }
    function status() {
        return JSON.stringify({
            query,
            visible: resultsVisible,
            count: results.length,
            selected: results[list.currentIndex]?.id || "",
            pins,
            lastRequest
        });
    }
    onResultsChanged: resetSelection()
    NumberAnimation {
        id: keyboardScroll
        target: list
        property: "contentY"
        duration: launcher.motionDuration
        easing.type: Easing.BezierSpline
        easing.bezierCurve: launcher.motionCurve
    }
    Component.onCompleted: Qt.callLater(focusSearch)
    Settings {
        id: preferences
        location: "file://" + (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/ghost/launcher.ini"
        property string pinnedIds: "[]"
    }
    G2Surface {
        width: parent.width
        height: launcher.searchHeight
        radius: 16
        smoothing: 0.6
        color: "#252525"
        Icon {
            x: 20
            anchors.verticalCenter: parent.verticalCenter
            width: 23; height: 23
            name: "search"
            ink: "#858585"
        }
        Controls.TextField {
            id: search
            x: 64
            width: parent.width - 80
            height: parent.height
            padding: 0
            color: Theme.text
            placeholderText: "Search"
            placeholderTextColor: "#858585"
            font.family: Theme.textFont
            font.pixelSize: 18
            selectByMouse: true
            selectionColor: Theme.text
            selectedTextColor: Theme.base
            background: Item {}
            Accessible.name: "Search applications or > followed by a background command"
            Keys.priority: Keys.BeforeItem
            Keys.onPressed: event => launcher.navigateKey(event)
            Keys.onReturnPressed: launcher.launch(launcher.results[list.currentIndex])
            Keys.onEnterPressed: launcher.launch(launcher.results[list.currentIndex])
        }
    }
    ListView {
        id: list
        objectName: "launcher-list"
        y: launcher.searchHeight + launcher.resultsGap
        width: parent.width
        // Whole rows only, up to maxRows; the panel grows down with the bar.
        height: launcher.results.length ? Math.min(launcher.results.length, launcher.maxRows) * launcher.rowStride - launcher.rowGap : launcher.emptyHeight
        visible: launcher.resultsVisible
        clip: true
        spacing: launcher.rowGap
        model: launcher.results
        currentIndex: 0
        boundsBehavior: Flickable.StopAtBounds
        onMovementStarted: keyboardScroll.stop()
        keyNavigationEnabled: false
        highlightFollowsCurrentItem: false
        highlight: G2Surface {
            objectName: "launcher-selection"
            y: list.originY + Math.max(0, list.currentIndex) * launcher.rowStride
            width: list.width
            height: launcher.rowHeight
            radius: 16
            smoothing: 0.6
            color: "transparent"
            border.width: 1
            border.color: "#555555"
            Behavior on y {
                NumberAnimation {
                    duration: Theme.reducedMotion ? 0 : launcher.motionDuration
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: launcher.motionCurve
                }
            }
        }
        delegate: Item {
            id: row
            required property var modelData
            required property int index
            readonly property bool chosen: ListView.isCurrentItem
            width: list.width
            height: launcher.rowHeight
            Key {
                id: rowKey
                width: parent.width
                height: parent.height
                radius: 16
                color: "transparent"
                hoverFeedback: false
                hint: row.modelData.name
                onClicked: {
                    list.currentIndex = row.index;
                    launcher.launch(row.modelData);
                }
                Image {
                    id: appIcon
                    x: 20
                    anchors.verticalCenter: parent.verticalCenter
                    width: launcher.appIconSize
                    height: launcher.appIconSize
                    source: launcher.appIcon(row.modelData)
                    sourceSize: Qt.size(launcher.appIconSize * Screen.devicePixelRatio, launcher.appIconSize * Screen.devicePixelRatio)
                    visible: status === Image.Ready
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    smooth: true
                }
                Icon {
                    x: 20
                    anchors.verticalCenter: parent.verticalCenter
                    width: launcher.appIconSize
                    height: launcher.appIconSize
                    visible: appIcon.status !== Image.Ready
                    name: Search.iconFor(row.modelData)
                    ink: Theme.text
                }
                Label {
                    x: 76
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - x - 54
                    text: row.modelData.name
                    font.family: Theme.textFont
                    font.pixelSize: 18
                    color: Theme.text
                    elide: Text.ElideRight
                }
            }
            Key {
                id: pinKey
                anchors.right: parent.right
                anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                width: 34; height: 34
                visible: !row.modelData.terminalCommand && (rowKey.hovered || hovered)
                color: "transparent"
                hint: launcher.pins.includes(row.modelData.id) ? "Unpin application" : "Pin application"
                onClicked: launcher.pin(row.modelData)
                Icon {
                    anchors.centerIn: parent
                    name: "pin"
                    ink: Theme.text
                    opacity: launcher.pins.includes(row.modelData.id) ? 1 : 0.3
                }
            }
        }
        Label {
            anchors.centerIn: parent
            visible: launcher.resultsVisible && !launcher.results.length
            text: launcher.commandMode ? "Enter a command after >" : "No matching applications"
            color: Theme.muted
        }
        Controls.ScrollBar.vertical: Controls.ScrollBar { policy: Controls.ScrollBar.AsNeeded; width: 3 }
    }
}
