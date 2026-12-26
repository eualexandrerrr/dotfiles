import QtQuick
import QtQuick.Templates as T
import org.kde.plasma.components as PC

T.AbstractButton {
    id: root

    property string symbol
    property int size: 40
    property int glyph: 20
    property bool filled: true
    property bool accent: false

    implicitWidth: size
    implicitHeight: size
    opacity: enabled ? 1 : 0.4
    Accessible.name: text

    background: Rectangle {
        radius: root.pressed ? 12 : height / 2
        color: root.accent ? "#b0aeff" : root.pressed ? "#3d3d3d" : root.hovered ? "#303030" : root.filled ? "#242424" : "transparent"
        border.width: root.visualFocus ? 2 : 0
        border.color: "#dddcff"
        Behavior on radius { NumberAnimation { duration: 120 } }
    }

    contentItem: Item {
        Sym {
            anchors.centerIn: parent
            name: root.symbol
            size: root.glyph
            color: root.accent ? "#17153d" : "#f3f3f3"
        }
    }

    PC.ToolTip.text: text
    PC.ToolTip.visible: hovered && text.length > 0
    PC.ToolTip.delay: 600
}
