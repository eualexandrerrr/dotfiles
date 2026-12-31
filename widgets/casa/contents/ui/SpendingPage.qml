import QtQuick
import QtQuick.Layouts
import "common"

Page {
    id: page

    property var control
    property int chosen: 0

    readonly property var info: control ? control.monthData : null
    readonly property var days: info && info.dias ? info.dias : []
    readonly property real highest: days.reduce((max, d) => Math.max(max, d.kwh ?? 0), 0)

    title: "Gastos"

    onInfoChanged: {
        if (info && (chosen < 1 || chosen > days.length || shownMonth !== info.mes)) {
            shownMonth = info.mes;
            chosen = info.ultimoDia || 1;
        }
    }
    property string shownMonth
    Component.onCompleted: chosen = info && info.ultimoDia ? info.ultimoDia : 1

    RowLayout {
        Layout.fillWidth: true
        IconButton {
            symbol: "go-previous"
            text: "Mês anterior"
            filled: false
            size: 36
            onClicked: page.control.stepMonth(-1)
        }
        Txt {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: page.info && page.info.nomeMes ? page.info.nomeMes : ""
            size: 15
            font.weight: Font.DemiBold
        }
        IconButton {
            symbol: "go-next"
            text: "Próximo mês"
            filled: false
            size: 36
            enabled: !!page.control && page.control.month < page.control.currentMonth()
            onClicked: page.control.stepMonth(1)
        }
    }

    Txt {
        visible: !!page.info && !!page.info.erro
        Layout.fillWidth: true
        Layout.leftMargin: 8
        wrapMode: Text.Wrap
        size: 13
        text: page.info ? page.info.erro ?? "" : ""
    }

    Empty {
        visible: !page.info || !page.info.temDado
        symbol: "go-home"
        text: !page.info ? "Lendo o gasto…" : page.info.situacao === "nao_conectado" ? "Não conectado" : page.info.situacao === "erro" ? "Não deu para ler o gasto" : page.info.atual ? "Sem dado ainda" : "Sem dado neste mês"
        detail: page.info && page.info.situacao === "sem_dado" && page.info.atual ? "O gasto aparece quando o celular enviar as primeiras leituras." : ""
    }

    ColumnLayout {
        visible: !!page.info && !!page.info.temDado
        Layout.fillWidth: true
        spacing: 0

        Txt {
            Layout.leftMargin: 8
            Layout.topMargin: 4
            text: page.info ? page.info.total ?? "" : ""
            size: 34
            font.weight: Font.DemiBold
            font.features: ({ "tnum": 1 })
        }
        Txt {
            visible: text.length > 0
            Layout.leftMargin: 8
            text: page.info ? page.info.aviso ?? "" : ""
            size: 13
            soft: true
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 8
            Layout.topMargin: 14
            spacing: 28
            Repeater {
                model: page.info && page.info.temDado ? [
                    { label: "Hoje", value: page.info.hoje },
                    { label: "Previsão", value: page.info.previsao },
                    { label: page.info.nomeAnterior, value: page.info.anterior }
                ].filter(c => c.value) : []
                delegate: Column {
                    required property var modelData
                    Txt {
                        text: modelData.label
                        size: 12
                        soft: true
                    }
                    Txt {
                        text: modelData.value
                        size: 16
                        font.weight: Font.DemiBold
                        font.features: ({ "tnum": 1 })
                    }
                }
            }
            Item { Layout.fillWidth: true }
        }

        Txt {
            Layout.fillWidth: true
            Layout.leftMargin: 8
            Layout.topMargin: 18
            text: page.days[page.chosen - 1] ? page.days[page.chosen - 1].texto : ""
            size: 13
        }

        Item {
            id: chart
            Layout.fillWidth: true
            Layout.leftMargin: 8
            Layout.rightMargin: 8
            Layout.topMargin: 8
            implicitHeight: 112
            activeFocusOnTab: true
            Accessible.role: Accessible.Chart
            Accessible.name: "Gasto por dia"
            Accessible.description: page.days[page.chosen - 1] ? page.days[page.chosen - 1].texto : ""
            Keys.onLeftPressed: page.chosen = Math.max(1, page.chosen - 1)
            Keys.onRightPressed: page.chosen = Math.min(page.days.length, page.chosen + 1)

            readonly property real slot: width / Math.max(1, page.days.length)

            Rectangle {
                anchors.fill: parent
                anchors.margins: -6
                radius: 10
                color: "transparent"
                border.width: chart.activeFocus ? 2 : 0
                border.color: "#dddcff"
            }
            Repeater {
                model: page.days
                delegate: Item {
                    required property var modelData
                    required property int index
                    readonly property bool picked: page.chosen === modelData.dia

                    x: index * chart.slot
                    width: chart.slot
                    height: chart.height

                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 92 - height
                        width: Math.max(3, parent.width - 3)
                        height: modelData.kwh === null ? 2 : Math.max(3, page.highest > 0 ? 92 * modelData.kwh / page.highest : 3)
                        radius: Math.min(3, height / 2)
                        color: parent.picked ? "#b0aeff" : modelData.kwh === null ? "#3d3d3d" : "#7a7a7a"
                    }
                    Txt {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 96
                        visible: modelData.dia === 1 || modelData.dia === 10 || modelData.dia === 20 || modelData.dia === page.days.length
                        text: modelData.dia
                        size: 12
                        soft: true
                        elide: Text.ElideNone
                    }
                }
            }
            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                function pick(x) {
                    page.chosen = Math.max(1, Math.min(page.days.length, Math.floor(x / chart.slot) + 1));
                }
                onPositionChanged: mouse => pick(mouse.x)
                onClicked: mouse => {
                    chart.forceActiveFocus();
                    pick(mouse.x);
                }
            }
        }
    }

    ColumnLayout {
        visible: !!page.info && !!page.info.temDado
        Layout.fillWidth: true
        Layout.topMargin: 14
        spacing: 2

        Repeater {
            model: page.info && page.info.temDado ? page.info.aparelhos : []
            delegate: RowLayout {
                required property var modelData
                Layout.fillWidth: true
                Layout.leftMargin: 8
                Layout.rightMargin: 8
                Layout.minimumHeight: 46
                spacing: 12
                Glyph {
                    name: modelData.icone
                    size: 20
                    color: "#b9b9b9"
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    Txt {
                        Layout.fillWidth: true
                        text: modelData.nome
                        size: 14
                        font.weight: Font.Medium
                    }
                    Txt {
                        Layout.fillWidth: true
                        text: modelData.detalhe + modelData.destaque
                        size: 12
                        soft: true
                        wrapMode: Text.Wrap
                    }
                }
                Txt {
                    text: modelData.valor
                    size: 14
                    font.features: ({ "tnum": 1 })
                }
            }
        }

        Txt {
            Layout.fillWidth: true
            Layout.leftMargin: 8
            Layout.rightMargin: 8
            Layout.topMargin: 10
            wrapMode: Text.Wrap
            size: 12
            soft: true
            text: page.info && page.info.tarifa ? page.info.tarifa + " Ajuste à mão e potência, só no celular." : ""
        }
    }
}
