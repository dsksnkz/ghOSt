import QtQuick

// A transient macOS-style capture thumbnail. It fades and settles into the
// rail, swells under the pointer, and opens the saved image on click.
Item {
    id: root
    objectName: "rail-screenshot-preview"

    property string path: ""
    property string displayPath: ""
    readonly property bool shown: path !== ""
    readonly property alias hovered: mouse.containsMouse

    signal openRequested
    signal menuRequested

    onPathChanged: {
        // Clear while hidden so reopening the same path reloads a cropped file.
        displayPath = path !== "" ? path : "";
    }

    visible: opacity > 0.001
    opacity: shown ? 1 : 0
    // Captures land large, then shrink down into the rail.
    scale: shown ? (hovered ? 1.12 : 1) : 1.35
    transformOrigin: Item.Center

    Behavior on opacity {
        NumberAnimation {
            duration: Theme.reducedMotion ? 0 : root.shown ? 150 : 180
            easing.type: Easing.OutCubic
        }
    }
    Behavior on scale {
        NumberAnimation {
            duration: Theme.reducedMotion ? 0 : root.hovered ? 160 : 200
            easing.type: root.hovered ? Easing.OutBack : Easing.OutCubic
            easing.overshoot: 1.1
        }
    }

    G2Surface {
        objectName: "screenshot-thumb-frame"
        anchors.fill: parent
        radius: 0
        smoothing: 0.6
        color: "#101010"
        border.width: 1
        border.color: root.hovered ? "#f4f4f4" : "#666666"
    }
    G2Image {
        objectName: "screenshot-thumb-image"
        anchors.fill: parent
        anchors.margins: 1
        radius: 0
        smoothing: 0.6
        source: root.displayPath ? "file://" + root.displayPath : ""
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: event => {
            if (event.button === Qt.RightButton)
                root.menuRequested();
            else
                root.openRequested();
        }
    }
    Accessible.role: Accessible.Button
    Accessible.name: "Open screenshot"
    Accessible.onPressAction: root.openRequested()
}
