import QtQuick
import QtQuick.Templates as T

T.TextField {
    id: root

    property string symbol
    property string hint
    property bool secret: false
    property bool shown: false
    property bool failed: false
    signal submitted()

    implicitWidth: 340
    implicitHeight: 56
    leftPadding: 52
    rightPadding: secret ? 104 : 20
    color: "#f3f3f3"
    selectionColor: "#b0aeff"
    selectedTextColor: "#17153d"
    font.family: "Google Sans Flex"
    font.pixelSize: 16
    verticalAlignment: TextInput.AlignVCenter
    echoMode: secret && !shown ? TextInput.Password : TextInput.Normal
    passwordCharacter: "•"
    inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText
    Accessible.name: hint
    onAccepted: submitted()
    onTextEdited: failed = false

    background: Rectangle {
        radius: height / 2
        color: "#b3101010"
        border.width: 2
        border.color: root.failed ? "#ff6d6d" : root.activeFocus ? "#b0aeff" : "#4dffffff"
        Glyph {
            x: 18
            anchors.verticalCenter: parent.verticalCenter
            name: root.symbol
            color: "#c9c9c9"
        }
        Txt {
            x: 52
            anchors.verticalCenter: parent.verticalCenter
            visible: root.text.length === 0 && root.preeditText.length === 0
            text: root.hint
            size: 16
            soft: true
        }
    }

    Row {
        visible: root.secret
        anchors.right: parent.right
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        spacing: 4
        Round {
            visible: root.text.length > 0
            size: 40
            glyph: 20
            filled: false
            symbol: root.shown ? "visibility_off" : "visibility"
            Accessible.name: root.shown ? "Esconder a senha" : "Mostrar a senha"
            onClicked: root.shown = !root.shown
        }
        Round {
            size: 40
            glyph: 20
            accent: true
            symbol: "arrow_forward"
            Accessible.name: "Entrar"
            onClicked: root.submitted()
        }
    }
}
