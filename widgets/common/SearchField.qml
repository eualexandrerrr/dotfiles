import QtQuick
import QtQuick.Templates as T
import org.kde.kirigami as Kirigami

T.TextField {
    id: root

    property string symbol: "search"
    property string hint: "Pesquisar"
    property bool secret: false
    property bool quiet: false
    property int glyph: 20

    implicitHeight: 44
    leftPadding: 46
    rightPadding: 16
    color: "#f3f3f3"
    font.family: Kirigami.Theme.defaultFont.family
    font.pixelSize: 15
    verticalAlignment: Text.AlignVCenter
    selectByMouse: true
    selectionColor: "#5a57a0"
    selectedTextColor: "#ffffff"
    echoMode: secret ? TextInput.Password : TextInput.Normal
    Accessible.name: hint

    background: Rectangle {
        radius: height / 2
        color: root.hovered ? "#2c2c2c" : "#242424"
        border.width: root.activeFocus && !(root.quiet && root.text.length === 0) ? 2 : 0
        border.color: "#b0aeff"
        Sym {
            x: root.leftPadding - root.glyph - 12
            anchors.verticalCenter: parent.verticalCenter
            name: root.symbol
            size: root.glyph
            color: "#b9b9b9"
        }
        Txt {
            x: root.leftPadding
            anchors.verticalCenter: parent.verticalCenter
            visible: root.text.length === 0 && root.preeditText.length === 0
            text: root.hint
            color: "#a3a3a3"
        }
    }
}
