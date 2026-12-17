import QtQuick
import org.kde.plasma.plasma5support as Plasma5Support

// Plasma broadcasts every removed command to every executable DataSource.
// Its property maps keep the keys even after disconnect, so a DataSource
// must live only as long as its request, including in otherwise idle owners.
QtObject {
    id: transport

    signal newData(string sourceName, var data)

    property int interval: 0
    readonly property var requests: new Map()
    readonly property Component factory: Component {
        Plasma5Support.DataSource {
            id: request

            required property string command
            property int removals: 0

            engine: "executable"
            interval: transport.interval
            onSourceRemoved: {
                // A shared poll can outlive thousands of unrelated commands.
                if (interval > 0 && ++removals === 64)
                    Qt.callLater(renew);
            }
            function renew() {
                if (transport.requests.get(command) !== request)
                    return;
                // Subscribe first so Plasma keeps the cached result and poll schedule.
                removals = 0;
                if (transport.open(command)) {
                    disconnectSource(command);
                    destroy();
                }
            }
            onNewData: function (sourceName, data) {
                if (transport.requests.get(sourceName) === request)
                    transport.newData(sourceName, data);
            }
        }
    }

    function connectSource(sourceName) {
        if (typeof sourceName !== "string" || !sourceName.length || requests.has(sourceName))
            return;
        open(sourceName);
    }

    function open(sourceName) {
        var request = factory.createObject(transport, {command: sourceName}) as Plasma5Support.DataSource;
        if (!request)
            return false;
        // Connecting can synchronously publish a cached reply.
        requests.set(sourceName, request);
        request.connectSource(sourceName);
        return true;
    }

    function disconnectSource(sourceName) {
        var request = requests.get(sourceName);
        if (!request)
            return;
        requests.delete(sourceName);
        request.disconnectSource(sourceName);
        request.destroy();
    }
}
