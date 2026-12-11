import QtQuick
import QtQuick.Controls as Controls
import QtTest
import "../contents/ui/SafeText.mjs" as SafeText

// General owns the global defaults action; Notifications owns the quota
// thresholds both of them share. Both pages read applied configuration, so
// every runtime-owned binding has to resolve without a plasmoid for these
// checks to observe the pending KCM state at all.
TestCase {
    id: testCase
    name: "SettingsPages"
    when: windowShown
    width: 620
    height: 760
    visible: true

    property bool mirroredPage: false
    property var openedPages: []

    LayoutMirroring.enabled: mirroredPage
    LayoutMirroring.childrenInherit: true

    function i18n(text, value, second) {
        var result = value === undefined ? text : String(text).replace("%1", value);
        return second === undefined ? result : result.replace("%2", second);
    }
    function i18np(singular, plural, count) {
        return String(count === 1 ? singular : plural).replace("%1", count);
    }

    function createPage(source, properties) {
        if (source.endsWith("configGeneral.qml"))
            properties = Object.assign({cfg_commandPath: "/nonexistent-codexbar-settings-test"}, properties || {});
        var component = Qt.createComponent(source);
        if (component.status === Component.Error
                && /module "org\.kde\.[^"]+" is not installed/.test(component.errorString())) {
            skip("Settings page checks need the optional KDE QML modules");
            return null;
        }
        compare(component.status, Component.Ready, component.errorString());
        failOnWarning(/.*/);
        var page = createTemporaryObject(component, testCase, Object.assign({
            width: testCase.width,
            height: testCase.height
        }, properties || {}));
        verify(page !== null);
        openedPages.push(page);
        var managed = findChild(page, "managedCliController");
        if (managed) {
            tryVerify(function() { return managed.activeAction === "status" && !managed.busy; });
        }
        var installedProbe = findChild(page, "installedCliProbe");
        if (installedProbe) {
            tryVerify(function() { return installedProbe.checked && !installedProbe.busy; });
        }
        return page;
    }

    function cleanup() {
        // Command changes schedule a fresh offline probe before the page is destroyed.
        wait(0);
        for (var page of openedPages) {
            var probe = findChild(page, "installedCliProbe");
            if (probe) tryVerify(function() { return probe.checked && !probe.busy; });
        }
        openedPages = [];
        mirroredPage = false;
    }

    function test_historyWindowSpinKeepsFollowingConfigAfterAUserEdit() {
        // Assigning to a SpinBox value severs its binding, which is exactly
        // what a user edit does. The valueModified handler re-installs it, so
        // a later config-driven write still reaches the control. Without the
        // re-install the settings page would keep showing the edited number
        // while the Usage & Spend tab moved the window somewhere else.
        var page = createPage("../contents/ui/configGeneral.qml", {
            cfg_costHistoryDays: 30
        });
        if (!page)
            return;
        var daysSpin = findChild(page, "costHistoryDaysSpin");
        verify(daysSpin !== null);
        compare(daysSpin.value, 30);

        daysSpin.value = 45;
        daysSpin.valueModified();
        compare(page.cfg_costHistoryDays, 45);

        page.cfg_costHistoryDays = 90;
        compare(daysSpin.value, 90);
    }

    function test_generalRtlLoadsWithoutWarnings() {
        mirroredPage = true;
        var page = createPage("../contents/ui/configGeneral.qml", {
            cfg_commandPath: " ",
            cfg_refreshInterval: 300,
            cfg_autoUpdateIntervalHours: 24
        });
        if (!page)
            return;
        wait(0);
    }

    function test_existingManagedCopyNeedsSuccessfulVerification_data() {
        return [{tag: "default", properties: {}, expectedUpdates: true},
                {tag: "saved opt-out", properties: {cfg_cliAutomaticUpdates: false}, expectedUpdates: false}];
    }

    function test_existingManagedCopyNeedsSuccessfulVerification(data) {
        var page = createPage("../contents/ui/configGeneral.qml",
            Object.assign({cfg_commandPath: "/usr/bin/codexbar"}, data.properties));
        if (!page) return;
        var managed = findChild(page, "managedCliController");
        managed.activeAction = "status";
        managed.activeSource = "synthetic";
        var path = "/home/test/.local/share/codexbar-plasma/cli/current/codexbar";
        managed.accept("synthetic", {"exit code": 0, stdout: JSON.stringify({
            status: "ready", version: "0.62.0", previous: "", path: path})});
        var button = findChild(page, "installManagedCliButton");
        compare(button.text, "Use managed CLI");
        managed.scriptUrl = "file:///nonexistent-helper.py";
        button.clicked();
        verify(managed.busy);
        compare(managed.activeAction, "install");
        compare(page.cfg_commandPath, "/usr/bin/codexbar");
        tryVerify(function() { return !managed.busy; });
        compare(page.cfg_commandPath, "/usr/bin/codexbar");
        managed.activeSource = "verified";
        managed.accept("verified", {"exit code": 0, stdout: JSON.stringify({
            status: "ready", version: "0.62.0", previous: "", path: path})});
        compare(page.cfg_commandPath, path);
        verify(!managed.busy);
        verify(managed.selected);
        compare(button.text, "Update now");
        compare(page.cfg_cliAutomaticUpdates, data.expectedUpdates);
    }

    function test_installWithWorkingExternalCliAsksForConfirmation() {
        var page = createPage("../contents/ui/configGeneral.qml", {cfg_commandPath: "/usr/bin/codexbar"});
        if (!page) return;
        findChild(page, "cliUpdatesDisclosure").clicked();
        var managed = findChild(page, "managedCliController");
        managed.activeAction = "status";
        managed.activeSource = "synthetic";
        managed.accept("synthetic", {"exit code": 0, stdout: JSON.stringify({status: "absent"})});
        var updater = findChild(page, "installedCliProbe");
        updater.activeSource = "manual";
        updater.accept("manual", {"exit code": 0, stdout: JSON.stringify({status: "local",
            version: "0.60.4", path: "/usr/bin/codexbar", manager: "external"})});
        var button = findChild(page, "installManagedCliButton");
        compare(button.text, "Install and select managed CLI");
        button.clicked();
        var confirmLabel = findChild(page, "managedInstallConfirmLabel");
        verify(confirmLabel.visible);
        verify(confirmLabel.text.indexOf("/usr/bin/codexbar") >= 0);
        verify(confirmLabel.text.indexOf("0.60.4") >= 0);
        verify(confirmLabel.text.includes("Apply") && confirmLabel.text.includes("OK"));
        verify(!managed.busy);
        var cancelButton = findChild(page, "cancelManagedInstallButton");
        cancelButton.clicked();
        verify(!confirmLabel.visible);
        verify(!managed.busy);
        button.clicked();
        verify(confirmLabel.visible);
        var confirmButton = findChild(page, "confirmManagedInstallButton");
        // A missing helper fails immediately, so no real download starts and
        // the failed probe retires before teardown.
        managed.scriptUrl = "file:///nonexistent-helper.py";
        confirmButton.clicked();
        verify(page.managedInstallConfirming === false);
        verify(managed.busy);
        verify(managed.activeAction === "install");
        tryVerify(function() { return !managed.busy; });
    }

    function test_installWithoutKnownExternalCliStartsImmediately() {
        var page = createPage("../contents/ui/configGeneral.qml", {});
        if (!page) return;
        var managed = findChild(page, "managedCliController");
        managed.activeAction = "status";
        managed.activeSource = "synthetic";
        managed.accept("synthetic", {"exit code": 0, stdout: JSON.stringify({status: "absent"})});
        var button = findChild(page, "installManagedCliButton");
        // A missing helper fails immediately, so no real download starts and
        // the failed probe retires before teardown.
        managed.scriptUrl = "file:///nonexistent-helper.py";
        button.clicked();
        verify(!findChild(page, "managedInstallConfirmLabel").visible);
        verify(managed.busy);
        verify(managed.activeAction === "install");
        tryVerify(function() { return !managed.busy; });
    }

    function test_diagnosticsCommandPathHasAccessibleName() {
        var page = createPage("../contents/ui/configDiagnostics.qml", {
            cfg_commandPath: "/opt/codexbar"
        });
        if (!page)
            return;
        var all = [];
        walkPageObjects(page, all);
        var fields = all.filter(function(item) {
            return item instanceof Controls.TextArea && item.text === "/opt/codexbar";
        });
        compare(fields.length, 1);
        compare(fields[0].Accessible.name, "Command path:");
        var overrideNames = {"Provider id (blank = all enabled)": "Provider:", "Provider default (blank)": "Source:"};
        var overrides = all.filter(function(item) {
            return item instanceof Controls.TextField && overrideNames[item.placeholderText] !== undefined;
        });
        compare(overrides.length, 2);
        overrides.forEach(function(item) { compare(item.Accessible.name, overrideNames[item.placeholderText]); });
        compare(findChild(page, "diagnosticOutputArea").Accessible.name, "Diagnostic output");
    }

    function test_supportReportCollectionAndCopy() {
        var page = createPage("../contents/ui/configDiagnostics.qml", {cfg_commandPath: "codexbar"});
        if (!page) return;
        page.supportScriptUrl = Qt.resolvedUrl("../scripts/smoke/fixture_support_report.py");
        page.diagnosticError = "Error Bearer private-secret /home/private/config user@example.com";
        page.diagnosticOutput = "RAW_OUTPUT_MUST_NOT_COPY";
        page.collectSupportReport();
        verify(page.supportBusy);
        verify(!findChild(page, "copySupportReportButton").enabled);
        tryVerify(function() { return !page.supportBusy; }, 5000);
        verify(page.supportFacts.valid);
        compare(page.moduleChecks["QtQuick"], true);
        compare(page.moduleChecks["org.kde.plasma.plasma5support"], true);
        verify(page.supportReport.indexOf("codex, claude") >= 0);
        verify(page.supportReport.indexOf("0.73.0") >= 0);
        for (var secret of ["private-secret", "/home/private", "user@example.com", "RAW_OUTPUT_MUST_NOT_COPY"])
            verify(page.supportReport.indexOf(secret) === -1, secret);
        findChild(page, "supportPreviewDisclosure").expanded = true;
        var preview = findChild(page, "supportReportScrollView");
        verify(preview.clip);
        tryVerify(function() { return preview.height <= preview.implicitHeight + 1; });
        page.copySupportReport();
        verify(page.supportCopied);
        compare(findChild(page, "supportClipboard").text, "");
        var pasted = createTemporaryQmlObject("import QtQuick; import QtQuick.Controls; TextArea { textFormat: TextEdit.PlainText }", testCase);
        pasted.paste();
        compare(pasted.text, page.supportReport);
        var timestamp = page.supportTimestamp;
        page.diagnosticError = "New Diagnostics failure Bearer another-private-secret";
        verify(page.supportReport.indexOf("### Latest Diagnostics error\n[redacted]") >= 0);
        verify(page.supportReport.indexOf("New Diagnostics failure") === -1);
        verify(page.supportReport.indexOf("another-private-secret") === -1);
        verify(page.supportReport.indexOf("Error Bearer") === -1);
        compare(page.diagnosticError, "New Diagnostics failure Bearer another-private-secret");
        compare(page.supportTimestamp, timestamp);
        verify(!page.supportCopied);
        page.diagnosticError = "Connection timed out. Retry later.";
        verify(page.supportReport.indexOf("Connection timed out. Retry later.") >= 0);
        page.copySupportReport();
        pasted.text = "";
        pasted.paste();
        compare(pasted.text, page.supportReport);
        page.cfg_commandPath = "/different/cli";
        compare(page.supportReport, "");
        compare(page.supportTimestamp, "");
        verify(!page.supportCopied);
    }

    function test_supportReportRetiresStaleRepliesAndTimeout() {
        var page = createPage("../contents/ui/configDiagnostics.qml", {cfg_commandPath: "codexbar"});
        if (!page) return;
        page.supportSource = "old-run";
        page.supportTimestamp = "2026-10-08T09:00:00Z";
        page.cfg_commandPath = "/different/cli";
        page.acceptSupport("old-run", {"exit code": 0, stdout: "{}"});
        verify(!page.supportFacts.valid);
        compare(page.supportReport, "");
        page.supportSource = "new-run";
        page.supportTimestamp = "2026-10-08T09:01:00Z";
        findChild(page, "supportDeadline").triggered();
        verify(!page.supportBusy);
        verify(page.supportError.indexOf("timed out") >= 0);
        verify(page.supportReport.indexOf("timed out") >= 0);
        verify(findChild(page, "copySupportReportButton").enabled);
        page.acceptSupport("new-run", {"exit code": 0, stdout: "{}"});
        verify(!page.supportFacts.valid);
        for (var exitCode of [124, 137]) {
            page.supportSource = "timeout-run";
            page.acceptSupport("timeout-run", {"exit code": exitCode});
            verify(page.supportError.indexOf("timed out") >= 0);
            verify(page.supportReport.indexOf("timed out") >= 0);
            verify(!page.supportBusy);
        }
    }

    function test_supportReportRejectsMalformedExitCode_data() {
        return [{tag: "null", code: null}, {tag: "false", code: false}, {tag: "empty", code: ""},
                {tag: "blank", code: " "}, {tag: "array", code: []}, {tag: "array-zero", code: [0]}];
    }

    function test_supportReportRejectsMalformedExitCode(data) {
        var page = createPage("../contents/ui/configDiagnostics.qml", {cfg_commandPath: "codexbar"});
        if (!page) return;
        var stdout = JSON.stringify({environment: {}, selected: {}, system: {}, providers: {}, tools: {}});
        page.supportSource = "run";
        page.supportTimestamp = "2026-10-28T13:00:00Z";
        // A malformed exit code must not read as a successful support check.
        page.acceptSupport("run", {"exit code": data.code, stdout: stdout});
        verify(!page.supportFacts.valid);
        verify(page.supportError.indexOf("failed") >= 0);
        page.supportSource = "ok-run";
        page.supportError = "";
        page.acceptSupport("ok-run", {"exit code": "0", stdout: stdout});
        verify(page.supportFacts.valid);
        compare(page.supportError, "");
    }

    function test_diagnosticsRejectsBlankPath() {
        var page = createPage("../contents/ui/configDiagnostics.qml", {cfg_commandPath: "   "});
        if (!page) return;
        page.runEnvironmentProbe();
        verify(page.environmentProbeFailed);
        compare(page.resolvedCommandPath, "");
        compare(page.diagnosticError, "Set the codexbar command path above.");
    }

    function test_diagnosticsShowsResolvedPathWithSpaces() {
        var page = createPage("../contents/ui/configDiagnostics.qml", {
            cfg_commandPath: "/opt/CodexBar CLI/bin/codexbar"
        });
        if (!page)
            return;

        var versions = findChild(page, "cliVersionsController");
        verify(versions !== null);
        verify(versions.localOnly);
        versions.activeSource = "environment";
        versions.accept("environment", {
            "exit code": 0,
            stdout: JSON.stringify({status: "local", version: "0.61.0",
                path: "/opt/CodexBar CLI/bin/codexbar", manager: "external"})
        });

        var resolvedCommandLabel = findChild(page, "resolvedCommandLabel");
        verify(resolvedCommandLabel !== null);
        compare(resolvedCommandLabel.text, "/opt/CodexBar CLI/bin/codexbar");
        verify(resolvedCommandLabel.text !== "Not checked");
    }

    // The resolved executable is separate from a configured bare name and
    // must remain fully available to keyboard selection at narrow widths.
    function test_diagnosticsResolvedPathIsKeyboardSelectable() {
        var longPath = "/home/test/.local/share/codexbar-plasma/cli/releases/0.62.0/bin/codexbar";
        var page = createPage("../contents/ui/configDiagnostics.qml", {cfg_commandPath: longPath, width: 240});
        if (!page) return;
        var versions = findChild(page, "cliVersionsController");
        versions.activeSource = "environment";
        versions.accept("environment", {
            "exit code": 0,
            stdout: JSON.stringify({status: "local", version: "0.62.0", path: longPath, manager: "managed"})
        });
        var path = findChild(page, "resolvedCommandLabel");
        verify(path !== null);
        compare(path.text, longPath);
        path.forceActiveFocus(Qt.TabFocusReason);
        keyClick(Qt.Key_A, Qt.ControlModifier);
        compare(path.selectedText, longPath);
        keyClick(Qt.Key_Backspace);
        compare(path.text, longPath);
        verify(path.lineCount > 1);
        var field = findChild(page, "commandPathField");
        verify(field.lineCount > 1);
        field.forceActiveFocus(Qt.TabFocusReason);
        field.cursorPosition = field.length;
        keyClick(Qt.Key_Return);
        keyClick(Qt.Key_Enter);
        compare(page.cfg_commandPath, longPath);
        keyClick(Qt.Key_A, Qt.ControlModifier);
        compare(field.selectedText, longPath);
    }

    function test_diagnosticsCommandPathTabNavigation_data() {
        return [
            {tag: "forward", key: Qt.Key_Tab, modifiers: Qt.NoModifier, forward: true},
            {tag: "shift-tab", key: Qt.Key_Tab, modifiers: Qt.ShiftModifier, forward: false},
            {tag: "backtab", key: Qt.Key_Backtab, modifiers: Qt.ShiftModifier, forward: false}
        ];
    }

    function test_diagnosticsCommandPathTabNavigation(data) {
        var configuredPath = "/opt/codexbar";
        var page = createPage("../contents/ui/configDiagnostics.qml", {cfg_commandPath: configuredPath});
        if (!page) return;
        var field = findChild(page, "commandPathField");
        field.forceActiveFocus(Qt.TabFocusReason);
        field.cursorPosition = 5;
        var next = field.nextItemInFocusChain(data.forward);
        verify(next !== field);
        keyClick(data.key, data.modifiers);
        compare(page.cfg_commandPath, configuredPath);
        verify(!field.activeFocus);
        verify(next.activeFocus);
    }

    function test_diagnosticsShowsSystemCliWhenItDiffers_data() {
        return [
            {tag: "separate-paths",
                selected: "/home/test/.local/share/codexbar-plasma/cli/current/codexbar",
                system: "/usr/bin/codexbar", displayedSystem: "/usr/bin/codexbar"},
            {tag: "same-redacted-display",
                selected: "/opt/token=fixture-selected/codexbar",
                system: "/opt/token=fixture-system/codexbar", displayedSystem: "/opt/token=[redacted]"}
        ];
    }

    function test_diagnosticsShowsSystemCliWhenItDiffers(data) {
        var page = createPage("../contents/ui/configDiagnostics.qml", {cfg_commandPath: data.selected});
        if (!page)
            return;

        var versions = findChild(page, "cliVersionsController");
        versions.activeSource = "selected";
        versions.accept("selected", {
            "exit code": 0,
            stdout: JSON.stringify({status: "local", version: "0.62.0",
                path: data.selected, manager: "managed"})
        });
        var systemVersions = findChild(page, "systemCliVersionsController");
        verify(systemVersions !== null);
        verify(systemVersions.localOnly);
        systemVersions.activeSource = "system";
        systemVersions.accept("system", {
            "exit code": 0,
            stdout: JSON.stringify({status: "local", version: "0.60.4",
                path: data.system, manager: "external"})
        });

        var label = findChild(page, "systemCliVersionLabel");
        verify(label.visible);
        verify(label.text.indexOf("0.60.4") >= 0);
        verify(label.text.indexOf(data.displayedSystem) >= 0);
    }

    function test_diagnosticsHidesStaleSystemCliAfterCommandPathEdit() {
        var page = createPage("../contents/ui/configDiagnostics.qml", {cfg_commandPath: "/opt/codexbar"});
        if (!page)
            return;

        var versions = findChild(page, "cliVersionsController");
        versions.activeSource = "selected";
        versions.accept("selected", {
            "exit code": 0,
            stdout: JSON.stringify({status: "local", version: "0.62.0",
                path: "/opt/codexbar", manager: "external"})
        });
        var systemVersions = findChild(page, "systemCliVersionsController");
        systemVersions.activeSource = "system";
        systemVersions.accept("system", {
            "exit code": 0,
            stdout: JSON.stringify({status: "local", version: "0.60.4",
                path: "/usr/bin/codexbar", manager: "external"})
        });
        var label = findChild(page, "systemCliVersionLabel");
        verify(label.visible);

        page.cfg_commandPath = "/opt/other/codexbar";
        verify(!versions.checked);
        verify(!label.visible);

        versions.activeSource = "reprobe";
        compare(findChild(page, "cliVersionLabel").text, "Checking…");
    }

    function test_diagnosticsHidesSystemCliWhenItMatchesSelection() {
        var page = createPage("../contents/ui/configDiagnostics.qml", {cfg_commandPath: "codexbar"});
        if (!page)
            return;

        var versions = findChild(page, "cliVersionsController");
        versions.activeSource = "selected";
        versions.accept("selected", {
            "exit code": 0,
            stdout: JSON.stringify({status: "local", version: "0.60.4",
                path: "/usr/bin/codexbar", manager: "external"})
        });
        var systemVersions = findChild(page, "systemCliVersionsController");
        systemVersions.activeSource = "system";
        systemVersions.accept("system", {
            "exit code": 0,
            stdout: JSON.stringify({status: "local", version: "0.60.4",
                path: "/usr/bin/codexbar", manager: "external"})
        });

        verify(!findChild(page, "systemCliVersionLabel").visible);
    }

    function test_diagnosticsReportsUnidentifiedSystemCli() {
        var page = createPage("../contents/ui/configDiagnostics.qml", {cfg_commandPath: "codexbar"});
        if (!page)
            return;

        var versions = findChild(page, "cliVersionsController");
        versions.activeSource = "selected";
        versions.accept("selected", {
            "exit code": 0,
            stdout: JSON.stringify({status: "unknown", version: "",
                path: "/usr/bin/codexbar", manager: "external"})
        });
        var systemVersions = findChild(page, "systemCliVersionsController");
        systemVersions.activeSource = "system";
        systemVersions.accept("system", {
            "exit code": 0,
            stdout: JSON.stringify({status: "unknown", version: "",
                path: "/usr/local/bin/codexbar", manager: "external"})
        });

        var label = findChild(page, "systemCliVersionLabel");
        verify(label.visible);
        compare(label.text, "Could not identify the installed CLI version.");
    }

    function test_restoringDefaultsStaysPendingUntilSaved() {
        var page = createPage("../contents/ui/configGeneral.qml", {
            cfg_commandPath: "/opt/codexbar/bin/codexbar",
            cfg_provider: "codex",
            cfg_source: "cli",
            cfg_refreshInterval: 900,
            cfg_privacyMode: true,
            cfg_cliAutomaticUpdates: false,
            cfg_refreshOnOpen: false,
            cfg_includeStatus: true,
            cfg_costUsageEnabled: false,
            cfg_costHistoryDays: 90,
            cfg_identifiedTokensEnabled: true,
            cfg_identifiedTokensSshHost: "build@host",
            cfg_identifiedTokensHistoryDays: 7,
            cfg_costHistoryMetric: "tokens",
            cfg_quotaWarningPercent: 70,
            cfg_quotaCriticalPercent: 90,
            cfg_enableNotifications: false,
            cfg_autoUpdateEnabled: false,
            cfg_autoUpdateIntervalHours: 48,
            cfg_menuBarDisplayMode: "pace",
            cfg_showAutoQuotaLabel: true,
            cfg_panelStyle: "minimal",
            cfg_panelQuotaLane: "primary",
            cfg_panelVisibilityRules: '{"text":{"condition":"runOut"}}',
            cfg_providerOrder: "claude,codex",
            cfg_overviewProviderIDs: "codex"
        });
        if (!page)
            return;
        compare(page.userSettingsAreDefault(), false);
        compare(page.defaultValuesPrepared, false);

        page.editCostHistoryDays(90);
        page.cfg_costHistoryPeriod = "all";
        page.restoreUserDefaults();
        // Values this page only holds so one action reaches the other pages have
        // to reach their schema default too, not just the ones with controls here.
        compare(page.cfg_commandPath, "codexbar");
        compare(page.cfg_provider, "");
        compare(page.cfg_source, "");
        compare(page.cfg_refreshInterval, 300);
        compare(page.cfg_privacyMode, false);
        compare(page.cfg_cliAutomaticUpdates, true);
        compare(page.cfg_refreshOnOpen, true);
        compare(page.cfg_includeStatus, false);
        compare(page.cfg_costUsageEnabled, true);
        compare(page.cfg_costHistoryDays, 30);
        compare(page.cfg_identifiedTokensEnabled, false);
        compare(page.cfg_identifiedTokensSshHost, "");
        compare(page.cfg_identifiedTokensHistoryDays, 30);
        compare(page.cfg_costHistoryMetric, "cost");
        compare(page.cfg_costHistoryPeriod, "");
        compare(page.cfg_quotaWarningPercent, 80);
        compare(page.cfg_quotaCriticalPercent, 95);
        compare(page.cfg_enableNotifications, true);
        compare(page.cfg_autoUpdateEnabled, true);
        compare(page.cfg_autoUpdateIntervalHours, 24);
        compare(page.cfg_menuBarDisplayMode, "percent");
        compare(page.cfg_showAutoQuotaLabel, false);
        compare(page.cfg_panelStyle, "standard");
        compare(page.cfg_panelQuotaLane, "auto");
        compare(page.cfg_panelVisibilityRules, "{}");
        compare(page.cfg_providerOrder, "");
        compare(page.cfg_overviewProviderIDs, "");
        compare(page.userSettingsAreDefault(), true);
        // The confirmation has to survive until Plasma saves, so Cancel can still
        // keep the stored settings.
        compare(page.defaultValuesPrepared, true);

        page.saveConfig();
        compare(page.defaultValuesPrepared, false);
        compare(page.costHistoryRangeEditPending, false);
        compare(page.costHistoryMetricEditPending, false);
    }

    function test_intervalControlsKeepTheirValueOnUnparsableText() {
        var page = createPage("../contents/ui/configGeneral.qml", {
            cfg_refreshInterval: 900,
            cfg_autoUpdateIntervalHours: 48
        });
        if (!page)
            return;
        var presetCombo = findChild(page, "refreshPresetCombo");
        var intervalSpin = findChild(page, "refreshIntervalSpin");
        var daysSpin = findChild(page, "costHistoryDaysSpin");
        var hoursSpin = findChild(page, "autoUpdateIntervalHoursSpin");
        verify(presetCombo !== null && intervalSpin !== null);
        verify(daysSpin !== null && hoursSpin !== null);

        // A stored preset selects its own entry and hides the custom field.
        compare(presetCombo.currentValue, 900);
        verify(!intervalSpin.visible);

        // Text without digits must not substitute an unrelated value: the
        // interval spin renders "No periodic refresh" for a disabled interval.
        compare(intervalSpin.valueFromText("", Qt.locale()), 900);
        compare(intervalSpin.valueFromText("No periodic refresh", Qt.locale()), 900);
        compare(intervalSpin.valueFromText("120 seconds", Qt.locale()), 120);
        compare(intervalSpin.valueFromText("1 second", Qt.locale()), 1);
        // Localized values from 1000 up carry a group separator.
        compare(intervalSpin.valueFromText("1,200 seconds", Qt.locale()), 1200);
        compare(intervalSpin.valueFromText("1.200 seconds", Qt.locale()), 1200);
        compare(intervalSpin.valueFromText("1\u202f200 seconds", Qt.locale()), 1200);
        compare(intervalSpin.valueFromText("3600 seconds", Qt.locale()), 3600);
        // Units live in the form label so desktop-style typing stays numeric.
        compare(intervalSpin.textFromValue(1, Qt.locale()), "1");
        compare(intervalSpin.textFromValue(120, Qt.locale()), "120");
        compare(presetCombo.model[1].text, "1 minute");
        compare(presetCombo.model[3].text, "5 minutes");
        compare(intervalSpin.valueFromText(intervalSpin.textFromValue(1200, Qt.locale()), Qt.locale()), 1200);
        // The history window mirrors the applied configuration rather than the
        // injected pending value, which resolves to the schema default here.
        compare(daysSpin.value, 30);
        compare(daysSpin.valueFromText("", Qt.locale()), 30);
        compare(hoursSpin.valueFromText("", Qt.locale()), 48);
        compare(hoursSpin.valueFromText("6 hours", Qt.locale()), 6);
        compare(page.cfg_refreshInterval, 900);
        compare(page.cfg_autoUpdateIntervalHours, 48);

        // An interval outside the presets keeps the combo on its custom entry.
        page.cfg_refreshInterval = 240;
        tryCompare(presetCombo, "currentValue", -1);
        verify(intervalSpin.visible);
    }

    // Non-visual children (timers, tooltips, data sources) live in resources
    // and data, not in children, so reaching the timeout timer or the
    // predictive tooltip needs the whole object tree.
    function walkPageObjects(root, out) {
        if (root === null || root === undefined || out.indexOf(root) >= 0)
            return;
        out.push(root);
        var groups = [root.children, root.resources, root.data];
        for (var g = 0; g < groups.length; g++) {
            var kids = groups[g];
            if (kids === undefined || kids === null)
                continue;
            for (var i = 0; i < kids.length; i++)
                walkPageObjects(kids[i], out);
        }
    }

    function notificationCheckBoxes(page) {
        var all = [];
        walkPageObjects(page, all);
        return all.filter(function(item) {
            return item.toString().indexOf("CheckBox") >= 0;
        });
    }

    function diagnosticTimeoutTimer(page) {
        return findChild(page, "diagnosticCommandTimeoutTimer");
    }

    function diagnosticProviderField(page) {
        return findChild(page, "diagnosticProviderField");
    }

    // The master switch owns the detail toggles: turning it off must disable
    // quota, predictive and reset notices, and its own checked state must
    // follow the applied configuration. The status toggle stays gated on the
    // General status probe and is covered by the threshold test above.
    function test_notificationTogglesFollowMasterSwitch() {
        var page = createPage("../contents/ui/configNotifications.qml", {
            cfg_quotaWarningPercent: 80,
            cfg_quotaCriticalPercent: 95
        });
        if (!page)
            return;
        var boxes = notificationCheckBoxes(page);
        compare(boxes.length, 5);

        page.cfg_enableNotifications = false;
        var masters = boxes.filter(function(box) { return box.enabled; });
        compare(masters.length, 1);
        compare(masters[0].checked, false);

        page.cfg_enableNotifications = true;
        compare(masters[0].checked, true);
        // All but the status toggle, which needs status fetching enabled.
        compare(boxes.filter(function(box) { return box.enabled; }).length, 4);
    }

    // The predictive tooltip must keep routing through plainText so the
    // shared escaping applies; assigning text directly would bypass it.
    // The tooltip is found through its parent checkbox, never by its words.
    function test_predictiveTooltipKeepsPlainTextRouting() {
        var page = createPage("../contents/ui/configNotifications.qml", {
            cfg_quotaWarningPercent: 80,
            cfg_quotaCriticalPercent: 95
        });
        if (!page)
            return;
        var all = [];
        walkPageObjects(page, all);
        var tips = all.filter(function(item) {
            return item.toString().indexOf("PlainToolTip") >= 0;
        });
        compare(tips.length, 1);
        // The predictive checkbox is the one the applied configuration
        // checks here, so the tooltip parent is identified by wiring.
        page.cfg_notifyPredictivePaceWarnings = true;
        var boxes = notificationCheckBoxes(page);
        var predictive = boxes.filter(function(box) { return box.checked; });
        compare(predictive.length, 1);
        verify(tips[0].parent === predictive[0]);
        verify(tips[0].plainText.length > 0);
        compare(tips[0].text, SafeText.plainTextAsRichText(tips[0].plainText));
    }

    function test_quotaThresholdsKeepCriticalAboveWarning() {
        var page = createPage("../contents/ui/configNotifications.qml", {
            cfg_quotaWarningPercent: 70,
            cfg_quotaCriticalPercent: 90
        });
        if (!page)
            return;
        var warningSpin = findChild(page, "quotaWarningPercentSpin");
        var criticalSpin = findChild(page, "quotaCriticalPercentSpin");
        var statusCheck = findChild(page, "notifyStatusIncidentsCheck");
        verify(warningSpin !== null && criticalSpin !== null && statusCheck !== null);
        compare(criticalSpin.from, 70);

        // Unparsable text keeps the configured threshold on both spin boxes.
        compare(warningSpin.valueFromText("", Qt.locale()), 70);
        compare(criticalSpin.valueFromText("", Qt.locale()), 90);
        compare(warningSpin.valueFromText("85% used", Qt.locale()), 85);

        // Raising the warning above the critical value carries critical with it,
        // so the widget never holds an unreachable critical threshold.
        page.cfg_quotaWarningPercent = 96;
        compare(criticalSpin.from, 96);
        compare(page.cfg_quotaCriticalPercent, 96);

        // Restoring defaults in alphabetical key order lowers critical before
        // warning; the spinbox floor must not clamp and lose the restored value.
        page.cfg_quotaWarningPercent = 98;
        compare(page.cfg_quotaCriticalPercent, 98);
        page.cfg_quotaCriticalPercent = 95;
        page.cfg_quotaWarningPercent = 80;
        compare(page.cfg_quotaCriticalPercent, 95);
        compare(criticalSpin.value, 95);

        // A user edit to critical keeps following later config writes.
        criticalSpin.value = 92;
        criticalSpin.valueModified();
        compare(page.cfg_quotaCriticalPercent, 92);
        page.cfg_quotaCriticalPercent = 95;
        compare(criticalSpin.value, 95);

        // Status incident notices stay unavailable while status fetching is off.
        verify(!statusCheck.enabled);
    }

    function test_quotaPreviewUsesEffectiveCriticalWhenConfigIsInverted() {
        var page = createPage("../contents/ui/configNotifications.qml", {
            cfg_quotaWarningPercent: 80,
            cfg_quotaCriticalPercent: 70
        });
        if (!page)
            return;
        var criticalSpin = findChild(page, "quotaCriticalPercentSpin");
        var scale = findChild(page, "quotaColorScale");
        var legend = findChild(page, "quotaCriticalLegend");
        verify(criticalSpin !== null && scale !== null && legend !== null);
        compare(criticalSpin.value, 80);
        compare(scale.firstBoundary, 0.8);
        compare(scale.secondBoundary, 0.8);
        verify(legend.text.indexOf((80).toLocaleString(Qt.locale(), "f", 0)) >= 0);
    }

    // A blank diagnostic provider explicitly requests "all" providers: the page
    // must send the redacted diagnose command with a run nonce behind it.
    // /bin/echo settles the DataSource immediately, so the test observes the
    // issued command instead of the source text that built it.
    function test_diagnosticBlankProviderRunsRedactedCommand() {
        var page = createPage("../contents/ui/configDiagnostics.qml", {cfg_commandPath: "/bin/echo"});
        if (!page)
            return;
        var field = diagnosticProviderField(page);
        verify(field !== null);

        field.text = "";
        page.runDiagnostic();
        tryVerify(function() { return !page.diagnosticRunning; }, 5000);
        compare(page.diagnosticOutput, "diagnose --provider all --format json --redact");

        field.text = "codex";
        page.runDiagnostic();
        tryVerify(function() { return !page.diagnosticRunning; }, 5000);
        compare(page.diagnosticOutput, "diagnose --provider codex --format json --redact");
    }

    // The output area renders whatever the page accepted, so a severed
    // binding shows up here even though the accepted property still changes.
    function test_diagnosticOutputAreaFollowsAcceptedOutput() {
        var page = createPage("../contents/ui/configDiagnostics.qml", {cfg_commandPath: "/bin/echo"});
        if (!page)
            return;
        var field = diagnosticProviderField(page);
        verify(field !== null);
        field.text = "";
        page.runDiagnostic();
        tryVerify(function() { return !page.diagnosticRunning; }, 5000);

        var area = findChild(page, "diagnosticOutputArea");
        verify(area !== null);
        compare(area.text, page.diagnosticOutput);
        verify(area.text.indexOf("diagnose --provider all") >= 0);
    }

    // The timeout timer must retire a hung command through the handler: with
    // no process attached the test shortens the timer itself and observes the
    // retired state and the timeout message, never the timeout constant.
    function test_diagnosticTimeoutRetiresActiveCommand() {
        var page = createPage("../contents/ui/configDiagnostics.qml", {cfg_commandPath: "/bin/echo"});
        if (!page)
            return;
        var timer = diagnosticTimeoutTimer(page);
        verify(timer !== null);
        compare(timer.interval, page.diagnosticCommandTimeoutMs);

        page.activeCommand = "synthetic-hung-source";
        page.diagnosticRunning = true;
        timer.interval = 80;
        timer.restart();
        tryVerify(function() { return !page.diagnosticRunning; }, 5000);
        compare(page.activeCommand, "");
        compare(page.diagnosticError, "Diagnostic command timed out. Try again.");
    }

    function test_diagnosticErrorSurvivesPageVisibilityChanges() {
        var page = createPage("../contents/ui/configDiagnostics.qml", {cfg_commandPath: "/bin/echo"});
        if (!page) return;
        page.diagnosticError = "Diagnostic command failed";
        page.visible = false;
        compare(page.diagnosticError, "Diagnostic command failed");
        page.visible = true;
        compare(page.diagnosticError, "Diagnostic command failed");
    }

    // Switching the command path must retire the in-flight command so a late
    // reply from the old executable cannot replace the new page state.
    function test_commandPathChangeRetiresActiveCommand() {
        var page = createPage("../contents/ui/configDiagnostics.qml", {cfg_commandPath: "/bin/echo"});
        if (!page)
            return;
        page.activeCommand = "synthetic-old-source";
        page.diagnosticRunning = true;
        page.cfg_commandPath = "/other/codexbar";
        verify(!page.diagnosticRunning);
        compare(page.activeCommand, "");
    }

    // Accepted output stays inside the diagnostic bound, and a reply for a
    // retired source never replaces the current output.
    function test_diagnosticOutputIsBoundedAndIgnoresStaleSources() {
        var page = createPage("../contents/ui/configDiagnostics.qml", {cfg_commandPath: "/bin/echo"});
        if (!page)
            return;
        page.activeCommand = "synthetic-source";
        page.diagnosticRunning = true;
        var overlong = new Array(70001).join("y");
        page.handleDiagnosticData("synthetic-source", {stdout: overlong, "exit code": 0});
        verify(!page.diagnosticRunning);
        compare(page.diagnosticOutput.length, 65536);

        page.handleDiagnosticData("stale-source", {stdout: "replacement", "exit code": 0});
        verify(page.diagnosticOutput.indexOf("replacement") < 0);
    }

    function generalCheckByText(page, label) {
        var all = [];
        walkPageObjects(page, all);
        var matches = all.filter(function(item) {
            return item instanceof Controls.CheckBox && item.text === label;
        });
        return matches.length > 0 ? matches[0] : null;
    }

    // Each General toggle owns its own configuration key: flipping the
    // visible checkbox must write only that key, found by its label.
    function test_generalTogglesWriteTheirOwnConfiguration() {
        var page = createPage("../contents/ui/configGeneral.qml", {
            cfg_commandPath: "/usr/bin/codexbar",
            cfg_updateChecksEnabled: true,
            cfg_enableNotifications: true
        });
        if (!page)
            return;
        findChild(page, "widgetUpdatesDisclosure").clicked();
        wait(0);
        var cases = [
            {label: "Fetch provider service status", key: "cfg_includeStatus"},
            {label: "Load local usage and spend history", key: "cfg_costUsageEnabled"},
            {label: "Check for widget updates", key: "cfg_updateChecksEnabled"},
            {label: "Notify about updates", key: "cfg_updateNotificationsEnabled"},
            {label: "Install automatically", key: "cfg_autoUpdateEnabled"}
        ];
        for (var i = 0; i < cases.length; i++) {
            var box = generalCheckByText(page, cases[i].label);
            verify(box !== null, cases[i].label);
            verify(box.enabled, cases[i].label);
            var before = page[cases[i].key];
            box.forceActiveFocus(Qt.TabFocusReason);
            keyClick(Qt.Key_Space);
            compare(page[cases[i].key], !before);
            keyClick(Qt.Key_Space);
            compare(page[cases[i].key], before);
        }
    }

    function test_customRefreshStaysVisibleWhileTypingAPresetPrefix() {
        var page = createPage("../contents/ui/configGeneral.qml", {cfg_refreshInterval: 45});
        if (!page) return;
        var combo = findChild(page, "refreshPresetCombo");
        var spin = findChild(page, "refreshIntervalSpin");
        var nextControl = findChild(page, "refreshOnOpenCheck");
        for (var target of [1200, 600, 3000, 120]) {
            page.cfg_refreshInterval = 45;
            compare(combo.currentValue, -1);
            spin.contentItem.forceActiveFocus(Qt.TabFocusReason);
            spin.contentItem.selectAll();
            for (var digit of String(target)) {
                keyClick(Qt.Key_0 + Number(digit));
                verify(spin.visible);
                compare(combo.currentValue, -1);
            }
            keyClick(Qt.Key_Return);
            compare(page.cfg_refreshInterval, target);
            nextControl.forceActiveFocus(Qt.TabFocusReason);
            compare(combo.currentValue, target === 120 ? 120 : -1);
            compare(spin.visible, target !== 120);
        }
    }

    // Every refresh preset must round-trip: a stored value selects its own
    // entry, activating an entry writes its value, and Custom writes nothing.
    function test_refreshPresetsRoundTripEveryEntry() {
        var page = createPage("../contents/ui/configGeneral.qml", {
            cfg_commandPath: "/usr/bin/codexbar",
            cfg_refreshInterval: 300
        });
        if (!page)
            return;
        var combo = findChild(page, "refreshPresetCombo");
        var intervalSpin = findChild(page, "refreshIntervalSpin");
        verify(combo !== null && intervalSpin !== null);
        // -1 is the Custom entry's marker, not a storable interval: the
        // spin alias clamps it to 0, so only listed non-negative values
        // round-trip through the stored setting.
        var entries = [0, 60, 120, 300, 900, -1];
        var stored = [0, 60, 120, 300, 900];
        for (var s = 0; s < stored.length; s++) {
            page.cfg_refreshInterval = stored[s];
            tryCompare(combo, "currentValue", stored[s]);
            verify(!intervalSpin.visible);
        }
        for (var a = 0; a < entries.length; a++) {
            page.cfg_refreshInterval = 300;
            tryCompare(combo, "currentValue", 300);
            combo.currentIndex = a;
            combo.activated(a);
            if (entries[a] >= 0)
                compare(page.cfg_refreshInterval, entries[a]);
            else
                compare(page.cfg_refreshInterval, 300);
        }
    }

    // The update status label renders the pending runtime status text, and
    // stays hidden while the status is empty.
    function test_closedCliSectionKeepsReleaseAndFailureFeedback() {
        var page = createPage("../contents/ui/configGeneral.qml");
        if (!page) return;
        var managed = findChild(page, "managedCliController");
        managed.result = Object.assign({}, managed.result, {status: "ready", version: "0.61.0"});
        var releases = findChild(page, "cliReleaseController");
        var summary = findChild(page, "cliUpdatesSummary");
        verify(summary.visible);
        releases.result = Object.assign({}, releases.result, {status: "available", version: "0.61.0", latest: "0.62.0"});
        releases.checked = true;
        compare(summary.text, releases.statusText);
        verify(summary.text.indexOf("0.62.0") >= 0);
        var disclosure = findChild(page, "cliUpdatesDisclosure");
        disclosure.expanded = true;
        verify(!summary.visible);
        disclosure.expanded = false;
        compare(summary.text, releases.statusText);
        managed.result = Object.assign({}, managed.result, {status: "network"});
        compare(summary.text, managed.statusText);
        compare(releases.activeSource, "");
    }

    function test_updateStatusLabelShowsPendingStatus() {
        var page = createPage("../contents/ui/configGeneral.qml", {
            cfg_commandPath: "/usr/bin/codexbar",
            cfg_updateChecksEnabled: true
        });
        if (!page)
            return;
        var all = [];
        walkPageObjects(page, all);
        var labels = all.filter(function(item) {
            return item.toString().indexOf("PlainControlsLabel") >= 0
                && item.text !== undefined
                && String(item.text).indexOf("Last update status:") === 0;
        });
        compare(labels.length, 1);
        compare(labels[0].text, "Last update status: ");
        verify(!labels[0].visible);
        page.cfg_updateChecksEnabled = false;
        verify(!labels[0].visible);
    }

    // The last-check label formats through the shared update logic: blank or
    // unparsable stamps stay on "never", dated stamps use the local format.
    function test_lastUpdateCheckTextFormatsLocalShortDate() {
        var page = createPage("../contents/ui/configGeneral.qml", {
            cfg_commandPath: "/usr/bin/codexbar"
        });
        if (!page)
            return;
        compare(page.lastUpdateCheckText(""), "Last checked: never");
        compare(page.lastUpdateCheckText("not-a-date"), "Last checked: never");
        var dated = page.lastUpdateCheckText("2026-09-21T12:00:00Z");
        verify(dated.indexOf("Last checked: ") === 0);
        verify(dated.indexOf("never") < 0);
    }

    // A cost-history edit stays pending across persisted changes until the
    // user saves, so runtime updates cannot clobber an unapplied edit.
    function test_costHistoryEditsStayPendingUntilSaved() {
        var page = createPage("../contents/ui/configGeneral.qml", {
            cfg_commandPath: "/usr/bin/codexbar"
        });
        if (!page)
            return;
        compare(page.costHistoryRangeEditPending, false);
        page.editCostHistoryDays(90);
        compare(page.cfg_costHistoryDays, 90);
        compare(page.costHistoryRangeEditPending, true);
        page.syncCostHistoryRangeFromPersisted();
        compare(page.cfg_costHistoryDays, 90);
        compare(page.costHistoryRangeEditPending, true);
        page.editCostHistoryMetric("tokens");
        compare(page.cfg_costHistoryMetric, "tokens");
        compare(page.costHistoryMetricEditPending, true);
        page.saveConfig();
        compare(page.cfg_costHistoryDays, 90);
        compare(page.costHistoryRangeEditPending, false);
        compare(page.costHistoryMetricEditPending, false);
    }

    function test_formInputsHaveAccessibleNames_data() {
        return [
            {tag: "refresh-preset", source: "configGeneral.qml", control: "refreshPresetCombo", label: "Usage refresh: Custom", nextLabel: "Usage refresh: 15 minutes", key: Qt.Key_Up},
            {tag: "refresh-seconds", source: "configGeneral.qml", control: "refreshIntervalSpin", label: "Custom interval (seconds):"},
            {tag: "history-days", source: "configGeneral.qml", control: "costHistoryDaysSpin", label: "History window (days):"},
            {tag: "identified-days", source: "configGeneral.qml", control: "identifiedDaysSpin", label: "Identified window (days):"},
            {tag: "ssh-host", source: "configGeneral.qml", control: "identifiedSshHostField", label: "Optional SSH host:"},
            {tag: "update-hours", source: "configGeneral.qml", control: "autoUpdateIntervalHoursSpin", label: "Check interval (hours):"},
            {tag: "panel-text", source: "configPanel.qml", control: "panelTextMode", label: "Text format: Percent used", nextLabel: "Text format: Pace", key: Qt.Key_Down},
            {tag: "panel-quota", source: "configPanel.qml", control: "panelQuotaCombo", label: "Panel quota: Automatic", nextLabel: "Panel quota: Primary", key: Qt.Key_Down},
            {tag: "quota-warning", source: "configNotifications.qml", control: "quotaWarningPercentSpin", label: "Quota warning (% used):"},
            {tag: "quota-critical", source: "configNotifications.qml", control: "quotaCriticalPercentSpin", label: "Quota critical (% used):"},
            {tag: "ollama-address", source: "configAiInsights.qml", control: "aiInsightsEndpointField", label: "Ollama address:"},
            {tag: "insights-frequency", source: "configAiInsights.qml", control: "aiInsightsIntervalCombo", label: "Frequency: Only on request", nextLabel: "Frequency: Every 6 hours", key: Qt.Key_Down}
        ];
    }

    function test_formInputsHaveAccessibleNames(data) {
        var properties = {};
        if (data.source === "configGeneral.qml") {
            properties = {cfg_refreshInterval: 370, cfg_costUsageEnabled: true,
                cfg_identifiedTokensEnabled: true, cfg_updateChecksEnabled: true};
        } else if (data.source === "configPanel.qml") {
            properties = {additionalExpanded: true, advancedExpanded: true, cfg_showPercentInPanel: true};
        } else if (data.source === "configAiInsights.qml") {
            properties = {cfg_aiInsightsEnabled: true, cfg_aiInsightsProvider: "ollama"};
        }
        var page = createPage("../contents/ui/" + data.source, properties);
        if (!page) return;
        if (data.control === "autoUpdateIntervalHoursSpin")
            findChild(page, "widgetUpdatesDisclosure").clicked();
        var control = findChild(page, data.control);
        verify(control !== null);
        wait(0);
        control.forceActiveFocus(Qt.TabFocusReason);
        verify(control.activeFocus);
        compare(control.Accessible.name, data.label);
        if (data.nextLabel !== undefined) {
            keyClick(data.key);
            compare(control.Accessible.name, data.nextLabel);
        }
    }
    function test_optionalSettingsRevealWithoutLosingValues() {
        var page = createPage("../contents/ui/configGeneral.qml", {
            cfg_identifiedTokensEnabled: false, cfg_identifiedTokensHistoryDays: 17,
            cfg_identifiedTokensSshHost: "build@host", cfg_autoUpdateIntervalHours: 48
        });
        if (!page) return;
        var widget = findChild(page, "widgetUpdatesDisclosure");
        var cli = findChild(page, "cliUpdatesDisclosure");
        var days = findChild(page, "identifiedDaysSpin");
        verify(!widget.expanded && !cli.expanded && !days.visible);
        widget.forceActiveFocus(Qt.TabFocusReason);
        keyClick(Qt.Key_Space);
        verify(widget.expanded);
        verify(findChild(page, "autoUpdateIntervalHoursSpin").visible);
        keyClick(Qt.Key_Space);
        verify(!widget.expanded);
        compare(page.cfg_autoUpdateIntervalHours, 48);
        page.cfg_identifiedTokensEnabled = true;
        verify(days.visible);
        compare(days.value, 17);
        compare(findChild(page, "identifiedSshHostField").text, "build@host");
        page.cfg_identifiedTokensEnabled = false;
        compare(page.cfg_identifiedTokensHistoryDays, 17);
        compare(page.cfg_identifiedTokensSshHost, "build@host");
    }

}
