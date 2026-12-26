/*
    SPDX-FileCopyrightText: 2014 Aleix Pol Gonzalez <aleixpol@blue-systems.com>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import org.kde.plasma.private.sessions
import "../common"

FocusScope {
    id: controls

    anchors.fill: parent
    focus: true
    opacity: 0

    readonly property Item hostRoot: parent
    property bool updates: softwareUpdatePending
    readonly property list<Item> tiles: [suspendTile, hibernateTile, rebootTile, haltTile, logoutTile, cancel].filter(tile => tile.visible)

    onHostRootChanged: fadeIn.restart()
    Component.onCompleted: {
        const chosen = sdtype === ShutdownType.ShutdownTypeReboot ? rebootTile : sdtype === ShutdownType.ShutdownTypeNone ? logoutTile : haltTile;
        (chosen.visible ? chosen : cancel).forceActiveFocus(Qt.OtherFocusReason);
    }

    function step(offset) {
        const place = Math.max(0, tiles.findIndex(tile => tile.activeFocus));
        tiles[(place + offset + tiles.length) % tiles.length].forceActiveFocus(Qt.TabFocusReason);
    }

    Keys.onLeftPressed: step(-1)
    Keys.onRightPressed: step(1)
    Keys.onDownPressed: cancel.forceActiveFocus(Qt.TabFocusReason)
    Keys.onUpPressed: haltTile.forceActiveFocus(Qt.TabFocusReason)

    NumberAnimation {
        id: fadeIn
        target: controls
        property: "opacity"
        from: 0
        to: 1
        duration: 180
    }

    SessionsModel {
        id: others
        includeUnusedSessions: false
        includeOwnSession: false
    }

    Column {
        anchors.centerIn: parent
        spacing: 28

        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 8
            Txt {
                anchors.horizontalCenter: parent.horizontalCenter
                size: 26
                font.weight: Font.DemiBold
                text: {
                    if (!controls.hostRoot?.countingDown) {
                        return "Desligar ou sair";
                    }
                    const left = controls.hostRoot.remainingTime;
                    const verb = sdtype === ShutdownType.ShutdownTypeReboot ? "Reiniciar" : sdtype === ShutdownType.ShutdownTypeNone ? "Sair" : "Desligar";
                    return `${verb} em ${left} ${left === 1 ? "segundo" : "segundos"}`;
                }
            }
            Txt {
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(implicitWidth, controls.width - 80)
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                soft: true
                visible: text.length > 0
                text: {
                    const notes = [];
                    if (others.count > 0) {
                        notes.push("Tem outra pessoa conectada neste computador; ela pode perder o que não salvou.");
                    }
                    if (controls.updates) {
                        notes.push("As atualizações serão instaladas antes.");
                    }
                    if (rebootToFirmwareSetup) {
                        notes.push("Ao reiniciar, o computador abre a configuração da placa-mãe.");
                    } else if (rebootToBootLoaderMenu) {
                        notes.push("Ao reiniciar, o computador abre a escolha de sistema.");
                    } else if (rebootToBootLoaderEntry !== "") {
                        notes.push(`Ao reiniciar, o computador entra em ${rebootToBootLoaderEntry}.`);
                    }
                    return notes.join("\n");
                }
            }
        }

        Grid {
            anchors.horizontalCenter: parent.horizontalCenter
            columns: controls.width > 720 ? Math.max(1, visibleChildren.length) : 2
            spacing: 16
            LogoutTile {
                id: suspendTile
                objectName: "suspendButton"
                symbol: "bedtime"
                text: "Suspender"
                visible: spdMethods.SuspendState
                onClicked: controls.hostRoot.sleepRequested()
            }
            LogoutTile {
                id: hibernateTile
                objectName: "hibernateButton"
                symbol: "ac_unit"
                text: "Hibernar"
                visible: spdMethods.HibernateState
                onClicked: controls.hostRoot.hibernateRequested()
            }
            LogoutTile {
                id: rebootTile
                objectName: "rebootButton"
                symbol: "restart_alt"
                text: "Reiniciar"
                visible: maysd
                onClicked: controls.updates ? controls.hostRoot.rebootUpdateRequested() : controls.hostRoot.rebootRequested()
            }
            LogoutTile {
                id: haltTile
                objectName: "shutdownButton"
                symbol: "power_settings_new"
                text: "Desligar"
                visible: maysd
                onClicked: controls.updates ? controls.hostRoot.haltUpdateRequested() : controls.hostRoot.haltRequested()
            }
            LogoutTile {
                id: logoutTile
                objectName: "logoutButton"
                symbol: "logout"
                text: "Sair"
                visible: canLogout
                onClicked: controls.hostRoot.logoutRequested()
            }
        }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 12
            Pill {
                visible: softwareUpdatePending
                text: controls.updates ? "Não instalar agora" : "Instalar atualizações"
                onClicked: controls.updates = !controls.updates
            }
            Pill {
                id: cancel
                objectName: "cancelButton"
                text: "Cancelar"
                onClicked: controls.hostRoot.cancelRequested()
            }
        }
    }
}
