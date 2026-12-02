import QtQuick 2.15
import QtQuick.Controls 2.15 as QQC2
import QtQuick.Layouts 1.15
import org.kde.kirigami 2.5 as Kirigami

ColumnLayout {
    id: generalPage

    property alias cfg_checkbox1Label: checkbox1Field.text
    property alias cfg_checkbox2Label: checkbox2Field.text
    property alias cfg_logFilePath: logFilePathField.text
    property alias cfg_closeOnSave: closeOnSaveCheck.checked
    property alias cfg_recentCount: recentCountSpin.value

    Kirigami.FormLayout {
        Layout.fillWidth: true

        QQC2.TextField {
            id: checkbox1Field
            Kirigami.FormData.label: i18n("Checkbox 1 label:")
            placeholderText: i18n("Mental")
        }

        QQC2.TextField {
            id: checkbox2Field
            Kirigami.FormData.label: i18n("Checkbox 2 label:")
            placeholderText: i18n("Inebriated")
        }

        QQC2.TextField {
            id: logFilePathField
            Kirigami.FormData.label: i18n("JSONL log file:")
            placeholderText: "~/.local/share/downlogger/entries.jsonl"
            Layout.fillWidth: true
        }

        QQC2.SpinBox {
            id: recentCountSpin
            Kirigami.FormData.label: i18n("Recent entries shown:")
            from: 0
            to: 50
        }

        QQC2.CheckBox {
            id: closeOnSaveCheck
            Kirigami.FormData.label: i18n("Behavior:")
            text: i18n("Close popup automatically after saving")
        }
    }
}
