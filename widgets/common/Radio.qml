import QtQuick
import QtQuick.Templates as T

T.AbstractButton {
    id: root

    property bool on: false

    implicitWidth: 34
    implicitHeight: 34
    Accessible.role: Accessible.RadioButton
    Accessible.name: text
    Accessible.checked: on

    background: Rectangle {
        radius: 17
        color: root.hovered ? "#3d3d3d" : "transparent"
        Rectangle {
            anchors.centerIn: parent
            width: 20
            height: 20
            radius: 10
            color: "transparent"
            border.width: 2
            border.color: root.on || root.visualFocus ? "#b0aeff" : "#8c8c8c"
            Rectangle {
                anchors.centerIn: parent
                visible: root.on
                width: 10
                height: 10
                radius: 5
                color: "#b0aeff"
            }
        }
    }
}
