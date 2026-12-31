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
    signal pinToggled()
    signal closing()

    readonly property int wanted: Math.min(760, Math.max(200, (loader.item ? loader.item.implicitHeight : 400) + 32))

    function showSpending() {
        control.showMonth(control.currentMonth());
        page = "spending";
    }

    onOpenChanged: {
        if (!open) {
            page = "home";
        }
    }

    Loader {
        id: loader
        anchors.fill: parent
        anchors.margins: 16
        focus: true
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
}
