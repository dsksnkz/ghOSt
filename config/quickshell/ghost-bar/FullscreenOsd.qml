import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

// Volume and brightness level for a fullscreen app, which hides the top bar:
// a flat wedge drops from the top edge, sides at 45° (\___/), and curves out
// into the edge at the top so it reads as part of the screen, like a phone's island.
PanelWindow {
    id: window
    readonly property real d: Theme.scaleFor(screen)
    readonly property bool wanted: fullscreenState.active && OsdState.railOpened && OsdState.railScreen === screen.name
    property real drop: wanted ? 1 : 0
    Behavior on drop {
        NumberAnimation {
            duration: Theme.reducedMotion ? 0 : window.wanted ? 260 : 200
            easing.type: window.wanted ? Easing.OutCubic : Easing.InCubic
        }
    }
    FullscreenState {
        id: fullscreenState
        monitor: Hyprland.monitorFor(window.screen)
    }

    anchors.top: true
    implicitWidth: Math.round(380 * d)
    implicitHeight: Math.round(30 * d)
    color: "transparent"
    visible: drop > 0.001
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "ghost-fullscreen-osd"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    Item {
        id: wedge
        width: parent.width
        height: parent.height
        y: -height * (1 - window.drop)
        readonly property real fillet: 12 * window.d          // Reverse radius into the top edge.
        // A 45° side runs as far across as the wedge is tall.
        readonly property real slant: fillet + height
        readonly property real amount: Math.max(0, Math.min(100, OsdState.amount))
        property real shown: amount
        Behavior on shown {
            enabled: !Theme.reducedMotion
            NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
        }
        Canvas {
            anchors.fill: parent
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onPaint: {
                const c = getContext("2d"), f = wedge.fillet, h = height, w = width, r = 6 * window.d;
                const t = f * .5;   // Where each top curve meets its 45° side.
                // Down the left side and back up the right, without the top edge.
                function sides() {
                    c.moveTo(0, 0);
                    c.quadraticCurveTo(f, 0, f + t, t);
                    c.lineTo(f + h - r, h - r);
                    c.quadraticCurveTo(f + h, h, f + h + r * 1.4, h);
                    c.lineTo(w - f - h - r * 1.4, h);
                    c.quadraticCurveTo(w - f - h, h, w - f - h + r, h - r);
                    c.lineTo(w - f - t, t);
                    c.quadraticCurveTo(w - f, 0, w, 0);
                }
                c.reset();
                c.beginPath();
                sides();
                c.closePath();
                c.fillStyle = "#0a0a0a";
                c.fill();
                c.beginPath();
                sides();
                c.strokeStyle = "#262626";
                c.lineWidth = 1;
                c.stroke();
            }
        }
        SvgIcon {
            x: wedge.slant + 6 * window.d
            anchors.verticalCenter: parent.verticalCenter
            width: 14 * window.d
            height: width
            name: OsdState.kind === "brightness" ? "brightness" : Desk.muted ? "mute" : "volume"
        }
        Rectangle {
            x: wedge.slant + 30 * window.d
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 2 * wedge.slant - 66 * window.d
            height: 4 * window.d
            radius: height / 2
            color: "#333333"
            Rectangle {
                width: parent.width * wedge.shown / 100
                height: parent.height
                radius: height / 2
                color: Desk.muted && OsdState.kind === "volume" ? "#6a6a6a" : "#e8e8e8"
            }
        }
        Text {
            anchors.right: parent.right
            anchors.rightMargin: wedge.slant + 6 * window.d
            anchors.verticalCenter: parent.verticalCenter
            text: OsdState.available ? Math.round(wedge.amount) : "—"
            font.family: Theme.font
            font.pixelSize: 11 * window.d
            color: "#9c9c9c"
        }
    }
}
