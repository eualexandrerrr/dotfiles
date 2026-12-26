import QtQuick
import org.kde.plasma.plasma5support as P5

P5.DataSource {
    id: root

    property var waiting: ({})

    engine: "executable"
    connectedSources: []
    onNewData: (source, data) => {
        disconnectSource(source);
        const done = waiting[source];
        delete waiting[source];
        if (done) {
            done(data.stdout);
        }
    }

    function run(command, done) {
        waiting[command] = done;
        connectSource(command);
    }
}
