import QtQuick
import Quickshell.Hyprland
import Quickshell
import "WorkspaceWheel.js" as Geometry

Item {
    id: wheel
    property var monitor
    property int fixtureWorkspace: -1
    property var fixtureWindows: []
    readonly property bool previewMode: fixtureWorkspace > 0
    readonly property int current: previewMode ? fixtureWorkspace : Math.max(1, monitor?.activeWorkspace?.id ?? Desk.activeWorkspace)
    readonly property var population: previewMode ? fixtureWindows : Hyprland.workspaces.values.map(w => ({
                id: w.id,
                windows: w.toplevels?.values.length ?? 0
            }))
    readonly property var workspaceRing: Geometry.ring(population, current)
    readonly property string ringSignature: workspaceRing.join(",")
    readonly property int ringEnd: Math.max(5, current || 1)
    property real position: 0
    property int targetIndex: 0
    property int inputDirection: 0
    property real scrollRemainder: 0
    property bool ready: false
    // The five-slot window slides once the current desktop crosses 5.
    property real windowEnd: 5
    property real shiftFromEnd: 5
    property real shiftToEnd: 5
    property int shiftFromWorkspace: 1
    property int shiftToWorkspace: 1
    property int lastWorkspace: 1
    // Two styles share one ring and one animation: the drum of numbers, or a row of
    // dots with a drop of light that flows between them.
    readonly property string style: Settings.state.preferences?.workspaceStyle ?? "numbers"
    readonly property bool pills: style === "pills"
    readonly property real pillRadius: Math.min(6, pillPitch * .38)
    // Wider rings tighten the pitch so every desktop still fits the rail slot.
    readonly property real pillPitch: workspaceRing.length > 1 ? Math.min(20, 96 / (workspaceRing.length - 1)) : 20
    readonly property real pillCentreX: 49.5
    // The rail's own centre line, not the taller wheel box the numbers use.
    readonly property real pillCentreY: 14.5
    property int hovered: -1
    // Which way the last step ran, so a step back mirrors a step forward.
    property int travel: 1
    // Set on landing: the drop flattens for a moment before it settles.
    property real settle: 0
    onPillsChanged: hovered = -1
    // The whole slot is a hit target: the nearest dot takes the click.
    function pillAt(x) {
        const count = workspaceRing.length;
        if (!count)
            return -1;
        const positions = Geometry.pills(count, pillPitch, pillCentreX);
        let best = -1, nearest = pillPitch;
        for (let i = 0; i < count; i++) {
            const distance = Math.abs(x - positions[i]);
            if (distance <= nearest) {
                nearest = distance;
                best = i;
            }
        }
        return best;
    }
    function reset() {
        rotation.stop();
        windowShift.stop();
        targetIndex = workspaceRing.indexOf(current);
        position = targetIndex;
        windowEnd = ringEnd;
        shiftFromEnd = ringEnd;
        shiftToEnd = ringEnd;
        shiftFromWorkspace = current;
        shiftToWorkspace = current;
        lastWorkspace = current;
    }
    function move() {
        if (!ready)
            return;
        const oldWorkspace = lastWorkspace;
        const oldEnd = Math.max(5, oldWorkspace || 1);
        const newEnd = Math.max(5, current || 1);
        const ring = Geometry.ring(population, current);
        const count = ring.length;
        const next = ring.indexOf(current);
        lastWorkspace = current;
        if (oldEnd !== newEnd) {
            rotation.stop();
            targetIndex = next;
            position = next;
            travel = current > oldWorkspace ? 1 : -1;
            inputDirection = 0;
            shiftFromWorkspace = oldWorkspace;
            shiftToWorkspace = current;
            shiftFromEnd = windowEnd;
            shiftToEnd = newEnd;
            windowShift.stop();
            if (Theme.reducedMotion || Math.abs(windowEnd - newEnd) < .001)
                windowEnd = newEnd;
            else {
                windowShift.to = newEnd;
                windowShift.restart();
            }
            return;
        }
        windowShift.stop();
        windowEnd = newEnd;
        const from = Geometry.modulo(targetIndex, count);
        // Dots do not wrap on screen: a chosen dot travels straight down the row. A
        // scroll still steps through the ring, so leaving an end crosses over.
        const delta = !pills || inputDirection ? Geometry.distance(from, next, count, inputDirection) : next - from;
        inputDirection = 0;
        if (!delta)
            return;
        travel = delta > 0 ? 1 : -1;
        targetIndex += delta;
        rotation.stop();
        if (Theme.reducedMotion)
            position = targetIndex;
        else {
            rotation.to = targetIndex;
            rotation.restart();
        }
    }
    function select(workspace) {
        if (previewMode)
            fixtureWorkspace = workspace;
        else
            Hyprland.dispatch("hl.dsp.focus({ workspace = " + workspace + " })");
    }
    function scroll(delta) {
        scrollRemainder += delta / 120;
        const notches = scrollRemainder > 0 ? Math.floor(scrollRemainder) : Math.ceil(scrollRemainder);
        if (!notches)
            return;
        scrollRemainder -= notches;
        inputDirection = notches > 0 ? -1 : 1;
        if (previewMode) {
            const allowed = Geometry.ring(population, 1);
            let index = allowed.indexOf(current);
            if (index < 0) {
                const insertion = allowed.findIndex(id => id > current);
                index = (insertion < 0 ? allowed.length : insertion) - (inputDirection > 0 ? 1 : 0);
            }
            select(allowed[Geometry.modulo(index + inputDirection * Math.abs(notches), allowed.length)]);
        } else
            Quickshell.execDetached(["python3", Quickshell.shellPath("workspace_scroll.py"), String(inputDirection), String(Math.abs(notches))]);
    }
    width: 99
    height: 46
    clip: true
    onCurrentChanged: move()
    Component.onCompleted: {
        reset();
        ready = true;
    }
    Connections {
        target: Theme
        function onReducedMotionChanged() {
            if (Theme.reducedMotion) {
                rotation.stop();
                windowShift.stop();
                wheel.position = wheel.targetIndex;
                wheel.windowEnd = wheel.ringEnd;
            }
        }
    }
    NumberAnimation {
        id: rotation
        target: wheel
        property: "position"
        // Water moves with weight: dots take longer and start more gently than the drum.
        duration: Theme.reducedMotion ? 0 : wheel.pills ? 430 : 320
        easing.type: wheel.pills ? Easing.BezierSpline : Easing.OutCubic
        easing.bezierCurve: [.34, .08, .18, 1, 1, 1]
        onFinished: {
            wheel.position = Geometry.modulo(wheel.targetIndex, wheel.workspaceRing.length);
            wheel.targetIndex = wheel.position;
            if (wheel.pills && !Theme.reducedMotion)
                settleMotion.restart();
        }
    }
    NumberAnimation {
        id: windowShift
        target: wheel
        property: "windowEnd"
        duration: Theme.reducedMotion ? 0 : wheel.pills ? 430 : 320
        easing.type: wheel.pills ? Easing.BezierSpline : Easing.OutCubic
        easing.bezierCurve: [.34, .08, .18, 1, 1, 1]
    }
    NumberAnimation {
        id: settleMotion
        target: wheel
        property: "settle"
        from: 1
        to: 0
        duration: 260
        easing.type: Easing.OutCubic
    }
    Item {
        objectName: "workspace-digits"
        anchors.fill: parent
        visible: !wheel.pills
        Repeater {
            id: digits
            model: [-2, -1, 0, 1, 2]
            Item {
                required property int modelData
                readonly property int slot: Math.floor(wheel.position) + modelData
                readonly property int workspace: wheel.workspaceRing[Geometry.modulo(slot, wheel.workspaceRing.length)] ?? 1
                readonly property real offset: slot - wheel.position
                readonly property var projection: Geometry.project(offset)
                x: projection.x
                // Side numbers sit 1px lower when settled.
                y: projection.y + (1 - projection.depth) * 1
                width: 23
                height: 18
                opacity: projection.opacity
                z: projection.depth
                visible: opacity > 0
                transform: [
                    Scale {
                        origin.x: 11.5
                        origin.y: 0
                        xScale: projection.scale
                        yScale: projection.scale
                    },
                    Rotation {
                        origin.x: 11.5
                        origin.y: 9
                        axis.y: 1
                        axis.z: 0
                        angle: projection.rotation
                    }
                ]
                InkLabel {
                    anchors.fill: parent
                    horizontalAlignment: Text.AlignHCenter
                    text: String(parent.workspace).padStart(2, "0")
                    font.family: Theme.font
                    font.pixelSize: 13
                    font.weight: Math.abs(parent.offset) < .5 ? Theme.boldWeight : Theme.mediumWeight
                    color: Qt.rgba(parent.projection.ink / 255, parent.projection.ink / 255, parent.projection.ink / 255, 1)
                }
            }
        }
    }
    // Pills: a grey dot per desktop and one white drop that flows between them. The
    // drop is painted from the same animated position the numbers rotate with, so
    // one shortcut moves both styles.
    Canvas {
        id: pillsCanvas
        objectName: "workspace-pills"
        anchors.fill: parent
        visible: wheel.pills
        antialiasing: true
        renderStrategy: Canvas.Cooperative
        onPaint: {
            const ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);
            if (!wheel.pills)
                return;
            const count = wheel.workspaceRing.length;
            const y = wheel.pillCentreY;
            const radius = wheel.pillRadius;
            const pitch = wheel.pillPitch;
            const centreX = wheel.pillCentreX;
            const sliding = Math.abs(wheel.windowEnd - wheel.ringEnd) > .0005;
            let shape;
            if (sliding && wheel.shiftFromWorkspace > 0) {
                const oldX = centreX + (wheel.shiftFromWorkspace - wheel.windowEnd + 2) * pitch;
                const targetX = centreX + (wheel.shiftToWorkspace - wheel.windowEnd + 2) * pitch;
                const span = wheel.shiftToEnd - wheel.shiftFromEnd;
                const progress = Math.abs(span) < .0001 ? 1 : Math.max(0, Math.min(1, (wheel.windowEnd - wheel.shiftFromEnd) / span));
                shape = Geometry.morph(progress, oldX, targetX, radius);
            } else {
                shape = Geometry.drop(wheel.position, count, pitch, centreX, radius, wheel.travel);
            }
            if (!shape.head)
                return;
            // The visible window is anchored to the animated end, so an outgoing
            // dot can leave through one edge while the next enters the other.
            const start = wheel.windowEnd - 4;
            const first = Math.max(1, Math.floor(start) - 1);
            const last = Math.ceil(wheel.windowEnd) + 1;
            const ringStart = wheel.ringEnd - 4;
            for (let id = first; id <= last; id++) {
                const x = centreX + (id - start - 2) * pitch;
                if (x < -radius || x > width + radius)
                    continue;
                let size = radius;
                // Keep the grey base dot visible while a white lobe is smaller than it,
                // then hide it when the white lobe fully covers the dot.
                if (shape.tail && shape.tail.r >= radius * .98
                        && Math.abs(x - shape.tail.x) < .5)
                    size = 0;
                if (shape.head && shape.head.rx >= radius * .98
                        && shape.head.ry >= radius * .98
                        && Math.abs(x - shape.head.x) < .5)
                    size = 0;
                if (size < .2)
                    continue;
                ctx.beginPath();
                ctx.arc(x, y, size, 0, Math.PI * 2);
                ctx.fillStyle = id - ringStart === wheel.hovered ? "#c0c0c0" : "#5d5d5d";
                ctx.fill();
            }
            ctx.fillStyle = "#ffffff";
            // The waist between the two lobes, then the lobes themselves.
            if (shape.bridge) {
                const link = shape.bridge;
                ctx.beginPath();
                ctx.moveTo(link.x1, y - link.r1);
                ctx.quadraticCurveTo((link.x1 + link.x2) / 2, y - link.waist, link.x2, y - link.r2);
                ctx.lineTo(link.x2, y + link.r2);
                ctx.quadraticCurveTo((link.x1 + link.x2) / 2, y + link.waist, link.x1, y + link.r1);
                ctx.closePath();
                ctx.fill();
            }
            if (shape.tail) {
                ctx.beginPath();
                ctx.arc(shape.tail.x, y, shape.tail.r, 0, Math.PI * 2);
                ctx.fill();
            }
            if (shape.head.rx > .05 && shape.head.ry > .05) {
                // Squash and stretch: wider along the travel, flatter as it lands.
                const squash = wheel.settle * .16;
                ctx.save();
                ctx.translate(shape.head.x, y);
                ctx.scale((shape.head.rx / shape.head.ry) * (1 + squash), 1 - squash);
                ctx.beginPath();
                ctx.arc(0, 0, shape.head.ry, 0, Math.PI * 2);
                ctx.fill();
                ctx.restore();
            }
        }
        Connections {
            target: wheel
            function onPositionChanged() {
                pillsCanvas.requestPaint();
            }
            function onWindowEndChanged() {
                pillsCanvas.requestPaint();
            }
            function onHoveredChanged() {
                pillsCanvas.requestPaint();
            }
            function onRingSignatureChanged() {
                pillsCanvas.requestPaint();
            }
            function onSettleChanged() {
                pillsCanvas.requestPaint();
            }
            function onTravelChanged() {
                pillsCanvas.requestPaint();
            }
        }
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onVisibleChanged: if (visible)
            requestPaint()
    }
    MouseArea {
        objectName: "workspace-pills-input"
        anchors.fill: parent
        visible: wheel.pills
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton
        onPositionChanged: mouse => wheel.hovered = wheel.pillAt(mouse.x)
        onEntered: wheel.hovered = wheel.pillAt(mouseX)
        onExited: wheel.hovered = -1
        onClicked: mouse => {
            const index = wheel.pillAt(mouse.x);
            if (index >= 0) {
                Desk.close();
                wheel.select(wheel.workspaceRing[index]);
            }
        }
        onWheel: event => wheel.scroll(event.angleDelta.y || event.angleDelta.x)
    }
    // Fixed hit targets stay responsive while the projected labels rotate.
    MouseArea {
        anchors.fill: parent
        z: -1
        acceptedButtons: Qt.NoButton
        onWheel: event => wheel.scroll(event.angleDelta.y || event.angleDelta.x)
    }
    Repeater {
        model: [-1, 0, 1]
        Key {
            required property int modelData
            readonly property int workspace: wheel.workspaceRing[Geometry.modulo(Math.round(wheel.position) + modelData, wheel.workspaceRing.length)] ?? 1
            visible: !wheel.pills
            x: 38 + modelData * 38
            width: 23
            height: 46
            color: "transparent"
            hoverFeedback: false
            pressFeedback: false
            hint: "Workspace " + workspace
            onClicked: {
                Desk.close();
                wheel.select(workspace);
            }
            wheelEnabled: true
            onScrolled: delta => wheel.scroll(delta)
        }
    }
    function status() {
        const rendered = [];
        for (let i = 0; i < digits.count; i++) {
            const item = digits.itemAt(i);
            if (item.visible)
                rendered.push({
                    workspace: item.workspace,
                    offset: item.offset,
                    x: item.x,
                    y: item.y,
                    scale: item.projection.scale,
                    rotation: item.projection.rotation,
                    opacity: item.opacity
                });
        }
        return {
            current,
            ring: workspaceRing,
            position,
            target: targetIndex,
            windowEnd,
            moving: rotation.running || windowShift.running,
            remainder: scrollRemainder,
            rendered
        };
    }
    function fixturePose(phase) {
        if (previewMode) {
            rotation.stop();
            position = phase;
        }
    }
}
