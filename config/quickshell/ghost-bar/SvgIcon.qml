import QtQuick

// Standalone assets; no system icon theme or other rice is required.
Item {
    id: icon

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
    function measure() {
        if (width <= 0 || height <= 0 || !visible)
            return;
        const start = mapToItem(null, 0, 0), end = mapToItem(null, width, 0);
        const scale = Math.abs(end.x - start.x) / width;
        if (scale > 0 && Math.abs(scale - pixelScale) > .0001)
            pixelScale = scale;
        // Offset, in this item's units, that moves the raster's corner onto a pixel.
        const size = pixels / (ratio * pixelScale);
        const left = start.x + (width - size) / 2 * pixelScale, top = start.y + (height - size) / 2 * pixelScale;
        const next = Qt.point((Math.round(left * ratio) / ratio - left) / pixelScale,
                              (Math.round(top * ratio) / ratio - top) / pixelScale);
        if (Math.abs(next.x - snap.x) > .0001 || Math.abs(next.y - snap.y) > .0001)
            snap = next;
    }
    function requestMeasure() {
        if (measureQueued)
            return;
        measureQueued = true;
        Qt.callLater(() => {
            icon.measureQueued = false;
            icon.measure();
        });
    }
    // Layout can settle after Component.onCompleted, and scaled ancestors move
    // the raster onto a new fractional position. Re-measure whenever any of
    // them moves or changes scale, not only when this icon's own x/y changes.
    function watchAncestors() {
        let ancestor = icon.parent;
        while (ancestor) {
            for (const signal of ["xChanged", "yChanged", "widthChanged", "heightChanged", "scaleChanged", "visibleChanged"]) {
                if (ancestor[signal] && ancestor[signal].connect)
                    ancestor[signal].connect(requestMeasure);
            }
            ancestor = ancestor.parent;
        }
    }
    Component.onCompleted: {
        watchAncestors();
        requestMeasure();
    }
    onWidthChanged: requestMeasure()
    onHeightChanged: requestMeasure()
    onXChanged: requestMeasure()
    onYChanged: requestMeasure()
    onVisibleChanged: requestMeasure()

    Image {
        id: artwork

        readonly property real size: icon.pixels / (icon.ratio * icon.pixelScale)
        x: (icon.width - size) / 2 + icon.snap.x
        y: (icon.height - size) / 2 + icon.snap.y
        width: size
        height: size
        // Version the cache key when replacing the pack during a live reload.
        source: "icons/" + (icon.black ? "black/" : "white/") + icon.name + ".svg?v=ghost-20261025"
        sourceSize.width: icon.pixels
        sourceSize.height: icon.pixels
        fillMode: icon.fillMode
        smooth: true
    }
}
