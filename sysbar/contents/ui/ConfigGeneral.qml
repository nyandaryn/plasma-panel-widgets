import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kcmutils as KCM
import org.kde.kirigami as Kirigami

KCM.SimpleKCM {
    property alias cfg_showCpu: showCpu.checked
    property alias cfg_showGpu: showGpu.checked
    property alias cfg_showRam: showRam.checked
    property alias cfg_showSwap: showSwap.checked
    property alias cfg_showNetwork: showNetwork.checked
    property alias cfg_showDisk: showDisk.checked
    property alias cfg_showTemperature: showTemperature.checked
    property alias cfg_colorUnits: colorUnits.checked
    property alias cfg_disks: disks.text
    property alias cfg_gpu: gpu.text

    Kirigami.FormLayout {
        QQC2.CheckBox { id: showCpu; Kirigami.FormData.label: i18n("Show:"); text: i18n("CPU") }
        QQC2.CheckBox { id: showGpu; text: i18n("GPU") }
        QQC2.CheckBox { id: showRam; text: i18n("RAM") }
        QQC2.CheckBox { id: showSwap; text: i18n("Swap") }
        QQC2.CheckBox { id: showNetwork; text: i18n("Network") }
        QQC2.CheckBox { id: showDisk; text: i18n("Disk") }
        QQC2.CheckBox { id: showTemperature; Kirigami.FormData.label: i18n("Temperature:"); text: i18n("Show for CPU and GPU"); enabled: showCpu.checked || showGpu.checked }
        QQC2.CheckBox { id: colorUnits; Kirigami.FormData.label: i18n("Rates:"); text: i18n("Color Ki, Mi and Gi differently") }

        QQC2.TextField {
            id: disks
            Kirigami.FormData.label: i18n("Disks:")
            enabled: showDisk.checked
            placeholderText: i18n("All physical disks (or e.g. nvme0n1,sda)")
            implicitWidth: Kirigami.Units.gridUnit * 18
        }
        QQC2.TextField {
            id: gpu
            Kirigami.FormData.label: i18n("GPU sensor:")
            enabled: showGpu.checked
            placeholderText: i18n("All GPUs (or e.g. gpu1)")
            implicitWidth: Kirigami.Units.gridUnit * 18
        }
    }
}
