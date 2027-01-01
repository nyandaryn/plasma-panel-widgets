import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.ksysguard.sensors as Sensors
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as P5Support
import org.kde.plasma.plasmoid

PlasmoidItem {
    id: root

    readonly property var cfg: Plasmoid.configuration
    readonly property string gpuName: cfg.gpu.trim()
    readonly property string gpuBase: "gpu/" + (gpuName || "all") + "/"

    // Not disk/all: it counts an encrypted (LUKS) partition twice, on its own and as part of its disk.
    property var detectedDisks: []
    readonly property var disks: {
        const chosen = cfg.disks.split(",").map(d => d.trim()).filter(d => d);
        return chosen.length ? chosen : detectedDisks;
    }

    component S: Sensors.Sensor { updateRateLimit: 1000 }

    function num(s) { return Number(s?.value) || 0; }

    S { id: cpu; sensorId: "cpu/all/usage" }
    S { id: cpuTemp; sensorId: "cpu/all/averageTemperature" }
    S { id: gpu; sensorId: root.gpuBase + "usage" }
    // There is no gpu/all/temperature.
    S { id: gpuTemp; sensorId: "gpu/" + (root.gpuName || "gpu0") + "/temperature" }
    S { id: vramUsed; sensorId: root.gpuBase + "usedVram" }
    S { id: vramTotal; sensorId: root.gpuBase + "totalVram" }
    S { id: ram; sensorId: "memory/physical/usedPercent" }
    S { id: ramUsed; sensorId: "memory/physical/used" }
    S { id: ramTotal; sensorId: "memory/physical/total" }
    S { id: swap; sensorId: "memory/swap/usedPercent" }
    S { id: swapUsed; sensorId: "memory/swap/used" }
    S { id: swapTotal; sensorId: "memory/swap/total" }
    S { id: netDown; sensorId: "network/all/download" }
    S { id: netUp; sensorId: "network/all/upload" }

    component DiskRate: Instantiator {
        required property string kind
        property real total: 0
        function update() {
            let sum = 0;
            for (let i = 0; i < count; ++i) sum += root.num(objectAt(i));
            total = sum;
        }
        model: root.disks
        onObjectAdded: update()
        onObjectRemoved: update()
        delegate: S {
            required property string modelData
            sensorId: "disk/" + modelData + "/" + kind
            onValueChanged: update()
        }
    }
    DiskRate { id: diskRead; kind: "read" }
    DiskRate { id: diskWrite; kind: "write" }

    P5Support.DataSource {
        id: shell
        readonly property string listDisks: "lsblk -dnro NAME,TYPE"
        engine: "executable"
        connectedSources: [listDisks]
        onNewData: (source, data) => {
            disconnectSource(source);
            if (source !== listDisks) return;
            root.detectedDisks = data.stdout.split("\n")
                .map(line => line.split(" "))
                .filter(([name, type]) => type === "disk" && !/^(zram|ram|nbd)/.test(name))
                .map(([name]) => name);
        }
    }
    function openMonitor() { shell.connectSource("kstart --application org.kde.plasma-systemmonitor"); }

    Plasmoid.contextualActions: [
        PlasmaCore.Action {
            text: i18n("Open System Monitor")
            icon.name: "utilities-system-monitor"
            onTriggered: root.openMonitor()
        },
        PlasmaCore.Action {
            text: i18n("Detect Disks Again")
            icon.name: "view-refresh"
            onTriggered: shell.connectSource(shell.listDisks)
        }
    ]

    function withTemperature(usage, temperature) {
        return temperature.value === undefined ? usage.formattedValue
                                               : usage.formattedValue + ", " + temperature.formattedValue;
    }
    function usedOf(used, total) { return i18nc("used of total memory", "%1 of %2", used.formattedValue, total.formattedValue); }

    toolTipMainText: i18n("System load")
    toolTipTextFormat: Text.PlainText
    toolTipSubText: [
        cfg.showCpu ? i18n("CPU: %1", withTemperature(cpu, cpuTemp)) : "",
        cfg.showGpu && gpu.value !== undefined ? i18n("GPU: %1", withTemperature(gpu, gpuTemp)) : "",
        cfg.showGpu && num(vramTotal) ? i18n("Video memory: %1", usedOf(vramUsed, vramTotal)) : "",
        cfg.showRam ? i18n("RAM: %1", usedOf(ramUsed, ramTotal)) : "",
        cfg.showSwap && num(swapTotal) ? i18n("Swap: %1", usedOf(swapUsed, swapTotal)) : "",
        cfg.showDisk && disks.length ? i18n("Disks: %1", disks.join(", ")) : ""
    ].filter(line => line).join("\n")

    preferredRepresentation: fullRepresentation

    fullRepresentation: MouseArea {
        Layout.minimumWidth: row.implicitWidth + Kirigami.Units.largeSpacing * 2
        Layout.preferredWidth: Layout.minimumWidth
        Layout.maximumWidth: Layout.minimumWidth
        Layout.minimumHeight: 32
        onClicked: root.openMonitor()

        component Divider: Rectangle {
            Layout.preferredWidth: 1
            Layout.preferredHeight: 26
            color: Qt.alpha(Kirigami.Theme.textColor, 0.2)
        }

        RowLayout {
            id: row
            readonly property bool hasMeters: root.cfg.showCpu || root.cfg.showGpu || root.cfg.showRam || root.cfg.showSwap
            anchors.centerIn: parent
            spacing: Kirigami.Units.largeSpacing + 2

            MeterCell { visible: root.cfg.showCpu; label: "CPU"; value: root.num(cpu); ready: cpu.value !== undefined; history: true; temperature: root.cfg.showTemperature ? cpuTemp.value : undefined }
            MeterCell { visible: root.cfg.showGpu; label: "GPU"; value: root.num(gpu); ready: gpu.value !== undefined; history: true; temperature: root.cfg.showTemperature ? gpuTemp.value : undefined }
            MeterCell { visible: root.cfg.showRam; label: "RAM"; value: root.num(ram); ready: ram.value !== undefined }
            MeterCell { visible: root.cfg.showSwap; label: "SWAP"; value: root.num(swap); ready: swap.value !== undefined }
            Divider { visible: root.cfg.showNetwork && row.hasMeters }
            RateCell {
                visible: root.cfg.showNetwork
                colorUnits: root.cfg.colorUnits
                topMark: "↓"; bottomMark: "↑"
                topValue: root.num(netDown); bottomValue: root.num(netUp)
            }
            Divider { visible: root.cfg.showDisk && (row.hasMeters || root.cfg.showNetwork) }
            RateCell {
                visible: root.cfg.showDisk
                colorUnits: root.cfg.colorUnits
                topMark: "R"; bottomMark: "W"
                topValue: diskRead.total; bottomValue: diskWrite.total
            }
        }
    }
}
