import QtQuick
import QtQuick.Templates as T

T.Slider {
    id: root

    property string symbol
    property bool dimmed: false
    property int thickness: 44

    readonly property real cut: visualPosition * (width - 12) + 6

    implicitHeight: thickness
    implicitWidth: 200
    from: 0
    to: 100
    stepSize: 1
    Accessible.name: symbol

    background: Item {
        Rectangle {
            x: 0
            width: Math.max(0, root.cut - 5)
            height: parent.height
            topLeftRadius: Math.min(16, height / 2)
            bottomLeftRadius: topLeftRadius
            topRightRadius: 4
            bottomRightRadius: 4
            color: root.dimmed ? "#6b6a86" : "#b0aeff"
        }
        Rectangle {
            x: Math.min(parent.width, root.cut + 5)
            width: Math.max(0, parent.width - x)
            height: parent.height
            topRightRadius: Math.min(16, height / 2)
            bottomRightRadius: topRightRadius
            topLeftRadius: 4
            bottomLeftRadius: 4
            color: "#303030"
        }
        Sym {
            visible: root.symbol.length > 0
            x: root.cut > 44 ? 12 : root.cut + 14
            anchors.verticalCenter: parent.verticalCenter
            name: root.symbol
            size: 22
            color: root.cut > 44 ? "#17153d" : "#f3f3f3"
        }
    }

    handle: Rectangle {
        x: root.cut - 2
        y: root.thickness > 30 ? 0 : -3
        width: root.pressed ? 2 : 4
        height: root.height - y * 2
        radius: 2
        color: root.visualFocus ? "#ffffff" : root.dimmed ? "#8c8c8c" : "#dddcff"
    }

    WheelHandler {
        onWheel: event => {
            root.value = Math.max(root.from, Math.min(root.to, root.value + (event.angleDelta.y > 0 ? 5 : -5)));
            root.moved();
        }
    }
}
