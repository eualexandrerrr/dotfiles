import QtQuick
import org.kde.kirigami as Kirigami

Text {
    property int size: 15
    property bool soft: false

    color: soft ? "#b9b9b9" : "#f3f3f3"
    font.family: Kirigami.Theme.defaultFont.family
    font.pixelSize: size
    elide: Text.ElideRight
    textFormat: Text.PlainText
    verticalAlignment: Text.AlignVCenter
}
