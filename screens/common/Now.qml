import QtQuick
import org.kde.plasma.clock as PlasmaClock

QtObject {
    id: root

    readonly property string hour: Qt.formatTime(source.dateTime, "HH")
    readonly property string minute: Qt.formatTime(source.dateTime, "mm")
    readonly property string day: {
        const text = source.dateTime.toLocaleDateString(Qt.locale("pt_BR"), "dddd, d 'de' MMMM");
        return text.charAt(0).toUpperCase() + text.slice(1);
    }
    readonly property PlasmaClock.Clock source: PlasmaClock.Clock {}
}
