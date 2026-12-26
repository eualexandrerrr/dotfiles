import QtQuick
import org.kde.kirigami as Kirigami

Kirigami.Icon {
    property string name
    property int size: 22

    source: name ? Qt.resolvedUrl("icons/expressive-" + name + ".svg") : ""
    isMask: true
    color: "#f3f3f3"
    implicitWidth: size
    implicitHeight: size
    width: size
    height: size
}
