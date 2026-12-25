import QtQuick
import Quickshell

ShellRoot {
    Component.onCompleted: Qt.callLater(validate)
    function validate() {
        const files = ["SettingsPanel.qml", "CalendarPanel.qml", "SoundPanel.qml",
            "MusicBar.qml", "SwitcherScene.qml", "SwitcherPreview.qml", "WorkspaceSwitcher.qml", "MediaPanel.qml", "PanelContent.qml", "OsdState.qml", "IntroWindow.qml", "shell.qml", "lock.qml", "Panel.qml", "Bar.qml", "Rail.qml", "ScreenshotPreview.qml", "RailReservation.qml", "CalendarWindow.qml", "NotificationToast.qml", "SettingsWindow.qml", "Scaled.qml", "lock/LockScene.qml", "NetworkMenu.qml", "BluetoothMenu.qml", "DisplayBrightness.qml", "AirPods.qml", "ListeningMode.qml", "MenuToggle.qml", "BatteryMenu.qml", "PowerMenu.qml", "PowerFan.qml", "FullscreenOsd.qml"];
        for (const file of files) {
            const component = Qt.createComponent(Qt.resolvedUrl(file));
            if (component.status !== Component.Ready) {
                console.error(file + ": " + component.errorString());
                Qt.exit(1);
                return;
            }
        }
        console.log("PASS: production surfaces compile without instantiating windows or actions");
        Qt.quit();
    }
}
