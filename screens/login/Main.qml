/*
    SPDX-FileCopyrightText: 2016 David Edmundson <davidedmundson@kde.org>
    SPDX-FileCopyrightText: 2026 Kristen McWilliam <kristen@kde.org>

    SPDX-License-Identifier: LGPL-2.0-or-later
*/

import QtQuick
import org.kde.plasma.private.keyboardindicator as KeyboardIndicator
import org.kde.plasma.workspace.keyboardlayout as Keyboards
import "common"

Rectangle {
    id: root

    width: 1600
    height: 900
    color: "black"

    readonly property bool tall: height > width
    property int userIndex: Math.max(0, userModel.lastIndex)
    property int sessionIndex: Math.max(0, sessionModel.lastIndex)
    readonly property var person: users.count > 0 ? users.objectAt(Math.min(userIndex, users.count - 1)) : null
    property bool typed: users.count === 0
    property bool busy: false
    property string notice

    function enter() {
        if (busy) {
            return;
        }
        const name = typed ? userName.text : person.name;
        if (name.length === 0) {
            userName.forceActiveFocus();
            return;
        }
        busy = true;
        notice = "";
        password.shown = false;
        sddm.login(name, password.text, sessionIndex);
    }

    Instantiator {
        id: users
        model: userModel
        delegate: QtObject {
            required property string name
            required property string realName
            required property string icon
        }
    }
    Instantiator {
        id: sessions
        model: sessionModel
        delegate: QtObject {
            required property string name
        }
    }
    KeyboardIndicator.KeyState {
        id: caps
        key: Qt.Key_CapsLock
    }
    Now { id: now }

    Connections {
        target: sddm
        function onLoginFailed() {
            root.busy = false;
            root.notice = "Senha errada. Tente de novo.";
            password.failed = true;
            password.selectAll();
            password.forceActiveFocus();
            shake.start();
        }
        function onLoginSucceeded() {
            content.opacity = 0;
        }
    }

    Image {
        anchors.fill: parent
        source: config.background ? "file://" + config.background : ""
        fillMode: Image.PreserveAspectCrop
        sourceSize: Qt.size(width, height)
    }
    Rectangle {
        anchors.fill: parent
        color: "black"
        opacity: 0.35
    }

    Item {
        id: content
        anchors.fill: parent
        Behavior on opacity { NumberAnimation { duration: 200 } }

        Column {
            x: root.tall ? (parent.width - width) / 2 : parent.width * 0.07
            y: parent.height * 0.08
            spacing: -root.clockSize * 0.24
            Txt {
                text: now.hour
                size: root.clockSize
                font.weight: Font.DemiBold
                font.letterSpacing: -size * 0.04
                font.features: ({ "tnum": 1 })
            }
            Txt {
                text: now.minute
                size: root.clockSize
                font.weight: Font.DemiBold
                font.letterSpacing: -size * 0.04
                font.features: ({ "tnum": 1 })
                color: "#dddcff"
            }
        }
        Txt {
            x: root.tall ? (parent.width - width) / 2 : parent.width * 0.07
            anchors.bottom: parent.bottom
            anchors.bottomMargin: root.tall ? 132 : 52
            text: now.day
            size: 22
        }

        Column {
            id: form
            readonly property real wide: 340
            width: wide
            x: root.tall ? (parent.width - width) / 2 : parent.width * 0.74 - width / 2
            y: root.tall ? parent.height * 0.52 : (parent.height - 268) / 2
            spacing: 14

            Avatar {
                anchors.horizontalCenter: parent.horizontalCenter
                size: 96
                name: root.typed ? userName.text : (root.person?.realName || root.person?.name || "")
                source: root.typed ? "" : (root.person?.icon ?? "")
                TapHandler {
                    enabled: users.count > 1
                    onTapped: root.userIndex = (root.userIndex + 1) % users.count
                }
            }
            Txt {
                visible: !root.typed
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: root.person?.realName || root.person?.name || ""
                size: 23
                font.weight: Font.DemiBold
            }
            Field {
                id: userName
                visible: root.typed
                symbol: "person"
                hint: "Usuário"
                text: userModel.lastUser
                onSubmitted: password.forceActiveFocus()
            }
            Item {
                width: parent.width
                height: 56
                Field {
                    id: password
                    anchors.horizontalCenter: parent.horizontalCenter
                    focus: true
                    enabled: !root.busy
                    symbol: "lock"
                    hint: "Senha"
                    secret: true
                    onSubmitted: root.enter()
                    Shake { id: shake; target: password }
                }
            }
            Txt {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                height: 24
                color: password.failed ? "#ff8f8f" : "#f3f3f3"
                text: root.busy ? "Entrando" : root.notice || (caps.locked ? "Maiúsculas ligadas" : "")
            }
        }

        Row {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: 40
            spacing: 12
            Pill {
                visible: sessions.count > 1
                height: 52
                symbol: "desktop_windows"
                text: sessions.count > 0 ? sessions.objectAt(Math.min(root.sessionIndex, sessions.count - 1)).name : ""
                onClicked: root.sessionIndex = (root.sessionIndex + 1) % sessions.count
            }
            Round {
                visible: Keyboards.KWinVirtualKeyboard.available
                symbol: "keyboard"
                text: "Teclado na tela"
                onClicked: {
                    if (Keyboards.KWinVirtualKeyboard.visible) {
                        Keyboards.KWinVirtualKeyboard.active = false;
                    } else {
                        password.forceActiveFocus();
                        Keyboards.KWinVirtualKeyboard.forceActivate();
                    }
                }
            }
            Round {
                visible: users.count > 0
                symbol: root.typed ? "group" : "person_add"
                text: root.typed ? "Escolher da lista" : "Outra pessoa"
                onClicked: {
                    root.typed = !root.typed;
                    password.text = "";
                    (root.typed ? userName : password).forceActiveFocus();
                }
            }
            Round {
                visible: sddm.canSuspend
                symbol: "bedtime"
                text: "Suspender"
                onClicked: sddm.suspend()
            }
            Round {
                visible: sddm.canReboot
                symbol: "restart_alt"
                text: "Reiniciar"
                onClicked: sddm.reboot()
            }
            Round {
                visible: sddm.canPowerOff
                symbol: "power_settings_new"
                text: "Desligar"
                onClicked: sddm.powerOff()
            }
        }
    }

    readonly property real clockSize: Math.min(width, height) * 0.27

    Timer {
        interval: 200
        running: true
        onTriggered: password.forceActiveFocus()
    }
}
