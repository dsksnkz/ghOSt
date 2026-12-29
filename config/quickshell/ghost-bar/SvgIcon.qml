import QtQuick

// Standalone assets; no system icon theme or other rice is required.
Item {
    id: svgItem

    property string name: "settings"
    property bool black: false
    property int fillMode: Image.PreserveAspectFit
    readonly property int status: artwork.status

    implicitWidth: 24
    implicitHeight: 24
    // Screen pixels per layout pixel, from every scaled parent (rail plane,
    // menus, shell Scale). The SVG is rasterised at exactly that size:
    // shrinking a larger raster is what made thin icon strokes look blurry.
    property real pixelScale: 1
    // The raster is drawn at whole screen pixels in size and position; a
    // fractional size or a half-pixel offset softens every edge.
    readonly property real ratio: Screen.devicePixelRatio || 1
    readonly property int pixels: Math.max(1, Math.round(Math.min(width, height) * ratio * pixelScale))
    property point snap: Qt.point(0, 0)
    property bool measureQueued: false
    property bool alive: true
    property var ancestorSignals: []

    function measure() {
        if (!svgItem.alive || svgItem.width <= 0 || svgItem.height <= 0 || !svgItem.visible)
            return;
        const start = svgItem.mapToItem(null, 0, 0), end = svgItem.mapToItem(null, svgItem.width, 0);
        const scale = Math.abs(end.x - start.x) / svgItem.width;
        if (scale > 0 && Math.abs(scale - svgItem.pixelScale) > .0001)
            svgItem.pixelScale = scale;
        // Offset, in this item's units, that moves the raster's corner onto a pixel.
        const ratio = svgItem.ratio, pixelScale = svgItem.pixelScale, pixels = svgItem.pixels;
        const size = pixels / (ratio * pixelScale);
        const left = start.x + (svgItem.width - size) / 2 * pixelScale;
        const top = start.y + (svgItem.height - size) / 2 * pixelScale;
        const next = Qt.point((Math.round(left * ratio) / ratio - left) / pixelScale,
                              (Math.round(top * ratio) / ratio - top) / pixelScale);
        if (Math.abs(next.x - svgItem.snap.x) > .0001 || Math.abs(next.y - svgItem.snap.y) > .0001)
            svgItem.snap = next;
    }
    function requestMeasure() {
        if (!svgItem.alive || svgItem.measureQueued)
            return;
        svgItem.measureQueued = true;
        Qt.callLater(() => {
            if (!svgItem.alive)
                return;
            svgItem.measureQueued = false;
            svgItem.measure();
        });
    }
    // Layout can settle after Component.onCompleted, and scaled ancestors move
    // the raster onto a new fractional position. Re-measure whenever any of
    // them moves or changes scale, not only when this icon's own x/y changes.
    function watchAncestors() {
        let ancestor = svgItem.parent;
        while (ancestor) {
            for (const signal of ["xChanged", "yChanged", "widthChanged", "heightChanged", "scaleChanged", "visibleChanged"]) {
                if (ancestor[signal] && ancestor[signal].connect) {
                    const handler = () => svgItem.requestMeasure();
                    ancestor[signal].connect(handler);
                    svgItem.ancestorSignals.push({ancestor: ancestor, signal: signal, handler: handler});
                }
            }
            ancestor = ancestor.parent;
        }
    }
    function unwatchAncestors() {
        for (const connection of svgItem.ancestorSignals) {
            try {
                connection.ancestor[connection.signal].disconnect(connection.handler);
            } catch (_) {}
        }
        svgItem.ancestorSignals = [];
    }
    Component.onCompleted: {
        watchAncestors();
        requestMeasure();
    }
    Component.onDestruction: {
        svgItem.alive = false;
        svgItem.unwatchAncestors();
    }
    onWidthChanged: requestMeasure()
    onHeightChanged: requestMeasure()
    onXChanged: requestMeasure()
    onYChanged: requestMeasure()
    onVisibleChanged: requestMeasure()

    Image {
        id: artwork

        readonly property real size: svgItem.pixels / (svgItem.ratio * svgItem.pixelScale)
        x: (svgItem.width - size) / 2 + svgItem.snap.x
        y: (svgItem.height - size) / 2 + svgItem.snap.y
        width: size
        height: size
        // Version the cache key when replacing the pack during a live reload.
        source: "icons/" + (svgItem.black ? "black/" : "white/") + svgItem.name + ".svg?v=ghost-20261025"
        sourceSize.width: svgItem.pixels
        sourceSize.height: svgItem.pixels
        fillMode: svgItem.fillMode
        smooth: true
    }
}
