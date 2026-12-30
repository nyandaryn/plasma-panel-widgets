import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as P5Support
import org.kde.plasma.plasmoid

PlasmoidItem {
    id: root

    readonly property var cfg: Plasmoid.configuration
    readonly property var claude: ({ key: "claude", name: "Claude", icon: "claude.svg", tint: false, url: "https://claude.ai/settings/usage" })
    readonly property var codex: ({ key: "codex", name: "ChatGPT", icon: "openai.svg", tint: true, url: "https://chatgpt.com/codex/settings/usage" })
    readonly property var providers: [cfg.showClaude ? claude : null, cfg.showCodex ? codex : null].filter(p => p)

    function quote(s) { return "'" + s.replace(/'/g, "'\\''") + "'"; }
    readonly property string command: {
        const script = decodeURIComponent(Qt.resolvedUrl("../code/fetch.py").toString().replace("file://", ""));
        const args = providers.map(p => p.key);
        if (cfg.codexPath.trim()) args.push("--codex-path", quote(cfg.codexPath.trim()));
        return ["python3 -I", quote(script), ...args].join(" ");
    }

    property var limits: ({})
    property real now: Date.now() / 1000
    property string running: ""

    P5Support.DataSource {
        id: fetcher
        engine: "executable"
        onNewData: (source, data) => {
            disconnectSource(source);
            // The settings changed while this was running: a newer request is on its way.
            if (source !== root.running) return;
            root.running = "";
            root.now = Date.now() / 1000;
            try {
                root.limits = JSON.parse(data.stdout);
            } catch (e) {
                console.warn("ailimits:", data["exit code"], data.stderr);
            }
        }
    }
    function refresh() {
        if (running === command || !providers.length) return;
        running = command;
        fetcher.connectSource(command);
    }
    onCommandChanged: refresh()
    Timer {
        interval: Math.max(1, root.cfg.refreshMinutes) * 60 * 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }

    // The countdown keeps going between requests.
    Timer {
        interval: 30 * 1000
        running: true
        repeat: true
        onTriggered: root.now = Date.now() / 1000
    }

    // Once a window has reset, its old percentage means nothing.
    function isCurrent(w) { return !w.resetsAt || w.resetsAt > now; }
    // The two largest units: "1d 13h", "4h 05m", "12m".
    function remaining(w) {
        if (!w.resetsAt || !isCurrent(w)) return "";
        const total = Math.ceil((w.resetsAt - now) / 60);
        const days = Math.floor(total / 1440), hours = Math.floor(total % 1440 / 60), minutes = total % 60;
        if (days) return i18nc("days and hours left, keep short", "%1d %2h", days, hours);
        if (hours) return i18nc("hours and minutes left, keep short", "%1h %2m", hours, String(minutes).padStart(2, "0"));
        return i18nc("minutes left, keep short", "%1m", minutes);
    }
    // Share of the window that has passed; -1 if the reset time is unknown.
    function elapsed(w) {
        if (!w.resetsAt || !w.minutes || !isCurrent(w)) return -1;
        return Math.max(0, 1 - (w.resetsAt - now) / (w.minutes * 60));
    }
    function windowLabel(minutes) {
        if (minutes === 10080) return i18n("week");
        return minutes % 1440 === 0 ? i18np("%1 day", "%1 days", minutes / 1440)
                                    : i18np("%1 hour", "%1 hours", Math.round(minutes / 60));
    }
    // The limit of a column; null if the service returned no such window.
    function limitOf(key, weekly) {
        return (limits[key]?.windows ?? []).find(w => (w.minutes >= 1440) === weekly) ?? null;
    }
    // The 5-hour column is only useful when at least one service has that limit.
    readonly property bool hasShortLimit: providers.some(p => limitOf(p.key, false) !== null)
    function when(epoch, format) {
        return new Date(epoch * 1000).toLocaleString(Qt.locale(), format);
    }
    function describe(w) {
        const title = (w.name ? w.name + ", " : "") + windowLabel(w.minutes);
        if (!isCurrent(w)) return "  " + i18n("%1: already reset", title);
        const percent = Math.round(w.percent) + "%";
        return "  " + (w.resetsAt ? i18n("%1: %2, resets %3", title, percent, when(w.resetsAt, "ddd d MMM, HH:mm"))
                                  : title + ": " + percent);
    }
    function summary(provider) {
        const data = limits[provider.key];
        if (!data) return i18n("%1: loading…", provider.name);
        const lines = [provider.name + (data.plan ? " (" + data.plan + ")" : "")];
        for (const w of [...data.windows, ...data.scoped]) lines.push(describe(w));
        if (data.error) lines.push("  ⚠ " + data.error);
        if (data.fetchedAt) lines.push("  " + i18n("updated %1", when(data.fetchedAt, data.error ? "d MMM, HH:mm" : "HH:mm")));
        return lines.join("\n");
    }

    toolTipMainText: i18n("Limits used")
    toolTipTextFormat: Text.PlainText
    toolTipSubText: providers.length ? providers.map(summary).join("\n") : i18n("Choose a service in the widget settings")

    Plasmoid.contextualActions: [
        PlasmaCore.Action {
            text: i18n("Refresh Now")
            icon.name: "view-refresh"
            onTriggered: root.refresh()
        },
        PlasmaCore.Action {
            text: i18n("Claude Limits in Browser")
            icon.name: "internet-services"
            visible: root.cfg.showClaude
            onTriggered: Qt.openUrlExternally(root.claude.url)
        },
        PlasmaCore.Action {
            text: i18n("ChatGPT Limits in Browser")
            icon.name: "internet-services"
            visible: root.cfg.showCodex
            onTriggered: Qt.openUrlExternally(root.codex.url)
        }
    ]

    preferredRepresentation: fullRepresentation

    fullRepresentation: MouseArea {
        Layout.minimumWidth: columns.implicitWidth + Kirigami.Units.largeSpacing * 2
        Layout.preferredWidth: Layout.minimumWidth
        Layout.maximumWidth: Layout.minimumWidth
        Layout.minimumHeight: 33
        onClicked: root.refresh()

        Row {
            id: columns
            anchors.centerIn: parent
            spacing: Kirigami.Units.largeSpacing + 2

            LimitColumn { weekly: false; visible: root.hasShortLimit }
            Separator { visible: root.hasShortLimit }
            LimitColumn { weekly: true; visible: root.providers.length > 0 }
            Kirigami.Icon {
                visible: !root.providers.length
                anchors.verticalCenter: parent.verticalCenter
                width: 22
                height: 22
                source: "speedometer"
            }
            Separator { visible: root.cfg.showSeparator }
        }
    }

    component Separator: Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: 1
        height: 26
        color: Qt.alpha(Kirigami.Theme.textColor, 0.2)
    }

    // One window (5 hours or a week), a row per provider.
    component LimitColumn: Column {
        id: column
        required property bool weekly
        readonly property real timeWidth: Math.max(root.cfg.showClaude ? claudeRow.ownTimeWidth : 0,
                                                   root.cfg.showCodex ? codexRow.ownTimeWidth : 0)
        anchors.verticalCenter: parent.verticalCenter
        spacing: 1

        ProviderRow { id: claudeRow; visible: root.cfg.showClaude; provider: root.claude; weekly: column.weekly; timeWidth: column.timeWidth }
        ProviderRow { id: codexRow; visible: root.cfg.showCodex; provider: root.codex; weekly: column.weekly; timeWidth: column.timeWidth }
    }

    component ProviderRow: LimitRow {
        required property var provider
        required property bool weekly
        readonly property var limit: root.limitOf(provider.key, weekly)
        providerIcon: Qt.resolvedUrl("../icons/" + provider.icon)
        tintProvider: provider.tint
        windowIcon: weekly ? "view-calendar-symbolic" : "clock-symbolic"
        value: limit?.percent ?? 0
        unlimited: limit === null && (root.limits[provider.key]?.windows ?? []).length > 0
        ready: limit !== null && root.isCurrent(limit)
        elapsed: limit ? root.elapsed(limit) : -1
        remaining: limit ? root.remaining(limit) : ""
        // Dimmed while showing stale data.
        opacity: root.limits[provider.key]?.error ? 0.5 : 1
    }
}
