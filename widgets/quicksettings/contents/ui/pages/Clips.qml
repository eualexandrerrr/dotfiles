import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.private.clipboard as Clipboard
import "../common"

Page {
    id: root

    property var applet
    property string search
    property bool confirming: false

    title: "Copiados"
    pinned: applet?.pinned ?? false

    Clipboard.HistoryModel { id: history }

    SearchField {
        Layout.fillWidth: true
        Layout.bottomMargin: 9
        onTextChanged: root.search = text
    }
    Repeater {
        id: list
        model: history
        Entry {
            id: item
            required property int index
            required property var model
            readonly property string clipText: String(model.display ?? "").trim()
            readonly property bool isImage: (model.imageSize?.width ?? 0) > 0

            visible: index < 60 && (root.search.length === 0 || clipText.toLowerCase().includes(root.search.toLowerCase()))
            symbol: isImage ? "image-x-generic" : /^https?:\/\//.test(clipText) ? "link" : "format-text-bold"
            title: isImage ? "Imagem, " + model.imageSize.width + " × " + model.imageSize.height : clipText.replace(/\s+/g, " ")
            detail: index === 0 ? "Pronto para colar" : ""
            chosen: index === 0
            wrap: true
            first: index === 0
            last: index === list.count - 1
            onClicked: {
                history.moveToTop(model.uuid);
                root.closing();
            }
            Kirigami.Icon {
                visible: item.isImage
                source: item.isImage ? item.model.decoration : ""
                Layout.preferredWidth: 58
                Layout.preferredHeight: 36
            }
            IconButton {
                size: 32
                glyph: 18
                filled: false
                symbol: "edit-delete"
                text: "Tirar da lista"
                onClicked: history.remove(item.model.uuid)
            }
        }
    }
    Empty {
        visible: list.count === 0
        symbol: "klipper"
        text: "Nada copiado ainda"
    }
    RowLayout {
        visible: list.count > 0
        Layout.fillWidth: true
        Layout.topMargin: 12
        Item { Layout.fillWidth: true }
        Pill {
            visible: root.confirming
            text: "Cancelar"
            onClicked: root.confirming = false
        }
        Pill {
            symbol: "edit-clear-all"
            accent: root.confirming
            text: root.confirming ? "Limpar mesmo" : "Limpar tudo"
            onClicked: {
                if (root.confirming) {
                    history.clearHistory();
                }
                root.confirming = !root.confirming;
            }
        }
    }
}
