import QtQuick
import Quickshell

ShellRoot {
    FloatingWindow {
        visible: true
        implicitWidth: 160
        implicitHeight: 100
        Row {
            id: icons
            Repeater {
                model: [12, 18, 24, 108]
                SvgIcon {
                    required property int modelData
                    width: modelData
                    height: modelData
                    scale: .7
                    name: "bluetooth"
                }
            }
        }
        // A scaled, fractionally positioned ancestor settles after completion;
        // the icon must re-measure and land on the pixel grid.
        Item {
            id: shiftedHost
            x: 11.37
            y: 62.63
            scale: 1.342857
            SvgIcon {
                id: shifted
                width: 16
                height: 16
                name: "wifi"
            }
        }
        Timer {
            interval: 500
            running: true
            onTriggered: {
                for (let icon of icons.children) {
                    if (icon.modelData === undefined)
                        continue;
                    const raster = icon.children[0];
                    // Rasterised at the size it is drawn on screen: no shrinking, no blur.
                    const expected = Math.round(icon.width * .7 * Screen.devicePixelRatio);
                    if (icon.status !== Image.Ready || Math.abs(raster.sourceSize.width - expected) > 1
                            || raster.mipmap || icon.width !== icon.modelData)
                        throw new Error("Icon raster " + raster.sourceSize.width + " for " + expected + " screen pixels");
                }
                const raster = shifted.children[0];
                const origin = raster.mapToItem(null, 0, 0);
                const far = raster.mapToItem(null, raster.width, 0);
                const drawnWidth = far.x - origin.x;
                if (shifted.status !== Image.Ready
                        || Math.abs(origin.x - Math.round(origin.x)) > .01
                        || Math.abs(origin.y - Math.round(origin.y)) > .01
                        || Math.abs(drawnWidth - Math.round(drawnWidth)) > .01
                        || raster.sourceSize.width !== Math.round(drawnWidth))
                    throw new Error("Scaled icon not snapped: origin " + origin.x + "," + origin.y
                        + " width " + drawnWidth + " raster " + raster.sourceSize.width);
                console.log("PASS: icons rasterised at their on-screen pixel size, unchanged logical size");
                Qt.quit();
            }
        }
    }
}
