import QtQuick
import QtQuick.Layouts
import org.kde.kcmutils as KCMUtils
import org.kde.plasma.private.keyboardindicator as Indicator
import org.kde.plasma.workspace.keyboardlayout as Layouts
import "../common"

Page {
    id: root

    property var applet

    title: "Teclado"
    settings: "kcm_keyboard"
    pinned: applet?.pinned ?? false

    Layouts.KeyboardLayout { id: layouts }
    readonly property var screenKeys: Layouts.KWinVirtualKeyboard
    Indicator.KeyState {
        id: caps
        key: Qt.Key_CapsLock
    }
    Indicator.KeyState {
        id: num
        key: Qt.Key_NumLock
    }

    Repeater {
        model: layouts.layoutsList
        Entry {
            required property int index
            required property var modelData
            symbol: "input-keyboard"
            title: modelData.longName
            chosen: layouts.layout === index
            first: index === 0
            last: false
            onClicked: layouts.layout = index
            Sym {
                visible: parent.parent.parent.parent.chosen
                name: "checkmark"
                size: 20
                color: "#dddcff"
            }
        }
    }
    Entry {
        symbol: "arrow-up"
        title: "Caps Lock"
        detail: caps.locked ? "Ligado" : "Desligado"
        first: layouts.layoutsList.length === 0
        last: false
        onClicked: caps.lock(!caps.locked)
        Toggle {
            text: "Caps Lock"
            on: caps.locked
            onClicked: caps.lock(!caps.locked)
        }
    }
    Entry {
        symbol: "configure-shortcuts"
        title: "Num Lock"
        detail: num.locked ? "Ligado" : "Desligado"
        first: false
        last: false
        onClicked: num.lock(!num.locked)
        Toggle {
            text: "Num Lock"
            on: num.locked
            onClicked: num.lock(!num.locked)
        }
    }
    Entry {
        visible: root.screenKeys.available
        symbol: "input-keyboard-virtual"
        title: "Teclado na tela"
        first: false
        last: false
        onClicked: root.screenKeys.active = !root.screenKeys.active
        Toggle {
            text: "Teclado na tela"
            on: root.screenKeys.active
            onClicked: root.screenKeys.active = !root.screenKeys.active
        }
    }
    Entry {
        symbol: "face-smile"
        title: "Emojis"
        detail: "Meta + ."
        first: false
        onClicked: root.applet.launch("plasma-emojier")
        Sym {
            name: "go-next"
            size: 18
            color: "#b9b9b9"
        }
    }
}
