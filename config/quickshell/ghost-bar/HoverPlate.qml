import QtQuick

// macOS menu-bar hover: a small flat plate settles in under the pointer, and a click
// presses it down. A key already filled by a white disc grows that disc instead,
// since no plate would show around it. The plate stays lit while its panel is open.
// Deliberately flat — one grey step above the bar, no blur, no tint, no glass.
Item {
    id: root
    objectName: "rail-hover-plate"

    // Wired by the key that owns this plate.
    property bool hovered: false
    property bool pressed: false
    property bool active: false
    property real inset: 2
    property color tint: "#ffffff"
    property real strength: .11
    // Some rail controls draw their own plate and use only the spring state.
    property bool showFill: true

    readonly property bool lit: hovered || active
    // One spring carries the whole response, so plate and disc cannot drift apart.
    property real presence: lit ? 1 : 0
    Behavior on presence {
        NumberAnimation {
            duration: Theme.reducedMotion ? 0 : root.lit ? 190 : 150
            easing.type: root.lit ? Easing.OutBack : Easing.OutCubic
            easing.overshoot: 1.35
        }
    }
    // A filled disc has no room for a plate, so it grows to the key instead. The
    // glyphs stay at their own size: scaled SVGs rasterise soft.
    readonly property real swell: 1 + .13 * presence - .13 * squeeze

    // 0 at rest, 1 while held down; letting go runs past zero so it springs back.
    property real squeeze: pressed && lit ? 1 : 0
    Behavior on squeeze {
        NumberAnimation {
            duration: Theme.reducedMotion ? 0 : root.pressed ? 70 : 220
            easing.type: root.pressed ? Easing.OutCubic : Easing.OutBack
            easing.overshoot: 1.4
        }
    }

    Rectangle {
        objectName: "rail-hover-plate-fill"
        visible: root.showFill
        anchors.fill: parent
        anchors.margins: root.inset
        radius: Math.min(width, height) * .3
        color: root.tint
        opacity: root.lit ? root.strength + .06 * root.squeeze : 0
        // Grows out of the bar as the pointer arrives, sinks away when it leaves.
        scale: .84 + .16 * root.presence - .05 * root.squeeze
        Behavior on opacity {
            NumberAnimation {
                duration: Theme.reducedMotion ? 0 : root.lit ? 110 : 170
                easing.type: Easing.OutCubic
            }
        }
    }
}
