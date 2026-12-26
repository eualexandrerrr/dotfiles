import QtQuick
import QtQuick.Templates as T

T.AbstractButton {
    id: root

    property string symbol
    property int size: 52
    property int glyph: 22
    property bool filled: true
    property bool accent: false

    implicitWidth: size
    implicitHeight: size
    opacity: enabled ? 1 : 0.4
    focusPolicy: Qt.TabFocus
    Accessible.name: text
    Keys.onReturnPressed: clicked()
    Keys.onEnterPressed: clicked()

    background: Rectangle {
        radius: root.pressed ? 14 : height / 2
        color: root.accent ? (root.hovered ? "#c1bfff" : "#b0aeff")
            : root.pressed ? "#66ffffff" : root.hovered ? "#4dffffff" : root.filled ? "#26ffffff" : "transparent"
        border.width: root.visualFocus ? 2 : 0
        border.color: "#dddcff"
        Behavior on radius { NumberAnimation { duration: 120 } }
    }

    contentItem: Item {
        Glyph {
            anchors.centerIn: parent
            name: root.symbol
            size: root.glyph
            color: root.accent ? "#17153d" : "#f3f3f3"
        }
    }

    Rectangle {
        visible: root.text.length > 0 && (root.hovered || root.visualFocus)
        anchors.bottom: parent.top
        anchors.bottomMargin: 8
        x: Math.min((parent.width - width) / 2, parent.width - width)
        width: hint.implicitWidth + 20
        height: 30
        radius: 10
        color: "#242424"
        Txt { id: hint; anchors.centerIn: parent; text: root.text; size: 13 }
    }
}
