import QtQuick
import QtQuick.Templates as T

T.AbstractButton {
    id: root

    property bool on: false

    implicitWidth: 50
    implicitHeight: 30
    opacity: enabled ? 1 : 0.4
    Accessible.role: Accessible.CheckBox
    Accessible.name: text
    Accessible.checked: on

    background: Rectangle {
        radius: 15
        color: root.on ? "#b0aeff" : "#303030"
        border.width: root.visualFocus ? 2 : root.on ? 0 : 2
        border.color: root.visualFocus ? "#dddcff" : "#8c8c8c"
        Behavior on color { ColorAnimation { duration: 140 } }

        Rectangle {
            width: root.on ? 22 : 16
            height: width
            radius: width / 2
            anchors.verticalCenter: parent.verticalCenter
            x: root.on ? parent.width - width - 4 : 7
            color: root.on ? "#17153d" : "#b9b9b9"
            Behavior on x { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
            Behavior on width { NumberAnimation { duration: 140 } }
        }
    }
}
