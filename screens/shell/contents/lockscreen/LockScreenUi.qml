/*
    SPDX-FileCopyrightText: 2014 Aleix Pol Gonzalez <aleixpol@blue-systems.com>
    SPDX-FileCopyrightText: 2026 Kristen McWilliam <kristen@kde.org>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Window
import org.kde.kscreenlocker as ScreenLocker
import org.kde.plasma.private.keyboardindicator as KeyboardIndicator
import org.kde.plasma.private.sessions
import org.kde.plasma.workspace.keyboardlayout as Keyboards
import "../common"

Item {
    id: ui

    property string pendingPassword
    property bool withoutPassword: false
    readonly property bool tall: height > width

    function handleMessage(message) {
        if (!message) {
            return;
        }
        if (!root.notification) {
            root.notification = message;
        } else if (root.notification.includes(message)) {
            root.notificationRepeated();
        } else {
            root.notification += "\n" + message;
        }
        stage.uiVisible = true;
    }

    function answer() {
        if (withoutPassword) {
            Qt.quit();
            return;
        }
        password.shown = false;
        stage.forceActiveFocus();
        if (authenticator.pamTimeout) {
            pendingPassword = password.text;
            password.enabled = false;
        } else {
            authenticator.respond(password.text);
        }
    }

    Connections {
        target: authenticator
        ignoreUnknownSignals: true
        function onFailed(kind) {
            if (kind != 0) {
                return;
            }
            ui.handleMessage("Senha errada. Tente de novo.");
            root.clearPassword();
            password.failed = true;
            authenticator.startAuthenticating();
            forget.restart();
            shake.start();
        }
        function onSucceeded() {
            authenticator.stopAuthenticating();
            if (authenticator.hadPrompt) {
                Qt.quit();
            } else {
                ui.withoutPassword = true;
                open.forceActiveFocus();
            }
        }
        function onInfoMessageChanged() {
            ui.handleMessage(authenticator.infoMessage);
        }
        function onErrorMessageChanged() {
            ui.handleMessage(authenticator.errorMessage);
        }
        function onPromptChanged() {
            ui.handleMessage(authenticator.prompt);
        }
        function onPromptForSecretChanged() {
            password.shown = false;
            password.forceActiveFocus();
        }
        function onPamTimeoutChanged() {
            if (!authenticator.pamTimeout && ui.pendingPassword.length > 0) {
                authenticator.respond(ui.pendingPassword);
                ui.pendingPassword = "";
                password.enabled = true;
                password.forceActiveFocus();
            }
        }
    }

    SessionManagement { id: session }
    Connections {
        target: session
        function onAboutToSuspend() {
            root.clearPassword();
        }
    }
    KeyboardIndicator.KeyState {
        id: caps
        key: Qt.Key_CapsLock
    }
    Now { id: now }

    MouseArea {
        id: stage

        property bool uiVisible: false
        property bool seenPositionChange: false
        readonly property bool blockUI: containsMouse && (password.text.length > 0 || Keyboards.KWinVirtualKeyboard.visible)

        anchors.fill: parent
        hoverEnabled: true
        focus: true
        cursorShape: uiVisible ? Qt.ArrowCursor : Qt.BlankCursor
        drag.filterChildren: true
        onPressed: uiVisible = true
        onPositionChanged: {
            uiVisible = seenPositionChange;
            seenPositionChange = true;
        }
        onUiVisibleChanged: {
            if (uiVisible) {
                Window.window.requestActivate();
                authenticator.startAuthenticating();
                (ui.withoutPassword ? open : password).forceActiveFocus();
            } else {
                authenticator.stopAuthenticating();
            }
            if (blockUI) {
                fadeout.stop();
            } else if (uiVisible) {
                fadeout.restart();
            }
        }
        onBlockUIChanged: {
            if (blockUI) {
                fadeout.stop();
                uiVisible = true;
            } else {
                fadeout.restart();
            }
        }

        Keys.onEscapePressed: {
            if (uiVisible) {
                uiVisible = false;
                Keyboards.KWinVirtualKeyboard.active = false;
                root.clearPassword();
            }
        }
        Keys.onPressed: event => {
            uiVisible = true;
            event.accepted = false;
        }

        Timer {
            interval: 1000
            running: !authenticator.unlocked && stage.uiVisible
            repeat: true
            onTriggered: authenticator.startAuthenticating()
        }
        Timer {
            id: fadeout
            interval: 10000
            onTriggered: {
                if (!stage.blockUI) {
                    password.shown = false;
                    stage.uiVisible = false;
                }
            }
        }
        Timer {
            id: forget
            interval: 3000
            onTriggered: root.notification = ""
        }
        ScreenLocker.ActiveScreenMonitor {
            lockscreenState: ScreenLocker.LockscreenState
            window: stage.Window.window
            onActiveChanged: {
                if (!active) {
                    stage.uiVisible = false;
                }
            }
        }

        Rectangle {
            anchors.fill: parent
            color: "black"
            opacity: stage.uiVisible ? 0.6 : 0.35
            Behavior on opacity { NumberAnimation { duration: 250 } }
        }

        Column {
            id: clock
            visible: config.alwaysShowClock && !(config.hideClockWhenIdle && !stage.uiVisible)
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height * (stage.uiVisible ? 0.24 : 0.42) - height / 2
            spacing: 4
            Behavior on y { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }

            Txt {
                anchors.horizontalCenter: parent.horizontalCenter
                text: `${now.hour}:${now.minute}`
                size: 120
                font.weight: Font.DemiBold
                font.letterSpacing: -4
                font.features: ({ "tnum": 1 })
            }
            Txt {
                anchors.horizontalCenter: parent.horizontalCenter
                text: now.day
                size: 19
            }
        }

        Column {
            id: form
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height * (ui.tall ? 0.42 : 0.46)
            spacing: 14
            enabled: stage.uiVisible
            opacity: stage.uiVisible ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 200 } }

            Avatar {
                anchors.horizontalCenter: parent.horizontalCenter
                size: 96
                name: kscreenlocker_userName
                source: kscreenlocker_userImage ? "file://" + kscreenlocker_userImage.split("/").map(encodeURIComponent).join("/") : ""
            }
            Txt {
                anchors.horizontalCenter: parent.horizontalCenter
                text: kscreenlocker_userName
                size: 23
                font.weight: Font.DemiBold
            }
            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 340
                height: 56
                Field {
                    id: password
                    anchors.horizontalCenter: parent.horizontalCenter
                    visible: !ui.withoutPassword
                    symbol: "lock"
                    hint: "Senha"
                    secret: true
                    text: PasswordSync.password
                    onTextChanged: PasswordSync.password = text
                    onSubmitted: {
                        if (stage.uiVisible) {
                            ui.answer();
                        }
                    }
                    Shake { id: shake; target: password }
                    Connections {
                        target: root
                        function onClearPassword() {
                            password.forceActiveFocus();
                            password.text = "";
                            password.text = Qt.binding(() => PasswordSync.password);
                        }
                        function onNotificationRepeated() {
                            shake.restart();
                        }
                    }
                }
                Pill {
                    id: open
                    anchors.centerIn: parent
                    visible: ui.withoutPassword
                    accent: true
                    text: "Entrar"
                    onClicked: Qt.quit()
                }
            }
            Txt {
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(implicitWidth, 420)
                height: 40
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignTop
                wrapMode: Text.Wrap
                color: password.failed && root.notification ? "#ff8f8f" : "#f3f3f3"
                text: root.notification || (caps.locked ? "Maiúsculas ligadas" : "")
            }
        }

        Loader {
            active: config.showMediaControls
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 48
            width: Math.min(460, parent.width - 2 * 200)
            source: "Player.qml"
        }

        Row {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: 40
            spacing: 12
            enabled: stage.uiVisible
            opacity: form.opacity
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
                visible: session.canSwitchUser
                symbol: "switch_account"
                text: "Trocar de pessoa"
                onClicked: session.switchUser()
            }
            Round {
                visible: session.canHibernate
                symbol: "ac_unit"
                text: "Hibernar"
                onClicked: session.hibernate()
            }
            Round {
                visible: session.canSuspend
                symbol: "bedtime"
                text: "Suspender"
                onClicked: session.suspend()
            }
        }

        Loader {
            z: 2
            active: root.viewVisible
            source: "LockOsd.qml"
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 150
        }
    }

    NumberAnimation {
        target: stage
        property: "opacity"
        from: 0
        to: 1
        duration: 400
        running: true
    }
}
