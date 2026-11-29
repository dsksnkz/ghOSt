import QtQuick
import QtQuick.Controls as Controls
import Quickshell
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
    margins.top: Math.round(Motion.topMargin(page, reveal, implicitHeight) * factor)
    margins.left: page === "calendar" || page === "launcher" ? Math.round((screen.width - implicitWidth) / 2) : Math.round(Math.max(6, Math.min(screen.width - implicitWidth - 6, Desk.panelX)))
    implicitWidth: Math.round(Math.min(page === "launcher" ? 560 : page === "media" ? 420 : page === "network" || page === "bluetooth" || page === "battery" ? 430 : page === "context" ? 220 : 392, (screen.width - 12) / factor) * factor)
    implicitHeight: Math.ceil((content.implicitHeight + Motion.windowLead(page)) * factor)
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "ghost-panel"
    // Sliding popups emerge beneath the rail; other popups keep their layer.
    WlrLayershell.layer: page === "launcher" || page === "media" ? WlrLayer.Top : WlrLayer.Overlay
    WlrLayershell.keyboardFocus: !opened ? WlrKeyboardFocus.None : page === "launcher" ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand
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

    Behavior on reveal {
        NumberAnimation {
            duration: Motion.duration(panelWindow.page, Theme.reducedMotion, Theme.panel)
            // Quicker finish without the launcher's previous long easing tail.
            easing.type: panelWindow.page === "launcher" ? Easing.OutQuad : Easing.OutCubic
        }
    }
}
