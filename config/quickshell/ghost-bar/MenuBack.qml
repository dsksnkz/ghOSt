import QtQuick

// Back arrow used on the second page of the top-bar menus.
Key {
    width: 30
    height: 30
    radius: 8
    hint: "Back"
    SvgIcon {
        anchors.centerIn: parent
        width: 18
        height: 18
        name: "back"
    }
}
