import QtQuick
import org.kde.kirigami as Kirigami

// Two rows of transfer rates; the width is fixed so the panel does not jump around.
Item {
    id: cell

    property string topMark
    property string bottomMark
    property real topValue: 0
    property real bottomValue: 0
    property bool colorUnits: true

    // Below 1 KiB/s is noise; showing bytes would only flicker.
    // Fixed colors, not the theme's: its green and blue look the same under a warm night light filter.
    readonly property bool dark: Kirigami.ColorUtils.brightnessForColor(Kirigami.Theme.backgroundColor) === Kirigami.ColorUtils.Dark
    readonly property var units: [
        { prefix: "Ki", color: dark ? "#9aa0a6" : "#6f757b" },
        { prefix: "Mi", color: dark ? "#4cff4c" : "#0b7a0b" },
        { prefix: "Gi", color: dark ? "#ff4040" : "#d01616" }
    ]
    readonly property int prefixWeight: colorUnits ? Font.Bold : Font.Normal
    readonly property real unitWidth: Math.ceil(Math.max(kiMetrics.advanceWidth, miMetrics.advanceWidth, giMetrics.advanceWidth)
                                                + baseMetrics.advanceWidth)

    function split(v) {
        let n = v / 1024, i = 0;
        while (n >= 999.5 && i < units.length - 1) { n /= 1024; ++i; }
        return { number: Number(n).toLocaleString(Qt.locale(), "f", i > 0 && n < 99.95 ? 1 : 0), unit: units[i] };
    }

    implicitWidth: Math.ceil(markMetrics.width + numberMetrics.width) + 4 + unitWidth + Kirigami.Units.smallSpacing * 2
    implicitHeight: 32

    component Metrics: TextMetrics { font.family: Kirigami.Theme.defaultFont.family; font.pixelSize: 12 }
    Metrics { id: markMetrics; text: "W" }
    Metrics { id: numberMetrics; text: "99.9" }
    Metrics { id: kiMetrics; text: "Ki"; font.weight: cell.prefixWeight }
    Metrics { id: miMetrics; text: "Mi"; font.weight: cell.prefixWeight }
    Metrics { id: giMetrics; text: "Gi"; font.weight: cell.prefixWeight }
    Metrics { id: baseMetrics; text: "B/s" }

    component Label: Text {
        anchors.verticalCenter: parent.verticalCenter
        color: Kirigami.Theme.textColor
        font.family: Kirigami.Theme.defaultFont.family
        font.pixelSize: 12
        font.features: { "tnum": 1 }
    }

    component Line: Item {
        id: line
        property string mark
        property real value
        readonly property var parts: cell.split(value)
        readonly property real strength: value < 1024 ? 0.5 : 1
        width: cell.width
        height: cell.height / 2
        Label {
            anchors.left: parent.left
            text: line.mark
            opacity: 0.65
        }
        Label {
            anchors { right: parent.right; rightMargin: cell.unitWidth + 4 }
            text: line.parts.number
            opacity: line.strength
        }
        Label {
            id: prefix
            x: parent.width - cell.unitWidth
            text: line.parts.unit.prefix
            color: cell.colorUnits ? line.parts.unit.color : Kirigami.Theme.textColor
            font.weight: cell.prefixWeight
            opacity: line.strength
        }
        Label {
            anchors.left: prefix.right
            text: "B/s"
            opacity: line.strength
        }
    }

    Line { mark: cell.topMark; value: cell.topValue }
    Line { y: cell.height / 2; mark: cell.bottomMark; value: cell.bottomValue }
}
