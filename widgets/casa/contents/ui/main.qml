import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid

PlasmoidItem {
    id: root

    property bool pinned: false

    preferredRepresentation: compactRepresentation
    hideOnWindowDeactivate: !pinned
    Plasmoid.icon: "go-home"
    toolTipMainText: "Casa"
    toolTipSubText: {
        const house = controller.house;
        if (!house) {
            return "Lendo a casa…";
        }
        if (!house.lido && house.erro) {
            return house.erro;
        }
        const spent = controller.spending;
        const month = spent && spent.temDado ? spent.nomeMes + ": " + spent.totalSimples : "Gasto do mês: sem dado ainda";
        return (controller.lit.length ? "Ligado: " + controller.lit.map(b => b.nome).join(", ") : "Tudo desligado") + "\n" + month + (house.erro ? "\n" + house.erro : "");
    }

    Control {
        id: controller
        open: root.expanded
    }

    compactRepresentation: Face {
        control: controller
        expanded: root.expanded
        onToggle: open => root.expanded = open
    }

    fullRepresentation: Item {
        Layout.minimumWidth: 404
        Layout.preferredWidth: 404
        Layout.maximumWidth: 404
        Layout.minimumHeight: body.wanted
        Layout.preferredHeight: body.wanted
        Layout.maximumHeight: body.wanted
        focus: true

        Panel {
            id: body
            anchors.fill: parent
            focus: true
            control: controller
            open: root.expanded
            pinned: root.pinned
            onPinToggled: root.pinned = !root.pinned
        }
    }
}
