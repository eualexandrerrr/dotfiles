/*
    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts
import org.kde.plasma.private.mpris as Mpris
import "../common"

Rectangle {
    id: root

    readonly property var player: players.currentPlayer
    readonly property bool playing: player?.playbackStatus === Mpris.PlaybackStatus.Playing

    visible: (player?.track ?? "").length > 0
    height: 80
    radius: 20
    color: "#cc181818"

    Mpris.Mpris2Model { id: players }

    RowLayout {
        anchors.fill: parent
        anchors.margins: 12
        anchors.leftMargin: 20
        spacing: 4
        ColumnLayout {
            Layout.fillWidth: true
            Layout.rightMargin: 10
            spacing: 2
            Txt {
                Layout.fillWidth: true
                text: root.player?.track ?? ""
                font.weight: Font.Medium
            }
            Txt {
                Layout.fillWidth: true
                visible: text.length > 0
                text: root.player?.artist || root.player?.identity || ""
                size: 13
                soft: true
            }
        }
        Round {
            size: 44
            filled: false
            symbol: "skip_previous"
            enabled: root.player?.canGoPrevious ?? false
            Accessible.name: "Anterior"
            onClicked: root.player.Previous()
        }
        Round {
            size: 52
            accent: true
            symbol: root.playing ? "pause" : "play_arrow"
            Accessible.name: root.playing ? "Pausar" : "Tocar"
            onClicked: root.player.PlayPause()
        }
        Round {
            size: 44
            filled: false
            symbol: "skip_next"
            enabled: root.player?.canGoNext ?? false
            Accessible.name: "Próxima"
            onClicked: root.player.Next()
        }
    }
}
