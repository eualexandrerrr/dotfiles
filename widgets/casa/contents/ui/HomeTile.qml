import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import "common"

T.AbstractButton {
    id: root

    property string symbol
    property string detail
    property string value
    property bool on: false
    property bool moving: false
    readonly property color ink: on ? "#17153d" : "#f3f3f3"
    readonly property color faded: on ? "#35335e" : "#b9b9b9"

    Layout.fillWidth: true
    Layout.preferredWidth: 1
    implicitHeight: 68
    Keys.onReturnPressed: clicked()
    Keys.onEnterPressed: clicked()
    Accessible.name: text
    Accessible.description: value ? detail + ", " + value + " no mês" : detail

    background: Rectangle {
        radius: root.on ? 24 : root.pressed ? 16 : 14
        color: root.on ? (root.hovered ? "#c1bfff" : "#b0aeff") : root.hovered && root.enabled ? "#303030" : "#242424"
        border.width: root.visualFocus ? 2 : 0
        border.color: "#dddcff"
        Behavior on radius { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        Behavior on color { ColorAnimation { duration: 140 } }
    }

    contentItem: Item {
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 12
            spacing: 10
            Glyph {
                name: root.symbol
                size: 22
                color: root.enabled ? root.ink : "#8c8c8c"
                spin: root.moving && root.on && root.symbol === "snowflake"
                breathe: root.moving && root.on && root.symbol === "bulb"
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                Txt {
                    Layout.fillWidth: true
                    text: root.text
                    size: 14
                    font.weight: Font.DemiBold
                    color: root.ink
                }
                Txt {
                    Layout.fillWidth: true
                    text: root.detail
                    size: 12
                    color: root.faded
                }
            }
            Txt {
                visible: text.length > 0
                text: root.value
                size: 12
                color: root.faded
                font.features: ({ "tnum": 1 })
            }
        }
    }
}
