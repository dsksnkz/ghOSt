import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland

// Reserve the rail's work area independently of its screen-edge overlay.
// Other shells may already reserve part of that area; never double-count it.
PanelWindow {
    id: reservation
    property bool measured: false
    // An auto-hiding bar leaves the work area to windows.
    visible: measured && !Settings.state.preferences?.autoHideBar
    anchors {
        top: true
        left: true
        right: true
    }
    implicitHeight: 1
    readonly property int requiredSpace: Math.ceil(Theme.railHeight * Theme.scaleFor(screen))
    property int otherSpace: requiredSpace
    exclusiveZone: Math.max(0, requiredSpace - otherSpace)
    color: "transparent"
    mask: Region {}
    WlrLayershell.namespace: "ghost-rail-reservation"
    WlrLayershell.layer: WlrLayer.Top
    function remeasure() {
        if (!readWorkarea.running)
            readWorkarea.running = true;
    }
    onRequiredSpaceChanged: settle.restart()
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (["configreloaded", "monitoradded", "monitoraddedv2", "monitorremoved"].includes(event.name))
                settle.restart();
        }
    }
    // A content item ensures a buffer is committed even for an input-empty,
    // completely transparent reservation surface.
    Item {
        width: 1
        height: 1
    }
    Process {
        id: readWorkarea
        command: ["hyprctl", "-j", "monitors"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const monitor = JSON.parse(text).find(m => m.name === reservation.screen.name);
                    const total = monitor?.reserved?.[1];
                    const own = reservation.measured ? reservation.exclusiveZone : 0;
                    if (typeof total === "number" && total >= own) {
                        reservation.otherSpace = Math.max(0, total - own);
                        reservation.measured = true;
                    }
                } catch (_) {}
            }
        }
    }
    Timer {
        id: settle
        interval: 150
        running: true
        onTriggered: reservation.remeasure()
    }
    Timer {
        // A low-frequency fallback detects unrelated layer-shell reservations.
        interval: 30000
        repeat: true
        running: true
        onTriggered: reservation.remeasure()
    }
}
