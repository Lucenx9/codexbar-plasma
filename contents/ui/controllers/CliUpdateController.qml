import QtQuick
import "../CliUpdate.js" as CliUpdate
import "../CommandLedger.js" as CommandLedger
import "../UpdateLogic.js" as UpdateLogic
import "../Guards.js" as Guards

Item {
    id: controller

    property string commandPath: "codexbar"
    property bool automaticChecks: false
    property bool localOnly: false
    property bool skipPackageLookup: false
    property string lastCheck: ""
    property string completedCheck: ""
    property url scriptUrl: Qt.resolvedUrl("../../../scripts/check-cli-update.py")
    readonly property bool busy: activeSource.length > 0
    property var result: CliUpdate.response("")
    property bool checked: false
    property string activeSource: ""
    property int serial: 0
    property double retryAfter: 0
    readonly property int retryCooldownMs: 60 * 60 * 1000
    property bool initialized: false
    // Keep a changed command due until a check succeeds, even across cancellation.
    property bool forceNextCheck: false
    signal checkedRelease(string timestamp)
    signal updateAvailable(string version, string releaseUrl, bool managedSelected)

    // General hosts the managed CLI controls itself, so its guidance points to
    // that section instead of naming the page the reader is already on.
    property bool managedControlsOnPage: false
    readonly property string guidanceText: {
        if (result.manager === "managed" && !result.managedSelected)
            return i18n("Managed by this widget. Choose “Use managed CLI” in General to enable updates and rollback.")
        if (result.manager === "managed")
            return managedControlsOnPage
                ? i18n("Managed by this widget. Install updates or restore the previous version in Managed CLI below.")
                : i18n("Managed by this widget. Install updates or restore the previous version in General.")
        if (result.manager === "homebrew")
            return i18n("Use Homebrew to update this CLI.")
        if (result.manager !== "external")
            return i18n("%1 manages this CLI. Use your package manager to update it. The latest release may not be available there yet.", result.manager)
        return i18n("External installation. Update using your original installation method.")
    }
    readonly property string statusText: {
        if (busy) return i18n("Checking…")
        if (!checked) return i18n("Not checked")
        switch (result.status) {
        case "available": return i18n("Upstream CLI %1 is available. Installed: %2.", result.latest, result.version)
        case "current": return i18n("CLI %1 is current or newer than the latest stable release.", result.version)
        case "local": return result.version
        case "missing": return i18n("CodexBar CLI not found.")
        case "unknown": return i18n("Could not identify the installed CLI version.")
        case "uncomparable": return i18n("Latest stable CLI: %1. The installed version cannot be compared automatically.", result.latest)
        default: return localOnly ? i18n("Could not identify the installed CLI version.")
            : i18n("Could not check CLI releases. Try again later.")
        }
    }

    function retire() {
        var source = activeSource
        activeSource = ""
        deadline.stop()
        if (source.length > 0) processSource.disconnectSource(source)
    }
    function reset() {
        retire()
        checked = false
        completedCheck = ""
        result = CliUpdate.response("")
        retryAfter = 0
        forceNextCheck = initialized
        Qt.callLater(checkIfDue)
    }
    onCommandPathChanged: reset()
    onLocalOnlyChanged: reset()
    onAutomaticChecksChanged: {
        if (!automaticChecks) retire()
        else Qt.callLater(checkIfDue)
    }
    Component.onCompleted: {
        initialized = true
        Qt.callLater(checkIfDue)
    }
    Component.onDestruction: retire()

    function checkIfDue() {
        var now = Date.now()
        // A deadline beyond one cooldown was set before the clock moved back.
        if (automaticChecks && !localOnly && (now >= retryAfter || retryAfter - now > retryCooldownMs)
                && UpdateLogic.updateCheckDue(true, completedCheck || lastCheck, 24, now, forceNextCheck)) checkNow()
    }
    function checkNow() {
        if (busy) return
        var command = CliUpdate.command(scriptUrl, commandPath, localOnly, skipPackageLookup)
        if (!command) {
            checked = true
            result = CliUpdate.response(commandPath.trim().length === 0
                ? '{"status":"missing"}' : "")
            forceNextCheck = true
            retryAfter = Date.now() + retryCooldownMs
            return
        }
        serial += 1
        activeSource = CommandLedger.withRunNonce(command, serial, Date.now() + "-" + Math.random())
        deadline.restart()
        processSource.connectSource(activeSource)
    }
    function accept(sourceName, data) {
        if (sourceName !== activeSource) return
        retire()
        checked = true
        result = CliUpdate.response(data && Guards.exitCode(data["exit code"]) === 0 ? data["stdout"] : "")
        retryAfter = Date.now() + retryCooldownMs
        var successfulReleaseCheck = ["available", "current", "uncomparable"].indexOf(result.status) >= 0
        // A failed early/retargeted check must retry even if the prior daily check is recent.
        forceNextCheck = !successfulReleaseCheck
        if (successfulReleaseCheck) {
            completedCheck = new Date().toISOString()
            checkedRelease(completedCheck)
            if (result.status === "available") updateAvailable(result.latest, result.releaseUrl, result.managedSelected)
        }
    }
    ExecutableSource {
        id: processSource
        onNewData: function(sourceName, data) { controller.accept(sourceName, data) }
    }
    Timer {
        id: deadline
        objectName: "cliUpdateDeadline"
        interval: 50000
        onTriggered: {
            controller.retire()
            controller.checked = true
            controller.result = CliUpdate.response("")
            controller.forceNextCheck = true
            controller.retryAfter = Date.now() + controller.retryCooldownMs
        }
    }
    Timer {
        interval: 60000
        repeat: true
        running: controller.automaticChecks && !controller.localOnly
        onTriggered: controller.checkIfDue()
    }
}
