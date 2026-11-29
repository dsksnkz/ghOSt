import QtQuick
import Quickshell.Hyprland

// A special workspace (a Magic Workspace) is separate from activeWorkspace in
// Hyprland's IPC. Only the special workspace displayed on this output counts.
// Hyprland reports special workspaces by name (their id is null), so match on that.
QtObject {
    id: state
    required property var monitor
    property var workspaces: Hyprland.workspaces.values
    readonly property string specialName: monitor?.lastIpcObject?.specialWorkspace?.name ?? ""
    readonly property var special: specialName !== ""
        ? workspaces.find(workspace => workspace.name === specialName) ?? null : null
    readonly property bool active: !!monitor &&
        ((monitor.activeWorkspace?.hasFullscreen ?? false) || (special?.hasFullscreen ?? false))

    // Showing or hiding a special workspace only reaches lastIpcObject after a refresh.
    property Connections events: Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (["activespecial", "activespecialv2", "fullscreen", "closewindow", "movewindowv2"].includes(event.name)) {
                Hyprland.refreshMonitors();
                Hyprland.refreshWorkspaces();
            }
        }
    }
}
