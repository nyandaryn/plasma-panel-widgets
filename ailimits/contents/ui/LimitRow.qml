import QtQuick
import org.kde.kirigami as Kirigami

// One limit: provider, window, bar, used percentage, time until reset.
Item {
    id: row

    property url providerIcon
    property bool tintProvider: false
    property string windowIcon
    property string remaining
    property real value: 0
    property bool ready: true
    // Share of the window that has passed (0–1); -1 if unknown.
    property real elapsed: -1
    // The service answered but has no such limit: gradient bar and ∞.
    property bool unlimited: false
    // Shared width of the time column, so bars and percentages of both rows line up.
    property real timeWidth: ownTimeWidth
    readonly property real ownTimeWidth: Math.ceil(timeMetrics.width)

    readonly property color levelColor: value >= 90 ? Kirigami.Theme.negativeTextColor
                                      : value >= 75 ? Kirigami.Theme.neutralTextColor
                                      : Kirigami.Theme.highlightColor

    implicitWidth: percent.x + percent.width + (timeWidth ? 8 + timeWidth : 0)
    implicitHeight: 16

    TextMetrics { id: timeMetrics; font: time.font; text: row.remaining }
    TextMetrics { id: percentMetrics; font: percent.font; text: "100%" }

    Kirigami.Icon {
        id: provider
        y: 1
        width: 14
        height: 14
        roundToIconSize: false
        source: row.providerIcon
        isMask: row.tintProvider
        color: row.tintProvider ? Kirigami.Theme.textColor : "transparent"
    }

    Kirigami.Icon {
        id: windowKind
        // Exactly 16 px at integer coordinates, otherwise the pixel-aligned icon blurs.
        x: 20
        width: 16
        height: 16
        source: row.windowIcon
        isMask: true
        color: Kirigami.Theme.textColor
        opacity: 0.65
    }

    Rectangle {
        id: track
        x: 42
        y: 6
        width: 72
        height: 5
        radius: height / 2
        color: Qt.alpha(Kirigami.Theme.textColor, 0.15)
        Rectangle {
            visible: row.ready && !row.unlimited
            width: Math.max(parent.height, parent.width * Math.min(100, row.value) / 100)
            height: parent.height
            radius: parent.radius
            color: row.levelColor
            Behavior on width { NumberAnimation { duration: Kirigami.Units.longDuration } }
        }
    }

    // Time mark: a fill past it means the limit is used faster than the window passes.
    Rectangle {
        visible: row.ready && !row.unlimited && row.elapsed >= 0
        x: track.x + Math.round((track.width - width) * Math.min(1, row.elapsed))
        y: track.y - 2
        width: 2
        height: track.height + 4
        color: Kirigami.Theme.textColor
    }

    Rectangle {
        anchors.fill: track
        visible: row.unlimited
        radius: track.radius
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: "#5eead4" }
            GradientStop { position: 0.45; color: "#5cb3f5" }
            GradientStop { position: 1; color: "#cf9bfa" }
        }
    }

    Image {
        visible: row.unlimited
        x: Math.round((percent.x + row.width - width) / 2)
        y: 3
        source: "../icons/infinity.svg"
        sourceSize: Qt.size(20, 10)
    }

    Text {
        id: percent
        visible: !row.unlimited
        x: track.x + track.width + 6
        width: Math.ceil(percentMetrics.width)
        height: parent.height
        horizontalAlignment: Text.AlignRight
        verticalAlignment: Text.AlignVCenter
        text: row.ready ? Math.round(row.value) + "%" : "–"
        color: row.ready && row.value >= 75 ? row.levelColor : Kirigami.Theme.textColor
        font.family: Kirigami.Theme.defaultFont.family
        font.pixelSize: 13
        font.weight: Font.DemiBold
        font.features: { "tnum": 1 }
    }

    Text {
        id: time
        anchors { right: parent.right; baseline: percent.baseline }
        text: row.remaining
        color: Kirigami.Theme.textColor
        opacity: 0.65
        font.family: Kirigami.Theme.smallFont.family
        font.pixelSize: 11
        font.features: { "tnum": 1 }
    }
}
