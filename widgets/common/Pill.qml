import QtQuick
import QtQuick.Templates as T

T.AbstractButton {
    id: root

    property string symbol
    property bool accent: false

    implicitHeight: 36
    implicitWidth: row.implicitWidth + 28
    opacity: enabled ? 1 : 0.4
    Accessible.name: text

    background: Rectangle {
        radius: root.pressed ? 12 : 18
        color: root.accent ? (root.hovered ? "#c1bfff" : "#b0aeff") : root.pressed ? "#4a4a4a" : root.hovered ? "#3d3d3d" : "#303030"
        border.width: root.visualFocus ? 2 : 0
        border.color: "#dddcff"
        Behavior on radius { NumberAnimation { duration: 120 } }
    }

    contentItem: Item {
        Row {
            id: row
            anchors.centerIn: parent
            spacing: 6
            Sym {
                visible: root.symbol.length > 0
                anchors.verticalCenter: parent.verticalCenter
                name: root.symbol
                size: 18
                color: root.accent ? "#17153d" : "#f3f3f3"
            }
            Txt {
                anchors.verticalCenter: parent.verticalCenter
                text: root.text
                size: 14
                font.weight: Font.Medium
                color: root.accent ? "#17153d" : "#f3f3f3"
            }
        }
    }
}
