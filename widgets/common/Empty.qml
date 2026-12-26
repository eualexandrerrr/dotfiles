import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: root

    property string symbol
    property string text
    property string detail

    Layout.fillWidth: true
    Layout.topMargin: 30
    Layout.bottomMargin: 30
    spacing: 8

    Sym {
        Layout.alignment: Qt.AlignHCenter
        name: root.symbol
        size: 36
        color: "#8c8c8c"
    }
    Txt {
        Layout.fillWidth: true
        horizontalAlignment: Text.AlignHCenter
        text: root.text
        font.weight: Font.Medium
    }
    Txt {
        Layout.fillWidth: true
        visible: text.length > 0
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        text: root.detail
        size: 13
        soft: true
    }
}
