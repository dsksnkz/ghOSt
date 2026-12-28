import QtQuick

Key {
    id: toggle

    property bool checked: false
    // Every flip adds a clockwise quarter of a half-turn: on goes to a
    // diamond (45°); off continues clockwise to the next square (90°).
    property real turn: 0
    property bool ready: false
    property color fill: checked ? "#f2f2f2" : "#262626"
    // The stroke stays grey in both states, so an enabled switch keeps its outline.
    property color stroke: "#7c7c7c"

    signal toggled(bool value)

    implicitWidth: 28
    implicitHeight: 28
    radius: 7
    color: "transparent"
    Accessible.role: Accessible.CheckBox
    Accessible.checked: checked
    onClicked: toggled(!checked)

    Component.onCompleted: {
        turn = checked ? 45 : 0;
        ready = true;
    }

    onCheckedChanged: {
        if (!ready) {
            turn = checked ? 45 : 0;
            return;
        }
        turn = checked ? Math.floor(turn / 90) * 90 + 45 : Math.ceil(turn / 90) * 90;
    }

    Behavior on turn {
        enabled: toggle.ready
        NumberAnimation {
            duration: Theme.reducedMotion ? 0 : 230
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.22, 1, 0.36, 1, 1, 1]
        }
    }

    Behavior on fill {
        ColorAnimation {
            duration: Theme.reducedMotion ? 0 : 230
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.22, 1, 0.36, 1, 1, 1]
        }
    }

    Behavior on stroke {
        ColorAnimation {
            duration: Theme.reducedMotion ? 0 : 230
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.22, 1, 0.36, 1, 1, 1]
        }
    }

    G2Surface {
        objectName: "settings-toggle-box"
        anchors.centerIn: parent
        width: 24
        height: 24
        radius: 6
        smoothing: 0.6
        color: toggle.fill
        border.width: 1.5
        border.color: toggle.stroke
        rotation: toggle.turn
    }
}
