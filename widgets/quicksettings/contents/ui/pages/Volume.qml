import QtQuick
import QtQuick.Layouts
import org.kde.plasma.private.volume
import "../common"

Page {
    id: root

    property var applet
    property int tab: 0
    readonly property int ceiling: config.raiseMaximumVolume ? 150 : 100

    title: "Volume"
    settings: "kcm_pulseaudio"
    pinned: applet?.pinned ?? false

    GlobalConfig { id: config }
    PulseObjectFilterModel {
        id: sinks
        filterOutInactiveDevices: true
        filterVirtualDevices: true
        sourceModel: SinkModel {}
    }
    PulseObjectFilterModel {
        id: sources
        filterOutInactiveDevices: true
        filterVirtualDevices: true
        sourceModel: SourceModel {}
    }
    PulseObjectFilterModel {
        id: playing
        filters: [
            { role: "VirtualStream", value: false },
            { role: "Client", value: client => client.name !== "libcanberra" }
        ]
        sourceModel: SinkInputModel {}
    }
    PulseObjectFilterModel {
        id: recording
        filters: [{ role: "VirtualStream", value: false }]
        sourceModel: SourceOutputModel {}
    }

    component Device: Rectangle {
        id: device

        property var object
        property string name
        property string icon
        property string glyph
        property bool radio: false
        property bool first: true
        property bool last: true
        readonly property bool chosen: radio && object.default
        readonly property int level: root.applet ? root.applet.percent(object.volume) : 0

        Layout.fillWidth: true
        readonly property int extra: title.lineCount > 1 ? 14 : 0
        implicitHeight: 88 + extra
        topLeftRadius: first ? 14 : 6
        topRightRadius: topLeftRadius
        bottomLeftRadius: last ? 14 : 6
        bottomRightRadius: bottomLeftRadius
        color: "#242424"

        RowLayout {
            x: 8
            y: 6
            width: parent.width - 20
            height: 34 + device.extra
            spacing: 4
            Radio {
                visible: device.radio
                on: device.chosen
                text: device.chosen ? "Em uso" : "Usar " + device.name
                onClicked: device.object.default = true
            }
            Sym {
                visible: !device.radio
                Layout.leftMargin: 8
                Layout.rightMargin: 6
                name: device.glyph
                size: 20
            }
            Txt {
                id: title
                Layout.fillWidth: true
                text: device.name
                wrapMode: Text.Wrap
                maximumLineCount: 2
                size: 14
                font.weight: device.chosen ? Font.DemiBold : Font.Normal
            }
            Txt {
                text: device.object.muted ? "mudo" : device.level + "%"
                size: 13
                soft: true
            }
        }
        RowLayout {
            x: 10
            y: 44 + device.extra
            width: parent.width - 24
            spacing: 8
            IconButton {
                size: 34
                glyph: 18
                filled: false
                symbol: device.object.muted ? "audio-volume-muted" : device.glyph || "audio-volume-high"
                text: device.object.muted ? "Ligar o som" : "Silenciar"
                onClicked: device.object.muted = !device.object.muted
            }
            Bar {
                Layout.fillWidth: true
                thickness: 20
                to: root.ceiling
                dimmed: device.object.muted || (device.radio && !device.chosen)
                value: device.level
                onMoved: root.applet.setVolume(device.object, value)
                onPressedChanged: if (!pressed && device.chosen) root.applet.feedbackSound()
            }
        }
    }

    Segments {
        Layout.fillWidth: true
        options: ["Dispositivos", "Aplicativos"]
        current: root.tab
        onPicked: index => root.tab = index
    }

    Heading {
        visible: root.tab === 0
        text: "Saída"
    }
    Repeater {
        id: outs
        model: root.tab === 0 ? sinks : null
        Device {
            required property int index
            required property var model
            object: model.PulseObject
            name: model.Description
            radio: true
            glyph: "audio-volume-high"
            first: index === 0
            last: index === outs.count - 1
        }
    }
    Heading {
        visible: root.tab === 0 && ins.count > 0
        text: "Entrada"
    }
    Repeater {
        id: ins
        model: root.tab === 0 ? sources : null
        Device {
            required property int index
            required property var model
            object: model.PulseObject
            name: model.Description
            radio: true
            glyph: "audio-input-microphone"
            first: index === 0
            last: index === ins.count - 1
        }
    }
    Entry {
        visible: root.tab === 0
        Layout.topMargin: 9
        symbol: "audio-volume-overamplified"
        title: "Passar de 100%"
        detail: "Pode distorcer o som"
        onClicked: {
            config.raiseMaximumVolume = !config.raiseMaximumVolume;
            config.save?.();
        }
        Toggle {
            on: config.raiseMaximumVolume
            text: "Passar de 100%"
            onClicked: parent.parent.parent.parent.clicked()
        }
    }

    Heading {
        visible: root.tab === 1 && plays.count > 0
        text: "Tocando"
    }
    Repeater {
        id: plays
        model: root.tab === 1 ? playing : null
        Device {
            required property int index
            required property var model
            object: model.PulseObject
            name: model.Client?.name ?? model.Name
            glyph: "audio-volume-high"
            first: index === 0
            last: index === plays.count - 1
        }
    }
    Heading {
        visible: root.tab === 1 && records.count > 0
        text: "Gravando"
    }
    Repeater {
        id: records
        model: root.tab === 1 ? recording : null
        Device {
            required property int index
            required property var model
            object: model.PulseObject
            name: model.Client?.name ?? model.Name
            glyph: "audio-input-microphone"
            first: index === 0
            last: index === records.count - 1
        }
    }
    Empty {
        visible: root.tab === 1 && plays.count + records.count === 0
        symbol: "audio-volume-muted"
        text: "Nenhum aplicativo usando som"
    }
}
