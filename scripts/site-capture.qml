import QtQuick
import Quickshell
import Quickshell.Io

// Website asset renderer: real ghOSt components with sample data only.
ShellRoot {
    FloatingWindow {
        visible: true
        title: "ghOSt Settings"
        implicitWidth: 1024
        implicitHeight: 699
        color: "#0b0b0c"
        Item {
            id: stage
            anchors.fill: parent
            property string scene: ""
            Rail {
                id: rail
                visible: stage.scene === "rail"
                width: 1920
                height: Theme.railHeight
                previewMode: true
                fixtureMedia: true
            }
            G2Surface {
                id: calendarFrame
                visible: stage.scene === "calendar"
                width: Theme.calendarWidth(1920, 1080)
                height: Math.round(width * Theme.calendarPlaneHeight / Theme.calendarPlaneWidth)
                radius: Theme.outerRadius
                color: "#0b0b0b"
                border.color: "#272727"
                border.width: 1
                CalendarPanel {
                    id: calendar
                    anchors.fill: parent
                    previewMode: true
                    active: false
                }
            }
            SettingsPanel {
                id: settings
                visible: stage.scene === "settings"
                width: 1024
                height: 699
                previewMode: true
            }
            G2Surface {
                id: launcherFrame
                visible: stage.scene === "launcher"
                width: 560
                height: launcher.implicitHeight + 32
                color: "#191919"
                radius: 22
                smoothing: 0.6
                border.width: 1
                border.color: "#333333"
                Launcher {
                    id: launcher
                    x: 16
                    y: 16
                    width: 528
                    previewMode: true
                }
            }
            G2Surface {
                id: mediaFrame
                visible: stage.scene === "media"
                width: 420
                height: media.implicitHeight
                radius: Theme.outerRadius
                color: "#0b0b0b"
                border.color: "#272727"
                border.width: 1
                MediaPanel {
                    id: media
                    width: parent.width
                    active: mediaFrame.visible
                }
            }
            // Wi-Fi, Bluetooth and battery menus in their flat frame.
            Repeater {
                model: ["network", "bluetooth", "battery"]
                Rectangle {
                    id: menuFrame
                    required property string modelData
                    objectName: "frame-" + modelData
                    visible: stage.scene === modelData
                    width: 430
                    height: loader.item ? loader.item.implicitHeight : 0
                    radius: Theme.outerRadius
                    color: "#0f0f0f"
                    border.width: 1
                    border.color: "#252525"
                    Loader {
                        id: loader
                        anchors.fill: parent
                        sourceComponent: menuFrame.modelData === "network" ? networkMenu : menuFrame.modelData === "bluetooth" ? bluetoothMenu : batteryMenu
                    }
                }
            }
            Component {
                id: networkMenu
                NetworkMenu {
                    previewMode: true
                    speed: ({down: 48.2, up: 11.6})
                    networks: [
                        {name: "Studio", connected: true, rate: 866, dbm: -42},
                        {name: "Studio 5G", connected: false, rate: 1200, dbm: -51},
                        {name: "Corner Cafe", connected: false, rate: 144, dbm: -63},
                        {name: "Library Guest", connected: false, rate: 65, dbm: -68},
                        {name: "Flat 4B", connected: false, rate: 300, dbm: -71},
                        {name: "Printer-Direct", connected: false, rate: 65, dbm: -74},
                        {name: "Neighbour", connected: false, rate: 144, dbm: -79}
                    ]
                }
            }
            Component {
                id: bluetoothMenu
                BluetoothMenu { previewMode: true }
            }
            Component {
                id: batteryMenu
                BatteryMenu { previewMode: true }
            }
            // The power menu, drawn without its blur; the capture script adds the blurred desktop.
            PowerFan {
                id: power
                visible: stage.scene === "power"
                width: 1920
                height: 1080
                opened: visible
            }
            SwitcherScene {
                id: switcher
                visible: stage.scene === "switcher"
                width: 1920
                height: 1080
                previewMode: true
                open: visible
            }
        }
        IpcHandler {
            target: "site"
            function frame(scene: string, path: string): void {
                stage.scene = scene;
                let item = rail;
                if (scene === "calendar") {
                    calendar.elapsed = 1500;
                    calendar.order = [2, 0, 4, 1, 3, 5];
                    calendar.readings = {gpu: 34, cpu: 22, memory: 46, processor: 2800, maximum: 4600};
                    item = calendarFrame;
                } else if (scene === "settings") {
                    settings.choose("general");
                    item = settings;
                } else if (scene === "launcher") {
                    launcher.query = "e";
                    item = launcherFrame;
                } else if (scene === "media") {
                    item = mediaFrame;
                } else if (scene === "switcher") {
                    item = switcher;
                } else if (scene === "power") {
                    item = power;
                } else if (["network", "bluetooth", "battery"].includes(scene)) {
                    for (let i = 0; i < stage.children.length; i++)
                        if (stage.children[i].objectName === "frame-" + scene)
                            item = stage.children[i];
                }
                settle.item = item;
                settle.path = path;
                settle.restart();
            }
            function stop(): void { Qt.quit(); }
        }
        // Gives motion, images and blur passes time to settle before the grab.
        Timer {
            id: settle
            property var item
            property string path
            interval: 1400
            onTriggered: item.grabToImage(result => result.saveToFile(path),
                Qt.size(Math.round(item.width * 2), Math.round(item.height * 2)))
        }
    }
}
