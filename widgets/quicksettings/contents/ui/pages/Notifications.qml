import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.notificationmanager as NM
import "../common"

Page {
    id: root

    property var applet
    property string replying

    title: "Notificações"
    settings: "kcm_notifications"
    pinned: applet?.pinned ?? false

    function ago(date) {
        const minutes = Math.floor((Date.now() - date.getTime()) / 60000);
        if (minutes < 1) {
            return "agora";
        }
        if (minutes < 60) {
            return "há " + minutes + " min";
        }
        if (minutes < 1440) {
            return "há " + Math.floor(minutes / 60) + " h";
        }
        return date.toLocaleDateString(Qt.locale("pt_BR"), "d MMM");
    }
    function behavior(model) {
        return model.resident ? NM.Notifications.None : NM.Notifications.Close;
    }

    Component.onDestruction: if (applet) applet.history.collapseAllGroups()

    Entry {
        symbol: "notifications-disabled"
        title: "Não perturbe"
        detail: root.applet?.dnd ? "Os avisos ficam guardados aqui" : ""
        onClicked: root.applet.toggleDnd()
        Toggle {
            text: "Não perturbe"
            on: root.applet?.dnd ?? false
            onClicked: root.applet.toggleDnd()
        }
    }
    Item { implicitHeight: 6 }

    Repeater {
        id: list
        model: root.applet?.history ?? null

        ColumnLayout {
            id: item

            required property int index
            required property var model
            readonly property var row: root.applet.history.index(index, 0)
            readonly property bool job: model.type === NM.Notifications.JobType
            readonly property bool running: job && model.jobState !== NM.Notifications.JobStateStopped
            readonly property var names: model.actionNames ?? []
            readonly property var labels: model.actionLabels ?? []

            Layout.fillWidth: true
            Layout.topMargin: model.isGroup && index > 0 ? 6 : 0
            spacing: 3

            RowLayout {
                visible: item.model.isGroup
                Layout.fillWidth: true
                Layout.leftMargin: 10
                spacing: 8
                Kirigami.Icon {
                    source: item.model.applicationIconName || "dialog-information"
                    Layout.preferredWidth: 18
                    Layout.preferredHeight: 18
                }
                Txt {
                    Layout.fillWidth: true
                    text: item.model.applicationName ?? ""
                    size: 13
                    soft: true
                }
                Pill {
                    visible: item.model.groupChildrenCount > (item.model.expandedGroupChildrenCount ?? 0) || item.model.isGroupExpanded
                    implicitHeight: 28
                    text: item.model.isGroupExpanded ? "Mostrar menos" : "Mostrar " + item.model.groupChildrenCount
                    onClicked: item.model.isGroupExpanded = !item.model.isGroupExpanded
                }
                IconButton {
                    size: 28
                    glyph: 16
                    filled: false
                    symbol: "window-close"
                    text: "Limpar este grupo"
                    onClicked: root.applet.history.close(item.row)
                }
            }

            Rectangle {
                visible: !item.model.isGroup
                Layout.fillWidth: true
                implicitHeight: body.implicitHeight + 24
                radius: 14
                color: hover.hovered ? "#2c2c2c" : "#242424"

                HoverHandler { id: hover }
                TapHandler {
                    enabled: item.model.hasDefaultAction ?? false
                    onTapped: {
                        root.applet.history.invokeDefaultAction(item.row, root.behavior(item.model));
                        root.closing();
                    }
                }

                ColumnLayout {
                    id: body
                    x: 14
                    y: 12
                    width: parent.width - 28
                    spacing: 4

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10
                        Kirigami.Icon {
                            visible: !item.model.isInGroup
                            source: item.model.applicationIconName || item.model.iconName || "dialog-information"
                            Layout.preferredWidth: 20
                            Layout.preferredHeight: 20
                        }
                        Txt {
                            Layout.fillWidth: true
                            text: item.model.isInGroup ? item.model.summary : (item.model.applicationName || item.model.summary)
                            size: 13
                            color: item.model.isInGroup ? "#f3f3f3" : "#b9b9b9"
                            font.weight: item.model.isInGroup ? Font.DemiBold : Font.Normal
                        }
                        Txt {
                            text: root.ago(item.model.updated ?? item.model.created)
                            size: 12
                            color: "#a3a3a3"
                        }
                        IconButton {
                            size: 28
                            glyph: 16
                            filled: false
                            symbol: "window-close"
                            text: "Fechar"
                            visible: item.model.closable ?? true
                            onClicked: root.applet.history.close(item.row)
                        }
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            Txt {
                                visible: !item.model.isInGroup && text.length > 0
                                Layout.fillWidth: true
                                text: item.model.summary ?? ""
                                size: 14
                                font.weight: Font.DemiBold
                                wrapMode: Text.Wrap
                                maximumLineCount: 2
                            }
                            Txt {
                                visible: text.length > 0
                                Layout.fillWidth: true
                                text: item.model.body ?? ""
                                textFormat: Text.StyledText
                                linkColor: "#b0aeff"
                                size: 14
                                color: "#d6d6d6"
                                wrapMode: Text.Wrap
                                maximumLineCount: 4
                                onLinkActivated: link => Qt.openUrlExternally(link)
                            }
                        }
                        Kirigami.Icon {
                            readonly property var picture: item.model.image
                            visible: !!picture && valid
                            source: picture
                            Layout.preferredWidth: 44
                            Layout.preferredHeight: 44
                        }
                    }
                    Rectangle {
                        visible: item.running
                        Layout.fillWidth: true
                        Layout.topMargin: 4
                        implicitHeight: 6
                        radius: 3
                        color: "#3d3d3d"
                        Rectangle {
                            width: parent.width * (item.model.percentage ?? 0) / 100
                            height: 6
                            radius: 3
                            color: "#a3a3a3"
                        }
                    }
                    RowLayout {
                        visible: item.running
                        Layout.topMargin: 4
                        spacing: 6
                        Pill {
                            visible: item.model.suspendable ?? false
                            text: item.model.jobState === NM.Notifications.JobStateSuspended ? "Continuar" : "Pausar"
                            onClicked: item.model.jobState === NM.Notifications.JobStateSuspended ? root.applet.history.resumeJob(item.row) : root.applet.history.suspendJob(item.row)
                        }
                        Pill {
                            visible: item.model.killable ?? false
                            text: "Cancelar"
                            onClicked: root.applet.history.killJob(item.row)
                        }
                    }
                    Flow {
                        visible: item.names.length > 0 || (item.model.hasReplyAction ?? false)
                        Layout.fillWidth: true
                        Layout.topMargin: 4
                        spacing: 6
                        Pill {
                            visible: item.model.hasReplyAction ?? false
                            text: item.model.replyActionLabel || "Responder"
                            onClicked: root.replying = root.replying === String(item.model.notificationId) ? "" : String(item.model.notificationId)
                        }
                        Repeater {
                            model: item.names.length
                            Pill {
                                required property int index
                                text: item.labels[index]
                                onClicked: root.applet.history.invokeAction(item.row, item.names[index], root.behavior(item.model))
                            }
                        }
                    }
                    RowLayout {
                        visible: (item.model.hasReplyAction ?? false) && root.replying === String(item.model.notificationId)
                        Layout.fillWidth: true
                        Layout.topMargin: 4
                        SearchField {
                            id: answer
                            Layout.fillWidth: true
                            symbol: "document-edit"
                            hint: item.model.replyPlaceholderText || "Responder"
                            onAccepted: send.clicked()
                        }
                        IconButton {
                            id: send
                            accent: true
                            symbol: "document-send"
                            text: "Enviar"
                            enabled: answer.text.length > 0
                            onClicked: {
                                root.applet.history.reply(item.row, answer.text, root.behavior(item.model));
                                root.replying = "";
                            }
                        }
                    }
                }
            }
        }
    }
    Empty {
        visible: list.count === 0
        symbol: "notifications"
        text: "Nada por aqui"
    }
    RowLayout {
        visible: list.count > 0
        Layout.fillWidth: true
        Layout.topMargin: 12
        Item { Layout.fillWidth: true }
        Pill {
            symbol: "edit-clear-all"
            text: "Limpar tudo"
            onClicked: root.applet.history.clear(NM.Notifications.ClearExpired)
        }
    }
}
