import QtQuick

Item {
    id: root

    property var value
    property int maximum: 100
    property string icon
    property string note
    property bool progress: false

    readonly property bool muted: icon.includes("mute") || icon.includes("disabled") || (icon.includes("volume") && Number(value) <= 0)
    readonly property string glyph: {
        const kinds = [["microphone", muted ? "mic_off" : "mic"], ["mic-", muted ? "mic_off" : "mic"],
            ["volume", muted ? "volume_off" : Number(value) < 34 ? "volume_down" : "volume_up"],
            ["keyboard-brightness", "keyboard"], ["brightness", "light_mode"], ["redshift", "dark_mode"],
            ["notifications-disabled", "notifications_off"], ["notifications", "notifications"],
            ["touchpad", "touchpad_mouse"], ["keyboard", "keyboard"], ["network-wireless", muted ? "wifi_off" : "wifi"],
            ["bluetooth", muted ? "bluetooth_disabled" : "bluetooth"], ["battery", "battery_full"], ["power", "speed"],
            ["speedometer", "speed"], ["headphone", "headphones"], ["headset", "headset_mic"], ["audio", "volume_up"],
            ["video-display", "desktop_windows"], ["monitor", "desktop_windows"], ["osd-", "desktop_windows"]];
        const found = kinds.find(kind => icon.includes(kind[0]));
        return found ? found[1] : "info";
    }

    implicitWidth: progress ? 380 : Math.min(560, message.implicitWidth + 60)
    implicitHeight: 44

    Item {
        visible: root.progress
        anchors.fill: parent

        Item {
            id: track
            readonly property real share: Math.max(0, Math.min(1, Number(root.value) / root.maximum))
            readonly property real cut: 6 + share * (width - 12)
            width: parent.width - 80
            height: parent.height

            Rectangle {
                width: Math.max(0, track.cut - 5)
                height: parent.height
                topLeftRadius: Math.min(16, height / 2)
                bottomLeftRadius: topLeftRadius
                topRightRadius: 4
                bottomRightRadius: 4
                color: root.muted ? "#6b6b6b" : "#b0aeff"
            }
            Rectangle {
                x: Math.min(parent.width, track.cut + 5)
                width: Math.max(0, parent.width - x)
                height: parent.height
                topRightRadius: Math.min(16, height / 2)
                bottomRightRadius: topRightRadius
                topLeftRadius: 4
                bottomLeftRadius: 4
                color: "#303030"
            }
            Rectangle {
                x: track.cut - 2
                width: 4
                height: parent.height
                radius: 2
                color: root.muted ? "#8c8c8c" : "#dddcff"
            }
            Glyph {
                x: track.cut > 48 ? 14 : track.cut + 14
                anchors.verticalCenter: parent.verticalCenter
                name: root.glyph
                color: track.cut > 48 ? (root.muted ? "#0f0f0f" : "#17153d") : "#f3f3f3"
            }
        }
        Txt {
            visible: !root.muted
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: 68
            horizontalAlignment: Text.AlignRight
            text: Math.round(Number(root.value)) + "%"
            size: 20
            font.weight: Font.DemiBold
            font.features: ({ "tnum": 1 })
            color: Number(root.value) > 100 ? "#ffc857" : "#f3f3f3"
        }
        Glyph {
            visible: root.muted
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            name: root.glyph
            size: 24
            color: "#b9b9b9"
        }
    }

    Row {
        visible: !root.progress
        anchors.centerIn: parent
        spacing: 14
        Glyph {
            anchors.verticalCenter: parent.verticalCenter
            name: root.glyph
            size: 24
        }
        Txt {
            id: message
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, 500)
            text: root.value ?? ""
            size: 16
            font.weight: Font.Medium
        }
    }
}
