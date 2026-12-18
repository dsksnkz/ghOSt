import QtQuick
import QtTest
import Quickshell

// Offscreen calendar system column: meters, service rows, captions and bars.
ShellRoot {
    FloatingWindow {
        visible: true
        implicitWidth: 820
        implicitHeight: 380
        TestCase {
            id: test
            visible: true
            anchors.fill: parent
            property bool saved: false
            readonly property string directory: Quickshell.env("GHOST_CALENDAR_SYSTEM_DIR") || ""
            Rectangle {
                id: frame
                anchors.fill: parent
                color: "#0f0f0f"
                CalendarPanel {
                    id: calendar
                    objectName: "calendar"
                    width: 820
                    height: 380
                    previewMode: true
                    active: true
                }
            }
            function capture(name) {
                if (!directory)
                    return;
                saved = false;
                frame.grabToImage(result => saved = result.saveToFile(directory + "/" + name + ".png"));
                tryCompare(test, "saved", true, 2000);
            }
            function test_system() {
                try {
                    check();
                } catch (error) {
                    console.error("FAIL! system: " + error.message + " " + error.stack);
                    throw error;
                }
            }
            function check() {
                Theme.reducedMotion = true;
                calendar.beginReveal();
                wait(250);
                compare(calendar.elapsed, 1500);

                const system = JSON.parse(calendar.status()).system;
                compare(system.memory, "9.92 GB of 16 GB used");
                compare(system.storage, "240.64 GB of 512 GB used");
                verify(Math.abs(system.storageLevel - 47) < .1);
                compare(system.cpu, 23);
                compare(system.network, "Studio");
                compare(system.bluetooth, "AirPods Pro");
                compare(system.battery, 76);
                compare(system.batteryText, "On battery · 5h 20m left");
                const rendering = calendar.renderingStatus();
                compare(rendering.meters.length, 3);
                for (const meter of rendering.meters) {
                    compare(meter.backend, "static");
                    compare(meter.moving, false);
                }
                compare(findChild(calendar, "system-wifi").value, "Studio");
                compare(findChild(calendar, "system-bluetooth").value, "AirPods Pro");
                compare(findChild(calendar, "system-battery").value, "76%");
                capture("calendar-system");

                // New telemetry updates the rows, bars and captions.
                calendar.readings = {
                    cpu: 50,
                    gpu: 2,
                    memory: 50,
                    memoryUsed: 8 * 1073741824,
                    memoryTotal: 16 * 1073741824,
                    storageUsed: 128 * 1073741824,
                    storageTotal: 512 * 1073741824,
                    processor: 2100,
                    maximum: 4500
                };
                const updated = JSON.parse(calendar.status()).system;
                compare(updated.memory, "8.00 GB of 16 GB used");
                compare(updated.storage, "128.00 GB of 512 GB used");
                verify(Math.abs(updated.storageLevel - 25) < .1);
                compare(updated.cpu, 50);
                const cpu = findChild(calendar, "system-cpu");
                wait(50);
                verify(Math.abs(findChild(calendar, "system-memory").shown - .5) < .01);
                verify(Math.abs(findChild(calendar, "system-storage").shown - .25) < .01);
                verify(Math.abs(cpu.shown - .5) < .01);

                // Clicking CPU still swaps between utilization and clock.
                calendar.clockMetric = true;
                compare(cpu.title, "CPU clock");
                compare(cpu.value, 2100);
                verify(Math.abs(cpu.shown - 2100 / 4500) < .01);
                calendar.clockMetric = false;

                // Unknown telemetry degrades to dashes and hides captions.
                calendar.readings = {};
                const empty = JSON.parse(calendar.status()).system;
                compare(empty.memory, "");
                compare(empty.storage, "");
                compare(empty.cpu, null);
                compare(findChild(calendar, "system-battery").value, "76%");
                console.info("PASS: calendar system rows show telemetry, bars and service labels");
            }
        }
    }
}
