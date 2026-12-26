import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import org.kde.plasma.private.mpris as Mpris
import "../common"

Page {
    id: root

    property var applet
    readonly property var player: players.currentPlayer
    readonly property bool playing: player?.playbackStatus === Mpris.PlaybackStatus.Playing

    title: "Tocando"
    pinned: applet?.pinned ?? false

    function clock(value) {
        const total = Math.floor(value / 1000000);
        return Math.floor(total / 60) + ":" + String(total % 60).padStart(2, "0");
    }

    Mpris.Mpris2Model { id: players }
    Timer {
        interval: 1000
        repeat: true
        running: root.playing && (root.applet?.expanded ?? false)
        onTriggered: root.player.updatePosition()
    }

    Item {
        visible: !!root.player && art.status === Image.Ready
        Layout.fillWidth: true
        implicitHeight: 200
        Image {
            id: art
            anchors.fill: parent
            source: root.player?.artUrl ?? ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            layer.enabled: true
            layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: mask
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1
            }
        }
        Rectangle {
            id: mask
            anchors.fill: parent
            radius: 14
            visible: false
            layer.enabled: true
        }
    }
    Txt {
        visible: !!root.player
        Layout.fillWidth: true
        Layout.topMargin: 12
        Layout.leftMargin: 6
        text: root.player?.track || root.player?.identity || ""
        size: 17
        font.weight: Font.DemiBold
    }
    Txt {
        visible: !!root.player && text.length > 0
        Layout.fillWidth: true
        Layout.leftMargin: 6
        text: root.player?.artist ?? ""
        size: 14
        soft: true
    }
    Bar {
        visible: (root.player?.length ?? 0) > 0
        Layout.fillWidth: true
        Layout.topMargin: 12
        thickness: 14
        to: root.player?.length ?? 1
        enabled: root.player?.canSeek ?? false
        value: root.player?.position ?? 0
        onMoved: root.player.position = value
    }
    RowLayout {
        visible: (root.player?.length ?? 0) > 0
        Layout.fillWidth: true
        Layout.topMargin: 4
        Txt {
            Layout.fillWidth: true
            text: root.clock(root.player?.position ?? 0)
            size: 13
            soft: true
        }
        Txt {
            text: root.clock(root.player?.length ?? 0)
            size: 13
            soft: true
        }
    }
    RowLayout {
        visible: !!root.player
        Layout.alignment: Qt.AlignHCenter
        Layout.topMargin: 10
        spacing: 10
        IconButton {
            size: 48
            symbol: "media-skip-backward"
            text: "Anterior"
            enabled: root.player?.canGoPrevious ?? false
            onClicked: root.player.Previous()
        }
        IconButton {
            size: 60
            glyph: 28
            accent: true
            symbol: root.playing ? "media-playback-pause" : "media-playback-start"
            text: root.playing ? "Pausar" : "Tocar"
            enabled: root.player?.canControl ?? false
            onClicked: root.player.PlayPause()
        }
        IconButton {
            size: 48
            symbol: "media-skip-forward"
            text: "Próxima"
            enabled: root.player?.canGoNext ?? false
            onClicked: root.player.Next()
        }
    }
    Empty {
        visible: !root.player
        symbol: "media-playback-start"
        text: "Nada tocando"
    }
}
