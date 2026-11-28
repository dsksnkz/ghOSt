import QtQuick
import Quickshell

// The power menu's drawing and motion: a tint, a large circle in the corner
// nearest the power button, and the actions fanned out along an arc around it.
// PowerMenu hosts it full-screen; the website capture renders it on its own.
Item {
    id: fan
    property bool opened: false
    property string pending: ""
    property real d: 1                                  // Design scale.
    property bool mirrored: false                       // Grow from the top-left corner.
    signal closeRequested
    signal launched(var command)
    // 0 → 1: the backdrop and the large circle; each action's travel lives in proxy.
    property real backdrop: 0
    property real hub: 0
    readonly property real cx: mirrored ? 0 : width
    readonly property real cy: 0
    readonly property real side: mirrored ? 1 : -1      // Inwards, horizontally.
    readonly property real hubRadius: 170 * d
    readonly property real orbit: 262 * d
    readonly property real dot: 70 * d
    readonly property var actions: [
        {label: "Lock", icon: "lock", confirm: false, command: [Quickshell.env("HOME") + "/.local/bin/ghost", "lock"]},
        {label: "Sleep", icon: "sleep", confirm: false, command: ["systemctl", "suspend"]},
        {label: "Log out", icon: "logout", confirm: true, command: ["hyprctl", "dispatch", "exit"]},
        {label: "Restart", icon: "restart", confirm: true, command: ["systemctl", "reboot"]},
        {label: "Shut down", icon: "power", confirm: true, command: ["systemctl", "poweroff"]}
    ]

    onOpenedChanged: {
        pending = "";
        if (opened) {
            closing.stop();
            opening.restart();
        } else {
            opening.stop();
            closing.restart();
        }
    }
    Component.onCompleted: if (opened)
        opening.restart()
    // Lock and Sleep act on one click; the others ask for a second click.
    function choose(action) {
        if (action.confirm && pending !== action.label) {
            pending = action.label;
            return;
        }
        launched(action.command);
    }

    // Opening: backdrop and circle together, then each action a beat apart.
    ParallelAnimation {
        id: opening
        NumberAnimation { target: fan; property: "backdrop"; to: 1; duration: Theme.reducedMotion ? 0 : 260; easing.type: Easing.OutCubic }
        NumberAnimation { target: fan; property: "hub"; to: 1; duration: Theme.reducedMotion ? 0 : 380; easing.type: Easing.OutQuint }
        SequentialAnimation {
            PauseAnimation { duration: Theme.reducedMotion ? 0 : 140 }
            NumberAnimation { target: proxy; property: "v0"; to: 1; duration: Theme.reducedMotion ? 0 : 420; easing.type: Easing.OutQuint }
        }
        SequentialAnimation {
            PauseAnimation { duration: Theme.reducedMotion ? 0 : 185 }
            NumberAnimation { target: proxy; property: "v1"; to: 1; duration: Theme.reducedMotion ? 0 : 420; easing.type: Easing.OutQuint }
        }
        SequentialAnimation {
            PauseAnimation { duration: Theme.reducedMotion ? 0 : 230 }
            NumberAnimation { target: proxy; property: "v2"; to: 1; duration: Theme.reducedMotion ? 0 : 420; easing.type: Easing.OutQuint }
        }
        SequentialAnimation {
            PauseAnimation { duration: Theme.reducedMotion ? 0 : 275 }
            NumberAnimation { target: proxy; property: "v3"; to: 1; duration: Theme.reducedMotion ? 0 : 420; easing.type: Easing.OutQuint }
        }
        SequentialAnimation {
            PauseAnimation { duration: Theme.reducedMotion ? 0 : 320 }
            NumberAnimation { target: proxy; property: "v4"; to: 1; duration: Theme.reducedMotion ? 0 : 420; easing.type: Easing.OutQuint }
        }
    }
    // Closing: everything folds back at once, a little quicker.
    ParallelAnimation {
        id: closing
        NumberAnimation { target: proxy; property: "v0"; to: 0; duration: Theme.reducedMotion ? 0 : 200; easing.type: Easing.InCubic }
        NumberAnimation { target: proxy; property: "v1"; to: 0; duration: Theme.reducedMotion ? 0 : 200; easing.type: Easing.InCubic }
        NumberAnimation { target: proxy; property: "v2"; to: 0; duration: Theme.reducedMotion ? 0 : 200; easing.type: Easing.InCubic }
        NumberAnimation { target: proxy; property: "v3"; to: 0; duration: Theme.reducedMotion ? 0 : 200; easing.type: Easing.InCubic }
        NumberAnimation { target: proxy; property: "v4"; to: 0; duration: Theme.reducedMotion ? 0 : 200; easing.type: Easing.InCubic }
        SequentialAnimation {
            PauseAnimation { duration: Theme.reducedMotion ? 0 : 80 }
            NumberAnimation { target: fan; property: "hub"; to: 0; duration: Theme.reducedMotion ? 0 : 220; easing.type: Easing.InCubic }
        }
        SequentialAnimation {
            PauseAnimation { duration: Theme.reducedMotion ? 0 : 100 }
            NumberAnimation { target: fan; property: "backdrop"; to: 0; duration: Theme.reducedMotion ? 0 : 220; easing.type: Easing.OutCubic }
        }
    }
    // Animatable stand-ins for the travel list (animations need plain properties).
    QtObject {
        id: proxy
        property real v0: 0
        property real v1: 0
        property real v2: 0
        property real v3: 0
        property real v4: 0
        function at(i) { return [v0, v1, v2, v3, v4][i]; }
    }

    // Dark tint over the blur; a click anywhere outside the circles closes.
    Rectangle {
        anchors.fill: parent
        color: "#000000"
        opacity: .38 * fan.backdrop
    }
    MouseArea {
        anchors.fill: parent
        onClicked: fan.closeRequested()
    }

    // The large circle around the power button; the screen edges cut it to a quarter.
    Rectangle {
        x: fan.cx - width / 2
        y: fan.cy - height / 2
        width: fan.hubRadius * 2
        height: width
        radius: width / 2
        color: "#4b4b4b"
        scale: fan.hub
        opacity: Math.min(1, fan.hub * 1.6)
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: fan.closeRequested()
        }
    }
    // The power glyph sits inside the quarter, toward its middle.
    SvgIcon {
        id: hubIcon
        x: fan.cx + fan.side * .38 * fan.hubRadius * fan.hub - width / 2
        y: fan.cy + .34 * fan.hubRadius * fan.hub - height / 2
        width: 42 * fan.d
        height: width
        name: "power"
        opacity: fan.hub
        scale: .7 + .3 * fan.hub
    }
    // Icons rasterise at their on-screen size; draw them again sharp once grown.
    Connections {
        target: fan
        function onHubChanged() {
            if (fan.hub >= 1)
                hubIcon.measure();
        }
    }

    Repeater {
        model: fan.actions
        Item {
            id: action
            required property var modelData
            required property int index
            readonly property real t: proxy.at(index)
            onTChanged: if (t >= 1)
                glyph.measure()
            onScaleChanged: if (t >= 1)
                Qt.callLater(glyph.measure)
            // Angles in screen space around the corner: 172° is along the top, 98° almost straight down.
            readonly property real angle: (172 - index * 18.5) * Math.PI / 180
            readonly property real dx: Math.cos(angle) * (fan.mirrored ? -1 : 1)
            readonly property real dy: Math.sin(angle)
            readonly property bool asking: fan.pending === modelData.label
            // Slides from the hub's centre to the arc.
            x: fan.cx + dx * fan.orbit * t - width / 2
            y: fan.cy + dy * fan.orbit * t - height / 2
            width: fan.dot
            height: fan.dot
            opacity: Math.min(1, t * 2)
            scale: (.35 + .65 * t) * (area.containsMouse ? 1.06 : 1)
            Behavior on scale {
                enabled: action.t >= 1
                NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
            }
            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: action.asking ? "#d9d9d9" : area.containsMouse ? "#5a5a5a" : "#4b4b4b"
                Behavior on color {
                    ColorAnimation { duration: 140 }
                }
            }
            SvgIcon {
                id: glyph
                anchors.centerIn: parent
                width: 30 * fan.d
                height: width
                name: action.modelData.icon
                black: action.asking
            }
            // Name below the circle while pointed at or waiting for a second click.
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.bottom
                anchors.topMargin: 8 * fan.d
                text: action.asking ? "Click again to " + action.modelData.label.toLowerCase() : action.modelData.label
                font.family: Theme.font
                font.pixelSize: 13 * fan.d
                font.weight: Theme.mediumWeight
                color: "#ffffff"
                opacity: (area.containsMouse || action.asking) && action.t > .9 ? 1 : 0
                Behavior on opacity {
                    NumberAnimation { duration: 140 }
                }
            }
            MouseArea {
                id: area
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                enabled: fan.opened
                Accessible.role: Accessible.Button
                Accessible.name: action.modelData.label
                onClicked: fan.choose(action.modelData)
            }
        }
    }
}
