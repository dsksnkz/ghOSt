import QtQuick

// Named switch row shared by the top-bar menus.
Item {
    id: row
    property string name: ""
    property bool checked: false
    signal toggled(bool value)
    width: parent ? parent.width : 0
    height: 30
    Label {
        anchors.verticalCenter: parent.verticalCenter
        text: row.name
        font.pixelSize: 13
    }
    MenuToggle {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        checked: row.checked
        hint: row.name
        onToggled: value => row.toggled(value)
    }
}
