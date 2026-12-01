import QtQuick
import QtCore as Core
import org.kde.plasma.plasma5support as Plasma5Support
import "../AiInsights.js" as AiInsights
import "../AiInsightsSnapshot.js" as AiInsightsSnapshot
import "../AiInsightsProtocol.js" as AiInsightsProtocol
import "../CommandLedger.js" as CommandLedger

// Owns the optional AI Insights generation process: one request at a time,
// a per-request nonce and deadline, stale-reply retirement, and interval
// scheduling. It never runs anything while disabled, and it never reads or
// writes configuration: main.qml persists the signals it emits.
Item {
    id: controller

    property bool insightsEnabled: false
    property string provider: "ollama"
    property string model: ""
    property string endpoint: ""
    property bool zdr: true
    property string language: "en"
    property int intervalHours: 0
    property string snapshotText: ""
    property string snapshotId: ""
    property string cacheText: ""
    property string lastAttempt: ""
    // A provider's persisted Retry-After deadline; see AiInsights.rateLimitText.
    property string rateLimit: ""
    property url scriptUrl: Qt.resolvedUrl("../../../scripts/ai-insights.py")

    readonly property var requestContext: AiInsights.context({provider: provider, model: model,
        language: language, endpoint: endpoint, zdr: zdr})
    readonly property string contextKey: AiInsights.contextKey(requestContext)
    readonly property bool configured: requestContext.configured
    readonly property bool busy: lifecycle.activeSource.length > 0
    readonly property string errorReason: lifecycle.errorReason
    readonly property double retryAtMs: lifecycle.retryAtMs

    signal attemptStarted(string timestamp)
    signal generated(string cacheText)
    signal rateLimitStored(string text)

    // Manual generation is explicit and still one request at a time. It waits
    // only for a provider's Retry-After: a fixed key or a started Ollama must
    // not stay blocked for the automatic retry delay.
    function generate(question) {
        return lifecycle.start(true, question)
    }

    onInsightsEnabledChanged: {
        if (!insightsEnabled) {
            lifecycle.retire()
            lifecycle.clearFailure()
        } else {
            Qt.callLater(lifecycle.checkIfDue)
        }
    }
    // A late reply must never land on a different language, provider, model,
    // or endpoint, so a context change retires the request in flight.
    onContextKeyChanged: {
        lifecycle.retire()
        lifecycle.clearFailure()
        Qt.callLater(lifecycle.checkIfDue)
    }
    onSnapshotIdChanged: Qt.callLater(lifecycle.checkIfDue)
    onIntervalHoursChanged: Qt.callLater(lifecycle.checkIfDue)
    Component.onCompleted: Qt.callLater(lifecycle.checkIfDue)
    Component.onDestruction: lifecycle.retire()

    Item {
        id: lifecycle
        objectName: "aiInsightsLifecycle"

        property string activeSource: ""
        property string activeContextKey: ""
        property string activeSnapshotId: ""
        property string activeQuestion: "summary"
        property string activePhase: ""
        property string activeRequest: ""
        property string capturedInput: ""
        property var activeOptions: null
        property int serial: 0
        property string errorReason: ""
        property double retryAtMs: 0
        property double rateLimitedUntilMs: 0

        function clearFailure() {
            errorReason = ""
            retryAtMs = 0
            rateLimitedUntilMs = 0
        }

        // The in-memory deadline, or the persisted one when this plasmashell
        // has not seen the rate limit itself.
        function rateLimitedUntil(nowMs) {
            return Math.max(
                AiInsights.activeDeadlineMs(rateLimitedUntilMs, nowMs, AiInsights.maximumRetryAfterSeconds * 1000),
                AiInsights.rateLimitUntilMs(controller.rateLimit, controller.contextKey, nowMs))
        }

        function activeRetryUntil(nowMs) {
            var maxDelayMs = rateLimitedUntilMs > 0
                ? AiInsights.maximumRetryAfterSeconds * 1000
                : AiInsights.retryDelayMs("failure", 0, controller.intervalHours)
            return Math.max(
                AiInsights.activeDeadlineMs(retryAtMs, nowMs, maxDelayMs),
                rateLimitedUntil(nowMs))
        }

        function retire() {
            var source = activeSource
            var request = activeRequest
            activeSource = ""
            activeRequest = ""
            activePhase = ""
            capturedInput = ""
            activeOptions = null
            deadline.stop()
            if (source.length > 0) {
                processSource.disconnectSource(source)
            }
            discardInput(request)
        }

        function discardInput(request) {
            if (!AiInsightsProtocol.validInputRequest(request)) return
            serial += 1
            var command = AiInsightsProtocol.command(controller.scriptUrl, "discard", {request: request})
            processSource.connectSource(CommandLedger.withRunNonce(command, serial, Date.now() + "-" + Math.random()))
        }

        function checkIfDue() {
            var nowMs = Date.now()
            var cache = AiInsights.parseCache(controller.cacheText)
            var due = AiInsights.automaticDue({
                enabled: controller.insightsEnabled,
                configured: controller.configured,
                intervalHours: controller.intervalHours,
                busy: controller.busy,
                sufficient: controller.snapshotText.length > 0,
                nowMs: nowMs,
                retryAtMs: activeRetryUntil(nowMs),
                lastAttemptMs: Date.parse(controller.lastAttempt),
                lastSuccessMs: cache ? cache.generatedAtMs : NaN,
                cacheMatchesContext: cache !== null && cache.contextKey === controller.contextKey,
                snapshotId: controller.snapshotId,
                cachedSnapshotId: cache ? cache.snapshotId : ""
            })
            if (due) {
                start(false)
            }
        }

        function start(manual, question) {
            if (!controller.insightsEnabled || controller.busy || !controller.configured
                    || controller.snapshotText.length === 0) {
                return false
            }
            var nowMs = Date.now()
            var limitedUntilMs = rateLimitedUntil(nowMs)
            if (nowMs < limitedUntilMs) {
                // Explain an explicit request the provider would still refuse.
                if (manual) {
                    errorReason = "rate_limited"
                    rateLimitedUntilMs = limitedUntilMs
                    retryAtMs = Math.max(retryAtMs, limitedUntilMs)
                }
                return false
            }
            if (!manual && nowMs < activeRetryUntil(nowMs)) {
                return false
            }
            var options = {
                provider: controller.requestContext.provider,
                model: controller.requestContext.model,
                endpoint: controller.requestContext.endpoint,
                zdr: controller.requestContext.zdr,
                language: controller.requestContext.language,
                request: "00000000000000000000000000000000"
            }
            var command = AiInsightsProtocol.command(controller.scriptUrl, "generate", options)
            var selection = AiInsightsSnapshot.forQuestion(controller.snapshotText, AiInsights.question(question))
            var input = AiInsightsProtocol.encodedSnapshot(selection.text)
            if (command.length === 0 || input.length === 0) {
                // An unbuildable command (for example an oversized Ollama
                // endpoint) is invalid input, not a silent skip: the assistant
                // shows it, and automatic generation waits out the interval.
                fail("invalid_input", 0)
                return false
            }
            errorReason = ""
            serial += 1
            activeContextKey = controller.contextKey
            activeSnapshotId = controller.snapshotId
            activeQuestion = AiInsights.question(question)
            capturedInput = input
            activeOptions = options
            activePhase = "prepare"
            activeSource = CommandLedger.withRunNonce(AiInsightsProtocol.command(controller.scriptUrl, "prepare", {}),
                serial, Date.now() + "-" + Math.random())
            // Persisted before the request, so a restart cannot repeat it at once.
            controller.attemptStarted(new Date().toISOString())
            deadline.restart()
            processSource.connectSource(activeSource)
            return true
        }

        function fail(reason, retryAfterSeconds) {
            errorReason = reason
            retryAtMs = Date.now() + AiInsights.retryDelayMs(reason, retryAfterSeconds, controller.intervalHours)
            rateLimitedUntilMs = reason === "rate_limited" ? retryAtMs : 0
            if (rateLimitedUntilMs > 0) {
                controller.rateLimitStored(AiInsights.rateLimitText(rateLimitedUntilMs, controller.contextKey))
            }
        }

        function accept(sourceName, data) {
            processSource.disconnectSource(sourceName)
            if (sourceName !== activeSource) {
                const abandonedResult = AiInsightsProtocol.processResult(data)
                const abandoned = AiInsightsProtocol.preparedInput(data ? data["stdout"] : "",
                    abandonedResult.exitCode, abandonedResult.exitStatus)
                if (abandoned) discardInput(abandoned.request)
                return
            }
            if (activePhase === "prepare") {
                acceptPreparedInput(data)
                return
            }
            var context = activeContextKey
            var snapshot = activeSnapshotId
            var question = activeQuestion
            retire()
            if (context !== controller.contextKey || !controller.insightsEnabled) {
                return
            }
            var processResult = AiInsightsProtocol.processResult(data)
            var reply = AiInsightsProtocol.generationReply(data ? data["stdout"] : "",
                processResult.exitCode, processResult.exitStatus)
            if (reply.outcome !== "ok") {
                fail(reply.reason, reply.retryAfterSeconds)
                return
            }
            clearFailure()
            if (controller.rateLimit.length > 0) {
                controller.rateLimitStored("")
            }
            controller.generated(AiInsights.cacheText({
                summary: reply.summary,
                question: question,
                highlights: reply.highlights,
                generatedAtMs: Date.now(),
                contextKey: context,
                provider: controller.requestContext.provider,
                model: controller.requestContext.model,
                language: controller.requestContext.language,
                snapshotId: snapshot
            }))
        }

        function acceptPreparedInput(data) {
            var prepared = AiInsightsProtocol.processResult(data)
            var input = AiInsightsProtocol.preparedInput(data ? data["stdout"] : "",
                prepared.exitCode, prepared.exitStatus)
            if (!input) {
                retire()
                fail("invalid_input", 0)
                return
            }
            activeRequest = input.request
            var settings = inputSettings.createObject(lifecycle, {location: input.location}) as Core.Settings
            if (!settings) {
                retire()
                fail("unavailable", 0)
                return
            }
            // Hexadecimal text is an unquoted INI scalar. No payload
            // property is declared, so destruction cannot write it again.
            settings.setValue("snapshot", capturedInput)
            settings.sync()
            settings.destroy()
            capturedInput = ""
            var options = Object.assign({}, activeOptions, {request: input.request})
            activePhase = "generate"
            serial += 1
            activeSource = CommandLedger.withRunNonce(AiInsightsProtocol.command(controller.scriptUrl, "generate", options),
                serial, Date.now() + "-" + Math.random())
            // Preparation must not consume the generation's 180-second shell bound.
            deadline.restart()
            processSource.connectSource(activeSource)
        }
    }

    Component {
        id: inputSettings
        Core.Settings {}
    }

    Plasma5Support.DataSource {
        id: processSource

        engine: "executable"
        interval: 0
        onNewData: function(sourceName, data) {
            lifecycle.accept(sourceName, data)
        }
    }

    Timer {
        id: deadline

        objectName: "aiInsightsDeadline"
        interval: 185000
        onTriggered: {
            lifecycle.retire()
            lifecycle.fail("timeout", 0)
        }
    }

    Timer {
        interval: 60000
        repeat: true
        running: controller.insightsEnabled && controller.intervalHours > 0
        onTriggered: lifecycle.checkIfDue()
    }
}
