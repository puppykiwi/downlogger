import QtQuick 2.15
import QtQuick.Layouts 1.15
import QtQuick.Controls 2.15 as QQC2
import org.kde.plasma.plasmoid 2.0
import org.kde.plasma.core 2.0 as PlasmaCore
import org.kde.plasma.components 3.0 as PlasmaComponents3
import org.kde.plasma.extras 2.0 as PlasmaExtras

Item {
    id: root

    property int todayCount: 0
    property var recentEntries: []
    property string resolvedLogPath: ""
    property bool isSaving: false
    property bool showRecent: false
    property string statusText: ""
    property bool statusIsError: false
    property var pendingCommands: ({})

    readonly property string checkbox1Text: (Plasmoid.configuration.checkbox1Label || "").trim() || i18n("Mental")
    readonly property string checkbox2Text: (Plasmoid.configuration.checkbox2Label || "").trim() || i18n("Inebriated")
    readonly property string configuredLogPath: (Plasmoid.configuration.logFilePath || "").trim() || "~/.local/share/downlogger/entries.jsonl"
    readonly property int configuredRecentCount: Plasmoid.configuration.recentCount !== undefined ? Plasmoid.configuration.recentCount : 5

    Plasmoid.switchWidth: PlasmaCore.Units.gridUnit * 14
    Plasmoid.switchHeight: PlasmaCore.Units.gridUnit * 12
    Plasmoid.icon: "face-sad-symbolic"
    Plasmoid.toolTipMainText: i18n("Downlogger")
    Plasmoid.toolTipSubText: todayCount === 1
        ? i18n("1 entry logged today")
        : i18n("%1 entries logged today", todayCount)

    function shellQuote(value) {
        return "'" + String(value).replace(/'/g, "'\\''") + "'";
    }

    function encodeBase64Utf8(str) {
        return Qt.btoa(unescape(encodeURIComponent(str)));
    }

    function storeScriptPath() {
        var url = Qt.resolvedUrl("../scripts/store.py").toString();
        if (url.indexOf("file://") === 0) {
            return decodeURIComponent(url.slice(7));
        }
        return url;
    }

    function runStore(command, payloadObj) {
        var jsonStr = JSON.stringify(payloadObj);
        var b64 = encodeBase64Utf8(jsonStr);
        var cmd = "python3 " + shellQuote(storeScriptPath()) + " " + command + " --payload-b64 " + b64;
        var nextPending = pendingCommands;
        nextPending[cmd] = command;
        pendingCommands = nextPending;
        execSource.connectSource(cmd);
    }

    function refreshSummary() {
        runStore("summary", {
            logFile: configuredLogPath,
            recentCount: configuredRecentCount
        });
    }

    function formatShortTime(isoStr) {
        if (!isoStr) {
            return "";
        }
        var d = new Date(isoStr);
        if (isNaN(d.getTime())) {
            return isoStr;
        }
        return Qt.formatDateTime(d, "yyyy-MM-dd hh:mm");
    }

    function logDirectoryUrl() {
        if (!resolvedLogPath) {
            return "";
        }
        var idx = resolvedLogPath.lastIndexOf("/");
        var dir = idx > 0 ? resolvedLogPath.slice(0, idx) : resolvedLogPath;
        return "file://" + dir;
    }

    onConfiguredLogPathChanged: refreshSummary()
    onConfiguredRecentCountChanged: refreshSummary()

    Component.onCompleted: {
        refreshSummary();
    }

    PlasmaCore.DataSource {
        id: execSource
        engine: "executable"
        connectedSources: []

        onNewData: {
            var command = root.pendingCommands[sourceName];
            var updated = root.pendingCommands;
            delete updated[sourceName];
            root.pendingCommands = updated;
            disconnectSource(sourceName);

            var stdoutText = (data["stdout"] || "").trim();
            var stderrText = (data["stderr"] || "").trim();
            var exitCode = data["exit code"];

            if (command === "append") {
                root.isSaving = false;
            }

            if (!stdoutText) {
                if (command === "append" || exitCode !== 0) {
                    root.statusIsError = true;
                    root.statusText = stderrText || i18n("Failed to run storage helper");
                    statusResetTimer.restart();
                }
                return;
            }

            try {
                var parsed = JSON.parse(stdoutText);
                if (!parsed.ok) {
                    root.statusIsError = true;
                    root.statusText = parsed.error || i18n("Save failed");
                    statusResetTimer.restart();
                    return;
                }

                if (parsed.todayCount !== undefined) {
                    root.todayCount = parsed.todayCount;
                }
                if (parsed.recent !== undefined) {
                    root.recentEntries = parsed.recent;
                }
                if (parsed.path) {
                    root.resolvedLogPath = parsed.path;
                }

                if (command === "append") {
                    root.statusIsError = false;
                    root.statusText = i18n("Saved");
                    statusResetTimer.restart();
                    appendSuccessSignal();
                }
            } catch (e) {
                root.statusIsError = true;
                root.statusText = i18n("Invalid helper response");
                statusResetTimer.restart();
            }
        }
    }

    signal appendSuccessSignal()

    Timer {
        id: statusResetTimer
        interval: 3500
        repeat: false
        onTriggered: {
            root.statusText = "";
            root.statusIsError = false;
        }
    }

    Plasmoid.compactRepresentation: MouseArea {
        id: compactRoot
        Layout.minimumWidth: PlasmaCore.Units.iconSizes.small
        Layout.minimumHeight: PlasmaCore.Units.iconSizes.small
        hoverEnabled: true
        onClicked: Plasmoid.expanded = !Plasmoid.expanded

        PlasmaCore.IconItem {
            id: compactIcon
            anchors.fill: parent
            source: Plasmoid.icon
            active: compactRoot.containsMouse || Plasmoid.expanded
        }

        Rectangle {
            visible: root.todayCount > 0
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            width: Math.max(height, badgeLabel.implicitWidth + PlasmaCore.Units.smallSpacing)
            height: PlasmaCore.Theme.smallestFont.pixelSize + 4
            radius: height / 2
            color: PlasmaCore.Theme.highlightColor

            QQC2.Label {
                id: badgeLabel
                anchors.centerIn: parent
                text: root.todayCount > 99 ? "99+" : String(root.todayCount)
                font.pixelSize: PlasmaCore.Theme.smallestFont.pixelSize
                font.bold: true
                color: PlasmaCore.Theme.highlightedTextColor
            }
        }
    }

    Plasmoid.fullRepresentation: ColumnLayout {
        id: fullRoot

        Layout.minimumWidth: PlasmaCore.Units.gridUnit * 18
        Layout.minimumHeight: PlasmaCore.Units.gridUnit * 15
        Layout.preferredWidth: PlasmaCore.Units.gridUnit * 22
        Layout.preferredHeight: root.showRecent
            ? PlasmaCore.Units.gridUnit * 26
            : PlasmaCore.Units.gridUnit * 17
        spacing: PlasmaCore.Units.smallSpacing

        function clearForm() {
            checkbox1.checked = false;
            checkbox2.checked = false;
            noteArea.text = "";
        }

        function saveEntry() {
            if (root.isSaving) {
                return;
            }
            root.isSaving = true;
            root.statusIsError = false;
            root.statusText = i18n("Saving...");
            root.runStore("append", {
                logFile: root.configuredLogPath,
                recentCount: root.configuredRecentCount,
                checkbox1: {
                    label: root.checkbox1Text,
                    checked: checkbox1.checked
                },
                checkbox2: {
                    label: root.checkbox2Text,
                    checked: checkbox2.checked
                },
                note: noteArea.text
            });
        }

        Connections {
            target: root
            function onAppendSuccessSignal() {
                fullRoot.clearForm();
                if (Plasmoid.configuration.closeOnSave) {
                    Plasmoid.expanded = false;
                }
            }
        }

        Connections {
            target: Plasmoid
            function onExpandedChanged() {
                if (Plasmoid.expanded) {
                    root.refreshSummary();
                    noteArea.forceActiveFocus();
                }
            }
        }

        PlasmaExtras.PlasmoidHeading {
            Layout.fillWidth: true

            RowLayout {
                anchors.fill: parent
                spacing: PlasmaCore.Units.smallSpacing

                PlasmaCore.IconItem {
                    Layout.preferredWidth: PlasmaCore.Units.iconSizes.smallMedium
                    Layout.preferredHeight: PlasmaCore.Units.iconSizes.smallMedium
                    source: "face-sad-symbolic"
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    PlasmaExtras.Heading {
                        level: 4
                        text: i18n("Downlogger")
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                    PlasmaComponents3.Label {
                        text: i18n("Today: %1", root.todayCount)
                        font: PlasmaCore.Theme.smallestFont
                        opacity: 0.7
                    }
                }

                PlasmaComponents3.ToolButton {
                    icon.name: "view-history"
                    checkable: true
                    checked: root.showRecent
                    visible: root.configuredRecentCount > 0
                    onClicked: root.showRecent = checked
                    PlasmaComponents3.ToolTip {
                        text: i18n("Toggle recent entries")
                    }
                }

                PlasmaComponents3.ToolButton {
                    icon.name: "folder-open"
                    enabled: root.resolvedLogPath.length > 0
                    onClicked: {
                        var dirUrl = root.logDirectoryUrl();
                        if (dirUrl) {
                            Qt.openUrlExternally(dirUrl);
                        }
                    }
                    PlasmaComponents3.ToolTip {
                        text: root.resolvedLogPath
                            ? i18n("Open folder (%1)", root.resolvedLogPath)
                            : i18n("Open log folder")
                    }
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.margins: PlasmaCore.Units.smallSpacing
            spacing: PlasmaCore.Units.smallSpacing

            RowLayout {
                Layout.fillWidth: true
                spacing: PlasmaCore.Units.largeSpacing

                PlasmaComponents3.CheckBox {
                    id: checkbox1
                    text: root.checkbox1Text
                }

                PlasmaComponents3.CheckBox {
                    id: checkbox2
                    text: root.checkbox2Text
                }

                Item {
                    Layout.fillWidth: true
                }
            }

            PlasmaComponents3.ScrollView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: PlasmaCore.Units.gridUnit * 5

                PlasmaComponents3.TextArea {
                    id: noteArea
                    wrapMode: TextEdit.Wrap
                    placeholderText: i18n("Optional note... (Ctrl+Enter to save)")
                    selectByMouse: true

                    Keys.onPressed: {
                        if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                                && (event.modifiers & Qt.ControlModifier)) {
                            event.accepted = true;
                            fullRoot.saveEntry();
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: PlasmaCore.Units.smallSpacing

                PlasmaComponents3.Label {
                    Layout.fillWidth: true
                    text: root.statusText
                    elide: Text.ElideRight
                    font: PlasmaCore.Theme.smallestFont
                    color: root.statusIsError
                        ? PlasmaCore.Theme.negativeTextColor
                        : PlasmaCore.Theme.positiveTextColor
                }

                PlasmaComponents3.Button {
                    text: i18n("Clear")
                    icon.name: "edit-clear"
                    enabled: !root.isSaving && (checkbox1.checked || checkbox2.checked || noteArea.text.length > 0)
                    onClicked: fullRoot.clearForm()
                }

                PlasmaComponents3.Button {
                    text: root.isSaving ? i18n("Saving...") : i18n("Save")
                    icon.name: "document-save"
                    highlighted: true
                    enabled: !root.isSaving
                    onClicked: fullRoot.saveEntry()
                }
            }

            ColumnLayout {
                visible: root.showRecent && root.configuredRecentCount > 0
                Layout.fillWidth: true
                Layout.preferredHeight: PlasmaCore.Units.gridUnit * 8
                spacing: PlasmaCore.Units.smallSpacing / 2

                PlasmaComponents3.Label {
                    text: i18n("Recent entries")
                    font: PlasmaCore.Theme.smallestFont
                    opacity: 0.75
                }

                PlasmaComponents3.ScrollView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    ListView {
                        id: recentList
                        clip: true
                        spacing: PlasmaCore.Units.smallSpacing / 2
                        model: root.recentEntries

                        PlasmaExtras.PlaceholderMessage {
                            anchors.centerIn: parent
                            width: parent.width - PlasmaCore.Units.largeSpacing
                            visible: recentList.count === 0
                            text: i18n("No entries logged yet")
                        }

                        delegate: Rectangle {
                            width: recentList.width
                            height: delegateCol.implicitHeight + PlasmaCore.Units.smallSpacing
                            radius: PlasmaCore.Units.smallSpacing / 2
                            color: PlasmaCore.Theme.viewBackgroundColor
                            border.color: PlasmaCore.Theme.disabledTextColor
                            border.width: 1
                            opacity: 0.9

                            ColumnLayout {
                                id: delegateCol
                                anchors.fill: parent
                                anchors.margins: PlasmaCore.Units.smallSpacing / 2
                                spacing: 2

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: PlasmaCore.Units.smallSpacing

                                    PlasmaComponents3.Label {
                                        text: root.formatShortTime(modelData.timestamp)
                                        font: PlasmaCore.Theme.smallestFont
                                        opacity: 0.7
                                    }

                                    PlasmaComponents3.Label {
                                        Layout.fillWidth: true
                                        horizontalAlignment: Text.AlignRight
                                        font: PlasmaCore.Theme.smallestFont
                                        color: PlasmaCore.Theme.highlightColor
                                        elide: Text.ElideRight
                                        text: {
                                            var tags = [];
                                            if (modelData.checkbox1 && modelData.checkbox1.checked) {
                                                tags.push(modelData.checkbox1.label);
                                            }
                                            if (modelData.checkbox2 && modelData.checkbox2.checked) {
                                                tags.push(modelData.checkbox2.label);
                                            }
                                            return tags.join(" · ");
                                        }
                                    }
                                }

                                PlasmaComponents3.Label {
                                    Layout.fillWidth: true
                                    visible: (modelData.note || "").length > 0
                                    text: modelData.note || ""
                                    wrapMode: Text.Wrap
                                    maximumLineCount: 3
                                    elide: Text.ElideRight
                                    font: PlasmaCore.Theme.smallestFont
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
