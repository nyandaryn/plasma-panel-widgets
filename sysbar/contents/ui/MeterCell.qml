import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.quickcharts as Charts

// Label and percentage on top; a one-minute graph or a fill bar below.
Item {
    id: cell

    property string label
    property real value: 0
    property bool ready: true
    property bool history: false

    readonly property color levelColor: value >= 90 ? Kirigami.Theme.negativeTextColor
                                      : value >= 75 ? Kirigami.Theme.neutralTextColor
                                      : Kirigami.Theme.highlightColor

    implicitWidth: Math.ceil(labelMetrics.width + valueMetrics.width) + Kirigami.Units.smallSpacing * 2
    implicitHeight: 32

    TextMetrics { id: labelMetrics; font: labelText.font; text: cell.label }
    TextMetrics { id: valueMetrics; font: valueText.font; text: "100%" }

    Text {
        id: labelText
        anchors { left: parent.left; baseline: valueText.baseline }
        text: cell.label
        color: Kirigami.Theme.textColor
        opacity: 0.65
        font.family: Kirigami.Theme.smallFont.family
        font.pixelSize: 11
    }

    Text {
        id: valueText
        anchors { right: parent.right; top: parent.top }
        text: cell.ready ? Math.round(cell.value) + "%" : "–"
        color: cell.value >= 75 ? cell.levelColor : Kirigami.Theme.textColor
        font.family: Kirigami.Theme.defaultFont.family
        font.pixelSize: 13
        font.weight: Font.DemiBold
        font.features: { "tnum": 1 }
    }

    Loader {
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: cell.history ? 13 : 5
        anchors.bottomMargin: cell.history ? 0 : 4
        sourceComponent: cell.history ? chartComponent : barComponent
    }

    Component {
        id: barComponent
        Rectangle {
            radius: height / 2
            color: Qt.alpha(Kirigami.Theme.textColor, 0.15)
            Rectangle {
                width: Math.max(parent.height, parent.width * Math.min(100, cell.value) / 100)
                height: parent.height
                radius: parent.radius
                color: cell.levelColor
                Behavior on width { NumberAnimation { duration: Kirigami.Units.longDuration } }
            }
        }
    }

    Component {
        id: chartComponent
        Item {
            Rectangle {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: 1
                color: Qt.alpha(Kirigami.Theme.textColor, 0.15)
            }
            Charts.LineChart {
                anchors.fill: parent
                direction: Charts.XYChart.ZeroAtEnd
                lineWidth: 1
                fillOpacity: 0.3
                yRange { from: 0; to: 100; automatic: false }
                colorSource: Charts.SingleValueSource { value: cell.levelColor }
                valueSources: Charts.HistoryProxySource {
                    source: Charts.SingleValueSource { value: cell.value }
                    maximumHistory: 60
                    interval: 1000
                    fillMode: Charts.HistoryProxySource.FillFromStart
                }
            }
        }
    }
}
