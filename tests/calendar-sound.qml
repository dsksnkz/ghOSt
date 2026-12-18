import QtQuick
import QtTest
import Quickshell

// Offscreen calendar sound panel: levels, mute toggles, device cycling and EasyEffects.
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
            readonly property string directory: Quickshell.env("GHOST_CALENDAR_SOUND_DIR") || ""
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
            function test_sound() {
                try {
                    check();
                } catch (error) {
                    console.error("FAIL! sound: " + error.message + " " + error.stack);
                    throw error;
                }
            }
            function check() {
                Theme.reducedMotion = true;
                calendar.beginReveal();
                wait(250);
                compare(calendar.elapsed, 1500);

                const sound = findChild(calendar, "calendar-sound-panel");
                verify(sound, "sound panel exists");
                let state = JSON.parse(calendar.status()).sound;
                compare(state.outputVolume, 62);
                compare(state.outputMuted, false);
                compare(state.outputDevice, "Headphones");
                compare(state.outputDevices, 2);
                compare(state.inputVolume, 80);
                compare(state.inputMuted, false);
                compare(state.inputDevice, "WO Mic (iPhone)");
                compare(state.inputDevices, 2);
                compare(state.easyeffects, "active");
                compare(state.preset, "Bass Enhancing + Perfect EQ");
                compare(state.presets, 5);
                compare(findChild(calendar, "sound-output-slider").value, 62);
                compare(findChild(calendar, "sound-input-slider").value, 80);
                compare(findChild(calendar, "sound-ee-preset").label, "Bass Enhancing + Perfect EQ");
                capture("calendar-sound");

                // Levels and mute keys drive the fixture state.
                sound.setOutputVolume(35);
                compare(JSON.parse(calendar.status()).sound.outputVolume, 35);
                compare(findChild(calendar, "sound-output-slider").value, 35);
                sound.toggleOutputMute();
                state = JSON.parse(calendar.status()).sound;
                compare(state.outputMuted, true);
                compare(findChild(calendar, "sound-output-mute").color, Qt.rgba(0x2c / 255, 0x2c / 255, 0x2c / 255, 1));
                sound.toggleOutputMute();
                sound.setInputVolume(45);
                compare(findChild(calendar, "sound-input-slider").value, 45);
                sound.toggleInputMute();
                compare(JSON.parse(calendar.status()).sound.inputMuted, true);
                sound.toggleInputMute();

                // Device selectors cycle and wrap both ways.
                sound.cycleOutputDevice(1);
                compare(JSON.parse(calendar.status()).sound.outputDevice, "HDMI / DisplayPort 3 Output");
                sound.cycleOutputDevice(1);
                compare(JSON.parse(calendar.status()).sound.outputDevice, "Headphones");
                sound.cycleInputDevice(-1);
                compare(JSON.parse(calendar.status()).sound.inputDevice, "Headset Mono Microphone");
                sound.cycleInputDevice(1);
                compare(JSON.parse(calendar.status()).sound.inputDevice, "WO Mic (iPhone)");

                // EasyEffects bypass toggles without stopping the service.
                sound.toggleEasyEffects();
                state = JSON.parse(calendar.status()).sound;
                compare(state.easyeffects, "bypassed");
                compare(findChild(calendar, "sound-ee-switch").checked, false);
                sound.toggleEasyEffects();
                compare(JSON.parse(calendar.status()).sound.easyeffects, "active");
                compare(findChild(calendar, "sound-ee-switch").checked, true);

                // Presets step and wrap.
                sound.cyclePreset(1);
                compare(JSON.parse(calendar.status()).sound.preset, "Dolby Atmos");
                sound.cyclePreset(1);
                compare(JSON.parse(calendar.status()).sound.preset, "Laptop");
                sound.cyclePreset(1);
                compare(JSON.parse(calendar.status()).sound.preset, "live_eq");
                sound.cyclePreset(-1);
                compare(JSON.parse(calendar.status()).sound.preset, "Laptop");
                compare(findChild(calendar, "sound-ee-preset").label, "Laptop");
                console.info("PASS: calendar sound panel controls output, microphone, devices and EasyEffects");
            }
        }
    }
}
