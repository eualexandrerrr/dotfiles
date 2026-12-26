import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import "common"

Page {
    id: root

    property date today
    property var agenda: []
    property var region
    property bool open: false
    property date selected: today
    property int year: today.getFullYear()
    property int month: today.getMonth()
    property int view: 0
    readonly property int decade: Math.floor(year / 12) * 12
    readonly property var events: agenda.filter(item => same(item.date, selected))
    readonly property var coming: agenda.filter(item => item.date >= today && !same(item.date, selected)).slice(0, 3)

    function same(a, b) {
        return a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth() && a.getDate() === b.getDate();
    }
    function capital(text) {
        return text.charAt(0).toUpperCase() + text.slice(1);
    }
    function goToday() {
        selected = today;
        year = today.getFullYear();
        month = today.getMonth();
        view = 0;
    }
    function step(way) {
        if (view === 0) {
            const next = new Date(year, month + way, 1);
            year = next.getFullYear();
            month = next.getMonth();
        } else {
            year += view === 1 ? way : way * 12;
        }
    }
    function pick(day) {
        selected = day;
        year = day.getFullYear();
        month = day.getMonth();
    }
    function distance(day) {
        const days = Math.round((day - today) / 86400000);
        return days === 0 ? "hoje" : days === 1 ? "amanhã" : days > 1 ? "em " + days + " dias" : days === -1 ? "ontem" : "há " + -days + " dias";
    }

    title: "Calendário"
    back: false
    settings: "kcm_clock"
    onOpenChanged: if (!open) goToday()

    Keys.onLeftPressed: pick(new Date(selected.getFullYear(), selected.getMonth(), selected.getDate() - 1))
    Keys.onRightPressed: pick(new Date(selected.getFullYear(), selected.getMonth(), selected.getDate() + 1))
    Keys.onUpPressed: pick(new Date(selected.getFullYear(), selected.getMonth(), selected.getDate() - 7))
    Keys.onDownPressed: pick(new Date(selected.getFullYear(), selected.getMonth(), selected.getDate() + 7))

    actions: Pill {
        text: "Hoje"
        enabled: !root.same(root.selected, root.today) || root.month !== root.today.getMonth() || root.year !== root.today.getFullYear() || root.view !== 0
        onClicked: root.goToday()
    }

    Segments {
        Layout.fillWidth: true
        options: ["Dias", "Meses", "Anos"]
        current: root.view
        onPicked: index => root.view = index
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: 12
        Layout.bottomMargin: 4
        IconButton {
            symbol: "go-previous"
            filled: false
            text: "Anterior"
            onClicked: root.step(-1)
        }
        Txt {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            font.weight: Font.DemiBold
            size: 16
            text: root.view === 0 ? root.capital(new Date(root.year, root.month, 1).toLocaleDateString(root.region, "MMMM 'de' yyyy")) : root.view === 1 ? root.year : root.decade + " a " + (root.decade + 11)
        }
        IconButton {
            symbol: "go-next"
            filled: false
            text: "Próximo"
            onClicked: root.step(1)
        }
    }

    Item {
        Layout.fillWidth: true
        implicitHeight: 24 + 6 * 46

        Grid {
            id: days
            readonly property real cell: parent.width / 7
            readonly property date start: new Date(root.year, root.month, 1 - new Date(root.year, root.month, 1).getDay())
            visible: root.view === 0
            columns: 7

            Repeater {
                model: ["dom", "seg", "ter", "qua", "qui", "sex", "sáb"]
                Txt {
                    required property string modelData
                    width: days.cell
                    height: 24
                    horizontalAlignment: Text.AlignHCenter
                    text: modelData
                    size: 13
                    color: "#8c8c8c"
                }
            }
            Repeater {
                model: 42
                T.AbstractButton {
                    id: day
                    required property int index
                    readonly property date when: new Date(days.start.getFullYear(), days.start.getMonth(), days.start.getDate() + index)
                    readonly property bool inside: when.getMonth() === root.month
                    readonly property bool isToday: root.same(when, root.today)
                    readonly property bool isSelected: root.same(when, root.selected)
                    readonly property bool marked: root.agenda.some(item => root.same(item.date, when))
                    width: days.cell
                    height: 46
                    Accessible.name: when.toLocaleDateString(root.region, "dddd, d 'de' MMMM 'de' yyyy")
                    onClicked: root.pick(when)
                    background: Item {
                        Rectangle {
                            anchors.centerIn: parent
                            width: 42
                            height: 42
                            radius: 21
                            color: day.isToday ? "#b0aeff" : day.isSelected ? "#34324f" : day.hovered ? "#242424" : "transparent"
                            border.width: day.isToday && day.isSelected && !root.same(root.selected, root.today) ? 2 : 0
                        }
                    }
                    contentItem: Item {
                        Txt {
                            anchors.centerIn: parent
                            text: day.when.getDate()
                            font.weight: day.isToday || day.isSelected ? Font.DemiBold : Font.Normal
                            color: day.isToday ? "#17153d" : day.isSelected ? "#dddcff" : day.inside ? "#f3f3f3" : "#6b6b6b"
                        }
                        Rectangle {
                            visible: day.marked
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 34
                            width: 5
                            height: 5
                            radius: 2.5
                            color: day.isToday ? "#17153d" : "#ffc857"
                        }
                    }
                }
            }
        }

        Grid {
            id: blocks
            visible: root.view !== 0
            anchors.fill: parent
            columns: 3
            rowSpacing: 8
            columnSpacing: 8
            Repeater {
                model: 12
                T.AbstractButton {
                    id: block
                    required property int index
                    readonly property int number: root.decade + index
                    readonly property bool current: root.view === 1 ? root.year === root.today.getFullYear() && index === root.today.getMonth() : number === root.today.getFullYear()
                    width: (blocks.width - 16) / 3
                    height: (blocks.height - 24) / 4
                    text: root.view === 1 ? root.capital(root.region.standaloneMonthName(index, Locale.LongFormat)) : number
                    Accessible.name: text
                    onClicked: {
                        if (root.view === 1) {
                            root.month = index;
                            root.view = 0;
                        } else {
                            root.year = number;
                            root.view = 1;
                        }
                    }
                    background: Rectangle {
                        radius: 14
                        color: block.current ? "#b0aeff" : block.hovered ? "#303030" : "#242424"
                    }
                    contentItem: Txt {
                        horizontalAlignment: Text.AlignHCenter
                        text: block.text
                        size: 14
                        font.weight: Font.Medium
                        color: block.current ? "#17153d" : "#f3f3f3"
                    }
                }
            }
        }
    }

    Heading { text: root.capital(root.selected.toLocaleDateString(root.region, "dddd, d 'de' MMMM")) }
    Txt {
        visible: root.events.length === 0
        Layout.leftMargin: 8
        Layout.bottomMargin: 4
        text: "Nada marcado"
        size: 14
    }
    Repeater {
        id: dayList
        model: root.events
        Entry {
            required property int index
            required property var modelData
            symbol: "view-calendar"
            title: modelData.title
            detail: modelData.detail
            wrap: true
            first: index === 0
            last: index === dayList.count - 1
        }
    }
    Heading {
        visible: root.coming.length > 0
        text: "Próximos"
    }
    Repeater {
        id: nextList
        model: root.coming
        Entry {
            required property int index
            required property var modelData
            symbol: "view-calendar"
            title: modelData.title
            detail: root.capital(modelData.date.toLocaleDateString(root.region, "d 'de' MMMM")) + ", " + root.distance(modelData.date)
            first: index === 0
            last: index === nextList.count - 1
            onClicked: root.pick(modelData.date)
        }
    }
}
