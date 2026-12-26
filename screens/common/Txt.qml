import QtQuick

Text {
    property int size: 15
    property bool soft: false

    color: soft ? "#c9c9c9" : "#f3f3f3"
    font.family: "Google Sans Flex"
    font.pixelSize: size
    elide: Text.ElideRight
    textFormat: Text.PlainText
    verticalAlignment: Text.AlignVCenter
}
