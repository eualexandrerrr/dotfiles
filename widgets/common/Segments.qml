import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T

RowLayout {
    id: root

    property var options: []
    property int current: 0
    signal picked(int index)

    spacing: 3

    Repeater {
        model: root.options

        T.AbstractButton {
            id: option

            required property int index
            required property string modelData
            readonly property bool on: root.current === index

            Layout.fillWidth: true
            Layout.preferredWidth: 1
            implicitHeight: 40
            Accessible.name: modelData
            onClicked: root.picked(index)

            background: Rectangle {
                readonly property int outer: 20
                topLeftRadius: option.on || option.index === 0 ? outer : 8
                bottomLeftRadius: topLeftRadius
                topRightRadius: option.on || option.index === root.options.length - 1 ? outer : 8
                bottomRightRadius: topRightRadius
                color: option.on ? "#b0aeff" : option.hovered ? "#303030" : "#242424"
            }
            contentItem: Txt {
                text: option.modelData
                size: 14
                font.weight: option.on ? Font.DemiBold : Font.Medium
                horizontalAlignment: Text.AlignHCenter
                color: option.on ? "#17153d" : "#f3f3f3"
            }
        }
    }
}
