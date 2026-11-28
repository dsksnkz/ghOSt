import QtQuick
import Quickshell
import Quickshell.Wayland

// Power menu from the top bar's power button: PowerFan full-screen over a blur
// (a Hyprland layer rule on "ghost-power"). Escape or a click outside closes it.
PanelWindow {
    id: window
    readonly property bool opened: Desk.panel === "session" && Desk.panelScreen === screen.name

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: "transparent"
    visible: opened || fan.backdrop > 0.001
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "ghost-power"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: opened ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    PowerFan {
        id: fan
        anchors.fill: parent
        focus: window.opened
        opened: window.opened
        d: Theme.scaleFor(window.screen)
        // The circle grows from the screen corner nearest the power button.
        mirrored: Desk.panelCenter > 0 && Desk.panelCenter < window.width / 2
        Keys.onEscapePressed: Desk.close()
        onCloseRequested: Desk.close()
        onLaunched: command => {
            Desk.launch(command);
            Desk.close();
        }
    }
}
