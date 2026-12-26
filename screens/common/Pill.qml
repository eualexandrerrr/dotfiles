import QtQuick
import QtQuick.Templates as T

T.AbstractButton {
    id: root

    property string symbol
    property bool accent: false

    implicitHeight: 44
    implicitWidth: row.implicitWidth + 40
    focusPolicy: Qt.StrongFocus
    Accessible.name: text
    Keys.onReturnPressed: clicked()
    Keys.onEnterPressed: clicked()

    background: Rectangle {
        radius: root.pressed ? 14 : height / 2
        color: root.accent ? (root.hovered ? "#c1bfff" : "#b0aeff")
            : root.pressed ? "#66ffffff" : root.hovered ? "#4dffffff" : "#26ffffff"
        border.width: root.visualFocus ? 2 : 0
        border.color: "#dddcff"
        Behavior on radius { NumberAnimation { duration: 120 } }
    }

    contentItem: Item {
        Row {
            id: row
            anchors.centerIn: parent
            spacing: 8
            Glyph {
                visible: root.symbol.length > 0
                anchors.verticalCenter: parent.verticalCenter
                name: root.symbol
                size: 20
                color: root.accent ? "#17153d" : "#f3f3f3"
            }
            Txt {
                anchors.verticalCenter: parent.verticalCenter
                text: root.text
                font.weight: Font.Medium
                color: root.accent ? "#17153d" : "#f3f3f3"
            }
        }
    }
}
