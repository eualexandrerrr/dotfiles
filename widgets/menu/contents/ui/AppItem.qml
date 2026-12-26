import QtQuick
import org.kde.kirigami as Kirigami
import "common"

MouseArea {
    id: root

    required property var model
    required property int index
    property var view
    property var page
    property bool tall: false
    property bool chosen: false
    property bool first: true
    property bool last: true
    readonly property bool current: view.currentIndex === index
    readonly property string detail: tall ? "" : page.clean(model.description, model.display)

    function run() {
        page.trigger(view.model, index);
    }

    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    enabled: model.disabled !== true
    opacity: page.dragged === root ? 0.4 : 1
    Accessible.role: Accessible.ListItem
    Accessible.name: model.display ?? ""
    Accessible.description: detail
    Accessible.onPressAction: run()
    onPositionChanged: {
        if (page.moved()) {
            view.currentIndex = index;
        }
    }
    onPressed: mouse => {
        if (mouse.button === Qt.RightButton) {
            page.openActions(root, mouse.x, mouse.y);
        }
    }
    onClicked: mouse => {
        if (mouse.button === Qt.LeftButton) {
            run();
        }
    }

    DragHandler {
        target: null
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad | PointerDevice.Stylus
        enabled: String(root.model.url ?? "").length > 0
        onActiveChanged: root.page.drag(root, active)
    }

    Rectangle {
        anchors.fill: parent
        anchors.margins: root.tall ? 4 : 0
        topLeftRadius: root.tall || root.first ? 14 : 6
        topRightRadius: topLeftRadius
        bottomLeftRadius: root.tall || root.last ? 14 : 6
        bottomRightRadius: bottomLeftRadius
        color: root.chosen && root.current ? "#34324f" : root.pressed ? "#3affffff" : root.current ? "#24ffffff" : root.tall ? "transparent" : "#14ffffff"
    }

    Item {
        id: picture
        width: root.tall ? 44 : 28
        height: width
        x: root.tall ? (parent.width - width) / 2 : 14
        y: root.tall ? (parent.height - height - 26) / 2 : (parent.height - height) / 2
        Kirigami.Icon {
            anchors.fill: parent
            source: root.model.decoration
        }
    }
    property alias picture: picture

    Txt {
        visible: root.tall
        anchors.top: picture.bottom
        anchors.topMargin: 8
        x: 6
        width: parent.width - 12
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        maximumLineCount: 2
        lineHeight: 0.95
        text: root.model.display ?? ""
        size: 14
        font.weight: Font.Medium
    }
    Column {
        visible: !root.tall
        anchors.verticalCenter: parent.verticalCenter
        x: 54
        width: parent.width - 54 - (enter.visible ? 74 : 14)
        Txt {
            width: parent.width
            text: root.model.display ?? ""
            size: 14
            font.weight: Font.Medium
            color: root.chosen && root.current ? "#dddcff" : "#f3f3f3"
        }
        Txt {
            width: parent.width
            visible: text.length > 0
            text: root.detail
            size: 12
            soft: true
        }
    }
    Txt {
        id: enter
        visible: root.chosen && root.current && !root.tall
        anchors.right: parent.right
        anchors.rightMargin: 16
        anchors.verticalCenter: parent.verticalCenter
        text: "Enter"
        size: 13
        soft: true
    }
}
