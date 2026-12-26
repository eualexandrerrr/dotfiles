/*
    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Templates as T
import "../common"
import "timer.js" as AutoTriggerTimer

T.AbstractButton {
    id: root

    property string symbol
    readonly property bool lit: activeFocus || hovered

    implicitWidth: 118
    implicitHeight: 84 + 10 + 20
    focusPolicy: Qt.StrongFocus
    Accessible.name: text
    Keys.onReturnPressed: clicked()
    Keys.onEnterPressed: clicked()
    Keys.onPressed: event => {
        AutoTriggerTimer.cancelAutoTrigger();
        event.accepted = false;
    }
    onHoveredChanged: {
        if (hovered && !activeFocus) {
            AutoTriggerTimer.cancelAutoTrigger();
            forceActiveFocus(Qt.MouseFocusReason);
        }
    }

    contentItem: Item {
        Rectangle {
            id: tile
            width: parent.width
            height: 84
            radius: root.activeFocus ? 42 : 26
            color: root.activeFocus ? (root.pressed ? "#c1bfff" : "#b0aeff") : root.lit ? "#4dffffff" : "#26ffffff"
            Behavior on radius { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
            Glyph {
                anchors.centerIn: parent
                name: root.symbol
                size: 30
                color: root.activeFocus ? "#17153d" : "#f3f3f3"
            }
        }
        Txt {
            anchors.top: tile.bottom
            anchors.topMargin: 10
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: root.text
            font.weight: root.activeFocus ? Font.DemiBold : Font.Normal
        }
    }
}
