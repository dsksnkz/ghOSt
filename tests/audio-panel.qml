import QtQuick
import QtTest
import Quickshell

// Standalone sound popup: the calendar audio controls plus mixer/Settings links.
ShellRoot {
    FloatingWindow {
        visible: true
        implicitWidth: 392
        implicitHeight: 340
        color: "#0f0f0f"
        TestCase {
            id: test
            visible: true
            anchors.fill: parent
            property bool saved: false
            readonly property string directory: Quickshell.env("GHOST_AUDIO_PANEL_DIR") || ""
            property int settingsRequests: 0
            property int mixerRequests: 0
            PanelContent {
                id: panel
                width: 392
                height: implicitHeight
                previewMode: true
                onSettingsPreviewRequested: test.settingsRequests++
                popup: QtObject {
                    property string page: "audio"
                    property bool opened: true
                    property real reveal: 1
                }
            }
            function capture(name) {
                if (!directory)
                    return;
                saved = false;
                panel.grabToImage(result => saved = result.saveToFile(directory + "/" + name + ".png"));
                tryCompare(test, "saved", true, 2000);
            }
            function test_audio_popup() {
                try {
                    check();
                } catch (error) {
                    console.error("FAIL! audio popup: " + error.message + " " + error.stack);
                    throw error;
                }
            }
            function check() {
                Theme.reducedMotion = true;
                tryVerify(() => findChild(panel, "panel-sound") !== null, 1000);
                const sound = findChild(panel, "panel-sound");
                verify(sound, "standalone SoundPanel exists");
                compare(sound.showActions, true);
                compare(sound.height, 278);
                compare(findChild(panel, "sound-output-slider").available, true);
                compare(findChild(panel, "sound-input-slider").value, 80);
                verify(findChild(sound, "sound-ee-switch").checked);
                const actions = findChild(sound, "sound-actions");
                verify(actions.visible);
                sound.mixerRequested.connect(() => test.mixerRequests++);
                const mixer = findChild(sound, "sound-open-mixer");
                const settings = findChild(sound, "sound-open-settings");
                compare(mixer.text, "Volume mixer");
                compare(settings.text, "Sound settings");
                mouseClick(mixer);
                compare(test.mixerRequests, 1);
                mouseClick(settings);
                compare(test.settingsRequests, 1);
                capture("audio-panel");
                console.info("PASS: standalone sound popup reuses calendar audio controls with mixer and settings actions");
            }
        }
    }
}
