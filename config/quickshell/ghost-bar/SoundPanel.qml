import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire

// Right column of the calendar popup: flat sound controls on the same plane.
// Output and microphone levels, device cycling and EasyEffects bypass/presets.
Item {
    id: sound
    objectName: "calendar-sound"

    property bool active: false
    property bool previewMode: false
    property bool fixtureMode: false
    // Standalone popup adds links that would crowd the calendar column.
    property bool showActions: false
    implicitHeight: showActions ? 278 : 244
    signal mixerRequested
    signal settingsRequested

    // Sample state for the isolated preview/tests; never touches real audio.
    property real fixtureOutput: 62
    property bool fixtureOutputMuted: false
    property int fixtureOutputIndex: 0
    property real fixtureInput: 80
    property bool fixtureInputMuted: false
    property int fixtureInputIndex: 0
    property bool fixtureEeRunning: true
    property bool fixtureEeBypassed: false
    property int fixturePresetIndex: 2
    readonly property var fixtureOutputs: [
        {name: "alsa_output.headphones", description: "Headphones"},
        {name: "alsa_output.hdmi3", description: "HDMI / DisplayPort 3 Output"}
    ]
    readonly property var fixtureInputs: [
        {name: "womic_iphone", description: "WO Mic (iPhone)"},
        {name: "alsa_input.headset", description: "Headset Mono Microphone"}
    ]
    readonly property var fixturePresets: [
        "live_eq",
        "Perfect EQ",
        "Bass Enhancing + Perfect EQ",
        "Dolby Atmos",
        "Laptop"
    ]

    // Live PipeWire state; the default sink is already tracked by Desk.
    readonly property var outputNode: fixtureMode ? null : Desk.sink
    readonly property var inputNode: fixtureMode ? null : Pipewire.defaultAudioSource
    readonly property var outputAudio: outputNode?.audio ?? null
    readonly property var inputAudio: inputNode?.audio ?? null
    PwObjectTracker {
        objects: sound.inputNode ? [sound.inputNode] : []
    }
    // EasyEffects virtual nodes are implementation details, not user devices.
    function usable(node) {
        if (!node)
            return false;
        const properties = node.properties || {};
        const virtual = properties["node.virtual"];
        if (virtual === true || virtual === "true")
            return false;
        return node.name !== "easyeffects_sink" && node.name !== "easyeffects_source"
            && !String(node.name || "").startsWith("ghost_multi_");
    }
    readonly property var liveOutputs: Pipewire.nodes.values.filter(n => !n.isStream && n.isSink && n.audio && usable(n))
    readonly property var liveInputs: Pipewire.nodes.values.filter(n => !n.isStream && !n.isSink && n.audio && usable(n))
    readonly property var outputDevices: fixtureMode ? fixtureOutputs : liveOutputs
    readonly property var inputDevices: fixtureMode ? fixtureInputs : liveInputs
    readonly property int outputIndex: {
        if (fixtureMode)
            return Math.max(0, Math.min(outputDevices.length - 1, fixtureOutputIndex));
        const index = outputDevices.indexOf(Pipewire.defaultAudioSink);
        return index < 0 ? 0 : index;
    }
    readonly property int inputIndex: {
        if (fixtureMode)
            return Math.max(0, Math.min(inputDevices.length - 1, fixtureInputIndex));
        const index = inputDevices.indexOf(Pipewire.defaultAudioSource);
        return index < 0 ? 0 : index;
    }
    function shortName(node) {
        let text = node?.description || node?.name || "";
        text = text.replace(/\s*\((Stereo|Mono)\)\s*$/i, "");
        const trimmed = text.match(/(?:HD Audio|Audio)\s+(.+)$/);
        if (trimmed)
            text = trimmed[1];
        return text;
    }
    readonly property string outputDevice: outputDevices.length ? shortName(outputDevices[outputIndex]) : "No output"
    readonly property string inputDevice: inputDevices.length ? shortName(inputDevices[inputIndex]) : "No input"

    readonly property bool outputAvailable: fixtureMode || !!outputAudio
    readonly property bool inputAvailable: fixtureMode || !!inputAudio
    readonly property int outputVolume: fixtureMode ? Math.round(fixtureOutput) : outputAudio ? Math.round(Math.max(0, Math.min(1, outputAudio.volume)) * 100) : 0
    readonly property bool outputMuted: fixtureMode ? fixtureOutputMuted : outputAudio?.muted ?? false
    readonly property int inputVolume: fixtureMode ? Math.round(fixtureInput) : inputAudio ? Math.round(Math.max(0, Math.min(1, inputAudio.volume)) * 100) : 0
    readonly property bool inputMuted: fixtureMode ? fixtureInputMuted : inputAudio?.muted ?? false

    // EasyEffects (8.x) exposes a small CLI over its local service socket.
    // Only query it while the service is running; otherwise the CLI would
    // launch the full application.
    property bool liveEeRunning: false
    property bool liveEeBypassed: false
    property string liveEePreset: ""
    property var livePresets: []
    readonly property bool eeRunning: fixtureMode ? fixtureEeRunning : liveEeRunning
    readonly property bool eeBypassed: fixtureMode ? fixtureEeBypassed : liveEeBypassed
    readonly property bool eeActive: eeRunning && !eeBypassed
    readonly property var presets: fixtureMode ? fixturePresets : livePresets
    readonly property string eePreset: fixtureMode ? (fixturePresets[fixturePresetIndex] || fixturePresets[0]) : liveEePreset
    readonly property string eeStatus: !eeRunning ? "Off" : eeBypassed ? "Bypassed" : "Active"

    function parsePresets(text) {
        return String(text).split("\n").map(line => line.trim()).filter(line => line.length > 0);
    }
    function acceptRefresh(line) {
        const parts = String(line).split("\t");
        if (parts[0] === "RUNNING" && (parts[1] === "1" || parts[1] === "2")) {
            liveEeRunning = true;
            liveEeBypassed = parts[1] === "1";
            if (parts[2])
                liveEePreset = parts.slice(2).join("\t");
        } else if (parts[0] === "STOPPED") {
            liveEeRunning = false;
            liveEeBypassed = false;
            if (parts[2])
                liveEePreset = parts.slice(2).join("\t");
        }
    }
    // The local service socket is the reliable sign that EasyEffects is active;
    // invoking its CLI without a running server would open the whole app.
    readonly property string refreshScript: [
        "sock=\"${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/EasyEffectsServer\"",
        "if [ -S \"$sock\" ] && command -v easyeffects >/dev/null 2>&1; then",
        "  b=$(timeout 2 easyeffects --bypass 3 2>/dev/null | tr -d '\\r\\n')",
        "  if [ \"$b\" = \"1\" ] || [ \"$b\" = \"2\" ]; then",
        "    p=$(timeout 2 easyeffects -a output 2>/dev/null | head -1 | tr -d '\\r')",
        "    printf 'RUNNING\\t%s\\t%s\\n' \"$b\" \"$p\"",
        "    exit 0",
        "  fi",
        "fi",
        "p=$(sed -n 's/^lastLoadedOutputPreset=//p' \"${XDG_CONFIG_HOME:-$HOME/.config}/easyeffects/db/easyeffectsrc\" 2>/dev/null | head -1)",
        "printf 'STOPPED\\t\\t%s\\n' \"$p\""
    ].join("\n")
    // Preset names are the JSON filenames in EasyEffects' output preset folders.
    readonly property string presetsScript: [
        "for d in \"${XDG_DATA_HOME:-$HOME/.local/share}/easyeffects/output\" \"${XDG_CONFIG_HOME:-$HOME/.config}/easyeffects/output\" /usr/share/easyeffects/output; do",
        "  [ -d \"$d\" ] || continue",
        "  for f in \"$d\"/*.json; do",
        "    [ -f \"$f\" ] || continue",
        "    b=${f##*/}; b=${b%.json}; printf '%s\\n' \"$b\"",
        "  done",
        "done | sort -u"
    ].join("\n")
    function refresh() {
        if (fixtureMode || refreshProcess.running)
            return;
        refreshProcess.running = true;
    }
    function loadPresets() {
        if (fixtureMode || presetsProcess.running)
            return;
        presetsProcess.running = true;
    }
    function scheduleRefresh(delay) {
        actionRefresh.interval = delay;
        actionRefresh.restart();
    }
    onActiveChanged: {
        if (active && !fixtureMode) {
            loadPresets();
            refresh();
        }
    }
    Component.onCompleted: if (active && !fixtureMode) {
        loadPresets();
        refresh();
    }

    function setOutputVolume(value) {
        const next = Math.max(0, Math.min(100, Math.round(Number(value))));
        if (fixtureMode) {
            fixtureOutput = next;
            return;
        }
        if (outputAudio)
            outputAudio.volume = next / 100;
    }
    function toggleOutputMute() {
        if (fixtureMode) {
            fixtureOutputMuted = !fixtureOutputMuted;
            return;
        }
        if (outputAudio)
            outputAudio.muted = !outputAudio.muted;
    }
    function setInputVolume(value) {
        const next = Math.max(0, Math.min(100, Math.round(Number(value))));
        if (fixtureMode) {
            fixtureInput = next;
            return;
        }
        if (inputAudio)
            inputAudio.volume = next / 100;
    }
    function toggleInputMute() {
        if (fixtureMode) {
            fixtureInputMuted = !fixtureInputMuted;
            return;
        }
        if (inputAudio)
            inputAudio.muted = !inputAudio.muted;
    }
    function cycleOutputDevice(step) {
        if (fixtureMode) {
            const total = fixtureOutputs.length;
            fixtureOutputIndex = (fixtureOutputIndex + step + total) % total;
            return;
        }
        const list = liveOutputs;
        if (list.length < 2)
            return;
        const index = Math.max(0, list.indexOf(Pipewire.defaultAudioSink));
        Pipewire.preferredDefaultAudioSink = list[(index + step + list.length) % list.length];
    }
    function cycleInputDevice(step) {
        if (fixtureMode) {
            const total = fixtureInputs.length;
            fixtureInputIndex = (fixtureInputIndex + step + total) % total;
            return;
        }
        const list = liveInputs;
        if (list.length < 2)
            return;
        const index = Math.max(0, list.indexOf(Pipewire.defaultAudioSource));
        Pipewire.preferredDefaultAudioSource = list[(index + step + list.length) % list.length];
    }
    function toggleEasyEffects() {
        if (fixtureMode) {
            fixtureEeBypassed = !fixtureEeBypassed;
            return;
        }
        if (!liveEeRunning) {
            liveEeRunning = true;
            liveEeBypassed = false;
            Quickshell.execDetached(["easyeffects", "--service-mode", "--hide-window"]);
            scheduleRefresh(1400);
            return;
        }
        liveEeBypassed = !liveEeBypassed;
        Quickshell.execDetached(["timeout", "3", "easyeffects", "--bypass", liveEeBypassed ? "1" : "2"]);
        scheduleRefresh(450);
    }
    function cyclePreset(step) {
        const list = presets;
        if (!list.length || !eeRunning)
            return;
        const total = list.length;
        const current = Math.max(0, list.indexOf(eePreset));
        const index = (current + step + total) % total;
        if (fixtureMode) {
            fixturePresetIndex = index;
            return;
        }
        liveEePreset = list[index];
        Quickshell.execDetached(["timeout", "3", "easyeffects", "-l", list[index]]);
        scheduleRefresh(600);
    }
    function openEasyEffects() {
        if (fixtureMode)
            return;
        Quickshell.execDetached(["easyeffects"]);
    }
    function openMixer() {
        if (fixtureMode)
            mixerRequested();
        else
            Quickshell.execDetached(["pavucontrol"]);
    }
    function openSoundSettings() {
        settingsRequested();
    }
    function status() {
        return {
            outputVolume: Math.round(outputVolume),
            outputMuted: outputMuted,
            outputDevice: outputDevice,
            outputDevices: outputDevices.length,
            inputVolume: Math.round(inputVolume),
            inputMuted: inputMuted,
            inputDevice: inputDevice,
            inputDevices: inputDevices.length,
            easyeffects: eeRunning ? eeBypassed ? "bypassed" : "active" : "off",
            preset: eePreset,
            presets: presets.length
        };
    }

    Process {
        id: refreshProcess
        command: ["sh", "-c", sound.refreshScript]
        stdout: SplitParser {
            onRead: line => sound.acceptRefresh(line)
        }
    }
    Process {
        id: presetsProcess
        command: ["sh", "-c", sound.presetsScript]
        stdout: StdioCollector {
            onStreamFinished: sound.livePresets = sound.parsePresets(text)
        }
    }
    Timer {
        id: poll
        interval: 2500
        repeat: true
        running: sound.active && !sound.fixtureMode
        onTriggered: sound.refresh()
    }
    Timer {
        id: actionRefresh
        onTriggered: sound.refresh()
    }

    // EasyEffects uses the same rotating square switch as the rest of ghOSt.
    component SoundSwitch: SettingsToggle {
        id: toggle
    }
    component SoundSlider: Item {
        id: slider
        property real value: 0
        property bool available: true
        property bool dimmed: false
        property string hint: ""
        signal moved(real value)
        width: 236
        height: 18
        activeFocusOnTab: true
        opacity: available ? 1 : .38
        Accessible.role: Accessible.Slider
        Accessible.name: hint
        Keys.onLeftPressed: if (available)
            moved(Math.max(0, Math.round(value) - 2))
        Keys.onRightPressed: if (available)
            moved(Math.min(100, Math.round(value) + 2))
        function setFromX(x) {
            if (!available)
                return;
            moved(Math.round(Math.max(0, Math.min(1, x / width)) * 100));
        }
        Rectangle {
            anchors.fill: parent
            anchors.topMargin: 3
            anchors.bottomMargin: 3
            radius: 4
            color: "transparent"
            border.width: slider.activeFocus ? 1 : 0
            border.color: Theme.muted
        }
        Rectangle {
            y: 8
            width: parent.width
            height: 3
            radius: 1.5
            color: "#2e2e2e"
            Rectangle {
                width: Math.max(slider.value > 0 ? height : 0, parent.width * Math.max(0, Math.min(1, slider.value / 100)))
                height: parent.height
                radius: 1.5
                color: Theme.text
                opacity: slider.dimmed ? .45 : 1
            }
        }
        G2Surface {
            x: Math.max(0, Math.min(slider.width - width, slider.width * Math.max(0, Math.min(1, slider.value / 100)) - width / 2))
            y: 4
            width: 10
            height: 10
            radius: 5
            color: Theme.text
            opacity: slider.dimmed ? .6 : 1
            scale: area.pressed ? 1.15 : area.containsMouse ? 1.08 : 1
            Behavior on scale {
                NumberAnimation {
                    duration: Theme.reducedMotion ? 0 : Theme.fast
                }
            }
        }
        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            enabled: slider.available
            cursorShape: Qt.PointingHandCursor
            preventStealing: true
            onPressed: event => slider.setFromX(event.x)
            onPositionChanged: event => {
                if (pressed)
                    slider.setFromX(event.x);
            }
            onWheel: event => {
                slider.moved(Math.max(0, Math.min(100, Math.round(slider.value) + (event.angleDelta.y > 0 ? 2 : -2))));
                event.accepted = true;
            }
        }
    }
    component ArrowKey: Key {
        property string icon: "back"
        width: 24
        height: 24
        radius: 6
        color: "transparent"
        SvgIcon {
            anchors.centerIn: parent
            width: 11
            height: 11
            name: parent.icon
            opacity: .8
        }
    }
    component SelectorRow: Item {
        id: selector
        property string label: ""
        property bool canStep: true
        property string backHint: "Previous"
        property string forwardHint: "Next"
        signal stepped(int direction)
        width: 236
        height: 24
        opacity: canStep ? 1 : .45
        G2Surface {
            anchors.fill: parent
            radius: 6
            color: "#151515"
        }
        ArrowKey {
            anchors.left: parent.left
            icon: "back"
            hint: selector.backHint
            enabled: selector.canStep
            onClicked: selector.stepped(-1)
        }
        Label {
            x: 26
            width: parent.width - 52
            anchors.verticalCenter: parent.verticalCenter
            horizontalAlignment: Text.AlignHCenter
            text: selector.label
            font.pixelSize: 11
            color: selector.canStep ? Theme.text : Theme.muted
        }
        ArrowKey {
            anchors.right: parent.right
            icon: "forward"
            hint: selector.forwardHint
            enabled: selector.canStep
            onClicked: selector.stepped(1)
        }
    }

    // Output: mute key, level, device selector.
    Item {
        id: outputBlock
        width: parent.width
        height: 72
        Key {
            id: outputMuteKey
            objectName: "sound-output-mute"
            x: 0
            y: 0
            width: 24
            height: 24
            radius: 6
            color: sound.outputMuted ? "#2c2c2c" : "#151515"
            hint: sound.outputMuted ? "Unmute output" : (sound.outputAvailable ? "Mute output" : "No output device")
            enabled: sound.outputAvailable
            onClicked: sound.toggleOutputMute()
            SvgIcon {
                anchors.centerIn: parent
                width: 13
                height: 13
                name: sound.outputMuted ? "mute" : "volume"
            }
        }
        Label {
            x: 32
            y: 4
            text: "Output"
            font.pixelSize: 12
            color: Theme.text
        }
        Text {
            anchors.right: parent.right
            y: 4
            text: !sound.outputAvailable ? "—" : sound.outputMuted ? "Muted" : Math.round(sound.outputVolume) + "%"
            font.family: Theme.font
            font.pixelSize: 12
            color: sound.outputMuted || !sound.outputAvailable ? Theme.muted : Theme.text
            renderType: Text.QtRendering
        }
        SoundSlider {
            objectName: "sound-output-slider"
            y: 28
            width: parent.width
            value: sound.outputVolume
            available: sound.outputAvailable
            dimmed: sound.outputMuted
            hint: "Output volume"
            onMoved: value => sound.setOutputVolume(value)
        }
        SelectorRow {
            objectName: "sound-output-device"
            y: 48
            width: parent.width
            label: sound.outputDevice
            canStep: sound.outputDevices.length > 1
            backHint: "Previous output device"
            forwardHint: "Next output device"
            onStepped: direction => sound.cycleOutputDevice(direction)
        }
    }
    // Microphone: mute key, level, input selector.
    Item {
        id: inputBlock
        y: 78
        width: parent.width
        height: 72
        Key {
            id: inputMuteKey
            objectName: "sound-input-mute"
            x: 0
            y: 0
            width: 24
            height: 24
            radius: 6
            color: sound.inputMuted ? "#2c2c2c" : "#151515"
            hint: sound.inputMuted ? "Unmute microphone" : (sound.inputAvailable ? "Mute microphone" : "No input device")
            enabled: sound.inputAvailable
            onClicked: sound.toggleInputMute()
            SvgIcon {
                anchors.centerIn: parent
                width: 13
                height: 13
                name: sound.inputMuted ? "microphone-off" : "microphone"
            }
        }
        Label {
            x: 32
            y: 4
            text: "Microphone"
            font.pixelSize: 12
            color: Theme.text
        }
        Text {
            anchors.right: parent.right
            y: 4
            text: !sound.inputAvailable ? "—" : sound.inputMuted ? "Muted" : Math.round(sound.inputVolume) + "%"
            font.family: Theme.font
            font.pixelSize: 12
            color: sound.inputMuted || !sound.inputAvailable ? Theme.muted : Theme.text
            renderType: Text.QtRendering
        }
        SoundSlider {
            objectName: "sound-input-slider"
            y: 28
            width: parent.width
            value: sound.inputVolume
            available: sound.inputAvailable
            dimmed: sound.inputMuted
            hint: "Microphone volume"
            onMoved: value => sound.setInputVolume(value)
        }
        SelectorRow {
            objectName: "sound-input-device"
            y: 48
            width: parent.width
            label: sound.inputDevice
            canStep: sound.inputDevices.length > 1
            backHint: "Previous input device"
            forwardHint: "Next input device"
            onStepped: direction => sound.cycleInputDevice(direction)
        }
    }
    // EasyEffects: bypass switch, output preset selector, open button.
    Item {
        id: effectsBlock
        y: 160
        width: parent.width
        height: 80
        SvgIcon {
            x: 5
            y: 6
            width: 13
            height: 13
            name: "graphic-eq"
            opacity: .8
        }
        Label {
            x: 32
            y: 4
            text: "EasyEffects"
            font.pixelSize: 12
            color: Theme.text
        }
        Label {
            anchors.right: eeSwitch.left
            anchors.rightMargin: 8
            y: 5
            text: sound.eeStatus
            font.pixelSize: 10
            color: Theme.muted
        }
        SoundSwitch {
            id: eeSwitch
            objectName: "sound-ee-switch"
            anchors.right: parent.right
            y: 1
            checked: sound.eeActive
            hint: "Easy Effects"
            onToggled: sound.toggleEasyEffects()
        }
        SelectorRow {
            objectName: "sound-ee-preset"
            y: 28
            width: parent.width
            label: sound.eePreset || "No preset"
            canStep: sound.eeRunning && sound.presets.length > 1
            backHint: "Previous preset"
            forwardHint: "Next preset"
            onStepped: direction => sound.cyclePreset(direction)
        }
        Key {
            objectName: "sound-ee-open"
            y: 56
            width: parent.width
            height: 24
            radius: 6
            color: "#151515"
            text: "Open EasyEffects"
            icon: "open-in-new"
            iconSize: 11
            hint: "Open EasyEffects"
            fontSize: 11
            onClicked: sound.openEasyEffects()
        }
    }
    // Standalone popup: jump from quick levels to the full mixer or Settings.
    Row {
        objectName: "sound-actions"
        visible: sound.showActions
        y: 248
        width: parent.width
        height: 26
        spacing: 8
        Key {
            objectName: "sound-open-mixer"
            width: (parent.width - parent.spacing) / 2
            height: parent.height
            radius: 6
            color: "#151515"
            text: "Volume mixer"
            icon: "graphic-eq"
            iconSize: 11
            hint: "Open the volume mixer"
            fontSize: 11
            onClicked: sound.openMixer()
        }
        Key {
            objectName: "sound-open-settings"
            width: (parent.width - parent.spacing) / 2
            height: parent.height
            radius: 6
            color: "#151515"
            text: "Sound settings"
            icon: "settings"
            iconSize: 11
            hint: "Open Sound settings"
            fontSize: 11
            onClicked: sound.openSoundSettings()
        }
    }
}
