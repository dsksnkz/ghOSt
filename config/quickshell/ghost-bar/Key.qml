import QtQuick
import QtQuick.Controls as Controls

G2Surface {
    id: root

    property string text: ""
    property string icon: ""
    property int iconSize: 12
    property string hint: ""
    property bool selected: false
    property color ink: selected ? Theme.base : Theme.text
    property real padding: 12
    property int fontSize: 11
    property alias hovered: mouse.containsMouse
    property alias pressed: mouse.pressed
    property bool hoverFeedback: true
    property bool pressFeedback: true
    property bool wheelEnabled: false

    signal clicked
    signal secondaryClicked
    signal scrolled(real delta)

    implicitWidth: label.implicitWidth + (icon ? iconSize + (text ? 6 : 0) : 0) + padding * 2
    implicitHeight: 30
    radius: 5
    activeFocusOnTab: true
    opacity: enabled ? 1 : 0.42
    border.width: activeFocus ? 1 : 0
    border.color: Theme.text
    Keys.onReturnPressed: clicked()
    Keys.onSpacePressed: clicked()
    color: selected ? Theme.text : mouse.pressed && pressFeedback ? Theme.line : "transparent"
    Controls.ToolTip.visible: false
    Controls.ToolTip.delay: 550
    Controls.ToolTip.text: hint
    Accessible.role: Accessible.Button
    Accessible.name: hint || text
    Accessible.onPressAction: clicked()

    G2Surface {
        objectName: "key-hover-feedback"
        anchors.fill: parent
        radius: root.radius
        smoothing: root.smoothing
        color: root.color.r > 0.5 ? "#111111" : "#ffffff"
        opacity: mouse.pressed && root.pressFeedback ? 0.16 : mouse.containsMouse && root.hoverFeedback ? 0.09 : 0

        Behavior on opacity {
            enabled: root.hoverFeedback
            NumberAnimation {
                duration: Theme.reducedMotion ? 0 : Theme.fast
            }
        }
    }

    Row {
        anchors.centerIn: parent
        spacing: 6

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            width: root.iconSize
            height: root.iconSize
            visible: root.icon !== ""
            name: root.icon || "dot"
            ink: root.ink
        }
        Label {
            id: label

            anchors.verticalCenter: parent.verticalCenter
            text: root.text
            color: root.ink
            font.pixelSize: root.fontSize
            visible: root.text !== ""
        }
    }

    MouseArea {
        id: mouse

        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        enabled: root.enabled
        cursorShape: Qt.PointingHandCursor
        onClicked: event => {
            return event.button === Qt.LeftButton ? root.clicked() : root.secondaryClicked();
        }
        onWheel: event => {
            if (!root.wheelEnabled) {
                event.accepted = false;
                return;
            }
            return root.scrolled(event.angleDelta.y);
        }
    }

    Behavior on color {
        ColorAnimation {
            duration: Theme.reducedMotion ? 0 : Theme.fast
        }
    }

}
