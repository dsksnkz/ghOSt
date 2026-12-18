import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io
import Quickshell.Services.UPower

Item {
    id: cal
    property bool active: false
    property bool previewMode: false
    property bool fixtureMode: previewMode && Quickshell.env("GHOST_CALENDAR_FIXTURE") === "1"
    property bool reducedMotion: Theme.reducedMotion
    property date now: fixtureMode ? new Date(2026, 8, 29, 9, 21) : Desk.now
    property date selectedDate: now
    property var readings: fixtureMode ? ({
            cpu: 23,
            gpu: 2,
            memory: 62,
            memoryUsed: 9.92 * 1073741824,
            memoryTotal: 16 * 1073741824,
            storageUsed: 240.64 * 1073741824,
            storageTotal: 512 * 1073741824,
            processor: 2100,
            maximum: 4500
        }) : ({})
    // System rows under the telemetry meters: network, Bluetooth and battery
    // summaries come from the same services as the top-bar menus.
    readonly property var adapter: Desk.adapter
    readonly property var battery: Desk.battery
    readonly property int batteryState: fixtureMode ? UPowerDeviceState.Discharging : battery?.state ?? UPowerDeviceState.Unknown
    readonly property bool hasBattery: fixtureMode || Desk.hasBattery
    readonly property int batteryLevel: fixtureMode ? 76 : Desk.charge
    readonly property bool batteryCharging: batteryState === UPowerDeviceState.Charging || batteryState === UPowerDeviceState.PendingCharge
    readonly property bool batteryDischarging: batteryState === UPowerDeviceState.Discharging
    readonly property real batterySeconds: fixtureMode ? 19200 : (batteryCharging ? battery?.timeToFull : battery?.timeToEmpty) ?? 0
    readonly property var bluetoothDevices: fixtureMode ? [{
            name: "AirPods Pro",
            connected: true
        }] : (Bluetooth.devices?.values ?? []).filter(d => d.connected)
    readonly property string networkLabel: fixtureMode ? "Studio" : Desk.networkName
    readonly property string bluetoothLabel: {
        if (fixtureMode)
            return bluetoothDevices.length ? bluetoothDevices[0].name : "Not connected";
        if (!adapter)
            return "Unavailable";
        if (!adapter.enabled)
            return "Off";
        if (!bluetoothDevices.length)
            return "Not connected";
        return bluetoothDevices.length === 1 ? bluetoothDevices[0].name : bluetoothDevices.length + " devices";
    }
    readonly property string batteryStateText: {
        if (!hasBattery)
            return "No battery";
        if (batteryCharging)
            return "Charging" + (batteryDuration(batterySeconds) ? " · " + batteryDuration(batterySeconds) + " to full" : "");
        if (batteryState === UPowerDeviceState.FullyCharged)
            return "Fully charged";
        if (batteryDischarging)
            return "On battery" + (batteryDuration(batterySeconds) ? " · " + batteryDuration(batterySeconds) + " left" : "");
        return "Plugged in";
    }
    function batteryDuration(seconds) {
        if (!(seconds > 0 && seconds < 259200))
            return "";
        const h = Math.floor(seconds / 3600), m = Math.floor(seconds % 3600 / 60);
        return h ? h + "h " + m + "m" : m + "m";
    }
    function gigabytes(bytes) {
        return typeof bytes === "number" && isFinite(bytes) && bytes > 0 ? bytes / 1073741824 : NaN;
    }
    readonly property string memoryCaption: {
        const used = gigabytes(readings.memoryUsed), total = gigabytes(readings.memoryTotal);
        return isFinite(used) && isFinite(total) ? used.toFixed(2) + " GB of " + Math.round(total) + " GB used" : "";
    }
    readonly property string storageCaption: {
        const used = gigabytes(readings.storageUsed), total = gigabytes(readings.storageTotal);
        return isFinite(used) && isFinite(total) ? used.toFixed(2) + " GB of " + Math.round(total) + " GB used" : "";
    }
    readonly property real storageLevel: {
        const used = gigabytes(readings.storageUsed), total = gigabytes(readings.storageTotal);
        return isFinite(used) && isFinite(total) ? 100 * used / total : NaN;
    }
    property var weather: fixtureMode ? ({
            condition: "storm",
            temperature: 15,
            days: [
                {
                    date: "2026-09-27",
                    condition: "rain",
                    temperature: 15
                },
                {
                    date: "2026-09-28",
                    condition: "rain",
                    temperature: 16
                },
                {
                    date: "2026-09-29",
                    condition: "storm",
                    temperature: 15
                },
                {
                    date: "2026-09-30",
                    condition: "clear",
                    temperature: 20
                },
                {
                    date: "2026-10-01",
                    condition: "clear",
                    temperature: 15
                }
            ]
        }) : ({
            condition: "unknown",
            days: []
        })
    property bool clockMetric: false
    property int forecastIndex: 2
    property bool forecastSelected: false
    property real weatherBlur: 0
    property bool weatherReady: false
    property bool weatherTransitionQueued: false
    property string displayedCondition: headlineCondition
    property var displayedTemperature: headlineTemperature
    function syncWeatherHeadline() {
        displayedCondition = headlineCondition;
        displayedTemperature = headlineTemperature;
    }
    function queueWeatherTransition() {
        if (!weatherReady || weatherTransitionQueued)
            return;
        weatherTransitionQueued = true;
        Qt.callLater(() => {
            weatherTransitionQueued = false;
            if (!active || reducedMotion) {
                weatherTransition.stop();
                weatherBlur = 0;
                syncWeatherHeadline();
            } else {
                weatherTransition.restart();
            }
        });
    }
    function selectForecast(index) {
        forecastIndex = Math.max(0, Math.min((weather.days?.length || 1) - 1, index));
        forecastSelected = true;
        queueWeatherTransition();
    }
    readonly property var selectedForecast: forecastSelected ? weather.days?.[forecastIndex] : null
    readonly property string headlineCondition: selectedForecast?.condition ?? weather.condition
    readonly property var headlineTemperature: selectedForecast?.temperature ?? weather.temperature
    onHeadlineConditionChanged: queueWeatherTransition()
    onHeadlineTemperatureChanged: queueWeatherTransition()
    signal navigateRequested(string page)
    onWeatherChanged: if (!previewMode)
        Desk.weatherSummary = weather
    property string actionPage: ""
    property string notice: ""
    property int elapsed: 1500
    property var order: [0, 1, 2, 3, 4, 5]
    implicitHeight: width * Theme.calendarPlaneHeight / Theme.calendarPlaneWidth
    function beginReveal() {
        let shuffled = [0, 1, 2, 3, 4, 5];
        for (let i = shuffled.length - 1; i > 0; i--) {
            const j = Math.floor(Math.random() * (i + 1));
            const t = shuffled[i];
            shuffled[i] = shuffled[j];
            shuffled[j] = t;
        }
        if (shuffled.join() === order.join())
            shuffled.push(shuffled.shift());
        order = shuffled;
        elapsed = reducedMotion ? 1500 : 0;
        if (!reducedMotion)
            entrance.restart();
        else
            entrance.stop();
    }
    onReducedMotionChanged: if (reducedMotion) {
        entrance.stop();
        elapsed = 1500;
        weatherTransition.stop();
        weatherBlur = 0;
        syncWeatherHeadline();
    }
    function groupOpacity(index) {
        if (reducedMotion || elapsed >= 1500)
            return 1;
        const t = elapsed - 280 - order.indexOf(index) * 200;
        if (t < 0)
            return 0;
        if (t < 80)
            return .25 + .75 * t / 80;
        if (t < 120)
            return 1 - .18 * (t - 80) / 40;
        if (t < 180)
            return .82 + .18 * (t - 120) / 60;
        return 1;
    }
    function dayOffset(dateString) {
        const d = new Date(dateString + "T12:00:00");
        const today = new Date(now.getFullYear(), now.getMonth(), now.getDate(), 12);
        return Math.round((d - today) / 86400000);
    }
    function forecastScale(dateString) {
        const distance = Math.abs(dayOffset(dateString));
        return distance === 0 ? 1 : distance === 1 ? 0.7 : 0.6;
    }
    function labelDay(dateString) {
        const delta = dayOffset(dateString);
        const d = new Date(dateString + "T12:00:00");
        return delta === 0 ? "Today" : delta === -1 ? "Yesterday" : delta === 1 ? "Tomorrow" : Qt.formatDateTime(d, "dd MMM");
    }
    function status() {
        return JSON.stringify({
            active: active,
            fixture: fixtureMode,
            elapsed: elapsed,
            order: order,
            readings: readings,
            weather: weather.condition,
            weatherMotion: weatherArt.motionState,
            action: actionPage,
            sound: soundPanel.status(),
            system: {
                memory: memoryCaption,
                storage: storageCaption,
                storageLevel: storageLevel,
                cpu: readings.cpu ?? null,
                network: networkLabel,
                bluetooth: bluetoothLabel,
                battery: hasBattery ? batteryLevel : null,
                batteryText: batteryStateText
            },
            width: width,
            height: height
        });
    }
    function renderingStatus() {
        return {
            active: active,
            reducedMotion: reducedMotion,
            elapsed: elapsed,
            meters: [ramMeter.renderingStatus(), storageMeter.renderingStatus(), cpuMeter.renderingStatus()],
            weatherBlur: weatherBlur,
            weatherTransition: weatherTransition.running,
            displayedCondition: displayedCondition,
            displayedTemperature: displayedTemperature
        };
    }
    onActiveChanged: {
        if (active) {
            beginReveal();
            if (!fixtureMode)
                serviceStart.restart();
        } else {
            serviceStart.stop();
            entrance.stop();
            weatherTransition.stop();
            weatherBlur = 0;
            syncWeatherHeadline();
            telemetry.running = false;
            weatherProcess.running = false;
            stale.stop();
            actionPage = "";
            notice = "";
            if (!fixtureMode)
                readings = {};
        }
    }
    Component.onCompleted: {
        weatherReady = true;
        syncWeatherHeadline();
        if (active) {
            beginReveal();
            if (!fixtureMode)
                serviceStart.restart();
        }
    }
    // Spawning the sampling processes costs a long frame; start them after
    // the window's 150 ms reveal so the opening motion is not interrupted.
    Timer {
        id: serviceStart
        interval: 170
        onTriggered: if (cal.active && !cal.fixtureMode) {
            telemetry.running = true;
            weatherProcess.running = true;
        }
    }
    SequentialAnimation {
        id: weatherTransition
        NumberAnimation {
            target: cal
            property: "weatherBlur"
            to: 1
            duration: 110
            easing.type: Easing.InOutCubic
        }
        ScriptAction {
            script: cal.syncWeatherHeadline()
        }
        NumberAnimation {
            target: cal
            property: "weatherBlur"
            to: 0
            duration: 190
            easing.type: Easing.OutCubic
        }
    }
    NumberAnimation {
        id: entrance
        target: cal
        property: "elapsed"
        from: 0
        to: 1500
        duration: 600
    }
    Timer {
        id: stale
        interval: 4000
        onTriggered: cal.readings = {}
    }
    Timer {
        running: cal.active && !cal.fixtureMode
        interval: 900000
        repeat: true
        onTriggered: if (!weatherProcess.running)
            weatherProcess.running = true
    }
    Process {
        id: telemetry
        command: ["python3", Quickshell.shellPath("metrics.py")]
        stdout: SplitParser {
            onRead: data => {
                try {
                    cal.readings = JSON.parse(data);
                    stale.restart();
                } catch (e) {
                    cal.readings = {};
                }
            }
        }
        onExited: if (!cal.fixtureMode)
            cal.readings = {}
    }
    Process {
        id: weatherProcess
        command: ["python3", Quickshell.shellPath("weather.py")]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    cal.weather = JSON.parse(text);
                } catch (e) {
                    cal.weather = {
                        condition: "unknown",
                        days: []
                    };
                }
            }
        }
    }
    // Icon, label, right-aligned readout, thin fill bar and an optional caption.
    component MeterRow: Item {
        id: meter
        property string icon: ""
        property string title: ""
        property var value: null
        property real maximum: 100
        property string unit: "%"
        property string caption: ""
        property bool compact: false
        signal clicked
        readonly property bool available: typeof value === "number" && isFinite(value)
        readonly property real level: available && maximum > 0 ? Math.max(0, Math.min(1, value / maximum)) : 0
        property real shown: level
        Behavior on shown {
            NumberAnimation {
                duration: Theme.reducedMotion ? 0 : 240
                easing.type: Easing.OutCubic
            }
        }
        function renderingStatus() {
            return {
                backend: "static",
                moving: false,
                level: shown
            };
        }
        width: 220
        height: compact ? 30 : 44
        activeFocusOnTab: true
        Keys.onReturnPressed: clicked()
        Keys.onSpacePressed: clicked()
        Accessible.role: Accessible.Button
        Accessible.name: title + ": " + (available ? Math.round(value) + unit : "Unavailable")
        SvgIcon {
            x: 0
            y: 2
            width: 13
            height: 13
            name: meter.icon
            opacity: .8
        }
        Label {
            x: 20
            y: 0
            text: meter.title
            font.pixelSize: 12
            color: Theme.text
        }
        Text {
            anchors.right: parent.right
            y: 0
            text: meter.available ? Math.round(meter.value) + meter.unit : "—"
            font.family: Theme.font
            font.pixelSize: 12
            color: meter.available ? Theme.text : Theme.muted
            renderType: Text.QtRendering
        }
        Rectangle {
            y: 19
            width: parent.width
            height: 3
            radius: 1.5
            color: "#2e2e2e"
            Rectangle {
                width: Math.max(meter.shown > 0 ? height : 0, parent.width * meter.shown)
                height: parent.height
                radius: 1.5
                color: Theme.text
            }
        }
        Label {
            visible: meter.caption !== "" && !meter.compact
            y: 25
            text: meter.caption
            font.pixelSize: 10
            color: Theme.muted
        }
        HoverHandler {
            id: hover
            cursorShape: Qt.PointingHandCursor
        }
        TapHandler {
            onTapped: meter.clicked()
        }
    }
    // Service row: icon and name on the left, value and chevron on the right.
    component InfoRow: Item {
        id: info
        property string icon: ""
        property string title: ""
        property string value: ""
        property string caption: ""
        property bool chevron: true
        width: 220
        height: caption !== "" ? 40 : 30
        SvgIcon {
            x: 0
            y: 8
            width: 13
            height: 13
            name: info.icon
            opacity: .8
        }
        Label {
            x: 20
            y: 5
            text: info.title
            font.pixelSize: 12
            color: Theme.text
        }
        Row {
            anchors.right: parent.right
            y: 5
            spacing: 5
            Text {
                text: info.value
                font.family: Theme.font
                font.pixelSize: 12
                color: Theme.text
                renderType: Text.QtRendering
            }
            SvgIcon {
                visible: info.chevron
                anchors.verticalCenter: parent.verticalCenter
                width: 11
                height: 11
                name: "forward"
                opacity: .55
            }
        }
        Label {
            visible: info.caption !== ""
            x: 20
            y: 27
            text: info.caption
            font.pixelSize: 10
            color: Theme.muted
        }
    }
    component Caption: Label {
        font.pixelSize: 12
        color: Theme.muted
    }
    // Tonal square button used for the header actions.
    component Tile: Key {
        property string icon: ""
        property real iconSize: 18
        width: 36
        height: 36
        radius: 7
        color: "#151515"
        SvgIcon {
            anchors.centerIn: parent
            width: parent.iconSize
            height: parent.iconSize
            name: parent.icon
        }
    }
    readonly property string mono: Theme.font
    Item {
        width: Theme.calendarPlaneWidth
        height: Theme.calendarPlaneHeight
        scale: cal.width / Theme.calendarPlaneWidth
        transformOrigin: Item.TopLeft
        // Header: the selected date, with actions on the right.
        Item {
            x: 32
            y: 28
            width: 756
            height: 44
            Text {
                objectName: "calendar-date-title"
                y: -2
                text: Qt.formatDateTime(cal.selectedDate, "dddd d MMMM")
                font.family: Theme.font
                font.pixelSize: 26
                font.weight: Font.Light
                color: Theme.text
                renderType: Text.QtRendering
            }
            Caption {
                y: 32
                text: cal.selectedDate.toDateString() === cal.now.toDateString() ? "Today" : Qt.formatDateTime(cal.selectedDate, "yyyy")
            }
            // Quick music controls between the date and the actions.
            Item {
                objectName: "calendar-music"
                readonly property var player: cal.fixtureMode ? null : Desk.player
                visible: !!player
                anchors.right: actions.left
                anchors.rightMargin: 28
                width: 286
                height: 40
                opacity: cal.groupOpacity(5)
                G2Image {
                    id: calendarArt
                    width: 40
                    height: 40
                    radius: 8
                    source: parent.player?.trackArtUrl || ""
                }
                G2Surface {
                    visible: !parent.player?.trackArtUrl
                    width: 40
                    height: 40
                    radius: 8
                    color: "#151515"
                    SvgIcon {
                        anchors.centerIn: parent
                        width: 18
                        height: 18
                        name: "play"
                        opacity: .5
                    }
                }
                Column {
                    x: 52
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 52 - 96
                    spacing: 2
                    Label {
                        width: parent.width
                        text: parent.parent.player?.trackTitle || parent.parent.player?.identity || ""
                        font.pixelSize: 13
                        color: Theme.text
                    }
                    Caption {
                        width: parent.width
                        elide: Text.ElideRight
                        text: parent.parent.player?.trackArtist || ""
                    }
                }
                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 0
                    Repeater {
                        model: ["previous", Desk.playing ? "pause" : "play", "next"]
                        Key {
                            required property string modelData
                            readonly property var player: parent.parent.player
                            width: 32
                            height: 32
                            radius: 7
                            hint: modelData
                            enabled: modelData === "previous" ? !!player?.canGoPrevious : modelData === "next" ? !!player?.canGoNext : !!player?.canTogglePlaying
                            onClicked: modelData === "previous" ? player.previous() : modelData === "next" ? player.next() : player.togglePlaying()
                            SvgIcon {
                                anchors.centerIn: parent
                                width: 16
                                height: 16
                                name: parent.modelData
                            }
                        }
                    }
                }
            }
            Row {
                id: actions
                anchors.right: parent.right
                spacing: 8
                opacity: cal.groupOpacity(5)
                Repeater {
                    model: [
                        {icon: "search", hint: "Applications", page: "launcher"},
                        {icon: "settings", hint: "Settings", page: "settings"},
                        {icon: "power", hint: "Power", page: "session"}
                    ]
                    Tile {
                        required property var modelData
                        icon: modelData.icon
                        hint: modelData.hint
                        onClicked: cal.navigateRequested(modelData.page)
                    }
                }
            }
        }
        Rectangle {
            x: 32
            y: 96
            width: 756
            height: 1
            color: "#1b1b1b"
        }
        Item {
            id: weatherSection
            x: 32
            y: 112
            width: 220
            height: 244
            opacity: cal.groupOpacity(0)
            readonly property string condition: cal.displayedCondition
            readonly property var temperature: cal.displayedTemperature
            // Wheel anywhere over the weather column steps through the forecast.
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.NoButton
                onWheel: event => {
                    cal.selectForecast(cal.forecastIndex + (event.angleDelta.y > 0 ? -1 : 1));
                }
            }
            Item {
                id: weatherHeadline
                objectName: "weather-headline"
                y: 0
                width: 220
                height: 60
                opacity: 1 - 0.7 * cal.weatherBlur
                layer.enabled: cal.weatherBlur > 0
                layer.effect: MultiEffect {
                    blurEnabled: true
                    blurMax: 24
                    blur: cal.weatherBlur
                }
                WeatherGlyph {
                    id: weatherArt
                    y: 2
                    scale: 52 / 108
                    transformOrigin: Item.TopLeft
                    condition: weatherSection.condition
                    active: cal.active
                    reducedMotion: cal.reducedMotion
                }
                Text {
                    x: 70
                    y: -8
                    text: typeof weatherSection.temperature === "number" ? Math.round(weatherSection.temperature) : "—"
                    font.family: cal.mono
                    font.pixelSize: 44
                    font.weight: Font.Light
                    color: Theme.text
                    renderType: Text.QtRendering
                    Text {
                        x: parent.contentWidth + 3
                        y: 9
                        visible: typeof weatherSection.temperature === "number"
                        text: "°C"
                        font.family: cal.mono
                        font.pixelSize: 12
                        color: Theme.muted
                    }
                }
                Label {
                    x: 72
                    y: 46
                    text: weatherSection.condition === "unknown" ? "No data" : weatherSection.condition.charAt(0).toUpperCase() + weatherSection.condition.slice(1)
                    font.pixelSize: 12
                    color: Theme.muted
                }
            }
            Item {
                objectName: "weather-forecast-list"
                y: 84
                width: 220
                height: 140
                clip: true
                Column {
                    width: parent.width
                    y: (2 - cal.forecastIndex) * 28
                    Behavior on y {
                        NumberAnimation {
                            duration: cal.reducedMotion ? 0 : 180
                            easing.type: Easing.OutCubic
                        }
                    }
                    Repeater {
                        model: cal.weather.days || []
                        Key {
                            id: day
                            required property var modelData
                            required property int index
                            readonly property bool current: index === cal.forecastIndex
                            width: 220
                            height: 28
                            radius: 6
                            color: current ? "#151515" : "transparent"
                            opacity: current ? 1 : Math.abs(index - cal.forecastIndex) > 1 ? .35 : .6
                            hint: cal.labelDay(modelData.date) + " forecast"
                            onClicked: cal.selectForecast(index)
                            Label {
                                x: 10
                                anchors.verticalCenter: parent.verticalCenter
                                width: 96
                                text: cal.labelDay(day.modelData.date)
                                font.pixelSize: 12
                            }
                            SvgIcon {
                                x: 118
                                anchors.verticalCenter: parent.verticalCenter
                                width: 15
                                height: 15
                                name: "weather-" + (day.modelData.condition === "clear" ? "brightness" : day.modelData.condition === "unknown" ? "cloud" : day.modelData.condition)
                            }
                            Text {
                                anchors.right: parent.right
                                anchors.rightMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                text: Math.round(day.modelData.temperature) + "°"
                                font.family: cal.mono
                                font.pixelSize: 12
                                color: Theme.text
                                renderType: Text.QtRendering
                            }
                        }
                    }
                }
                Label {
                    visible: !(cal.weather.days?.length)
                    y: 4
                    text: cal.weather.error || "Weather unavailable"
                    font.pixelSize: 11
                    color: Theme.muted
                    width: 210
                    wrapMode: Text.WordWrap
                }
            }
        }
        // Middle column: metrics on top, live services below the rule.
        Item {
            x: 300
            y: 112
            width: 220
            height: 244
            InfoRow {
                objectName: "system-wifi"
                y: 0
                icon: "wifi"
                title: "Wi-Fi"
                value: cal.networkLabel
                opacity: cal.groupOpacity(1)
            }
            InfoRow {
                objectName: "system-bluetooth"
                y: 32
                icon: "bluetooth"
                title: "Bluetooth"
                value: cal.bluetoothLabel
                opacity: cal.groupOpacity(1)
            }
            InfoRow {
                objectName: "system-battery"
                y: 64
                icon: "battery"
                title: "Battery"
                value: cal.hasBattery ? cal.batteryLevel + "%" : "—"
                caption: cal.batteryStateText
                chevron: false
                opacity: cal.groupOpacity(1)
            }
            Rectangle {
                y: 114
                width: parent.width
                height: 1
                color: "#1b1b1b"
                opacity: Math.max(cal.groupOpacity(2), cal.groupOpacity(3))
            }
            MeterRow {
                id: ramMeter
                objectName: "system-memory"
                y: 126
                icon: "memory"
                title: "Memory"
                value: cal.readings.memory ?? null
                caption: cal.memoryCaption
                opacity: cal.groupOpacity(2)
                onClicked: cal.notice = "Memory · " + (available ? Math.round(value) + "%" : "Unavailable")
            }
            MeterRow {
                id: storageMeter
                objectName: "system-storage"
                y: 170
                icon: "storage"
                title: "Storage"
                value: cal.storageLevel
                caption: cal.storageCaption
                opacity: cal.groupOpacity(2)
                onClicked: cal.notice = "Storage · " + (available ? Math.round(value) + "%" : "Unavailable")
            }
            MeterRow {
                id: cpuMeter
                objectName: "system-cpu"
                y: 214
                icon: "cpu"
                compact: true
                title: cal.clockMetric ? "CPU clock" : "CPU"
                value: cal.clockMetric ? cal.readings.processor ?? null : cal.readings.cpu ?? null
                maximum: cal.clockMetric ? cal.readings.maximum ?? 0 : 100
                unit: cal.clockMetric ? " MHz" : "%"
                opacity: cal.groupOpacity(3)
                onClicked: cal.clockMetric = !cal.clockMetric
            }
        }
        Label {
            x: 300
            y: 362
            width: 488
            text: cal.notice
            font.pixelSize: 10
            color: Theme.muted
        }
        SoundPanel {
            id: soundPanel
            objectName: "calendar-sound-panel"
            x: 552
            y: 112
            width: 236
            height: 244
            active: cal.active
            previewMode: cal.previewMode
            fixtureMode: cal.fixtureMode
            opacity: cal.groupOpacity(4)
        }
        G2Surface {
            visible: cal.actionPage !== ""
            x: 205
            y: 100
            width: 410
            height: 230
            radius: Theme.outerRadius
            color: "#0e0e0e"
            border.color: "#2c2c2c"
            border.width: 1
            Label {
                x: 24
                y: 20
                text: cal.actionPage === "power" ? "Power" : "Settings"
                font.pixelSize: 18
                font.weight: Font.Light
            }
            Key {
                x: 356
                y: 16
                width: 32
                hint: "Close"
                onClicked: cal.actionPage = ""
                SvgIcon {
                    anchors.centerIn: parent
                    width: 13
                    height: 13
                    name: "close"
                }
            }
            Column {
                x: 24
                y: 67
                spacing: 12
                Key {
                    visible: cal.actionPage === "settings"
                    width: 362
                    height: 40
                    text: "Reduced motion · " + (cal.reducedMotion ? "On" : "Off")
                    onClicked: Theme.reducedMotion = !Theme.reducedMotion
                }
                Label {
                    visible: cal.actionPage === "settings"
                    text: "Weather location: ghost/weather.json"
                    font.pixelSize: 11
                    color: Theme.muted
                }
                Repeater {
                    model: cal.actionPage === "power" ? ["Lock", "Sleep", "Restart", "Shut down"] : []
                    Key {
                        required property string modelData
                        width: 362
                        height: 29
                        text: modelData
                        onClicked: cal.notice = "Session actions unavailable in staging"
                    }
                }
            }
        }
    }
}
