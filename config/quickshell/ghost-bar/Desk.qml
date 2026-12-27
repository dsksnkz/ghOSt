pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Networking
import Quickshell.Bluetooth
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import Quickshell.Services.Mpris
import "NetworkScanPolicy.js" as ScanPolicy

Singleton {
    id: root
    property string panel: ""
    property string panelScreen: ""
    property bool airplaneMode: false
    property real panelX: 0
    property real panelCenter: 0          // Centre x of the bar button that opened the panel.
    property string notice: ""
    property string performanceMetric: "cpu"
    property var weatherSummary: ({
            condition: "unknown",
            temperature: null
        })
    property bool settingsRequested: false
    property string settingsPage: "general"
    signal settingsNavigationRequested
    property bool networkSettingsVisible: false
    property string screenshotPath: ""
    property string screenshotScreen: ""
    property var screenshotThumbRect: ({x: 0, y: 0, width: 0, height: 0})
    // Screenshot previews linger for 10 seconds before fading out of the rail.
    property int screenshotTimeout: 10000
    function showScreenshot(path, screenName) {
        if (!path)
            return;
        screenshotPath = path;
        screenshotScreen = screenName || "";
        screenshotExpiry.restart();
    }
    function dismissScreenshot() {
        screenshotExpiry.stop();
        screenshotPath = "";
        screenshotScreen = "";
    }
    function openScreenshot() {
        if (!screenshotPath)
            return;
        const path = screenshotPath;
        close();
        dismissScreenshot();
        Quickshell.execDetached(["xdg-open", path]);
    }
    function cropScreenshot() {
        if (!screenshotPath)
            return;
        const path = screenshotPath;
        const screen = screenshotScreen;
        close();
        dismissScreenshot();
        cropProcess.pendingPath = path;
        cropProcess.pendingScreen = screen;
        cropProcess.command = [
            "satty", "--filename", path, "--output-filename", path,
            "--initial-tool", "crop", "--actions-on-enter", "save-to-file",
            "--early-exit", "save", "--floating-hack", "--disable-notifications"
        ];
        cropProcess.running = true;
    }
    function deleteScreenshot() {
        if (!screenshotPath)
            return;
        const path = screenshotPath;
        close();
        dismissScreenshot();
        deleteProcess.command = ["rm", "--", path];
        deleteProcess.running = true;
    }
    Process {
        id: cropProcess
        property string pendingPath: ""
        property string pendingScreen: ""
        onExited: code => {
            if (code === 0 && pendingPath !== "")
                root.showScreenshot(pendingPath, pendingScreen);
            else if (code !== 0)
                root.notice = "Could not crop screenshot";
            pendingPath = "";
            pendingScreen = "";
        }
    }
    Process {
        id: deleteProcess
        onExited: code => {
            if (code !== 0)
                root.notice = "Could not delete screenshot";
        }
    }
    Timer {
        id: screenshotExpiry
        objectName: "screenshot-expiry"
        interval: root.screenshotTimeout
        onTriggered: root.dismissScreenshot()
    }
    function openSettings(screenName, page = "general") {
        panelScreen = screenName;
        panel = "";
        settingsPage = page;
        settingsRequested = true;
        settingsNavigationRequested();
    }
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var audio: sink?.audio ?? null
    readonly property int volume: audio ? Math.round(audio.volume * 100) : 0
    readonly property bool muted: audio?.muted ?? false
    readonly property var battery: UPower.displayDevice
    readonly property bool hasBattery: battery?.isLaptopBattery ?? false
    readonly property int charge: hasBattery ? Math.round(battery.percentage * 100) : 0
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property var wifi: Networking.devices.values.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property bool networkScanRequested: ScanPolicy.shouldScan({
        wifiAvailable: wifi !== null,
        wifiEnabled: Networking.wifiEnabled,
        panel: panel,
        networkSettingsVisible: networkSettingsVisible
    })
    readonly property var wired: Networking.devices.values.find(d => d.type === DeviceType.Wired && d.connected) ?? null
    readonly property var network: wifi?.networks.values.find(n => n.connected) ?? null
    readonly property string networkName: wired ? "Ethernet" : network ? network.name : Networking.wifiEnabled ? "Not connected" : "Wi-Fi off"
    readonly property bool connected: !!wired || !!network
    readonly property var player: Mpris.players.values.find(p => p.playbackState === MprisPlaybackState.Playing) ?? Mpris.players.values[0] ?? null
    readonly property bool playing: player?.playbackState === MprisPlaybackState.Playing
    readonly property var now: clock.date
    readonly property int activeWorkspace: Hyprland.focusedWorkspace?.id ?? 1
    property SystemClock clock: SystemClock {
        // Every clock readout is HH:mm; avoid rebinding the desktop each second.
        precision: SystemClock.Minutes
    }
    PwObjectTracker {
        objects: root.sink ? [root.sink] : []
    }
    property string switcherScreen: ""
    signal switcherStepped(int direction)
    signal switcherConfirmed
    // Super+Tab opens the overview on the current desktop and closes it again.
    // It never changes desktop by itself: Enter or a click does.
    function openSwitcher(screenName, direction) {
        if (switcherScreen) {
            closeSwitcher();
            return;
        }
        close();
        switcherScreen = screenName;
    }
    function superScroll(direction) {
        if (switcherScreen)
            switcherStepped(direction);
        else
            Quickshell.execDetached(["python3", Quickshell.shellPath("workspace_scroll.py"), String(direction)]);
    }
    function closeSwitcher() {
        switcherScreen = "";
    }
    function toggle(name, screenName, x, center) {
        if (!["launcher", "audio", "calendar", "network", "bluetooth", "battery", "media", "session", "context", "screenshot", "clipboard"].includes(name))
            return;
        if (panel === name && panelScreen === screenName) {
            close();
            return;
        }
        if (panel === "screenshot" && name !== "screenshot" && screenshotPath !== "")
            screenshotExpiry.restart();
        if (name === "screenshot" && screenshotPath !== "")
            screenshotExpiry.stop();
        panelScreen = screenName;
        panelX = x;
        panelCenter = center ?? 0;
        notice = "";
        panel = name;
    }
    function close() {
        if (panel === "screenshot" && screenshotPath !== "")
            screenshotExpiry.restart();
        panel = "";
        switcherScreen = "";
        settingsRequested = false;
    }
    function setVolume(value) {
        if (audio)
            audio.volume = Math.max(0, Math.min(1, value));
    }
    function mute() {
        if (audio)
            audio.muted = !audio.muted;
    }
    function launch(args) {
        close();
        Quickshell.execDetached(args);
    }
    function setPerformanceMetric(value) {
        performanceMetric = value;
    }
    // A one-time panel-change assignment missed Settings entirely.
    // Bind demand to all visible network browsers and release it when hidden.
    Binding {
        target: root.wifi
        property: "scannerEnabled"
        value: root.networkScanRequested || scanLinger.running
        when: root.wifi !== null
    }
    // Scanning outlives a closing network browser by its fade: stopping at once
    // drops the networks it found and the closing menu collapsed mid-fade.
    Timer {
        id: scanLinger
        interval: 500
    }
    onNetworkScanRequestedChanged: if (!networkScanRequested)
        scanLinger.restart()
    function networkScanStatus() {
        return {
            available: wifi !== null,
            wifiEnabled: Networking.wifiEnabled,
            requested: networkScanRequested,
            scannerEnabled: wifi?.scannerEnabled ?? false,
            networkSettingsVisible: networkSettingsVisible
        };
    }
}
