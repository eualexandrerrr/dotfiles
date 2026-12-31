import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import "common"

Page {
    id: page

    property var control
    property bool moving: false
    signal askOff(var buttons)
    signal openSpending()

    readonly property var house: control ? control.house : null
    readonly property string situation: house ? house.situacao : "carregando"
    readonly property int shown: control ? control.lights.length + control.cooling.length + control.others.length + control.situations.length : 0
    readonly property string monthName: control && control.spending && control.spending.nomeMes ? control.spending.nomeMes : new Date().toLocaleDateString(Qt.locale("pt_BR"), "MMMM").replace(/^./, c => c.toUpperCase())
    readonly property string monthTotal: control && control.spending && control.spending.temDado ? control.spending.totalSimples : "sem dado ainda"

    title: "Casa"
    back: false

    function press(button) {
        const on = button.estado !== "ligado";
        if (!on && button.confirmar) {
            askOff([button]);
        } else {
            control.change(button, on);
        }
    }
    function detailOf(button) {
        if (button.estado === "sem_conexao") {
            return "Sem conexão";
        }
        if (button.estado === "sem_dado") {
            return "Sem leitura";
        }
        const on = button.estado === "ligado";
        return button.grupo === "luzes" ? (on ? "Acesa" : "Apagada") : (on ? "Ligado" : "Desligado");
    }

    Txt {
        visible: text.length > 0
        Layout.fillWidth: true
        Layout.leftMargin: 8
        Layout.rightMargin: 8
        Layout.bottomMargin: 6
        wrapMode: Text.Wrap
        size: 13
        text: !page.control ? "" : page.control.failure || (page.shown > 0 && page.house && page.house.erro ? page.house.erro : "")
        Accessible.role: Accessible.AlertMessage
        Accessible.name: text
    }

    Empty {
        visible: page.shown === 0
        symbol: page.situation === "chave_recusada" || page.situation === "nao_conectado" ? "dialog-password" : page.situation === "sem_internet" ? "network-offline" : "go-home"
        text: ({ carregando: "Lendo a casa…", nao_conectado: "Não conectado", chave_recusada: "Chave recusada", sem_internet: "Sem internet", pausa: "Consultas em pausa", erro: "Não deu para ler a casa", ok: "Nenhum aparelho" })[page.situation] ?? ""
        detail: page.situation === "carregando" ? "" : page.house && page.house.erro ? page.house.erro : "Adicione os aparelhos no app Smart Life."
    }

    Repeater {
        model: [
            { key: "lights", title: "Luzes", action: "Apagar todas", symbol: "bulb" },
            { key: "cooling", title: "Ar-condicionado", action: "Desligar todos", symbol: "snowflake" },
            { key: "others", title: "Outros", action: "", symbol: "plug" }
        ]
        delegate: ColumnLayout {
            id: section

            required property var modelData
            readonly property var buttons: page.control ? page.control[modelData.key] : []
            readonly property var lit: buttons.filter(b => b.estado === "ligado")

            visible: buttons.length > 0
            Layout.fillWidth: true
            spacing: 2

            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: 8
                Heading {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 32
                    verticalAlignment: Text.AlignVCenter
                    Layout.topMargin: 0
                    Layout.bottomMargin: 0
                    text: section.modelData.title
                }
                T.AbstractButton {
                    id: all
                    visible: section.modelData.action.length > 0
                    enabled: section.lit.length > 0
                    text: section.modelData.action
                    implicitHeight: 32
                    implicitWidth: label.implicitWidth + 24
                    Accessible.name: text
                    Keys.onReturnPressed: clicked()
                    Keys.onEnterPressed: clicked()
                    onClicked: {
                        if (section.lit.some(b => b.confirmar)) {
                            page.askOff(section.lit);
                        } else {
                            section.lit.forEach(b => page.control.change(b, false));
                        }
                    }
                    background: Rectangle {
                        radius: 16
                        color: all.hovered && all.enabled ? "#303030" : "transparent"
                        border.width: all.visualFocus ? 2 : 0
                        border.color: "#dddcff"
                    }
                    contentItem: Item {
                        Txt {
                            id: label
                            anchors.fill: parent
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            text: all.text
                            size: 13
                            font.weight: Font.Medium
                            color: all.enabled ? "#f3f3f3" : "#6f6f6f"
                        }
                    }
                }
            }

            GridLayout {
                Layout.fillWidth: true
                columns: 2
                columnSpacing: 8
                rowSpacing: 8
                uniformCellWidths: true

                Repeater {
                    model: section.buttons.length
                    delegate: HomeTile {
                        readonly property var entry: section.buttons[index] ?? ({})
                        required property int index

                        Layout.columnSpan: index === 0 && section.modelData.key !== "lights" && (section.buttons.length % 2 === 1) ? 2 : 1
                        symbol: section.modelData.symbol
                        text: entry.nome ?? ""
                        detail: page.detailOf(entry)
                        value: page.control.valueOf(entry.id)
                        on: entry.estado === "ligado"
                        moving: page.moving
                        enabled: entry.estado !== "sem_conexao"
                        onClicked: page.press(entry)
                    }
                }
            }
        }
    }

    Flow {
        visible: page.shown > 0 && page.control.situations.length > 0
        Layout.fillWidth: true
        Layout.topMargin: 12
        Layout.leftMargin: 8
        spacing: 16

        Repeater {
            model: page.control ? page.control.situations : []
            delegate: Row {
                required property var modelData
                spacing: 6
                height: 24
                Glyph {
                    anchors.verticalCenter: parent.verticalCenter
                    name: modelData.robo ? "robot" : "door"
                    size: 16
                    color: "#b9b9b9"
                }
                Txt {
                    anchors.verticalCenter: parent.verticalCenter
                    text: modelData.texto
                    size: 12
                    soft: true
                }
            }
        }
    }

    T.AbstractButton {
        id: month
        visible: page.shown > 0
        Layout.fillWidth: true
        implicitHeight: 40
        Keys.onReturnPressed: clicked()
        Keys.onEnterPressed: clicked()
        Accessible.name: "Gastos de " + page.monthName + ", " + page.monthTotal
        onClicked: page.openSpending()
        background: Rectangle {
            radius: 20
            color: month.hovered ? "#303030" : "transparent"
            border.width: month.visualFocus ? 2 : 0
            border.color: "#dddcff"
        }
        contentItem: Item {
            Txt {
                anchors.left: parent.left
                anchors.leftMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                text: page.monthName
                size: 13
                soft: true
            }
            Row {
                anchors.right: parent.right
                anchors.rightMargin: 4
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6
                Txt {
                    anchors.verticalCenter: parent.verticalCenter
                    text: page.monthTotal
                    size: 14
                    font.weight: Font.DemiBold
                    font.features: ({ "tnum": 1 })
                }
                Sym {
                    anchors.verticalCenter: parent.verticalCenter
                    name: "go-next"
                    size: 16
                    color: "#b9b9b9"
                }
            }
        }
    }
}
