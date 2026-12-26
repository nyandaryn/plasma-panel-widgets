import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kcmutils as KCM
import org.kde.kirigami as Kirigami

KCM.SimpleKCM {
    property alias cfg_showClaude: showClaude.checked
    property alias cfg_showCodex: showCodex.checked
    property alias cfg_refreshMinutes: refreshMinutes.value
    property alias cfg_codexPath: codexPath.text
    property alias cfg_showSeparator: showSeparator.checked

    Kirigami.FormLayout {
        QQC2.CheckBox { id: showClaude; Kirigami.FormData.label: i18n("Show:"); text: i18n("Claude (needs Claude Code)") }
        QQC2.CheckBox { id: showCodex; text: i18n("ChatGPT (needs Codex CLI)") }
        QQC2.CheckBox { id: showSeparator; text: i18n("Separator on the right edge") }

        QQC2.SpinBox {
            id: refreshMinutes
            Kirigami.FormData.label: i18n("Refresh every, minutes:")
            from: 1
            to: 120
        }
        QQC2.TextField {
            id: codexPath
            Kirigami.FormData.label: i18n("Codex executable:")
            enabled: showCodex.checked
            placeholderText: i18n("Find automatically")
            implicitWidth: Kirigami.Units.gridUnit * 18
        }
    }
}
