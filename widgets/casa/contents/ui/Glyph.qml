import QtQuick
import org.kde.kirigami as Kirigami

Item {
    id: root

    property string name
    property int size: 20
    property color color: "#f3f3f3"
    property bool spin: false
    property bool breathe: false
    property int fps: 0

    implicitWidth: size
    implicitHeight: size
    width: size
    height: size

    Kirigami.Icon {
        id: icon
        anchors.fill: parent
        source: root.name ? Qt.resolvedUrl("../icons/expressive-" + root.name + "-symbolic.svg") : ""
        isMask: true
        color: root.color
    }

    RotationAnimator {
        target: icon
        from: 0
        to: 360
        duration: 12000
        loops: Animation.Infinite
        running: root.spin && root.fps === 0
        onRunningChanged: if (!running) icon.rotation = 0
    }

    SequentialAnimation {
        running: root.breathe && root.fps === 0
        loops: Animation.Infinite
        onRunningChanged: if (!running) icon.opacity = 1
        OpacityAnimator { target: icon; from: 1; to: 0.55; duration: 1600; easing.type: Easing.InOutSine }
        OpacityAnimator { target: icon; from: 0.55; to: 1; duration: 1600; easing.type: Easing.InOutSine }
    }

    Timer {
        property int step: 0
        interval: root.fps > 0 ? Math.round(1000 / root.fps) : 1000
        repeat: true
        running: root.breathe && root.fps > 0
        onTriggered: {
            step = (step + 1) % Math.round(3.2 * root.fps);
            icon.opacity = 0.775 + 0.225 * Math.cos(2 * Math.PI * step / Math.round(3.2 * root.fps));
        }
        onRunningChanged: {
            if (!running) {
                step = 0;
                icon.opacity = 1;
            }
        }
    }
}
