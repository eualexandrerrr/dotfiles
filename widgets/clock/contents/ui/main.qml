import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.clock
import org.kde.plasma.plasmoid
import "common"

PlasmoidItem {
    id: root

    property bool pinned: false
    property var agenda: []
    readonly property var region: Qt.locale("pt_BR")
    readonly property date now: clock.dateTime

    function refresh() {
        shell.run("command -v node >/dev/null && [ -f \"$HOME/Claude/ferramentas/agenda.mjs\" ] && node \"$HOME/Claude/ferramentas/agenda.mjs\" lista", out => {
            const found = [];
            for (const line of out.split("\n")) {
                const match = line.match(/^(\d{2})\/(\d{2})\/(\d{4}) \([^)]*\) (.+?)(?: — (.*))?$/);
                if (match) {
                    found.push({ date: new Date(Number(match[3]), Number(match[2]) - 1, Number(match[1])), title: match[4], detail: match[5] ?? "" });
                }
            }
            agenda = found.sort((a, b) => a.date - b.date);
        });
    }

    preferredRepresentation: compactRepresentation
    hideOnWindowDeactivate: !pinned
    Plasmoid.icon: "preferences-system-time"
    toolTipMainText: now.toLocaleDateString(region, "dddd, d 'de' MMMM 'de' yyyy")
    toolTipSubText: {
        const next = agenda.find(item => item.date.getTime() >= new Date(now.getFullYear(), now.getMonth(), now.getDate()).getTime());
        return next ? next.date.toLocaleDateString(region, "d 'de' MMMM") + ": " + next.title : "";
    }
    onExpandedChanged: isOpen => {
        if (isOpen) {
            refresh();
        }
    }
    Component.onCompleted: refresh()

    Clock { id: clock }
    Shell { id: shell }

    compactRepresentation: MouseArea {
        id: face

        property bool wasOpen: false

        Layout.minimumWidth: text.implicitWidth + 34
        Layout.maximumWidth: Layout.minimumWidth
        hoverEnabled: true
        activeFocusOnTab: true
        Accessible.name: "Relógio e calendário"
        Accessible.role: Accessible.Button
        onPressed: wasOpen = root.expanded
        onClicked: root.expanded = !wasOpen
        Keys.onReturnPressed: root.expanded = !root.expanded
        Keys.onSpacePressed: root.expanded = !root.expanded

        Rectangle {
            anchors.centerIn: parent
            width: parent.width - 6
            height: Math.min(34, parent.height - 8)
            radius: height / 2
            color: root.expanded ? "#34324f" : face.containsMouse ? "#24ffffff" : "#12ffffff"
            border.width: face.activeFocus ? 2 : 0
            border.color: "#b0aeff"
            Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration } }
        }
        Row {
            id: text
            anchors.centerIn: parent
            spacing: 9
            Txt {
                id: hour
                text: Qt.formatTime(root.now, "HH:mm")
                size: 17
                font.weight: Font.DemiBold
                font.features: ({ "tnum": 1 })
            }
            Txt {
                anchors.baseline: hour.baseline
                text: root.now.toLocaleDateString(root.region, "ddd, d MMM").replace(/\./g, "")
                size: 15
            }
        }
    }

    fullRepresentation: Item {
        Layout.minimumWidth: 404
        Layout.preferredWidth: 404
        Layout.maximumWidth: 404
        Layout.minimumHeight: Math.min(760, calendar.implicitHeight + 32)
        Layout.preferredHeight: Layout.minimumHeight
        Layout.maximumHeight: Layout.minimumHeight
        focus: true

        CalendarPage {
            id: calendar
            anchors.fill: parent
            anchors.margins: 16
            focus: true
            today: new Date(root.now.getFullYear(), root.now.getMonth(), root.now.getDate())
            agenda: root.agenda
            region: root.region
            pinned: root.pinned
            open: root.expanded
            onPinToggled: root.pinned = !root.pinned
            onClosing: root.expanded = root.pinned
        }
    }
}
