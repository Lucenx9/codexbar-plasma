"""Execute provider source writes and lifecycle handlers without optional KDE modules."""
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts/lib"))
from qml_surfaces import Surface

QML = r'''import QtQuick
import QtTest
import "SOURCE_URL/config/ProviderCredentials.js" as ProviderCredentials
import "SOURCE_URL/config/ProviderCapabilities.js" as ProviderCapabilities
import "SOURCE_URL/config/ProviderSource.js" as ProviderSource
import "SOURCE_URL/config/ProviderSavedSources.js" as ProviderSavedSources
import "SOURCE_URL/config/ProviderOperations.js" as ProviderOperations
import "SOURCE_URL/config/ProviderConfigProtocol.js" as ProviderConfigProtocol
import "SOURCE_URL/CommandLedger.js" as CommandLedger
import "SOURCE_URL/Guards.js" as Guards
import "SOURCE_URL/config/ProviderDescriptor.js" as ProviderDescriptor
import "SOURCE_URL/ProviderIdentity.mjs" as ProviderIdentity
TestCase {
    name: "ProviderSourceWrites"
    Component {
        id: harness
        QtObject {
            id: page
            property string commandPath: "codexbar"
            property bool providerSourceSetupSupported: true
            property string credentialCliVersion: ""
            property url credentialScriptUrl: "file:///tmp/provider-auth.py"
            property bool fireworksSingleKeySetupSupported: false
            property bool sonioxApiKeySetupSupported: false
            property bool siliconflowTripoKeySetupSupported: false
            property bool abliterationChatboxKeySetupSupported: false
            property bool munitoApiKeySetupSupported: false
            property bool commandCodeFalApiKeySetupSupported: false
            property int configCommandTimeoutMs: 60000
            property int configSecretPromptTimeoutMs: 60000
            property real configSecretPromptDialogTimeoutSeconds: 30
            property real configSecretPromptDialogKillAfterSeconds: 1
            property real configSecretCommandTimeoutSeconds: 20
            property real configSecretCommandKillAfterSeconds: 1
            property int commandRunSerial: 0
            property var commands: ({})
            property var operationState: ProviderOperations.initialState()
            property bool loading: false
            property bool providerListFailed: false
            property bool providerDescriptorsUnavailable: false
            property var providers: [{provider: "codex", enabled: false}, {provider: "future", enabled: true}]
            property string selectedProviderID: "codex"
            property string errorText: ""
            property string statusText: ""
            property string cfg_source: "web"
            property var savedProviderSources: ({})
            property string providerSourceDraft: ""
            property var sourcesConfirmedAfterFailure: null
            readonly property bool providerSourcesLoading: CommandLedger.hasKind(commands, "sources")
            readonly property var selectedProviderSourceModes: ProviderSource.availableModes(
                providerByID(selectedProviderID) ? providerByID(selectedProviderID).authentication : null)
            readonly property string selectedProviderSavedSource: ProviderSavedSources.savedMode(savedProviderSources, selectedProviderID)
            property int revisions: 0
            property int writes: 0
            property int diagnosticsCleared: 0
            property QtObject providerSourceBox: QtObject { property int currentIndex: 1 }
            property QtObject configSource: QtObject {
                function connectSource(source) {}
                function disconnectSource(source) {}
            }
            property QtObject credentialCancelSource: QtObject {
                property var requests: []
                function connectSource(source) { requests = requests.concat([source]); }
            }
            function cancelCredentialRequest(descriptor) {
                if (descriptor.kind === "credential" && descriptor.action === "login")
                    credentialCancelSource.connectSource("--request " + descriptor.requestID);
            }
            SOURCE_FUNCTIONS
            function i18n(text, first, second) {
                return text.replace("%1", first).replace("%2", second);
            }
            function providerCliArgument(provider) { return provider; }
            function displayNameForProvider(provider) { return provider; }
            function providerTitle(provider) { return provider; }
            function providerKey(provider) { return ProviderIdentity.resolveProviderKey(provider); }
            function providerDiagnosticFor(provider) { return null; }
            function providerMapKey(provider) { return provider; }
            function updateProviderEnabled(provider, enabled) { writes++; }
            function bumpProviderConfigRevision() { revisions++; }
            function setProviderDiagnostic(provider, value) { diagnosticsCleared++; }
            function setProviderDiagnosticLoading(provider, value) {}
            function setProviderDiagnosticError(provider, value) {}
            function providerConfigRevisionValue() { return revisions; }
            function shellQuote(value) { return Guards.shellQuote(value); }
        }
    }
    function start(page, mode) {
        page.setProviderSource("codex", mode);
        compare(Object.keys(page.commands).length, 1);
        return Object.keys(page.commands)[0];
    }
    function test_savedSourceReadsDoNotOverwriteANewerSaveOrDraft() {
        var page = createTemporaryObject(harness, this);
        page.runProviderSourcesCommand();
        var old = Object.keys(page.commands)[0];
        verify(old.indexOf("config dump --format json --json-only") >= 0);
        verify(old.indexOf("--show-secrets") < 0);
        page.providerSourceDraft = "cli";
        page.handleData(old, '{"providers":[{"id":"codex","source":"api"}]}', "", 0);
        compare(page.providerSourceBox.currentIndex, 2);
        compare(page.selectedProviderSavedSource, "api");
        page.setProviderSource("codex", "cli");
        page.runProviderSourcesCommand();
        old = CommandLedger.sourcesOfKind(page.commands, "sources")[0];
        var write = CommandLedger.sourcesOfKind(page.commands, "setSource")[0];
        page.handleData(write, sourceResult("cli"), "", 0);
        compare(page.selectedProviderSavedSource, "cli");
        compare(page.providerSourceBox.currentIndex, 2);
        page.handleData(old, '{"providers":[{"id":"codex","source":"api"}]}', "", 0);
        compare(page.selectedProviderSavedSource, "cli");
        var read = CommandLedger.sourcesOfKind(page.commands, "sources")[0];
        verify(read !== undefined);
        page.handleData(read, '{"providers":[{"id":"codex","source":"cli"}]}', "", 0);
        compare(page.selectedProviderSavedSource, "cli");
        compare(page.providerSourceDraft, "");
    }
    function test_reloadRetainsConfirmationAndBlocksWritesUntilSourceReadCompletes() {
        var page = createTemporaryObject(harness, this);
        page.savedProviderSources = {"provider:codex": "api"};
        page.syncProviderSourceSelection();
        page.reload();
        compare(page.selectedProviderSavedSource, "api");
        compare(page.providerSourceBox.currentIndex, 1);
        page.loading = false; // The list can finish before the source read.
        page.setProviderSource("codex", "cli");
        compare(CommandLedger.sourcesOfKind(page.commands, "setSource").length, 0);
        var read = CommandLedger.sourcesOfKind(page.commands, "sources")[0];
        page.handleData(read, "", "unavailable", 1);
        verify(page.sourceReadFailed(page.selectedProviderID));
        compare(page.selectedProviderSavedSource, "api");
        page.setProviderSource("codex", "cli");
        var writes = CommandLedger.sourcesOfKind(page.commands, "setSource");
        compare(writes.length, 1);
        page.handleData(writes[0], sourceResult("cli"), "", 0);
        compare(page.selectedProviderSavedSource, "cli");
        verify(!page.sourceReadFailed(page.selectedProviderID));
        page.selectedProviderID = "future";
        verify(page.sourceReadFailed(page.selectedProviderID));
        page.selectedProviderID = "codex";
        verify(!page.sourceReadFailed(page.selectedProviderID));
    }
    function test_sourceReadFailuresAndRetiredRepliesNeverInventAutomatic() {
        var page = createTemporaryObject(harness, this);
        for (var value of ["broken", "{}", "", '{"providers":null}']) {
            page.runProviderSourcesCommand();
            var read = Object.keys(page.commands)[0];
            page.handleData(read, value, "", 0);
            verify(page.sourceReadFailed(page.selectedProviderID));
            compare(page.selectedProviderSavedSource, "");
            compare(page.providerSourceBox.currentIndex, -1);
        }
        page.runProviderSourcesCommand();
        var expired = Object.keys(page.commands)[0];
        page.expireConfigCommands(Date.now() + 61000);
        verify(page.sourceReadFailed(page.selectedProviderID));
        page.handleData(expired, '{"providers":[{"id":"codex","source":"api"}]}', "", 0);
        compare(page.selectedProviderSavedSource, "");
        page.runProviderSourcesCommand();
        var retired = Object.keys(page.commands)[0];
        page.runProviderSourcesCommand();
        page.handleData(retired, '{"providers":[{"id":"codex","source":"api"}]}', "", 0);
        compare(page.selectedProviderSavedSource, "");
        var current = Object.keys(page.commands)[0];
        page.handleData(current, '{"providers":[{"id":"codex"}]}', "", 0);
        compare(page.selectedProviderSavedSource, "auto");
        compare(page.providerSourceBox.currentIndex, 0);
    }
    function test_successAndClearingPreserveGlobalOverride() {
        for (var mode of ["api", "auto"]) {
            var page = createTemporaryObject(harness, this);
            var source = start(page, mode);
            verify(page.isPending("codex"));
            compare(page.visualEnabled("codex", true), false);
            page.setProviderSource("codex", "web");
            compare(Object.keys(page.commands).length, 1);
            page.handleData(source, JSON.stringify({provider: "codex", enabled: false, source: mode}), "noise", 0);
            compare(page.revisions, 1);
            compare(page.writes, 1);
            compare(page.diagnosticsCleared, 1);
            compare(page.cfg_source, "web");
            compare(page.providerSourceBox.currentIndex, ProviderSource.modes.indexOf(mode));
            verify(!page.isPending("codex"));
            page.handleData(source, JSON.stringify({provider: "codex", enabled: true, source: "web"}), "", 0);
            compare(page.revisions, 1);
        }
    }
    function test_failuresAndCancellationDoNotCommit_data() {
        return [
            {tag: "unsupported", stdout: JSON.stringify([{error: {message: "Unsupported source"}}]), code: 1},
            {tag: "malformed", stdout: "broken", code: 0},
            {tag: "empty", stdout: "", code: 0},
            {tag: "wrongProvider", stdout: JSON.stringify({provider: "future", enabled: false, source: "api"}), code: 0},
            {tag: "wrongMode", stdout: JSON.stringify({provider: "codex", enabled: false, source: "auto"}), code: 0},
            {tag: "cancelled", stdout: JSON.stringify({cancelled: true}), code: 0},
            {tag: "timeoutExit", stdout: "", code: 124}
        ];
    }
    function test_failuresAndCancellationDoNotCommit(data) {
        var page = createTemporaryObject(harness, this);
        var source = start(page, "api");
        page.handleData(source, data.stdout, "", data.code);
        verify(!page.isPending("codex"));
        compare(page.revisions, 0);
        compare(page.writes, 0);
        compare(page.statusText, "");
        compare(page.providerSourceBox.currentIndex, 1);
        compare(page.cfg_source, "web");
        compare(page.errorText.length > 0, data.tag !== "cancelled");
    }
    function test_munitoVersionGateAndReset() {
        var page = createTemporaryObject(harness, this);
        for (var version of ["CodexBar 0.76.0", "CodexBar 0.77.0-rc1", "unknown"]) {
            page.handleCliVersionResult(version, 0);
            verify(!page.munitoApiKeySetupSupported);
        }
        page.handleCliVersionResult("CodexBar 0.77.0", 0);
        verify(page.munitoApiKeySetupSupported);
        page.reload();
        verify(page.munitoApiKeySetupSupported);
        page.handleConfigCommandTimeout({kind: "version"});
        verify(!page.munitoApiKeySetupSupported);
        page.handleCliVersionResult("CodexBar 0.77.0", 1);
        verify(!page.munitoApiKeySetupSupported);
        page.handleCliVersionResult("CodexBar 1.0.0", 0);
        verify(page.munitoApiKeySetupSupported);
    }
    function test_reloadRetainsCapabilitiesUntilVersionResult() {
        var page = createTemporaryObject(harness, this);
        page.handleCliVersionResult("CodexBar 0.76.0", 0);
        page.reload();
        verify(page.fireworksSingleKeySetupSupported);
        verify(page.commandCodeFalApiKeySetupSupported);
        verify(page.providerSourceSetupSupported);
        page.handleCliVersionResult("CodexBar 0.72.0", 0);
        verify(page.fireworksSingleKeySetupSupported);
        verify(!page.commandCodeFalApiKeySetupSupported);
        verify(!page.providerSourceSetupSupported);
        page.handleCliVersionResult("unknown", 1);
        verify(!page.fireworksSingleKeySetupSupported);
    }
    function test_newKeyVersionGatesAndMetadata() {
        var page = createTemporaryObject(harness, this);
        function expectSetup(soniox, others) {
            compare(page.supportsApiKeySetup("soniox"), soniox);
            compare(page.supportsApiKeySetup("SONIOX"), soniox);
            compare(page.supportsApiKeySetup("abliteration"), others);
            compare(page.supportsApiKeySetup("chatbox"), others);
            compare(page.providerCliCommandText({provider: "chatbox"}).indexOf("--stdin") >= 0, others);
        }
        expectSetup(false, false);
        for (var banner of ["CodexBar 0.79.0", "CodexBar 0.80.0-rc1", "unknown"]) {
            page.handleCliVersionResult(banner, 0);
            expectSetup(false, false);
        }
        page.handleCliVersionResult("CodexBar 0.80.0", 0);
        expectSetup(true, false);
        for (var banner of ["CodexBar 0.81.0", "CodexBar 0.83.0", "CodexBar 1.0.0"]) {
            page.handleCliVersionResult(banner, 0);
            expectSetup(true, true);
        }
        verify(page.providerCliCommandText({provider: "chatbox"}).indexOf("$CHATBOX_LICENSE_KEY") >= 0);
        verify(page.providerCliCommandText({provider: "soniox"}).indexOf("$SONIOX_ORG_API_KEY") >= 0);
        for (var id of ["soniox", "abliteration", "chatbox"]) {
            page.providers = ProviderConfigProtocol.normalizeProviderList([
                {provider: id, authentication: {supportsConfigAPIKey: false}}]);
            verify(!page.supportsApiKeySetup(id));
            page.providers = ProviderConfigProtocol.normalizeProviderList([
                {provider: id, authentication: {supportsConfigAPIKey: true}}]);
            verify(page.supportsApiKeySetup(id));
            page.providers = ProviderConfigProtocol.normalizeProviderList([
                {provider: id, authentication: []}]);
            verify(!page.supportsApiKeySetup(id));
            page.providers = [];
        }
        page.handleCliVersionResult("CodexBar 0.83.0", 1);
        expectSetup(false, false);
        page.handleCliVersionResult("CodexBar 0.83.0", 0);
        page.handleConfigCommandTimeout({kind: "version"});
        expectSetup(false, false);
    }
    function test_apiKeyPromptKeepsCurrentEnablement() {
        var page = createTemporaryObject(harness, this);
        page.setApiKey("codex");
        verify(page.isPending("codex"));
        verify(!page.visualEnabled("codex", false));
        page.setApiKey("future");
        verify(page.isPending("future"));
        verify(page.visualEnabled("future", true));
    }
    function test_inventoryCapabilitiesGateSourceAndKeyCommands() {
        var page = createTemporaryObject(harness, this);
        page.providers = ProviderConfigProtocol.normalizeProviderList([
            {provider: "openrouter", authentication: {sourceModes: ["api", "auto"], supportsConfigAPIKey: false}},
            {provider: "flora", authentication: {sourceModes: ["api", "auto"], supportsConfigAPIKey: true}},
            {provider: "future", authentication: {sourceModes: ["api"], supportsConfigAPIKey: true}}
        ]);
        verify(!page.supportsApiKeySetup("openrouter"));
        verify(!page.supportsApiKeySetup("flora"));
        verify(!page.supportsApiKeySetup("future"));
        page.setApiKey("openrouter");
        page.setProviderSource("openrouter", "web");
        compare(Object.keys(page.commands).length, 0);
        page.setProviderSource("openrouter", "api");
        compare(Object.keys(page.commands).length, 1);
        page.retireAllConfigCommands();
        page.providers = ProviderConfigProtocol.normalizeProviderList([
            {provider: "openrouter", authentication: {supportsConfigAPIKey: true}},
            {provider: "copilot"}
        ]);
        verify(page.supportsApiKeySetup("openrouter"));
        verify(page.supportsApiKeySetup("copilot"));
        page.setApiKey("openrouter");
        compare(Object.keys(page.commands).length, 1);
    }
    function test_inventoryHintsAreReadOnlyAndUseTheSelectedExecutable() {
        var page = createTemporaryObject(harness, this);
        page.commandPath = "/tmp/custom cli";
        page.providers = ProviderConfigProtocol.normalizeProviderList([{provider: "copilot", authentication: {
            sourceModes: ["api", "auto"], supportsConfigAPIKey: true,
            environmentVariables: ["COPILOT_API_TOKEN"],
            tokenAccounts: {title: "GitHub accounts", setupHint: "Use multiple accounts"},
            loginCommand: "codexbar config login --provider copilot"
        }}]);
        var rows = page.providerSettingsRows(page.providers[0]);
        var values = rows.map(function(row) { return row.value; });
        verify(values.indexOf("COPILOT_API_TOKEN") >= 0);
        verify(values.indexOf("GitHub accounts") >= 0);
        verify(values.indexOf("Use multiple accounts") >= 0);
        verify(values.indexOf("codexbar config login --provider copilot") >= 0);
        verify(page.providerCliCommandText(page.providers[0]).indexOf("'/tmp/custom cli' config login --provider copilot") >= 0);
        compare(Object.keys(page.commands).length, 0);
    }
    function test_linuxSetupShowsPrerequisitesWithoutEnablingActions() {
        var page = createTemporaryObject(harness, this);
        var route = {id: "deployment-api-key", platforms: ["linux"], method: "apiKey",
            hint: "Supply an endpoint and deployment.", requiredInputs: [
                {id: "endpoint", environmentVariables: ["AZURE_OPENAI_ENDPOINT"]},
                {id: "deployment", environmentVariables: ["AZURE_OPENAI_DEPLOYMENT_NAME"]}]};
        page.providers = ProviderConfigProtocol.normalizeProviderList([{provider: "azureopenai",
            setup: {status: "declared", routes: [route]}, authentication: {supportsConfigAPIKey: false,
                environmentVariables: ["AZURE_OPENAI_API_KEY", "AZURE_OPENAI_ENDPOINT", "AZURE_OPENAI_DEPLOYMENT_NAME"]}}]);
        var rows = page.providerSettingsRows(page.providers[0]);
        var guidance = rows.filter(function(row) { return row.label === "Linux setup"; });
        compare(guidance.length, 1);
        compare(guidance[0].value, "Supply an endpoint and deployment.\nRequired input: endpoint (AZURE_OPENAI_ENDPOINT)\nRequired input: deployment (AZURE_OPENAI_DEPLOYMENT_NAME)");
        verify(rows.some(row => row.label === "Other environment variables" && row.value === "AZURE_OPENAI_API_KEY"));
        verify(!page.supportsApiKeySetup("azureopenai"));
        compare(Object.keys(page.commands).length, 0);
    }
    function test_alternativeRoutesAndTheirSharedInventory() {
        var page = createTemporaryObject(harness, this);
        var command = "codexbar config login --provider copilot";
        var routes = [
            {id: "device-login", platforms: ["linux"], method: "deviceCode",
                hint: "Sign in with a device code.", command: command, requiredInputs: []},
            {id: "github-token", platforms: ["linux"], method: "token",
                hint: "Supply a GitHub token.", requiredInputs: [{id: "github-token", environmentVariables: ["COPILOT_API_TOKEN"]}]}
        ];
        var item = ProviderConfigProtocol.normalizeProviderList([{provider: "copilot",
            setup: {status: "declared", routes: routes}, authentication: {
                environmentVariables: ["COPILOT_API_TOKEN"], loginCommand: command}}])[0];
        var rows = page.providerSettingsRows(item);
        verify(rows.some(row => row.label === "Setup option 1 of 2" && row.value.indexOf(command) >= 0));
        verify(rows.some(row => row.label === "Setup option 2 of 2" && row.value.indexOf("COPILOT_API_TOKEN") >= 0));
        verify(!rows.some(row => row.value === "COPILOT_API_TOKEN" || row.value === command));
    }
    function test_gateAndUnknownProvider() {
        var page = createTemporaryObject(harness, this);
        for (var version of ["CodexBar 0.72.0", "CodexBar 0.73.0-rc1", "unknown"]) {
            page.handleCliVersionResult(version, 0);
            page.setProviderSource("codex", "auto");
            compare(Object.keys(page.commands).length, 0);
        }
        page.handleCliVersionResult("CodexBar 0.74.0", 1);
        verify(!page.providerSourceSetupSupported);
        verify(!page.commandCodeFalApiKeySetupSupported);
        page.handleCliVersionResult("CodexBar 0.73.0", 0);
        verify(page.providerSourceSetupSupported);
        verify(!page.commandCodeFalApiKeySetupSupported);
        page.handleCliVersionResult("CodexBar 0.75.0-rc1", 0);
        verify(!page.commandCodeFalApiKeySetupSupported);
        page.handleCliVersionResult("CodexBar 0.75.0", 1);
        verify(!page.commandCodeFalApiKeySetupSupported);
        page.handleCliVersionResult("CodexBar 0.75.0", 0);
        verify(page.commandCodeFalApiKeySetupSupported);
        page.setProviderSource("missing", "auto");
        compare(Object.keys(page.commands).length, 0);
        page.setProviderSource("future", "api");
        compare(Object.keys(page.commands).length, 1);
    }
    function test_timeoutAndCommandRetirementIgnoreLateReplies() {
        var page = createTemporaryObject(harness, this);
        var source = start(page, "api");
        page.expireConfigCommands(Date.now() + 61000);
        verify(!page.isPending("codex"));
        verify(page.errorText.indexOf("timed out") >= 0);
        var newer = start(page, "auto");
        var result = JSON.stringify({provider: "codex", enabled: false, source: "api"});
        page.handleData(source, result, "", 0);
        verify(page.isPending("codex"));
        compare(page.revisions, 0);
        page.retireAllConfigCommands();
        page.commandPath = "other-cli";
        page.handleData(newer, result, "", 0);
        compare(page.revisions, 0);
        verify(!page.isPending("codex"));
    }
    function test_selectionChangeDoesNotResetAnotherProvidersChoice() {
        var page = createTemporaryObject(harness, this);
        var source = start(page, "api");
        page.selectedProviderID = "future";
        page.providerSourceBox.currentIndex = 4;
        page.handleData(source, JSON.stringify({provider: "codex", enabled: false, source: "api"}), "", 0);
        compare(page.revisions, 1);
        compare(page.providerSourceBox.currentIndex, 4);
    }
    function test_writeRetiresOldSourceDiagnostics() {
        var page = createTemporaryObject(harness, this);
        page.commands = {"old-diagnostic": {kind: "diagnose", provider: "codex",
            commandPathSignature: "codexbar", deadlineMs: Date.now() + 60000}};
        start(page, "api");
        verify(page.commands["old-diagnostic"] === undefined);
        page.handleData("old-diagnostic", "{}", "", 0);
        verify(page.isPending("codex"));
        compare(page.revisions, 0);
    }
    function test_descriptorPendingBlocksOnlyItsProvidersSource() {
        var page = createTemporaryObject(harness, this);
        page.markFieldPending("codex", "key", true);
        page.markFieldPending("future", "action", true);
        page.setProviderSource("codex", "api");
        compare(Object.keys(page.commands).length, 0);
        verify(!page.isPending("codex"));
        page.markFieldPending("codex", "key", false);
        start(page, "api");
        verify(page.isPending("codex"));
    }
    function test_reloadAndSourceWritesCannotOverlap() {
        var page = createTemporaryObject(harness, this);
        page.reload();
        verify(page.loading);
        compare(Object.keys(page.commands).length, 3);
        // Version can complete before the retained provider list refresh.
        page.handleCliVersionResult("CodexBar 0.73.0", 0);
        verify(page.providerSourceSetupSupported);
        page.setProviderSource("codex", "web");
        compare(Object.keys(page.commands).length, 3);
        verify(!page.isPending("codex"));
        page.retireAllConfigCommands();
        var source = start(page, "web");
        page.reload();
        compare(Object.keys(page.commands).length, 1);
        verify(page.commands[source] !== undefined);
        verify(!page.loading);
        page.handleData(source, JSON.stringify([{error: {message: "Unsupported source"}}]), "", 1);
        compare(page.errorText, "codex: Unsupported source");
    }
    function sourceResult(mode) {
        return JSON.stringify({provider: "codex", enabled: false, source: mode});
    }
    function textField(provider) {
        return {id: "name", kind: "text", title: "Name",
            writeCommand: ["codexbar", "config", "set", "--provider", provider, "{value}"]};
    }
    function test_reloadRequestedDuringSourceWriteRunsAfterIt() {
        var page = createTemporaryObject(harness, this);
        var source = start(page, "api");
        // Another provider's descriptor write finished and asked for a roster refresh.
        page.reload(true);
        compare(Object.keys(page.commands).length, 1);
        page.handleData(source, sourceResult("api"), "", 0);
        compare(CommandLedger.sourcesOfKind(page.commands, "list").length, 1);
        compare(CommandLedger.sourcesOfKind(page.commands, "version").length, 1);
        verify(page.loading);
        compare(page.statusText, "codex setting saved");
        verify(!page.operationState.reloadDeferred);
    }
    function rosterResult() {
        return JSON.stringify([{provider: "codex", enabled: false}, {provider: "future", enabled: true}]);
    }
    function finishList(page) {
        var lists = CommandLedger.sourcesOfKind(page.commands, "list");
        compare(lists.length, 1);
        page.handleData(lists[0], rosterResult(), "", 0);
        verify(!page.loading);
    }
    function test_deferredReloadKeepsSourceWriteError() {
        var page = createTemporaryObject(harness, this);
        var source = start(page, "api");
        page.reload(true);
        page.handleData(source, JSON.stringify([{error: {message: "Unsupported source"}}]), "", 1);
        compare(page.errorText, "codex: Unsupported source");
        // A successful roster refresh must not clear the write's error.
        finishList(page);
        compare(page.errorText, "codex: Unsupported source");
        // The retained error belongs to that one refresh, not to later reloads.
        page.reload(true);
        compare(page.errorText, "");
        finishList(page);
        compare(page.errorText, "");
    }
    function test_deferredReloadRunsAfterSourceWriteTimeout() {
        var page = createTemporaryObject(harness, this);
        start(page, "api");
        page.reload(true);
        page.expireConfigCommands(Date.now() + 61000);
        verify(page.errorText.indexOf("timed out") >= 0);
        finishList(page);
        verify(page.errorText.indexOf("timed out") >= 0);
    }
    function test_deferredReloadWaitsForEverySourceWrite() {
        var page = createTemporaryObject(harness, this);
        var codex = start(page, "api");
        page.setProviderSource("future", "web");
        var future = Object.keys(page.commands).filter(function(name) { return name !== codex; })[0];
        page.reload(true);
        page.handleData(codex, sourceResult("api"), "", 0);
        compare(CommandLedger.sourcesOfKind(page.commands, "list").length, 0);
        page.handleData(future, JSON.stringify({provider: "future", enabled: true, source: "web"}), "", 0);
        compare(CommandLedger.sourcesOfKind(page.commands, "list").length, 1);
    }
    function test_sourceWriteWithoutDeferredReloadDoesNotReload() {
        var page = createTemporaryObject(harness, this);
        var source = start(page, "api");
        page.handleData(source, sourceResult("api"), "", 0);
        compare(Object.keys(page.commands).length, 0);
        verify(!page.loading);
    }
    function credentialPage() {
        var page = createTemporaryObject(harness, this);
        page.providers = [{provider: "copilot", enabled: false}, {provider: "claude", enabled: false},
            {provider: "future", enabled: true}, {provider: "helmcode", enabled: false},
            {provider: "claudeplatform", enabled: false}, {provider: "workbuddy", enabled: false}];
        page.credentialCliVersion = "CodexBar 0.83.0";
        return page;
    }
    function test_credentialActionsRejectOldCliRefusedProvidersAndBusyState() {
        var page = credentialPage();
        page.credentialCliVersion = "CodexBar 0.79.0";
        page.startDeviceLogin("copilot");
        page.clearCredentials("future");
        page.setCookie("claude");
        compare(Object.keys(page.commands).length, 0);
        page.credentialCliVersion = "CodexBar 0.83.0";
        page.startDeviceLogin("claude");
        page.setCookie("helmcode");
        page.clearCredentials("unknown");
        compare(Object.keys(page.commands).length, 0);
        page.loading = true;
        page.startDeviceLogin("copilot");
        compare(Object.keys(page.commands).length, 0);
        page.loading = false;
        page.startDeviceLogin("copilot");
        verify(page.deviceLoginActive());
        compare(Object.keys(page.commands).length, 1);
        page.startDeviceLogin("copilot");
        page.clearCredentials("copilot");
        page.setProviderSource("copilot", "auto");
        compare(Object.keys(page.commands).length, 1);
        page.cancelDeviceLogin();
        compare(page.credentialCancelSource.requests.length, 1);
        verify(!page.isPending("copilot"));
        compare(Object.keys(page.commands).length, 0);
    }
    function test_credentialCompletionInvalidatesDiagnosticsAndRefreshes() {
        for (var action of ["login", "set-cookie", "clear-credential", "import-session"]) {
            var page = credentialPage();
            page.credentialCliVersion = "CodexBar 0.84.0";
            var provider = action === "import-session" ? "claudeplatform" : action === "set-cookie" ? "claude" : "copilot";
            if (action === "set-cookie") page.setCookie(provider);
            else if (action === "login") page.startDeviceLogin(provider);
            else if (action === "import-session") page.importSession(provider);
            else page.clearCredentials(provider);
            var source = Object.keys(page.commands)[0];
            verify(source !== undefined);
            verify(page.isPending(provider));
            page.handleData(source, JSON.stringify({status:"ok", provider:provider, enabled:true}), "", 0);
            verify(!page.isPending(provider));
            compare(page.revisions, 1);
            compare(page.diagnosticsCleared, 1);
            compare(page.writes, action === "clear-credential" ? 0 : 1);
            verify(page.loading);
            page.retireAllConfigCommands();
        }
    }
    function test_credentialCancelTimeoutAndStaleRepliesCannotCommit() {
        var page = credentialPage();
        page.startDeviceLogin("copilot");
        var source = Object.keys(page.commands)[0];
        page.cancelDeviceLogin();
        page.startDeviceLogin("copilot");
        var newer = Object.keys(page.commands)[0];
        page.handleData(source, '{"status":"ok","provider":"copilot"}', "", 0);
        verify(page.isPending("copilot"));
        compare(page.revisions, 0);
        page.handleData(newer, '{"status":"conflict","provider":"copilot"}', "", 0);
        verify(page.errorText.indexOf("changed during sign-in") >= 0);
        verify(!page.isPending("copilot"));
        page.setCookie("claude");
        source = Object.keys(page.commands)[0];
        page.handleData(source, '{"cancelled":true}', "", 0);
        compare(page.revisions, 0);
        verify(!page.isPending("claude"));
        page.setCookie("claude");
        source = Object.keys(page.commands)[0];
        page.expireConfigCommands(Date.now() + 1000000);
        page.handleData(source, '{"status":"ok","provider":"claude","enabled":true}', "", 0);
        compare(page.revisions, 0);
        verify(!page.isPending("claude"));
        page.startDeviceLogin("copilot");
        source = Object.keys(page.commands)[0];
        page.retireAllConfigCommands();
        page.handleData(source, '{"status":"ok","provider":"copilot"}', "", 0);
        compare(page.revisions, 0);
        compare(page.credentialCancelSource.requests.length, 2);
    }
    function test_sessionImportGuardsFailureAndRetirement() {
        for (var action of ["import-session", "set-cookie"]) {
            var page = credentialPage();
            var provider = action === "import-session" ? "claudeplatform" : "workbuddy";
            function start() {
                if (action === "import-session") page.importSession(provider);
                else page.setCookie(provider);
            }
            start();
            compare(Object.keys(page.commands).length, 0);
            page.credentialCliVersion = "CodexBar 0.84.0";
            for (var status of ["failed", "conflict", "cancelled"]) {
                start();
                var source = Object.keys(page.commands)[0];
                verify(page.isPending(provider));
                start();
                page.clearCredentials(provider);
                compare(Object.keys(page.commands).length, 1);
                page.handleData(source, JSON.stringify({provider:provider, status:status}), "private", 0);
                verify(!page.isPending(provider));
                compare(page.revisions, 0);
                compare(page.writes, 0);
                verify(page.errorText.indexOf("private") < 0);
            }
            start();
            var retired = Object.keys(page.commands)[0];
            page.expireConfigCommands(Date.now() + 1000000);
            start();
            var current = Object.keys(page.commands)[0];
            verify(current !== retired);
            page.handleData(retired, JSON.stringify({provider:provider, status:"ok", enabled:true}), "", 0);
            verify(page.isPending(provider));
            compare(page.revisions, 0);
            page.retireAllConfigCommands();
            page.handleData(current, JSON.stringify({provider:provider, status:"ok", enabled:true}), "", 0);
            compare(page.revisions, 0);
            verify(!page.isPending(provider));
        }
    }
    function test_reloadDuringLoginKeepsLoginActive() {
        var page = credentialPage();
        page.startDeviceLogin("copilot");
        page.reload();
        verify(page.loading);
        verify(!page.operationState.reloadDeferred);
        verify(page.deviceLoginActive());
        verify(page.isPending("copilot"));
        compare(Object.keys(page.commands).length, 4);
        page.cancelDeviceLogin();
        compare(Object.keys(page.commands).length, 3);
        page.retireAllConfigCommands();
    }
    function test_reloadWaitsForCredentialPromptAndPreservesRefusal() {
        var page = credentialPage();
        page.setCookie("claude");
        var source = Object.keys(page.commands)[0];
        page.reload();
        compare(Object.keys(page.commands).length, 1);
        verify(page.operationState.reloadDeferred);
        page.handleData(source, '{"status":"failed","provider":"claude"}', "private raw stderr", 0);
        verify(page.loading);
        verify(page.errorText.indexOf("command failed") >= 0);
        verify(page.errorText.indexOf("private") < 0);
        compare(page.revisions, 0);
        page.retireAllConfigCommands();
    }
    function test_sourceWriteBlocksOnlyItsProvidersDescriptorWrites() {
        var page = createTemporaryObject(harness, this);
        start(page, "api");
        page.writeDescriptorField("codex", textField("codex"), "abc");
        page.promptDescriptorSecret("codex", {id: "apiKey", title: "API key", kind: "secret",
            writeCommand: ["codexbar", "config", "set-api-key", "--provider", "codex", "--stdin"]});
        page.runDescriptorAction("codex", {id: "login", command: ["codexbar", "config", "action", "login"]});
        compare(Object.keys(page.commands).length, 1);
        verify(!page.hasPendingFields("codex"));
        verify(!page.hasPendingFields("future"));
        page.writeDescriptorField("future", textField("future"), "abc");
        compare(Object.keys(page.commands).length, 2);
        verify(page.isFieldPending("future", "name"));
    }
}
'''

class ProviderSourceTests(unittest.TestCase):
    def test_source_writes_and_lifecycle(self):
        source = (ROOT / "contents/ui/configProviders.qml").read_text()
        surface = Surface("providers", ROOT)
        names = ("sourceReadFailed", "syncProviderSourceSelection", "runProviderSourcesCommand", "handleProviderSourcesResult", "hasCredentialWrite", "credentialWriteAllowed", "setCookie", "importSession", "clearCredentials",
                 "startDeviceLogin", "startCredentialCommand", "cancelDeviceLogin", "deviceLoginActive",
                 "handleCredentialResult", "setProviderSource", "handleSetSourceResult", "setApiKey", "apiKeyPrompt", "visualEnabled",
                 "retireProviderDiagnostic", "invalidateProviderDiagnostic",
                 "providerCommandFailureText", "applyProviderCapabilities", "handleCliVersionResult", "handleData",
                 "applySetSourceResult", "runReloadDeferredBySourceWrite",
                 "providerByID", "markPending", "isPending", "runCommand", "copyObject",
                 "hasOwnKey", "expireConfigCommands", "handleConfigCommandTimeout",
                 "retireAllConfigCommands", "reload", "disconnectCommandsByKind",
                 "runProviderListCommand", "runCliVersionCommand", "writeDescriptorField",
                 "promptDescriptorSecret", "runDescriptorAction", "isFieldPending",
                 "markFieldPending", "hasPendingFields",
                 "handleListResult", "shouldRetryProviderListWithoutDescriptors",
                 "firstSelectableProvider", "supportsApiKeySetup",
                 "providerSettingsRows", "setupRouteText", "appendSettingsRow", "providerCliCommandText")
        functions = []
        for name in names:
            signature = re.search(r"function " + name + r"\([^)]*\)", source).group(0)
            functions.append(signature + " {" + surface.function_body(name) + "}")
        qml = QML.replace("SOURCE_URL", (ROOT / "contents/ui").as_uri())
        qml = qml.replace("SOURCE_FUNCTIONS", "\n".join(functions))
        with tempfile.TemporaryDirectory(prefix="codexbar-source-test-") as temporary:
            fixture = Path(temporary) / "tst_provider_source.qml"
            fixture.write_text(qml)
            result = subprocess.run(
                [os.environ.get("QMLTESTRUNNER", "/usr/lib/qt6/bin/qmltestrunner"), "-input", str(fixture)],
                env={**os.environ, "QT_QPA_PLATFORM": "offscreen", "QT_QUICK_BACKEND": "software"},
                capture_output=True, text=True, timeout=30)
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

if __name__ == "__main__":
    unittest.main()
