import QtQuick
import QtQuick.Controls as Controls
import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth
import Quickshell.Hyprland
import Quickshell.Networking
import Quickshell.Services.UPower
import Quickshell.Wayland
import "PanelMotion.js" as Motion

PanelWindow {
    id: panelWindow

    property var companion
    property bool managedFocus: false
    property string page: ""
    property bool opened: false
    property real reveal: revealGate.open ? 1 : 0
    readonly property bool screenshotMenuOpen: opened && page === "screenshot"

    function cursorOutsideScreenshotUnion(globalX, globalY) {
        const thumb = Desk.screenshotThumbRect;
        if (!thumb || !(thumb.width > 0) || !(thumb.height > 0))
            return false;
        const localX = globalX - screen.x;
        const localY = globalY - screen.y;
        const left = Math.min(thumb.x, margins.left);
        const top = Math.min(thumb.y, margins.top);
        const right = Math.max(thumb.x + thumb.width, margins.left + width);
        const bottom = Math.max(thumb.y + thumb.height, margins.top + height);
        return localX < left || localX > right || localY < top || localY > bottom;
    }

    function syncPanel() {
        const show = Desk.panel !== "" && Desk.panel !== "calendar" && Desk.panel !== "session" && Desk.panelScreen === screen.name;
        if (show)
            page = Desk.panel;

        opened = show;
    }

    onOpenedChanged: {
        Qt.callLater(() => {
            if (opened)
                content.focusPage();

            if (!panelWindow.managedFocus)
                focusGrab.active = opened;
        });
    }
    Component.onCompleted: syncPanel()
    readonly property real factor: Theme.scaleFor(screen)
    margins.top: {
        if (page === "launcher") {
            // The closed bar (44 + 32 padding) is centred vertically; results
            // extend the window downward while the search bar stays put.
            // Do not read implicitHeight here: it animates on every result
            // change and rebinding margins reconfigures the surface each frame.
            return Math.max(6, Math.round((screen.height - 76 * factor) / 2));
        }
        if (page === "clipboard")
            return Math.max(6, Math.round((screen.height - implicitHeight) / 2));
        return Math.round(Motion.topMargin(page, reveal, implicitHeight) * factor);
    }
    margins.left: page === "calendar" || page === "launcher" || page === "clipboard" ? Math.round((screen.width - implicitWidth) / 2) : Math.round(Math.max(6, Math.min(screen.width - implicitWidth - 6, Desk.panelX)))
    implicitWidth: Math.round(Math.min(page === "launcher" ? 560 : page === "clipboard" ? Theme.clipboardWidth : page === "media" ? 420 : page === "screenshot" ? 180 : page === "network" || page === "bluetooth" || page === "battery" ? 430 : page === "context" ? 220 : 392, (screen.width - 12) / factor) * factor)
    implicitHeight: Math.ceil(Motion.windowHeight(page, content.implicitHeight + Motion.windowLead(page)) * factor)
    // The launcher's window is already full-size; keep input to the visible
    // bar/results so the transparent area below never swallows clicks.
    mask: Region {
        width: panelWindow.width
        height: panelWindow.page === "launcher" ? Math.ceil(content.implicitHeight * panelWindow.factor) : panelWindow.height
    }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "ghost-panel"
    // Media stays beneath the rail; Spotlight-style panels sit above everything.
    WlrLayershell.layer: page === "media" ? WlrLayer.Top : WlrLayer.Overlay
    WlrLayershell.keyboardFocus: !opened ? WlrKeyboardFocus.None : page === "launcher" || page === "clipboard" ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand
    color: "transparent"
    visible: opened || reveal > 0.001

    Connections {
        function onPanelChanged() {
            panelWindow.syncPanel();
        }

        function onPanelScreenChanged() {
            panelWindow.syncPanel();
        }

        target: Desk
    }

    anchors {
        top: true
        left: true
    }

    HyprlandFocusGrab {
        id: focusGrab

        windows: panelWindow.companion ? [panelWindow, panelWindow.companion] : [panelWindow]
        onCleared: {
            if (!panelWindow.managedFocus) {
                Qt.callLater(Desk.close);
            }
        }
    }

    // Start the motion after the window has mapped and built its content.
    RevealGate {
        id: revealGate
        target: panelWindow.opened
    }
    Scaled {
        factor: panelWindow.factor
        PanelContent {
            id: content

            y: Motion.windowLead(panelWindow.page)
            width: parent.width
            height: implicitHeight
            popup: panelWindow
        }
    }

    Timer {
        interval: 50
        repeat: true
        running: panelWindow.screenshotMenuOpen
        onTriggered: {
            if (!screenshotCursor.running) {
                screenshotCursor.command = ["hyprctl", "cursorpos", "-j"];
                screenshotCursor.running = true;
            }
        }
    }
    Process {
        id: screenshotCursor
        stdout: StdioCollector {
            onStreamFinished: {
                if (!panelWindow.screenshotMenuOpen)
                    return;
                try {
                    const pos = JSON.parse(text);
                    if (Number.isFinite(pos.x) && Number.isFinite(pos.y)
                            && panelWindow.cursorOutsideScreenshotUnion(pos.x, pos.y))
                        Desk.close();
                } catch (_) {}
            }
        }
    }

    Behavior on reveal {
        NumberAnimation {
            duration: Motion.duration(panelWindow.page, Theme.reducedMotion, Theme.panel)
            // Quicker finish without the launcher's previous long easing tail.
            easing.type: panelWindow.page === "launcher" || panelWindow.page === "clipboard" ? Easing.OutQuad : Easing.OutCubic
        }
    }
}
