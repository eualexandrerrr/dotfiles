import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "common"

Item {
    id: panel

    property var control
    property bool open: true
    property bool pinned: false
    property bool animate: Kirigami.Units.longDuration > 1
    property string page: "home"
    property var asking: []
    signal pinToggled()
    signal closing()

    readonly property int wanted: Math.min(760, Math.max(200, (loader.item ? loader.item.implicitHeight : 400) + 32))

    function showSpending() {
        control.showMonth(control.currentMonth());
        page = "spending";
    }
    function questionFor(list) {
        const names = list.map(b => b.nome);
        const joined = names.join(", ").replace(/, ([^,]*)$/, " e $1");
        if (!list.every(b => b.grupo === "ares")) {
            return "Desligar " + joined + "?";
        }
        if (list.length > 1) {
            return "Desligar os ares: " + joined + "?";
        }
        const first = names[0].split(" ")[0].toLowerCase();
        if (["sala", "cozinha", "suíte", "suite"].indexOf(first) >= 0) {
            return "Desligar o ar da " + names[0] + "?";
        }
        if (["quarto", "escritório", "escritorio", "banheiro"].indexOf(first) >= 0) {
            return "Desligar o ar do " + names[0] + "?";
        }
        return "Desligar o ar: " + names[0] + "?";
    }
    function dismiss() {
        asking = [];
        loader.item.forceActiveFocus();
    }

    onOpenChanged: {
        if (!open) {
            asking = [];
            page = "home";
        }
    }

    Loader {
        id: loader
        anchors.fill: parent
        anchors.margins: 16
        focus: true
        enabled: panel.asking.length === 0
        sourceComponent: panel.page === "home" ? home : spending
        onLoaded: {
            item.forceActiveFocus();
            enter.restart();
        }
        NumberAnimation {
            id: enter
            target: loader
            property: "opacity"
            from: 0
            to: 1
            duration: Kirigami.Units.shortDuration
        }
    }

    Component {
        id: home
        HomePage {
            control: panel.control
            pinned: panel.pinned
            moving: panel.animate && panel.open
            onPinToggled: panel.pinToggled()
            onAskOff: buttons => {
                panel.asking = buttons;
                cancel.forceActiveFocus();
            }
            onOpenSpending: panel.showSpending()
        }
    }
    Component {
        id: spending
        SpendingPage {
            control: panel.control
            pinned: panel.pinned
            onPinToggled: panel.pinToggled()
            onGoBack: panel.page = "home"
        }
    }

    Rectangle {
        anchors.fill: parent
        visible: panel.asking.length > 0
        color: "#b3000000"

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            onClicked: panel.dismiss()
        }
        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: 12
            height: question.implicitHeight + 36
            radius: 24
            color: "#242424"

            Keys.onEscapePressed: panel.dismiss()

            MouseArea { anchors.fill: parent }

            ColumnLayout {
                id: question
                anchors.fill: parent
                anchors.margins: 18
                spacing: 6

                Txt {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    size: 16
                    font.weight: Font.DemiBold
                    text: panel.asking.length > 0 ? panel.questionFor(panel.asking) : ""
                }
                Txt {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    size: 14
                    soft: true
                    text: panel.asking.length === 1 ? "Corta a energia da tomada." : "Corta a energia das tomadas."
                }
                RowLayout {
                    Layout.alignment: Qt.AlignRight
                    Layout.topMargin: 10
                    spacing: 8
                    Pill {
                        id: cancel
                        text: "Cancelar"
                        KeyNavigation.tab: confirm
                        onClicked: panel.dismiss()
                        Keys.onReturnPressed: panel.dismiss()
                        Keys.onEnterPressed: panel.dismiss()
                    }
                    Pill {
                        id: confirm
                        text: "Desligar"
                        accent: true
                        KeyNavigation.tab: cancel
                        Keys.onReturnPressed: clicked()
                        Keys.onEnterPressed: clicked()
                        onClicked: {
                            const list = panel.asking;
                            panel.dismiss();
                            list.forEach(b => panel.control.change(b, false));
                        }
                    }
                }
            }
        }
    }
}
