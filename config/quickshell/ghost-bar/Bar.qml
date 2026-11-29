import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

PanelWindow {
    id: bar

    readonly property var monitor: Hyprland.monitorFor(screen)
    // Auto-hide: the bar slides up out of view and returns when the pointer
    // touches the top edge, or while one of its panels is open.
    readonly property bool autoHide: !!Settings.state.preferences?.autoHideBar
    readonly property bool revealed: !autoHide || pointerInside || (Desk.panel !== "" && Desk.panelScreen === screen.name)
    property bool pointerInside: false
    property real shown: revealed ? 1 : 0
    Behavior on shown {
        NumberAnimation {
            duration: Theme.reducedMotion ? 0 : bar.revealed ? 180 : 240
            easing.type: bar.revealed ? Easing.OutCubic : Easing.InOutCubic
        }
    }
    // Leaving the bar hides it after a short pause, so a brief slip does not.
    Timer {
        id: leaveDelay
        interval: 400
        onTriggered: bar.pointerInside = false
    }
    visible: !fullscreenState.active
    implicitHeight: Math.ceil(Theme.railHeight * Theme.scaleFor(screen))
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "ghost-bar"
    // Keep normal controls above other shells; fullscreen unmaps this surface.
    WlrLayershell.layer: WlrLayer.Overlay

    FullscreenState {
        id: fullscreenState
        monitor: bar.monitor
    }

    anchors {
        top: true
        left: true
        right: true
    }

    // While hidden only a 2px strip along the top edge takes input.
    mask: Region {
        width: bar.width
        height: bar.shown > 0.01 ? bar.height : 2
    }
    HoverHandler {
        onHoveredChanged: {
            if (hovered) {
                leaveDelay.stop();
                bar.pointerInside = true;
            } else
                leaveDelay.restart();
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        // Right-clicking empty bar space opens a small menu at the pointer.
        onPressed: event => {
            if (event.button === Qt.RightButton)
                Desk.toggle("context", bar.screen.name, event.x, event.x);
            else if (Desk.panel === "calendar" || Desk.panel === "context")
                Desk.close();
        }
    }

    Rail {
        active: bar.visible
        width: parent.width
        height: parent.height
        y: -height * (1 - bar.shown)
        opacity: bar.shown
        monitor: bar.monitor
        trayWindow: bar
        screenName: bar.screen.name
    }
}
