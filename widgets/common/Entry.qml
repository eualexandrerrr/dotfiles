import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import org.kde.kirigami as Kirigami

T.AbstractButton {
    id: root

    property string symbol
    property var picture
    property string title
    property string detail
    property bool chosen: false
    property bool first: true
    property bool last: true
    property bool wrap: false
    default property alias extra: slot.data

    Layout.fillWidth: true
    implicitHeight: Math.max(56, body.implicitHeight + 20)
    Accessible.name: title
    Accessible.description: detail

    background: Rectangle {
        topLeftRadius: root.first ? 14 : 6
        topRightRadius: topLeftRadius
        bottomLeftRadius: root.last ? 14 : 6
        bottomRightRadius: bottomLeftRadius
        color: root.chosen ? "#34324f" : root.hovered ? "#2c2c2c" : "#242424"
        border.width: root.visualFocus ? 2 : 0
        border.color: "#dddcff"
    }

    contentItem: Item {
        RowLayout {
            id: body
            anchors.verticalCenter: parent.verticalCenter
            x: 14
            width: parent.width - 26
            spacing: 12

            Kirigami.Icon {
                visible: !!root.picture
                source: root.picture
                Layout.preferredWidth: 24
                Layout.preferredHeight: 24
            }
            Sym {
                visible: !root.picture && root.symbol.length > 0
                name: root.symbol
                size: 22
                color: root.chosen ? "#dddcff" : "#f3f3f3"
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                Txt {
                    Layout.fillWidth: true
                    text: root.title
                    size: 14
                    font.weight: Font.Medium
                    color: root.chosen ? "#dddcff" : "#f3f3f3"
                    maximumLineCount: root.wrap ? 2 : 1
                    wrapMode: root.wrap ? Text.Wrap : Text.NoWrap
                }
                Txt {
                    Layout.fillWidth: true
                    visible: text.length > 0
                    text: root.detail
                    size: 13
                    soft: true
                    maximumLineCount: root.wrap ? 4 : 1
                    wrapMode: root.wrap ? Text.Wrap : Text.NoWrap
                }
            }
            RowLayout {
                id: slot
                spacing: 6
            }
        }
    }
}
