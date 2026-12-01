import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import org.kde.kcmutils as KCM
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as Plasma5Support
import org.kde.plasma.plasmoid
import "components" as Components
import "AiInsights.js" as AiInsights
import "AiInsightsProtocol.js" as AiInsightsProtocol
import "CommandLedger.js" as CommandLedger

KCM.SimpleKCM {
    id: page

    readonly property Controls.ScrollView scrollView: contentItem as Controls.ScrollView

    // Reserve the themed scrollbar width even when initial overflow disappears.
    Binding {
        target: page.scrollView
        property: page.mirrored ? "leftPadding" : "rightPadding"
        value: page.scrollView.Controls.ScrollBar.vertical.implicitWidth
    }

    property alias cfg_aiInsightsEnabled: enabledCheck.checked
    property bool cfg_aiInsightsEnabledDefault: false
    property string cfg_aiInsightsProvider: "ollama"
    property string cfg_aiInsightsProviderDefault: "ollama"
    property string cfg_aiInsightsModel: ""
    property string cfg_aiInsightsModelDefault: ""
    property alias cfg_aiInsightsOllamaEndpoint: endpointField.text
    property string cfg_aiInsightsOllamaEndpointDefault: "http://localhost:11434"
    property alias cfg_aiInsightsOpenRouterZdr: zdrCheck.checked
    property bool cfg_aiInsightsOpenRouterZdrDefault: true
    property int cfg_aiInsightsIntervalHours: 0
    property int cfg_aiInsightsIntervalHoursDefault: 0

    readonly property string provider: AiInsights.safeProvider(cfg_aiInsightsProvider)
    readonly property bool cloudProvider: provider !== "ollama"
    readonly property string providerName: messages.providerName(provider)
    readonly property bool localEndpoint: AiInsights.isLocalEndpoint(cfg_aiInsightsOllamaEndpoint)
    property var availableModels: []
    property string keyStatus: ""
    property string actionText: ""
    property bool actionFailed: false
    // Helper processes: one at a time, each with a nonce and a deadline.
    property string activeSource: ""
    property string activeAction: ""
    property int commandSerial: 0
    readonly property bool busy: activeSource.length > 0
    readonly property url scriptUrl: Qt.resolvedUrl("../../scripts/ai-insights.py")
    readonly property var runtimeConfig: typeof Plasmoid !== "undefined" ? Plasmoid.configuration : null
    readonly property bool cacheStored: runtimeConfig
        ? String(runtimeConfig.aiInsightsCache || "").length > 0 : false
    property bool cacheCleared: false
    // Models typed for other providers during this settings session, so
    // trying another provider and switching back keeps the earlier model.
    property var modelsByProvider: ({})

    onCfg_aiInsightsModelChanged: {
        actionText = ""
        if (modelCombo.editText.trim() !== cfg_aiInsightsModel) {
            modelCombo.editText = cfg_aiInsightsModel
        }
    }
    onProviderChanged: {
        retire()
        if (availableModels.length > 0) {
            // A new model list resets the combo; keep the typed or saved model.
            // This also fires during instantiation from creation properties,
            // even when the stored provider equals the default, so an already
            // empty list is left alone instead of churning the combo.
            const model = cfg_aiInsightsModel
            availableModels = []
            modelCombo.editText = model
        }
        keyStatus = ""
        actionText = ""
        Qt.callLater(refreshKeyStatus)
    }
    // A connection test describes the address it listed. An edited address
    // is untested, so a running test is retired and its result cleared.
    onCfg_aiInsightsOllamaEndpointChanged: {
        if (activeAction === "models") {
            retire()
        }
        actionText = ""
        if (availableModels.length > 0) {
            // A new model list resets the combo; keep the typed or saved model.
            const model = cfg_aiInsightsModel
            availableModels = []
            modelCombo.editText = model
        }
    }
    onCfg_aiInsightsEnabledChanged: {
        if (!cfg_aiInsightsEnabled) {
            retire()
            keyStatus = ""
            actionText = ""
        } else {
            Qt.callLater(refreshKeyStatus)
        }
    }
    // The cleared flag disables Clear at once; a newly stored insight re-arms
    // the button while the page stays open.
    onCacheStoredChanged: {
        if (cacheStored) {
            cacheCleared = false
        }
    }
    Component.onCompleted: {
        // Offer the stored model as the initial picker entry, so the menu is
        // never empty on open. A connection test replaces it with the live
        // list; a provider or address change empties it until the next test.
        if (cfg_aiInsightsModel.length > 0 && availableModels.length === 0) {
            availableModels = [cfg_aiInsightsModel]
        }
        modelCombo.editText = cfg_aiInsightsModel
        Qt.callLater(refreshKeyStatus)
    }
    Component.onDestruction: retire()

    function selectProvider(value) {
        if (cfg_aiInsightsProvider === value) {
            return
        }
        // Model identifiers belong to one provider.
        var models = modelsByProvider
        models[provider] = cfg_aiInsightsModel
        modelsByProvider = models
        cfg_aiInsightsProvider = value
        cfg_aiInsightsModel = models[value] || ""
    }

    function retire() {
        var source = activeSource
        activeSource = ""
        activeAction = ""
        actionDeadline.stop()
        if (source.length > 0) {
            helperSource.disconnectSource(source)
        }
    }

    function run(action) {
        if (!cfg_aiInsightsEnabled || busy) {
            return false
        }
        var command = AiInsightsProtocol.command(scriptUrl, action, {
            provider: provider,
            endpoint: cfg_aiInsightsOllamaEndpoint,
            prompt: i18n("%1 API key for CodexBar AI Insights", providerName)
        })
        if (command.length === 0) {
            return false
        }
        commandSerial += 1
        activeAction = action
        activeSource = CommandLedger.withRunNonce(command, commandSerial, Date.now() + "-" + Math.random())
        actionDeadline.interval = action === "set-key" ? 340000 : 50000
        actionDeadline.restart()
        helperSource.connectSource(activeSource)
        return true
    }

    // A local Secret Service lookup, never a network request.
    function refreshKeyStatus() {
        if (enabledCheck.checked && cloudProvider && !busy) {
            keyStatus = ""
            run("key-status")
        }
    }

    function report(text, failed) {
        actionText = text
        actionFailed = failed
    }

    function accept(sourceName, data) {
        if (sourceName !== activeSource) {
            return
        }
        var action = activeAction
        retire()
        var stdout = data ? data["stdout"] : ""
        var processResult = AiInsightsProtocol.processResult(data)
        var exitCode = processResult.exitCode
        var exitStatus = processResult.exitStatus
        if (action === "key-status") {
            keyStatus = AiInsightsProtocol.statusReply(stdout, ["present", "absent", "unavailable"], exitCode, exitStatus)
        } else if (action === "set-key") {
            const saved = AiInsightsProtocol.statusReply(stdout,
                ["saved", "cancelled", "invalid", "dialog_missing", "unavailable"], exitCode, exitStatus)
            if (saved === "saved") {
                report(i18n("API key saved in the system wallet."), false)
            } else if (saved === "invalid") {
                report(i18n("The API key contains unsupported characters."), true)
            } else if (saved === "dialog_missing") {
                report(i18n("kdialog is required to enter an API key."), true)
            } else if (saved === "unavailable") {
                report(i18n("Could not save the API key. The system wallet is unavailable."), true)
            } else {
                // Cancelled: an earlier verdict must not read as this prompt's result.
                report("", false)
            }
            Qt.callLater(refreshKeyStatus)
        } else if (action === "clear-key") {
            const cleared = AiInsightsProtocol.statusReply(stdout, ["cleared", "unavailable"], exitCode, exitStatus)
            report(cleared === "cleared" ? i18n("API key removed from the system wallet.")
                : i18n("Could not remove the API key. The system wallet is unavailable."), cleared !== "cleared")
            Qt.callLater(refreshKeyStatus)
        } else if (action === "models") {
            const result = AiInsightsProtocol.modelsReply(stdout, exitCode, exitStatus)
            // The test read the wallet itself, so its answer replaces a status
            // lookup that failed or timed out, for example on a locked wallet.
            if (result.key === "valid") {
                keyStatus = "present"
            } else if (result.reason === "missing_key") {
                keyStatus = "absent"
            } else if (result.reason === "secret_unavailable") {
                keyStatus = "unavailable"
            }
            if (result.outcome !== "ok") {
                report(messages.errorText(result.reason, provider), true)
                return
            }
            const model = cfg_aiInsightsModel
            availableModels = result.models
            // A new model list resets the combo; keep the typed or saved model.
            modelCombo.currentIndex = modelCombo.find(model)
            modelCombo.editText = model
            // The list proves access, not that a generation will succeed, so
            // never report an unlisted model as working.
            if (model.length === 0) {
                report(i18np("Connected. %1 model available.", "Connected. %1 models available.",
                    result.models.length), false)
            } else if (!AiInsights.modelListed(provider, model, result.models)) {
                report(i18n("Connected. %1 is not listed for AI Insights. Choose a listed model.", model), true)
            } else {
                const listed = i18n("Connected. %1 is listed for AI Insights.", model)
                report(provider === "openrouter" && cfg_aiInsightsOpenRouterZdr
                    ? listed + " " + i18n("Zero Data Retention routing is checked only when an insight is generated.")
                    : listed, false)
            }
        }
    }

    Components.AiInsightsMessages {
        id: messages
    }

    Plasma5Support.DataSource {
        id: helperSource

        engine: "executable"
        interval: 0
        onNewData: function(sourceName, data) {
            page.accept(sourceName, data)
        }
    }

    Timer {
        id: actionDeadline

        onTriggered: {
            var action = page.activeAction
            page.retire()
            if (action === "key-status") {
                page.keyStatus = "unavailable"
            } else {
                page.report(messages.errorText("timeout", page.provider), true)
            }
        }
    }

    // The page title already names the feature, so the form starts with
    // the switch instead of a repeated section heading.
    Kirigami.FormLayout {
        Controls.CheckBox {
            id: enabledCheck
            objectName: "aiInsightsEnabledCheck"
            implicitWidth: 0
            Layout.fillWidth: true
            text: i18n("Enable AI Insights")
        }

        Components.PlainControlsLabel {
            text: i18n("Adds questions to Usage & Spend. No AI service is contacted while disabled.")
            leftPadding: LayoutMirroring.enabled || !enabledCheck.indicator
                ? 0 : enabledCheck.indicator.width + enabledCheck.spacing
            rightPadding: LayoutMirroring.enabled && enabledCheck.indicator
                ? enabledCheck.indicator.width + enabledCheck.spacing : 0
            font: Kirigami.Theme.smallFont
            opacity: 0.7
            Layout.fillWidth: true
            Layout.preferredWidth: Kirigami.Units.gridUnit * 24
            Layout.maximumWidth: Kirigami.Units.gridUnit * 24
            wrapMode: Text.WordWrap
        }

        Kirigami.Separator {
            Kirigami.FormData.label: i18n("Model")
            Kirigami.FormData.isSection: true
        }

        ColumnLayout {
            id: providerRadioColumn
            Kirigami.FormData.label: i18n("AI provider:")
            Kirigami.FormData.buddyFor: ollamaRadio
            enabled: enabledCheck.checked
            spacing: 0

            function bindProviderRadios() {
                ollamaRadio.checked = Qt.binding(function() { return page.provider === "ollama" })
                openRouterRadio.checked = Qt.binding(function() { return page.provider === "openrouter" })
                openAiRadio.checked = Qt.binding(function() { return page.provider === "openai" })
            }

            Controls.RadioButton {
                id: ollamaRadio
                objectName: "aiInsightsOllamaRadio"
                text: i18n("Ollama (local)")
                checked: page.provider === "ollama"
                onToggled: {
                    if (checked) page.selectProvider("ollama")
                    providerRadioColumn.bindProviderRadios()
                }
            }

            Controls.RadioButton {
                id: openRouterRadio
                objectName: "aiInsightsOpenRouterRadio"
                text: "OpenRouter"
                checked: page.provider === "openrouter"
                onToggled: {
                    if (checked) page.selectProvider("openrouter")
                    providerRadioColumn.bindProviderRadios()
                }
            }

            Controls.RadioButton {
                id: openAiRadio
                objectName: "aiInsightsOpenAIRadio"
                text: "OpenAI"
                checked: page.provider === "openai"
                onToggled: {
                    if (checked) page.selectProvider("openai")
                    providerRadioColumn.bindProviderRadios()
                }
            }
        }

        Controls.TextField {
            id: endpointField
            objectName: "aiInsightsEndpointField"
            Kirigami.FormData.label: i18n("Ollama address:")
            Accessible.name: endpointField.Kirigami.FormData.label
            visible: !page.cloudProvider
            enabled: enabledCheck.checked
            placeholderText: "http://localhost:11434"
            Layout.preferredWidth: Kirigami.Units.gridUnit * 16
        }

        // Capped like the model row: a wider row would re-center the whole
        // form each time the provider changes.
        GridLayout {
            columns: page.width < Kirigami.Units.gridUnit * 28 ? 1 : 2
            objectName: "aiInsightsKeyRow"
            Kirigami.FormData.label: i18n("API key:")
            visible: page.cloudProvider
            enabled: enabledCheck.checked && !page.busy
            rowSpacing: Kirigami.Units.smallSpacing
            columnSpacing: Kirigami.Units.smallSpacing
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 24

            Components.PlainControlsLabel {
                objectName: "aiInsightsKeyStatus"
                Layout.fillWidth: true
                Layout.minimumWidth: Kirigami.Units.gridUnit * 4
                wrapMode: Text.WordWrap
                text: page.keyStatus === "present" ? i18n("Stored in the system wallet")
                    : (page.keyStatus === "absent" ? i18n("Not set")
                    : (page.keyStatus === "unavailable" ? i18n("System wallet unavailable") : ""))
                opacity: 0.7
            }

            RowLayout {
                spacing: Kirigami.Units.smallSpacing
                Controls.Button {
                    text: page.keyStatus === "present" ? i18n("Replace…") : i18n("Set API key…")
                    icon.name: "document-encrypt"
                    onClicked: page.run("set-key")
                }

                Controls.Button {
                    visible: page.keyStatus === "present"
                    text: i18n("Remove")
                    icon.name: "edit-delete"
                    onClicked: page.run("clear-key")
                }
            }
        }

        Components.PlainControlsLabel {
            visible: page.cloudProvider
            text: i18n("API key changes take effect immediately.")
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 24
            font: Kirigami.Theme.smallFont
            opacity: 0.7
            wrapMode: Text.WordWrap
        }

        // The model field yields width first, so a narrow dialog wraps the
        // form instead of pushing the test button past the viewport.
        GridLayout {
            columns: page.width < Kirigami.Units.gridUnit * 28 ? 1 : 2
            Kirigami.FormData.label: i18n("Model:")
            enabled: enabledCheck.checked
            rowSpacing: Kirigami.Units.smallSpacing
            columnSpacing: Kirigami.Units.smallSpacing
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 24

            Controls.ComboBox {
                id: modelCombo
                objectName: "aiInsightsModelCombo"
                editable: true
                model: page.availableModels
                implicitWidth: Kirigami.Units.gridUnit * 6
                Layout.fillWidth: true
                Layout.preferredWidth: Kirigami.Units.gridUnit * 16
                // The control resets its text on its own while it initializes
                // and whenever its list changes. Only a focused edit is user
                // intent; anything else restores the setting instead of
                // adopting the reset, so opening the page cannot wipe it.
                onEditTextChanged: {
                    if (!modelCombo.activeFocus) {
                        if (editText !== page.cfg_aiInsightsModel) {
                            modelCombo.editText = page.cfg_aiInsightsModel
                        }
                        return
                    }
                    var value = editText.trim()
                    if (value !== page.cfg_aiInsightsModel) {
                        page.cfg_aiInsightsModel = value
                    }
                }
                // A mouse selection can land while the popup holds focus, so
                // commit it explicitly. This fires only for user interaction.
                onActivated: {
                    var value = currentText.trim()
                    if (value.length > 0) {
                        page.cfg_aiInsightsModel = value
                    }
                }
                Accessible.name: i18n("Model")
                Components.PlainControlsLabel {
                    anchors.fill: parent
                    leftPadding: modelCombo.leftPadding
                    rightPadding: modelCombo.rightPadding
                    verticalAlignment: Text.AlignVCenter
                    visible: modelCombo.editText.length === 0
                    text: i18n("Type a model name")
                    color: Kirigami.Theme.disabledTextColor
                    elide: Text.ElideRight
                    Accessible.ignored: true
                }
                Accessible.description: i18n("Type a model name, or test the connection to list available models.")

                // OpenRouter lists hundreds of models; without a cap the list
                // covers the whole settings window. It scrolls past the cap,
                // and typing still completes a model name.
                Binding {
                    target: modelCombo.popup
                    when: modelCombo.popup !== null
                    property: "height"
                    value: Math.min(modelCombo.popup.implicitHeight, Kirigami.Units.gridUnit * 16)
                }
            }

            Controls.Button {
                objectName: "aiInsightsTestButton"
                text: i18n("Test connection")
                icon.name: "network-connect"
                enabled: !page.busy
                onClicked: {
                    page.report("", false)
                    // The button is only enabled while idle, so a refused run
                    // means the command itself is invalid (for example an
                    // oversized Ollama endpoint), not a busy helper.
                    if (!page.run("models")) {
                        page.report(messages.errorText("invalid_input", page.provider), true)
                    }
                }
            }
        }

        Components.PlainControlsLabel {
            visible: page.busy && page.activeAction !== "key-status"
            text: page.activeAction === "set-key" ? i18n("Waiting for the API key dialog…") : i18n("Checking…")
            opacity: 0.7
            Layout.fillWidth: true
        }

        Components.PlainControlsLabel {
            objectName: "aiInsightsActionText"
            visible: page.actionText.length > 0 && !page.busy
            text: page.actionText
            color: page.actionFailed ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.textColor
            Layout.fillWidth: true
            Layout.preferredWidth: Kirigami.Units.gridUnit * 24
            Layout.maximumWidth: Kirigami.Units.gridUnit * 24
            wrapMode: Text.WordWrap
        }

        Controls.CheckBox {
            id: zdrCheck
            objectName: "aiInsightsZdrCheck"
            visible: page.provider === "openrouter"
            enabled: enabledCheck.checked
            implicitWidth: 0
            Layout.fillWidth: true
            text: i18n("Use only Zero Data Retention endpoints")
        }

        Components.PlainControlsLabel {
            visible: page.cloudProvider
            Layout.fillWidth: true
            Layout.preferredWidth: Kirigami.Units.gridUnit * 24
            Layout.maximumWidth: Kirigami.Units.gridUnit * 24
            font: Kirigami.Theme.smallFont
            opacity: 0.7
            wrapMode: Text.WordWrap
            text: {
                return page.provider === "openai"
                    ? i18n("Requests are billed to your OpenAI API account. A ChatGPT subscription does not include API credits.")
                    : i18n("Uses OpenRouter credits at the selected model's price. Excludes providers that may collect data.")
            }
        }

        Components.PlainControlsLabel {
            visible: page.cloudProvider
            text: i18n("Sends aggregated usage only, without account names, emails, projects, paths, or prompts.")
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 24
            font: Kirigami.Theme.smallFont
            opacity: 0.7
            wrapMode: Text.WordWrap
        }

        Components.DisclosureButton {
            id: dataDisclosure
            alignWithForm: true
            plainText: i18n("What is sent")
            visible: page.cloudProvider
            expanded: false
            onClicked: expanded = !expanded
        }

        Components.PlainControlsLabel {
            visible: !page.cloudProvider || dataDisclosure.expanded
            text: {
                if (page.provider === "ollama") {
                    return page.localEndpoint
                        ? i18n("Generation uses the Ollama service on this computer. Usage statistics stay on this device.")
                        : i18n("Aggregated usage statistics are sent to the Ollama service at this address. Remote addresses must use https://.")
                }
                var sent = i18n("Sends quotas, reset times, pace forecasts, and weekly spend and tokens per provider to %1.", page.providerName)
                return sent
            }
            font: Kirigami.Theme.smallFont
            opacity: 0.7
            Layout.fillWidth: true
            Layout.preferredWidth: Kirigami.Units.gridUnit * 24
            Layout.maximumWidth: Kirigami.Units.gridUnit * 24
            wrapMode: Text.WordWrap
        }

        Kirigami.Separator {
            Kirigami.FormData.label: i18n("Generation")
            Kirigami.FormData.isSection: true
        }

        Controls.ComboBox {
            id: intervalCombo
            objectName: "aiInsightsIntervalCombo"
            Kirigami.FormData.label: i18n("Frequency:")
            Accessible.name: intervalCombo.Kirigami.FormData.label + " " + intervalCombo.displayText
            enabled: enabledCheck.checked
            textRole: "text"
            valueRole: "value"
            model: [
                { text: i18n("Only on request"), value: 0 },
                { text: i18n("Every 6 hours"), value: 6 },
                { text: i18n("Every 12 hours"), value: 12 },
                { text: i18n("Daily"), value: 24 }
            ]
            implicitContentWidthPolicy: Controls.ComboBox.WidestText
            Layout.preferredWidth: Math.max(implicitWidth, Kirigami.Units.gridUnit * 12)
            Layout.maximumWidth: page.availableWidth
            Component.onCompleted: currentIndex = Math.max(0, indexOfValue(AiInsights.intervalHours(page.cfg_aiInsightsIntervalHours)))
            onActivated: page.cfg_aiInsightsIntervalHours = currentValue
            Connections {
                target: page
                function onCfg_aiInsightsIntervalHoursChanged() {
                    intervalCombo.currentIndex = Math.max(0, intervalCombo.indexOfValue(
                        AiInsights.intervalHours(page.cfg_aiInsightsIntervalHours)))
                }
            }
        }

        Components.PlainControlsLabel {
            text: i18n("Select %1 under %2 in %3 or the fixed-provider view. Automatic generation runs at most once per interval. Usage refreshes do not trigger it.",
                i18n("Generate analysis"), i18n("AI Insights"), i18n("Usage & Spend"))
            font: Kirigami.Theme.smallFont
            opacity: 0.7
            Layout.fillWidth: true
            Layout.preferredWidth: Kirigami.Units.gridUnit * 24
            Layout.maximumWidth: Kirigami.Units.gridUnit * 24
            wrapMode: Text.WordWrap
        }

        RowLayout {
            Kirigami.FormData.label: i18n("Saved insight:")
            spacing: Kirigami.Units.smallSpacing
            Components.PlainControlsLabel {
                text: i18n("None saved")
                visible: !page.cacheStored || page.cacheCleared
            }
            Controls.Button {
                objectName: "aiInsightsClearButton"
                text: i18n("Clear")
                Accessible.name: i18n("Clear saved insight")
                icon.name: "edit-clear-history"
                enabled: page.cacheStored && !page.cacheCleared
                onClicked: {
                    page.runtimeConfig.aiInsightsCache = ""
                    page.cacheCleared = true
                }
            }
        }
    }
}
