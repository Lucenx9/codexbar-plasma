import QtQuick
import QtQuick.Window
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid
import "../../contents/ui/ThemeContrast.js" as ThemeContrast

// Added only to a temporary copy of main.qml by smoke_popup.py.
Item {
    id: capture

    required property var usageLifecycle
    required property var applet
    required property string scenario
    required property string imagePath
    property int subscriptionDatesStep: 0
    property int detailSeverityPrivacyStep: 0
    property bool prepared: false
    property bool identifiedRequested: false
    property bool navigationVerified: false
    property var navigationTooltip: null
    property bool navigationTooltipVerified: false
    property var providerTabWidths: []
    property int providerTabSelectionStep: 0
    property var manualOverviewFocusTargets: []
    property int manualOverviewFocusStep: 0
    property bool detailBeforeCaptured: false
    property bool hiddenRowsCaptured: false
    property bool cacheRestart: false
    property double cacheSavedAtMs: 0
    property int costDetailsStep: 0
    property var costRetentionProviders: null
    property bool costRetentionChecked: false
    property var costSnapshot: null
    property var costSelectionProviderMemo: null
    property var costSelectionPointsMemo: null
    property string costSelectionDayMemo: ""
    property int localizationStep: 0
    property var panelUsageSnapshot
    property var compactPanelItem
    property var displaySettingsPage
    property var providerSettingsPage
    property int settingsBehaviorStep: 0
    property int providerAuthenticationStep: 0
    property int settingsCommandSerial: 0
    property var settingsCostSnapshot
    property var settingsProviderSnapshot
    property int missingCliStep: 0
    property int analysisStep: 0
    property int recoveryStep: 0
    property var recoveryUsageSnapshot
    property var recoveryCostSnapshot
    readonly property bool settingsScenario: scenario.indexOf("settings-") === 0
    readonly property bool panelInformationScenario: scenario.indexOf("panel-information") === 0
    readonly property bool panelDefaultsScenario: scenario === "panel-default" || scenario === "panel-default-single"
    readonly property bool readmePanelScenario: scenario.indexOf("readme-panel-") === 0
    readonly property bool verticalPanelScenario: scenario.indexOf("panel-vertical") === 0
    readonly property bool capsulePanelScenario: verticalPanelScenario || scenario === "panel-small" || scenario === "panel-dual-edge"
    readonly property bool standardPanelScenario: scenario === "estimated-panel" || scenario === "unknown-panel" || scenario === "percent-only-panel" || scenario === "panel-standard" || scenario === "readme-panel-standard"
        || scenario === "panel-vertical" || scenario === "panel-small" || scenario === "panel-dual-edge"
        || scenario === "panel-information" || scenario === "panel-information-single"
    readonly property bool panelAppearanceScenario: scenario === "estimated-panel" || scenario === "unknown-panel" || scenario === "percent-only-panel" || scenario === "panel-standard" || scenario === "panel-minimal"
        || scenario === "panel-minimal-single" || readmePanelScenario || capsulePanelScenario || panelInformationScenario
    readonly property bool readmeScenario: scenario.indexOf("readme-") === 0
    readonly property int expectedProviderCount: scenario === "empty-providers" || scenario === "usage-error"
        || scenario === "cli-missing" || scenario === "cli-setup-unusable" ? 0
        : scenario === "panel-information-single" || scenario === "panel-minimal-single" || scenario === "panel-default-single"
            || scenario === "ai-insights-single"
        ? 1 : (readmeScenario ? 3 : 2)

    Loader {
        id: configurationPreview
        parent: capture.applet.fullRepresentationItem
        active: capture.settingsScenario
        visible: active
        z: 100
        sourceComponent: SettingsPreview {
            applet: capture.applet
            // Narrow variants also use 13-point text, staged by smoke_popup.py.
            width: /-narrow$/.test(capture.scenario) ? 420
                : capture.scenario === "settings-providers-wide" ? 1440 : 840
            // Side-by-side provider panes fill the viewport, so they need a
            // fixed height instead of one derived from their own content.
            viewportHeight: capture.scenario === "settings-panel-scrolled" ? 500
                : capture.scenario.indexOf("settings-providers") === 0
                    && !/-narrow$/.test(capture.scenario) ? 900 : 0
            pageSource: capture.settingsPageSource(capture.scenario)
        }
    }

    Loader {
        id: settingsPreview
        active: capture.scenario.indexOf("localization-") === 0
        visible: false
        source: "configGeneral.qml"
    }

    Loader {
        id: panelPreview
        parent: capture.applet.fullRepresentationItem
        anchors.centerIn: parent
        active: capture.scenario === "panel-rules" || capture.panelAppearanceScenario || capture.panelDefaultsScenario
        z: 100
        sourceComponent: Rectangle {
            width: capture.verticalPanelScenario ? 84 : Math.max(240, panel.compactItem ? panel.compactItem.implicitWidth + 48 : 240)
            height: capture.verticalPanelScenario ? Math.max(160, panel.height + 48) : 84
            color: panel.compactItem ? panel.compactItem.Kirigami.Theme.backgroundColor : Kirigami.Theme.backgroundColor
            Loader {
                id: panel
                readonly property Item compactItem: item as Item
                sourceComponent: capture.applet.compactRepresentation
                onLoaded: capture.compactPanelItem = item
                anchors.centerIn: parent
                width: capture.verticalPanelScenario ? 44 : (compactItem ? compactItem.implicitWidth : 0)
                height: capture.verticalPanelScenario ? (compactItem ? compactItem.implicitHeight : 0)
                    : (capture.scenario === "panel-small" || capture.panelInformationScenario ? 24
                        : (capture.panelAppearanceScenario || capture.panelDefaultsScenario ? 44 : 40))
            }
        }
    }

    Loader {
        id: providerSettingsPreview
        parent: capture.applet.fullRepresentationItem
        anchors.fill: parent
        active: capture.scenario === "provider-settings" || capture.scenario === "providers-0740"
        visible: active
        z: 100
        sourceComponent: Rectangle {
            color: Kirigami.Theme.backgroundColor
            Loader {
                id: settingsPageLoader
                anchors.fill: parent
                source: "configProviders.qml"
                onLoaded: {
                    capture.providerSettingsPage = item;
                    item.runtimeConfig = {commandPath: capture.applet.commandPath};
                    if (capture.scenario === "providers-0740")
                        item.selectedProviderID = "aerostack";
                }
            }
        }
    }

    function settingsPageSource(name) {
        var pages = [["settings-general", "configGeneral.qml"], ["settings-providers", "configProviders.qml"],
            ["settings-panel", "configPanel.qml"], ["settings-popup", "configPopup.qml"],
            ["settings-notifications", "configNotifications.qml"], ["settings-diagnostics", "configDiagnostics.qml"],
            ["settings-ai-insights", "configAiInsights.qml"]];
        for (var i = 0; i < pages.length; i++) {
            if (name.indexOf(pages[i][0]) === 0)
                return pages[i][1];
        }
        return "";
    }

    function verifyScenario(condition, message) {
        if (!condition)
            throw new Error("SMOKE_FAILED: " + message);
    }

    function verifyGeneralDefaults(page) {
        var config = applet.Plasmoid.configuration;
        var row = applet.providers[applet.providerIndexForID("codex")].rows[0];
        verifyScenario(applet.displayPercent(row) === 43 && !applet.notifyLimitResets,
            "fresh defaults must show used quota and leave reset notifications off");
        verifyScenario(!config.showProviderInPanel && !config.showPercentInPanel
            && config.showMultiProviderInPanel && !applet.minimalPanel,
            "fresh defaults must show Standard icons and meters without panel text");
        verifyScenario(config.cliAutomaticUpdates && config.cliUpdateChecksEnabled,
            "fresh defaults must enable managed CLI updates and daily release checks");
        config.usageBarsShowUsed = false;
        config.notifyLimitResets = true;
        config.panelStyle = "minimal";
        config.showProviderInPanel = true;
        config.showPercentInPanel = true;
        config.showMultiProviderInPanel = false;
        config.cliAutomaticUpdates = false;
        verifyScenario(applet.displayPercent(row) === 57 && applet.notifyLimitResets,
            "explicit preferences must override the defaults");
        page.cfg_usageBarsShowUsed = false;
        page.cfg_notifyLimitResets = true;
        page.cfg_panelStyle = "minimal";
        page.cfg_showProviderInPanel = true;
        page.cfg_showPercentInPanel = true;
        page.cfg_showMultiProviderInPanel = false;
        page.cfg_cliAutomaticUpdates = false;
        page.restoreUserDefaults();
        verifyScenario(page.defaultValuesPrepared && page.cfg_usageBarsShowUsed && !page.cfg_notifyLimitResets,
            "Restore all defaults did not prepare the new defaults");
        verifyScenario(page.cfg_cliAutomaticUpdates && !config.cliAutomaticUpdates,
            "restoring pending managed CLI updates must preserve the live opt-out until Apply");
        verifyScenario(!config.usageBarsShowUsed && config.notifyLimitResets,
            "restoring pending defaults changed the live configuration before Apply");
        verifyScenario(page.cfg_panelStyle === "standard" && !page.cfg_showProviderInPanel
            && !page.cfg_showPercentInPanel && page.cfg_showMultiProviderInPanel,
            "Restore all defaults did not prepare the Standard icon-and-meter preset");
        verifyScenario(applet.minimalPanel && config.showProviderInPanel && config.showPercentInPanel
            && !config.showMultiProviderInPanel,
            "restoring pending panel defaults changed the live configuration before Apply");
        config.usageBarsShowUsed = true;
        config.notifyLimitResets = false;
        config.cliAutomaticUpdates = true;
        config.panelStyle = "standard";
        config.showProviderInPanel = false;
        config.showPercentInPanel = false;
        config.showMultiProviderInPanel = true;
        page.defaultsActionRequested = false;
    }

    function verifyPanelDefaults() {
        var config = applet.Plasmoid.configuration;
        panelUsageSnapshot = applet.providers;
        verifyScenario(!applet.minimalPanel && !config.showProviderInPanel
            && !config.showPercentInPanel && config.showMultiProviderInPanel,
            "fresh panel defaults must use Standard icons and meters");
        verifyScenario(applet.compactText() === "" && applet.compactProviders().length === expectedProviderCount,
            "fresh panel defaults lost a provider meter or retained text");
        config.showProviderInPanel = true;
        config.showPercentInPanel = true;
        config.showMultiProviderInPanel = false;
        var selectedProvider = applet.selectedCompactProvider();
        verifyScenario(selectedProvider && applet.compactText().indexOf("%") >= 0
            && applet.compactText().indexOf(selectedProvider.title) >= 0
            && applet.compactProviders().length === 0,
            "explicit text and meter preferences must override the defaults");
        config.showProviderInPanel = false;
        config.showPercentInPanel = false;
        verifyScenario(compactPanelItem && applet.compactText() === "" && compactPanelItem.showPrimaryIdentity
            && compactPanelItem.implicitWidth > 0,
            "hiding panel text and meters lost the icon fallback");
        config.showMultiProviderInPanel = true;
        config.panelQuotaLane = "tertiary";
        verifyScenario(compactPanelItem && applet.compactProviders().length === 0 && compactPanelItem.showPrimaryIdentity,
            "missing quotas lost the icon fallback");
        config.panelQuotaLane = "auto";
        verifyScenario(applet.providers === panelUsageSnapshot, "panel defaults reloaded usage");
    }

    function preparePanelAppearance() {
        var config = applet.Plasmoid.configuration;
        panelUsageSnapshot = applet.providers;
        verifyScenario(config.panelStyle === "standard", "existing installations must retain standard appearance");
        var component = Qt.createComponent(Qt.resolvedUrl("configPanel.qml"));
        verifyScenario(component.status === Component.Ready, component.errorString());
        displaySettingsPage = component.createObject(capture, {
            cfg_panelQuotaLane: "secondary",
            cfg_panelVisibilityRules: '{"text":{"condition":"usageAtLeast","usedPercent":50}}'
        });
        var page = displaySettingsPage;
        verifyScenario(page !== null, "panel settings did not load");
        var oldRules = page.cfg_panelVisibilityRules;
        page.applyMinimalPanelPreset();
        verifyScenario(page.cfg_panelStyle === "minimal" && page.cfg_showMultiProviderInPanel
            && !page.cfg_showProviderInPanel && !page.cfg_showPercentInPanel && !page.cfg_showCreditsInPanel,
            "minimal preset did not configure its panel elements");
        verifyScenario(page.cfg_panelQuotaLane === "secondary"
            && page.cfg_panelVisibilityRules === oldRules, "preset changed quota or visibility rules");
        verifyScenario(config.panelStyle === "standard", "settings took effect before Apply");
        config.panelStyle = standardPanelScenario ? "standard" : page.cfg_panelStyle;
        if (scenario === "panel-dual-edge") config.usageBarsShowUsed = false;
        config.showMultiProviderInPanel = page.cfg_showMultiProviderInPanel;
        config.showProviderInPanel = page.cfg_showProviderInPanel;
        config.showPercentInPanel = page.cfg_showPercentInPanel;
        config.showCreditsInPanel = page.cfg_showCreditsInPanel;
        if (panelInformationScenario) {
            config.showPercentInPanel = true;
            applet.openProviderFromPanel(scenario === "panel-information-minimal" ? "claude" : "codex");
        }
        page.destroy();
        displaySettingsPage = null;
        component.destroy();
        if (scenario === "panel-minimal-single") {
            verifyScenario(applet.compactProviders().length === 1, "minimal preset hid the single-provider quota");
            config.panelStyle = "unknown";
            verifyScenario(!applet.minimalPanel && applet.compactProviders().length === 1,
                "unknown style did not preserve Standard single-provider behavior");
            config.panelStyle = "minimal";
            config.showMultiProviderInPanel = false;
            verifyScenario(applet.compactProviders().length === 0, "single-provider meter ignored visibility checkbox");
            config.showMultiProviderInPanel = true;
            config.panelQuotaLane = "tertiary";
            verifyScenario(applet.compactProviders().length === 0, "single-provider meter ignored missing quota");
            config.panelQuotaLane = "auto";
            config.panelVisibilityRules = '{"meters":{"condition":"usageAtLeast","usedPercent":100}}';
            verifyScenario(applet.compactProviders().length === 0, "single-provider meter ignored visibility rules");
            config.panelVisibilityRules = "{}";
            verifyScenario(applet.compactProviders().length === 1, "single-provider meter did not recover");
        }
    }

    function namedItems(item, name) {
        var found = item.objectName === name ? [item] : [];
        var children = item.children || [];
        for (var i = 0; i < children.length; i++)
            found = found.concat(namedItems(children[i], name));
        return found;
    }

    function verifyCapsulePanel() {
        var panel = compactPanelItem;
        var tracks = namedItems(panel, "panelMeterTrack");
        var expected = scenario === "panel-dual-edge" ? 3 : expectedProviderCount * 2;
        verifyScenario(tracks.length === expected, "automatic capsules lost a quota or invented a missing one");
        for (var i = 0; i < tracks.length; i++) {
            var track = tracks[i];
            var origin = track.mapToItem(panel, 0, 0);
            var end = track.mapToItem(panel, track.width, track.height);
            verifyScenario(track.width > 0 && track.height >= 3 && origin.x >= 0 && origin.y >= 0
                && end.x <= panel.width + 1 && end.y <= panel.height + 1, "capsule is clipped by the panel");
        }
        if (scenario === "panel-dual-edge") {
            var fills = namedItems(panel, "panelMeterFill");
            verifyScenario(fills[1].width === 0 && tracks[1].border.width > 0,
                "exhausted remaining quota lost its warning track");
        }
        verifyScenario(applet.providers === panelUsageSnapshot, "panel appearance refetched or mutated usage");
    }

    function preparePanelScenario() {
        var config = applet.Plasmoid.configuration;
        var codex = applet.providers[applet.providerIndexForID("codex")];
        panelUsageSnapshot = applet.providers;
        applet.openProviderFromPanel("codex");
        config.showProviderInPanel = true;
        config.showPercentInPanel = true;
        config.showMultiProviderInPanel = true;
        config.usageBarsShowUsed = true;
        config.panelQuotaLane = "secondary";
        verifyScenario(applet.panelDisplayRow(codex, "percent").usedPercent === 28, "secondary quota not selected");
        verifyScenario(applet.compactText().indexOf("28%") >= 0, "text does not show the selected quota");
        verifyScenario(applet.switcherMetricRow(codex).usedPercent === 43, "panel preference changed popup quota");
        config.panelQuotaLane = "tertiary";
        verifyScenario(applet.panelDisplayRow(codex, "percent") === null, "missing quota fell back to another lane");
        verifyScenario(applet.compactProviders().length === 0, "missing quotas retained meters");
        verifyScenario(applet.compactText().indexOf("%") < 0, "missing quota retained a percentage");
        config.panelQuotaLane = "primary";
        config.panelVisibilityRules = JSON.stringify({text: {condition: "usageAtLeast", usedPercent: 50},
            meters: {condition: "usageAtLeast", usedPercent: 50}});
        verifyScenario(applet.compactText() === "", "text condition did not hide healthy usage");
        verifyScenario(applet.compactProviders().length === 1 && applet.compactProviders()[0].provider === "claude",
            "meter rules were not evaluated per provider");
        config.usageBarsShowUsed = false;
        verifyScenario(applet.compactText() === "" && applet.compactProviders().length === 1,
            "left-percent preference changed the used-percent condition");
        config.panelVisibilityRules = '{"text":{"condition":"resetWithin","resetMinutes":60}}';
        var originalClock = applet.panelClockMs;
        verifyScenario(applet.compactText() === "", "distant reset satisfied the condition");
        applet.panelClockMs = Date.parse(codex.rows[0].resetsAt) - 1800000;
        verifyScenario(applet.compactText().length > 0, "reset condition did not advance with the clock");
        applet.panelClockMs = Date.parse(codex.rows[0].resetsAt) + 1;
        verifyScenario(applet.compactText() === "", "expired reset satisfied the condition");
        applet.panelClockMs = originalClock;
        config.panelVisibilityRules = '{"text":{"condition":"runOut"},"meters":{"condition":"runOut"}}';
        verifyScenario(applet.compactText() === "" && applet.compactProviders().length === 0,
            "absent forecasts satisfied the condition");
        config.panelQuotaLane = "auto";
        config.panelVisibilityRules = "{}";
        verifyScenario(applet.compactText().indexOf("57%") >= 0 && applet.compactProviders().length === 2,
            "defaults did not restore the original panel");
        config.showPercentInPanel = false;
        config.showMultiProviderInPanel = false;
        verifyScenario(applet.compactText().indexOf("%") < 0 && applet.compactProviders().length === 0,
            "rules overrode the visibility checkboxes");
        config.showPercentInPanel = true;
        config.showMultiProviderInPanel = true;
        config.panelQuotaLane = "secondary";
        console.log("SMOKE_PANEL_RULES_VERIFIED");
    }

    function verifyEmptyPanelRules() {
        var config = applet.Plasmoid.configuration;
        var wasLoading = applet.loading;
        var conditions = ["usageAtLeast", "resetWithin", "runOut"];
        for (var busy = 0; busy < 2; busy++) {
            usageLifecycle.loading = busy === 1;
            for (var i = 0; i < conditions.length; i++) {
                config.panelVisibilityRules = JSON.stringify({text: {condition: conditions[i]}});
                verifyScenario(applet.compactText() === "", "missing data bypassed the text condition");
            }
            config.panelVisibilityRules = "{}";
            verifyScenario(applet.compactText().length > 0, "Always lost its loading or empty text");
        }
        usageLifecycle.loading = wasLoading;
    }

    Component.onCompleted: {
        applet.expanded = true;
        console.log("SMOKE_LOADED:" + scenario);
    }

    // plasmawindowed owns the window background in a different QML engine;
    // grabToImage callbacks cannot cross that boundary. Supply the same theme
    // background inside the popup's engine so its capture is opaque.
    Rectangle {
        parent: capture.applet.fullRepresentationItem
        anchors.fill: parent
        z: -1
        color: Kirigami.Theme.backgroundColor
    }

    function verifyTabNavigation() {
        var popup = applet.fullRepresentationItem;
        var strip = findItem(popup, "providerTabsFlickable");
        var navigation = findItem(popup, "popupTabStrip");
        var previous = findItem(popup, "previousTabsButton");
        var next = findItem(popup, "nextTabsButton");
        verifyScenario(strip && navigation && previous && next, "tab navigation controls missing");
        var countLabel = findItem(popup, "overviewProviderCountLabel");
        verifyScenario(countLabel.text.indexOf(i18np("%2 of %1 provider", "%2 of %1 providers",
            applet.providers.length, 3)) >= 0, "Overview did not identify its subset of the provider roster");
        verifyScenario(previous.visible && next.visible, "overflow controls are hidden");
        verifyScenario(previous.x + previous.width <= strip.x
            && next.x >= strip.x + strip.width, "scroll controls overlap tabs");
        verifyScenario(!previous.enabled && next.enabled, "incorrect controls at start of strip");
        var focus = navigation.selectedTab.nextItemInFocusChain(true);
        var visited = 0;
        var lastFocused = null;
        while (navigation.containsTab(focus) && visited < 20) {
            lastFocused = focus;
            focus.forceActiveFocus(Qt.TabFocusReason);
            var position = focus.mapToItem(strip, 0, 0);
            verifyScenario(position.x >= -1 && position.x + focus.width <= strip.width + 1,
                "keyboard focus was not revealed immediately");
            visited++;
            focus = focus.nextItemInFocusChain(true);
        }
        verifyScenario(visited === 13, "not every global and provider tab is keyboard reachable");
        verifyScenario(previous.enabled && !next.enabled, "incorrect controls at end of strip");
        var focusedTip = findToolTip(lastFocused.parent);
        var focusedProvider = lastFocused.parent.modelData;
        verifyScenario(focusedTip !== null && focusedTip.plainText
            === [focusedProvider.title, applet.switcherDescription(focusedProvider)]
                .filter(function(part) { return part.length > 0; }).join("\n"),
            "a provider tab lost its complete name or quota tooltip");
        navigationTooltip = focusedTip;
        var tabs = navigation.focusableTabs(lastFocused);
        providerTabWidths = tabs.filter(function(item) {
            return item.parent && item.parent.modelData;
        }).map(function(item) {
            return {tab: item.parent, width: item.parent.width};
        });
        verifyScenario(providerTabWidths.length === applet.providers.length,
            "provider width checks did not collect every production tab");
        var first = tabs[0];
        var last = tabs[tabs.length - 1];
        verifyScenario(last === lastFocused && tabs.length >= visited,
            "the strip collected a different set of keyboard tabs");
        verifyScenario(navigation.navigateFromTab(last, Qt.Key_Right) && first.activeFocus
            && first.mapToItem(strip, 0, 0).x >= -1, "Right on the last tab did not wrap to the first");
        verifyScenario(navigation.navigateFromTab(first, Qt.Key_Left) && last.activeFocus,
            "Left on the first tab did not wrap to the last");
        verifyScenario(navigation.navigateFromTab(last, Qt.Key_Home) && first.activeFocus,
            "Home did not focus the first tab");
        verifyScenario(navigation.navigateFromTab(first, Qt.Key_End) && last.activeFocus
            && last.mapToItem(strip, 0, 0).x + last.width <= strip.width + 1, "End did not focus the last tab");
        verifyScenario(!navigation.navigateFromTab(last, Qt.Key_Up) && last.activeFocus,
            "an unrelated key moved tab focus");
        applet.selectedProviderID = providerTabWidths[0].tab.modelData.provider;
        var focusedPosition = last.mapToItem(strip, 0, 0).x;
        verifyScenario(navigation.selectedTab !== last.parent && last.activeFocus
            && focusedPosition >= -1 && focusedPosition + last.width <= strip.width + 1,
            "a background selection hid the keyboard-focused tab");
        navigationVerified = true;
    }

    function verifyProviderTabSelectionWidths() {
        // The readiness timer allows a layout pass after each selection.
        for (var probe of providerTabWidths) {
            verifyScenario(probe.tab.width === probe.width,
                "selection changed provider tab width: " + probe.tab.modelData.provider);
        }
        if (providerTabSelectionStep <= providerTabWidths.length) {
            if (providerTabSelectionStep < providerTabWidths.length)
                applet.selectedProviderID = providerTabWidths[providerTabSelectionStep].tab.modelData.provider;
            else
                applet.selectGlobalView("overview");
            providerTabSelectionStep++;
            return false;
        }
        return true;
    }

    function verifyManualOverview() {
        var popup = applet.fullRepresentationItem;
        var viewport = findItem(popup, "overviewScroll").contentItem;
        var countLabel = findItem(popup, "overviewProviderCountLabel");
        verifyScenario(countLabel.providerCount === applet.providers.length,
            "manual Overview did not show every selected provider");

        if (manualOverviewFocusTargets.length === 0) {
            var start = findItem(popup, "popupTabStrip").selectedTab;
            var visited = [start];
            var targets = [];
            var item = start.nextItemInFocusChain(true);
            while (item && visited.indexOf(item) < 0) {
                visited.push(item);
                var owner = item.parent;
                if (owner && owner.providerData && typeof owner.activate === "function")
                    targets.push(item);
                item = item.nextItemInFocusChain(true);
            }
            verifyScenario(targets.length === applet.providers.length,
                "the extended Overview did not expose every provider in its keyboard focus chain");
            var last = targets[targets.length - 1].parent;
            verifyScenario(last.mapToItem(viewport, 0, last.height).y > viewport.height + 1,
                "the extended Overview did not test a row outside the viewport");
            manualOverviewFocusTargets = targets;
            targets[0].forceActiveFocus(Qt.TabFocusReason);
            return false;
        }

        var focus = manualOverviewFocusTargets[manualOverviewFocusStep];
        if (!focus)
            return true;
        var row = focus.parent;
        var top = row.mapToItem(viewport, 0, 0).y;
        verifyScenario(focus.activeFocus && top >= -1 && top + row.height <= viewport.height + 1,
            "keyboard focus did not reveal Overview provider " + row.providerData.provider);
        manualOverviewFocusStep++;
        var next = manualOverviewFocusTargets[manualOverviewFocusStep];
        if (next) {
            next.forceActiveFocus(Qt.TabFocusReason);
            return false;
        }
        row.activate(Qt.TabFocusReason);
        verifyScenario(!applet.overviewSelected && applet.selectedProviderID === row.providerData.provider,
            "the focused Overview row did not open its provider tab");
        popup.forceActiveFocus(Qt.OtherFocusReason);
        applet.selectGlobalView("overview");
        viewport.contentY = viewport.originY;
        return true;
    }

    function verifyCostRefreshError() {
        var section = findItem(applet.fullRepresentationItem, "providerLocalCostSection");
        if (!section || applet.costLoading || (costDetailsStep === 0 && !section.tokenCost))
            return false;
        if (costDetailsStep === 0) {
            costSnapshot = section.tokenCost.totals.cost;
            section.detailsExpanded = false;
        } else if (costDetailsStep <= 8 || costDetailsStep === 13) {
            verifyScenario(section.tokenCost !== null && section.tokenCost.totals.cost === costSnapshot,
                "cost failure discarded the retained snapshot");
            verifyScenario(applet.costErrorText.length > 0
                && hasVisibleText(section, section.costErrorText),
                "cost refresh error is hidden beside retained data");
            if (costDetailsStep === 4)
                section.detailsExpanded = true;
            if (costDetailsStep === 8) {
                section.detailsExpanded = false;
                applet.Plasmoid.configuration.privacyMode = true;
                verifyScenario(section.costErrorText === i18n("Details hidden by privacy mode.")
                    && hasVisibleText(section, section.costErrorText), "cost error lost its privacy projection");
                applet.Plasmoid.configuration.privacyMode = false;
            }
            if (costDetailsStep === 13) {
                findItem(applet.fullRepresentationItem, "providerScroll").contentItem.contentY = section.y;
                return true;
            }
        } else if (costDetailsStep === 9) {
            verifyScenario(section.tokenCost === null && applet.costErrorText.length === 0,
                "confirmed empty cost reply retained old data");
        } else if (costDetailsStep === 10) {
            verifyScenario(section.tokenCost === null && section.visible
                && hasVisibleText(section, section.costErrorText), "initial cost failure is hidden");
        } else if (costDetailsStep === 11) {
            verifyScenario(section.tokenCost !== null && section.tokenCost.totals.cost === 4
                && section.costErrorText.length === 0, "successful cost refresh did not clear the warning");
        } else if (costDetailsStep === 12) {
            verifyScenario(section.tokenCost !== null && section.tokenCost.totals.cost === costSnapshot,
                "synthetic history did not reload for the review capture");
        }
        verifyScenario(applet.refreshCost(true), "manual cost refresh did not start");
        costDetailsStep++;
        return false;
    }

    function verifyCostDetails() {
        var section = findItem(applet.fullRepresentationItem, "providerLocalCostSection");
        var chart = findItem(section, "providerCostChart");
        var details = findItem(section, "costDrillDownSection");
        var toggle = findItem(section, "costDetailsToggle");
        if (!section || !chart || !details || !toggle)
            return false;
        if (costDetailsStep >= 8)
            return verifyCostSelectionRefresh(section, chart, details);
        if (!section.tokenCost)
            return false;
        if (costDetailsStep === 0) {
            verifyScenario(!details.visible && !section.detailsExpanded, "provider details must start collapsed");
            chart.hoveredIndex = 0;
            costSnapshot = applet.tokenCosts;
            var metric = findItem(section, "providerCostMetricToggle");
            metric.activated(1);
            costDetailsStep = 1;
            return false;
        }
        if (costDetailsStep === 1) {
            verifyScenario(applet.costHistoryShowsTokens && applet.tokenCosts === costSnapshot && !applet.costLoading,
                "provider metric switch must reuse the same payload");
            chart.hoveredIndex = 0;
            verifyScenario(!details.visible && section.selectedDay === null, "hover must not expand the popup");
            chart.hoveredIndex = -1;
            chart.moveSelection(1);
            costDetailsStep = 2;
            return false;
        }
        if (costDetailsStep === 2) {
            verifyScenario(details.visible && details.modelRows.length === 1
                && details.modelRows[0].label === "Earlier model", "first day leaked period models");
            chart.hoveredIndex = chart.points.length - 1;
            verifyScenario(details.modelRows[0].label === "Earlier model", "hover replaced the selected day");
            chart.hoveredIndex = -1;
            chart.moveSelection(1);
            costDetailsStep = 3;
            return false;
        }
        if (costDetailsStep === 3) {
            verifyScenario(section.selectedDay !== null && details.modelRows.length === 0,
                "missing daily models must not fall back to the period");
            verifyScenario(hasText(details, i18n("No model data for this day.")), "missing model notice absent");
            findItem(section, "providerCostMetricToggle").activated(0);
            costDetailsStep = 4;
            return false;
        }
        if (costDetailsStep === 4) {
            verifyScenario(section.selectedDay === null && !details.visible, "metric change kept a stale day");
            if (scenario === "popup-cost-tokens") {
                verifyScenario(chart.points.length === 0, "token-only data became a cost chart");
                verifyScenario(hasText(section, i18n("Cost unavailable")), "missing cost became a zero");
                findItem(section, "providerCostMetricToggle").activated(1);
                costDetailsStep = 5;
                return false;
            }
            costDetailsStep = 5;
        }
        if (costDetailsStep === 5) {
            toggle.clicked();
            costDetailsStep = 6;
            return false;
        }
        if (costDetailsStep === 6) {
            verifyScenario(section.detailsExpanded && details.visible && details.modelRows.length === 3,
                "expanded period details must retain all period models");
            var originalMetricIndex = applet.costHistoryShowsTokens ? 1 : 0;
            var metricCombo = findItem(section, "providerCostMetricToggle");
            metricCombo.activated(1 - originalMetricIndex);
            verifyScenario(section.detailsExpanded && details.visible,
                "metric change collapsed explicitly expanded period details");
            metricCombo.activated(originalMetricIndex);
            toggle.clicked();
            chart.moveSelection(-1);
            costDetailsStep = 7;
            return false;
        }
        verifyScenario(details.visible && details.modelRows.length === 2
            && details.modelRows[0].label === "Example reasoning model", "latest day model selection failed");
        verifyScenario(details.modelRows[0].value === (scenario === "popup-cost-tokens" ? "50K tokens" : "$1.40 · 50K tokens"),
            "selected model amounts differ from the daily contract");
        verifyScenario(applet.tokenCosts === costSnapshot && !applet.costLoading,
            "day selection or expansion reloaded cost history");
        costDetailsStep = 8;
        return false;
    }

    function replaceCostSelectionProvider(providerData) {
        applet.providers = applet.providers.map(function(item) {
            return item.provider === providerData.provider ? providerData : item;
        });
    }

    function verifyCostSelectionRefresh(section, chart, details) {
        if (costDetailsStep === 15) {
            if (applet.costLoading || !section.tokenCost)
                return false;
        } else {
            verifyScenario(applet.tokenCosts === costSnapshot && !applet.costLoading,
                "selection reconciliation fetched cost data");
        }
        var next;
        switch (costDetailsStep) {
        case 8:
            costSelectionProviderMemo = section.providerData;
            costSelectionDayMemo = section.selectedDay.label;
            replaceCostSelectionProvider(JSON.parse(JSON.stringify(section.providerData)));
            break;
        case 9:
            verifyScenario(details.visible && section.selectedDay.label === costSelectionDayMemo,
                "identical background refresh cleared the pinned day");
            next = JSON.parse(JSON.stringify(section.providerData));
            next.tokenCost.daily = [next.tokenCost.daily[next.tokenCost.daily.length - 1], next.tokenCost.daily[0]];
            verifyScenario(typeof next.tokenCost.daily[0].tokens === "number"
                && isFinite(next.tokenCost.daily[0].tokens), "refresh fixture must have a measured token count");
            next.tokenCost.daily[0].tokens++;
            replaceCostSelectionProvider(next);
            break;
        case 10:
            verifyScenario(details.visible && chart.selectedIndex === 0
                && section.selectedDay.label === costSelectionDayMemo,
                "shrinking history lost the pinned day or clamped to another day");
            verifyScenario(section.selectedDay.tokens === costSelectionProviderMemo.tokenCost.daily[
                costSelectionProviderMemo.tokenCost.daily.length - 1].tokens + 1,
                "pinned details retained stale amounts after refresh");
            next = JSON.parse(JSON.stringify(costSelectionProviderMemo));
            replaceCostSelectionProvider(next);
            break;
        case 11:
            verifyScenario(details.visible && chart.selectedIndex === chart.points.length - 1
                && section.selectedDay.label === costSelectionDayMemo,
                "reordered history replaced the pinned day");
            next = JSON.parse(JSON.stringify(section.providerData));
            next.tokenCost.daily.pop();
            replaceCostSelectionProvider(next);
            break;
        case 12:
            verifyScenario(section.selectedDay === null && chart.selectedIndex === -1 && !details.visible,
                "a day outside the new window remained pinned");
            replaceCostSelectionProvider(costSelectionProviderMemo);
            chart.moveSelection(-1);
            section.detailsExpanded = true;
            chart.hoveredIndex = 0;
            costSelectionPointsMemo = chart.points;
            next = applet.copyObject(section.providerData);
            next.account = "another-synthetic-account";
            replaceCostSelectionProvider(next);
            break;
        case 13:
            verifyScenario(chart.points === costSelectionPointsMemo && chart.selectedIndex === -1
                && chart.hoveredIndex === -1 && section.selectedDay === null
                && !section.detailsExpanded && !details.visible,
                "account change retained details for the same cached cost snapshot");
            replaceCostSelectionProvider(costSelectionProviderMemo);
            next = applet.copyObject(section.providerData);
            next.account = "";
            next.organization = "First synthetic organization";
            replaceCostSelectionProvider(next);
            chart.moveSelection(-1);
            verifyScenario(section.selectedDay !== null, "organization account fixture must pin a day");
            next = applet.copyObject(next);
            next.organization = "Second synthetic organization";
            replaceCostSelectionProvider(next);
            break;
        case 14:
            verifyScenario(chart.points === costSelectionPointsMemo && section.selectedDay === null
                && chart.selectedIndex === -1 && !details.visible,
                "organization-based account change retained the pinned day");
            replaceCostSelectionProvider(costSelectionProviderMemo);
            chart.moveSelection(-1);
            applet.setCostHistoryDays(7);
            applet.applyTokenCosts();
            verifyScenario(Object.keys(applet.tokenCosts).length === 0 && section.tokenCost === null && section.selectedDay === null
                && chart.selectedIndex === -1 && !details.visible,
                "requested range change retained the previous cached payload or selection");
            applet.setCostHistoryDays(30);
            break;
        case 15:
            verifyScenario(section.selectedDay === null && !details.visible,
                "range refresh restored the previous pin");
            costSnapshot = applet.tokenCosts;
            chart.moveSelection(-1);
            break;
        default:
            verifyScenario(details.visible && section.selectedDay.label === costSelectionDayMemo
                && details.modelRows[0].label === "Example reasoning model",
                "selection did not recover after scope changes");
            return true;
        }
        costDetailsStep++;
        return false;
    }

    function verifyCostCoverage() {
        var section = findItem(applet.fullRepresentationItem, "providerLocalCostSection");
        var chart = findItem(section, "providerCostChart");
        var details = findItem(section, "costDrillDownSection");
        var empty = findItem(section, "costModelsEmptyNotice");
        var partial = findItem(section, "costModelsPartialNotice");
        if (!section || !section.tokenCost || !chart || !details || !empty || !partial)
            return false;
        if (costDetailsStep === 0) {
            costSnapshot = applet.tokenCosts;
            findItem(section, "costDetailsToggle").clicked();
            costDetailsStep++;
            return false;
        }
        verifyScenario(applet.tokenCosts === costSnapshot && !applet.costLoading,
            "cost coverage inspection fetched data");
        if (costDetailsStep === 5) {
            verifyScenario(section.selectedDay === null && details.visible
                && (scenario === "popup-cost-missing-tokens"
                    ? empty.visible && empty.text === i18n("No model data for this period.")
                    : partial.visible), "period model notices did not recover after day inspection");
            return true;
        }
        if (scenario === "popup-cost-missing-tokens") {
            verifyScenario(section.tokenCost.today.tokens === null && section.tokenCost.totals.tokens === null,
                "missing summary tokens became zero");
            verifyScenario(hasText(section, i18n("Tokens unavailable")), "missing token notice absent");
            verifyScenario(applet.spendTotalLine() === i18n("%1 total", applet.amountString(
                section.tokenCost.totals.cost, section.tokenCost.totals.currency)),
                "aggregate spend summary fabricated a token count");
            for (var i = 0; i < section.tokenCost.daily.length; i++)
                verifyScenario(section.tokenCost.daily[i].tokens === null, "gap filling invented token counts");
            if (costDetailsStep === 1) {
                verifyScenario(empty.visible && empty.text === i18n("No model data for this period.")
                    && !partial.visible, "missing period models must have an explicit empty state");
                findItem(section, "providerCostMetricToggle").activated(1);
            } else if (costDetailsStep === 2) {
                verifyScenario(chart.points.length === 0, "missing token history became a zero-valued chart");
                findItem(section, "providerCostMetricToggle").activated(0);
            } else if (costDetailsStep === 3) {
                chart.selectedIndex = chart.points.length - 1;
            } else {
                verifyScenario(section.selectedDay.tokens === null && empty.visible
                    && empty.text === i18n("No model data for this day.") && !partial.visible,
                    "missing day models or tokens lost their unknown state");
                section.clearDaySelection();
                costDetailsStep = 5;
                return false;
            }
        } else {
            if (costDetailsStep === 1) {
                verifyScenario(section.tokenCost.modelsTruncated === true
                    && details.modelRows.length === 6 && partial.visible && !empty.visible,
                    "period model cap hid its truncation notice");
                chart.moveSelection(1);
            } else if (costDetailsStep === 2) {
                verifyScenario(section.selectedDay !== null && details.modelRows.length === 1
                    && !partial.visible, "complete day inherited period truncation");
                chart.selectedIndex = chart.points.length - 1;
            } else {
                verifyScenario(section.selectedDay.modelsTruncated === true
                    && details.modelRows.length === 6 && partial.visible && !empty.visible,
                    "daily model cap hid its truncation notice");
                section.clearDaySelection();
                costDetailsStep = 5;
                return false;
            }
        }
        costDetailsStep++;
        return false;
    }

    function verifySettingsPanelPreview(page) {
        var preview = findItem(page, "panelSettingsPreview");
        var renderer = findItem(page, "panelPreviewRenderer");
        verifyScenario(preview && renderer, "panel settings preview missing");
        var disclosure = findItem(page, "panelAdvancedButton");
        var options = findItem(page, "panelAdvancedOptions");
        var textMode = findItem(page, "panelTextMode");
        var additional = findItem(page, "panelAdditionalOptions");
        verifyScenario(additional && !additional.visible, "additional information is visible by default");
        verifyScenario(disclosure && options && textMode && !options.visible && !textMode.visible,
            "panel details or text format are visible by default");
        var snapshots = applet.providers;
        var serial = usageLifecycle.commandRunSerial;
        var liveStyle = applet.Plasmoid.configuration.panelStyle;
        var liveShape = applet.Plasmoid.configuration.panelMeterShape;
        page.cfg_showSpendInPanel = true;
        verifyScenario(renderer.fullText === i18n("Spend %1 / %2", applet.amountString(12, "USD"),
            applet.amountString(20, "USD")), "spend preview differs from live number formatting");
        page.cfg_showSpendInPanel = false;
        page.cfg_showPercentInPanel = true;
        page.cfg_showProviderInPanel = true;
        page.cfg_panelElementOrder = "meters,text,identity,status";
        verifyScenario(renderer.primaryText.indexOf(i18n("%1%", 42)) >= 0
            && renderer.applet.panelElementOrder()[0] === "meters", "preview ignored pending text or order");
        page.cfg_panelStyle = "minimal";
        verifyScenario(renderer.minimalStyle && !renderer.animationsEnabled && !renderer.interactive,
            "preview did not apply pending style immediately");
        page.cfg_panelMeterShape = "rings";
        verifyScenario(renderer.ringMeters && findItem(renderer, "panelMeterRing"),
            "preview did not apply the pending ring shape");
        page.applyMinimalPanelPreset();
        verifyScenario(page.cfg_panelMeterShape === "rings" && page.cfg_panelStyle === "minimal",
            "minimal-content preset changed the selected meter shape");
        page.cfg_showPercentInPanel = true;
        page.cfg_showProviderInPanel = true;
        preview.scenario = "nearLimit";
        verifyScenario(renderer.primaryText.indexOf(i18n("%1%", 98)) >= 0, "near-limit preview did not update");
        page.cfg_panelVisibilityRules = '{"meters":{"condition":"usageAtLeast","usedPercent":95}}';
        verifyScenario(renderer.applet.compactProviders().length === 1, "preview ignored conditional meters");
        preview.scenario = "missing";
        verifyScenario(renderer.applet.compactProviders().length === 0 && renderer.implicitWidth > 0,
            "no-data preview lost icon fallback");
        preview.scenario = "incident";
        verifyScenario(renderer.incidentProvider !== null, "incident preview lost service status");
        page.cfg_panelVisibilityRules = "{}";
        page.cfg_panelStyle = "standard";
        page.cfg_panelElementOrder = "identity,status,text,meters";
        preview.scenario = "normal";
        verifyScenario(renderer.inlinePrimaryText && !renderer.showPrimaryIdentity,
            "selected text has a duplicate provider identity");
        page.additionalExpanded = true;
        verifyScenario(additional.visible && textMode.visible, "additional information did not expose the text format");
        page.additionalExpanded = false;
        verifyScenario(!textMode.visible && page.cfg_showPercentInPanel,
            "collapsing additional information changed the panel content");
        page.cfg_showPercentInPanel = false;
        page.cfg_showProviderInPanel = false;
        page.advancedExpanded = true;
        verifyScenario(options.visible && !textMode.visible, "disclosure did not reveal only its own options");
        page.cfg_panelQuotaLane = "secondary";
        page.cfg_panelVisibilityRules = '{"meters":{"condition":"usageAtLeast","usedPercent":70}}';
        var summary = page.advancedSummary;
        page.advancedExpanded = false;
        verifyScenario(!options.visible && page.advancedSummary === summary
            && page.cfg_panelQuotaLane === "secondary", "collapsing details reset a pending setting");
        page.cfg_panelQuotaLane = "auto";
        page.cfg_panelVisibilityRules = "{}";
        page.cfg_panelMeterShape = "capsules";
        verifyScenario(!renderer.ringMeters && applet.Plasmoid.configuration.panelMeterShape === liveShape,
            "pending shape settings changed the live panel before Apply");
        verifyScenario(applet.Plasmoid.configuration.panelStyle === liveStyle
            && !applet.Plasmoid.configuration.showPercentInPanel
            && applet.providers === snapshots && usageLifecycle.commandRunSerial === serial,
            "pending preview changed live settings or executed a command");
    }

    function verifyHiddenDetailSections() {
        var popup = applet.fullRepresentationItem;
        var details = findItem(popup, "providerDetailsSection");
        var config = applet.Plasmoid.configuration;
        if (!details || !details.visible)
            return false;
        if (settingsBehaviorStep === 0) {
            settingsProviderSnapshot = applet.providers;
            settingsCommandSerial = usageLifecycle.commandRunSerial;
            popup.grabToImage(function(result) {
                capture.verifyScenario(result.saveToFile(capture.imagePath.replace(/\.png$/, "-before.png")),
                    "detail sections before capture failed");
                capture.detailBeforeCaptured = true;
            });
            settingsBehaviorStep++;
            return false;
        }
        if (!detailBeforeCaptured)
            return false;
        if (settingsBehaviorStep === 1) {
            findItem(details, "hideDetailSectionButton").clicked();
            settingsBehaviorStep++;
            return false;
        }
        var toggle = findItem(details, "hiddenDetailSectionsToggle");
        if (settingsBehaviorStep === 2) {
            verifyScenario(details.details.length === 0 && details.hiddenDetails.length === 1 && toggle.visible,
                "hiding the last section lost its restore action");
            verifyScenario(config.popupHiddenDetailSections.indexOf("Generic details") < 0,
                "the section title was persisted");
            verifyScenario(applet.popupDetailSections(applet.providers[1]).length === 1,
                "hiding a section affected another provider");
            toggle.clicked();
            settingsBehaviorStep++;
            return false;
        }
        if (settingsBehaviorStep === 3) {
            findItem(details, "restoreDetailSectionButton").clicked();
            settingsBehaviorStep++;
            return false;
        }
        if (settingsBehaviorStep === 4) {
            verifyScenario(details.details.length === 1 && details.hiddenDetails.length === 0,
                "individual restore did not restore the section");
            verifyScenario(!toggle.expanded, "restoring the last hidden section left the list expanded");
            findItem(details, "hideDetailSectionButton").clicked();
            verifyScenario(toggle.visible && !toggle.expanded,
                "a newly hidden section reopened the restore list expanded");
            config.privacyMode = true;
            verifyScenario(!details.visible, "privacy mode exposed hidden section titles");
            config.privacyMode = false;
            settingsBehaviorStep++;
            return false;
        }
        verifyScenario(applet.providers === settingsProviderSnapshot
            && usageLifecycle.commandRunSerial === settingsCommandSerial,
            "section visibility mutated snapshots or fetched usage");
        verifyScenario(details.details.length === 0 && details.hiddenDetails.length === 1,
            "privacy mode lost section visibility preferences");
        toggle.expanded = true;
        return findItem(details, "restoreDetailSectionButton") !== null;
    }

    function verifyHiddenUsageRows() {
        var popup = applet.fullRepresentationItem;
        var providerContent = findItem(popup, "providerScroll");
        if (!providerContent)
            return false;
        var section = findItem(providerContent, "hiddenUsageRowsSection");
        var toggle = findItem(providerContent, "hiddenUsageRowsToggle");
        if (!section || !toggle)
            return false;
        if (settingsBehaviorStep === 0) {
            settingsProviderSnapshot = applet.providers;
            settingsCommandSerial = usageLifecycle.commandRunSerial;
            popup.grabToImage(function(result) {
                capture.verifyScenario(result.saveToFile(capture.imagePath.replace(/\.png$/, "-before.png")),
                    "usage rows before capture failed");
                capture.detailBeforeCaptured = true;
            });
            settingsBehaviorStep++;
            return false;
        }
        if (!detailBeforeCaptured)
            return false;
        if (settingsBehaviorStep <= 2) {
            var hide = findItem(providerContent, "hideUsageRowButton");
            verifyScenario(hide && hide.visible, "usage row has no hide action");
            hide.clicked();
            settingsBehaviorStep++;
            return false;
        }
        if (settingsBehaviorStep === 3) {
            verifyScenario(applet.popupUsageRows(applet.presentedProviderData).length === 0
                && section.hiddenRows.length === 2 && section.visible && toggle.visible,
                "hiding all usage rows lost the popup restore list");
            verifyScenario(applet.popupUsageRows(applet.providers[1]).length === 2,
                "hiding Codex rows affected another provider");
            toggle.clicked();
            settingsBehaviorStep++;
            return false;
        }
        if (settingsBehaviorStep === 4) {
            verifyScenario(findItem(section, "restorePopupUsageRowButton") !== null,
                "the expanded list has no restore action");
            popup.grabToImage(function(result) {
                capture.verifyScenario(result.saveToFile(capture.imagePath.replace(/\.png$/, "-hidden.png")),
                    "hidden usage rows capture failed");
                capture.hiddenRowsCaptured = true;
            });
            settingsBehaviorStep++;
            return false;
        }
        if (!hiddenRowsCaptured)
            return false;
        if (settingsBehaviorStep <= 6) {
            findItem(section, "restorePopupUsageRowButton").clicked();
            settingsBehaviorStep++;
            return false;
        }
        verifyScenario(applet.popupUsageRows(applet.presentedProviderData).length === 2
            && section.hiddenRows.length === 0 && !section.visible && !toggle.expanded,
            "restoring all usage rows left one hidden or the list expanded");
        verifyScenario(applet.providers === settingsProviderSnapshot
            && usageLifecycle.commandRunSerial === settingsCommandSerial,
            "row visibility mutated snapshots or fetched usage");
        var config = applet.Plasmoid.configuration;
        var fullList = [];
        for (var i = 0; i < 64; i++)
            fullList.push({provider: "fixture" + i, row: "primary"});
        config.popupHiddenUsageRows = JSON.stringify(fullList);
        var hideAction = findItem(providerContent, "hideUsageRowButton");
        verifyScenario(hideAction !== null && !hideAction.visible,
            "a full hidden-row list still offered an ineffective hide action");
        applet.restorePopupUsageRow("fixture0", {lane: "primary"});
        verifyScenario(hideAction.visible, "restoring a saved row did not free the hide action");
        config.popupHiddenUsageRows = "";
        return true;
    }

    function verifyPopupContent() {
        var popup = applet.fullRepresentationItem;
        var providerContent = findItem(popup, "providerScroll");
        if (!providerContent)
            return false;
        var config = applet.Plasmoid.configuration;
        var pace = findItem(providerContent, "usagePaceLabel");
        var marker = findItem(providerContent, "usagePaceMarker");
        var credits = findItem(providerContent, "creditsSection");
        var details = findItem(providerContent, "providerDetailsSection");
        if (!pace || !marker || !credits || !details)
            return false;
        if (!navigationVerified) {
            verifyScenario(pace.visible && marker.visible && credits.visible && details.visible,
                "optional content changed default visibility");
            var providers = applet.providers;
            var costs = applet.tokenCosts;
            var memo = applet.notificationMemo;
            var serial = usageLifecycle.commandRunSerial;
            var actions = findItem(providerContent, "providerActionsToggle");
            var actionButtons = namedItems(providerContent, "providerActionButton");
            verifyScenario(actions && !actions.expanded && actionButtons.length > 0
                && actionButtons.every(function(button) { return !button.visible; }),
                "provider actions must start collapsed");
            actions.clicked();
            verifyScenario(actions.expanded
                && actionButtons.every(function(button) { return button.visible; }),
                "provider actions did not expand");
            actions.clicked();
            verifyScenario(!actions.expanded
                && actionButtons.every(function(button) { return !button.visible; }),
                "provider actions did not collapse");
            config.showPopupPace = false;
            config.showPopupCredits = false;
            config.showPopupProviderDetails = false;
            verifyScenario(!pace.visible && !marker.visible && !credits.visible && !details.visible,
                "popup content switches left a section visible");
            verifyScenario(applet.providers === providers && applet.tokenCosts === costs
                && applet.notificationMemo === memo && usageLifecycle.commandRunSerial === serial,
                "popup content switches changed data, notifications or commands");
            config.showPopupPace = true;
            config.showPopupCredits = true;
            config.showPopupProviderDetails = true;
            verifyScenario(pace.visible && marker.visible && credits.visible && details.visible,
                "popup content did not return without fetching");
            config.showPopupPace = false;
            config.showPopupCredits = false;
            config.showPopupProviderDetails = false;
            navigationVerified = true;
        }
        return !pace.visible && !credits.visible && !details.visible;
    }

    function containsPrivateText(item) {
        if (!item || item.visible === false)
            return false;
        var values = [item.text, item.plainText, item.Accessible.name];
        var privateTexts = ["demo@example", "Example team", "Example project", "Another project", "Documentation site",
                            "Unpriced experiment", "Example model", "Earlier model"];
        for (var value of values) {
            if (typeof value !== "string")
                continue;
            for (var privateText of privateTexts) {
                if (value.indexOf(privateText) >= 0)
                    return true;
            }
        }
        for (var child of item.children) {
            if (containsPrivateText(child))
                return true;
        }
        return false;
    }

    function verifyPrivacy() {
        if (!applet.privacyMode)
            return false;
        if (scenario === "privacy-provider" && (applet.accountLoadingForProvider("codex")
                || applet.accountOptionsForProvider("codex").length !== 2))
            return false;
        if (scenario === "privacy-sessions" && (applet.sessionsLoading || applet.sessions.length !== 2))
            return false;
        verifyScenario(applet.providers === settingsProviderSnapshot && applet.tokenCosts === settingsCostSnapshot,
            "privacy mode mutated source snapshots");
        verifyScenario(applet.panelToolTipText().indexOf("demo@example.com") < 0,
            "panel tooltip exposes account in privacy mode");
        if (scenario === "privacy-provider") {
            var options = applet.accountOptionsForProvider("codex");
            verifyScenario(applet.accountDisplayLabel(options[0], 0) === "Account 1"
                && applet.accountIsSelected(options[0], applet.presentedProviderData),
                "private account labels changed default account selection");
            verifyScenario(applet.accountLabel(options[0]) === "demo@example.com",
                "privacy mode changed the account command key");
            var cursor = JSON.parse(JSON.stringify(applet.selectedProviderData));
            cursor.provider = "cursor";
            cursor.rows[0].usedPercent = 100;
            cursor.rows[0].leftPercent = 0;
            cursor.providerCost = {percentUsed: 32, spendLine: "Example team billing"};
            var privateCursor = applet.providerPresentation(cursor);
            verifyScenario(applet.panelDisplayRow(privateCursor, "percent").usedPercent === 32
                && applet.switcherMetricRow(privateCursor).usedPercent === 32,
                "privacy changed Cursor's included-plan quota fallback");
        }
        if (scenario === "privacy-sessions") {
            var sessionView = findItem(applet.fullRepresentationItem, "sessionsView");
            verifyScenario(sessionView !== null, "sessions view is missing");
            sessionView.copySessionValue("demo@example.com", "privacy-test");
            verifyScenario(sessionView.copiedValueKey === "", "private session allowed copying");
        }
        verifyScenario(!containsPrivateText(applet.fullRepresentationItem), "private text remains visible");
        if (scenario === "privacy-cost-details")
            return verifyPrivateCostDetails();
        return true;
    }

    function verifyPrivateCostDetails() {
        var section = findItem(applet.fullRepresentationItem, "providerLocalCostSection");
        var chart = findItem(section, "providerCostChart");
        var details = findItem(section, "costDrillDownSection");
        if (!section || !section.tokenCost || !chart || !details || applet.costLoading)
            return false;
        verifyScenario(section.tokenCost.windowLabel === applet.costHistoryWindowLabel(section.tokenCost, 30)
            && section.tokenCost.valueMode === "estimated", "privacy lost the cost period or estimation qualifier");
        verifyScenario(applet.tokenCosts === settingsCostSnapshot, "private drill-down changed cost snapshots");
        if (settingsBehaviorStep === 0) {
            costSelectionProviderMemo = applet.selectedProviderData;
            findItem(section, "costDetailsToggle").clicked();
            verifyScenario(details.modelRows.length === 6 && details.modelRows[0].label === "Model 1"
                && findItem(section, "costModelsPartialNotice").visible,
                "private period models lost amounts, anonymity or truncation");
            chart.moveSelection(-1);
        } else if (settingsBehaviorStep === 1) {
            verifyScenario(section.selectedDay !== null && details.modelRows.length === 6
                && details.modelRows[0].label === "Model 1"
                && findItem(section, "costModelsPartialNotice").visible,
                "private daily models lost amounts, anonymity or truncation");
            findItem(section, "providerCostMetricToggle").activated(1);
        } else if (settingsBehaviorStep === 2) {
            verifyScenario(section.selectedDay === null, "private metric switch retained its day pin");
            chart.moveSelection(-1);
            var next = JSON.parse(JSON.stringify(applet.selectedProviderData));
            next.account = "";
            next.organization = "Example team A";
            replaceCostSelectionProvider(next);
        } else if (settingsBehaviorStep === 3) {
            verifyScenario(section.selectedDay === null, "private account switch retained its day pin");
            chart.moveSelection(-1);
            var nextOrganization = JSON.parse(JSON.stringify(applet.selectedProviderData));
            nextOrganization.organization = "Example team B";
            replaceCostSelectionProvider(nextOrganization);
        } else if (settingsBehaviorStep === 4) {
            verifyScenario(section.selectedDay === null, "private organization switch retained its day pin");
            replaceCostSelectionProvider(costSelectionProviderMemo);
        } else if (settingsBehaviorStep === 5) {
            chart.selectedIndex = chart.points.length - 1;
            verifyScenario(applet.refreshCost(true), "private cost refresh did not start");
        } else {
            verifyScenario(section.costErrorText === i18n("Details hidden by privacy mode."),
                "private cost error was exposed");
            findItem(applet.fullRepresentationItem, "providerScroll").contentItem.contentY = section.y;
            return true;
        }
        // Source identity changes above simulate an account switch, not a CLI refresh.
        settingsProviderSnapshot = applet.providers;
        settingsBehaviorStep++;
        return false;
    }

    function verifyRefreshOnOpen() {
        var config = applet.Plasmoid.configuration;
        if (settingsBehaviorStep === 0) {
            settingsCommandSerial = usageLifecycle.commandRunSerial;
            settingsCostSnapshot = applet.tokenCosts;
            config.refreshOnOpen = false;
            usageLifecycle.usageLastRefreshAttemptAtMs = Date.now() - 300001;
            usageLifecycle.usageLastCompletedAtMs = Date.now() - 300001;
            usageLifecycle.refreshUsageOnOpen();
            verifyScenario(usageLifecycle.commandRunSerial === settingsCommandSerial, "disabled popup opening refreshed usage");
            config.refreshOnOpen = true;
            usageLifecycle.usageLastCompletedAtMs = Date.now();
            usageLifecycle.refreshUsageOnOpen();
            verifyScenario(usageLifecycle.commandRunSerial === settingsCommandSerial, "fresh popup opening refreshed usage");
            usageLifecycle.usageLastCompletedAtMs = Date.now() - 300001;
            applet.expanded = false;
            applet.expanded = true;
            settingsBehaviorStep = 1;
            return false;
        }
        if (applet.loading || usageLifecycle.commandRunSerial === settingsCommandSerial)
            return false;
        var serial = usageLifecycle.commandRunSerial;
        usageLifecycle.refreshUsageOnOpen();
        verifyScenario(usageLifecycle.commandRunSerial === serial && applet.tokenCosts === settingsCostSnapshot,
            "reopening fresh popup fetched usage or local history");
        return true;
    }

    function analysisAssistantVisible() {
        return visibleAnalysisAssistants().length;
    }

    // Usage & Spend and the fixed-provider fallback are mutually exclusive.
    function visibleAnalysisAssistants() {
        var popup = applet.fullRepresentationItem;
        var cards = [];
        (function collect(item) {
            if (item.objectName === "analysisAssistant")
                cards.push(item);
            for (var i = 0; i < item.children.length; i++)
                collect(item.children[i]);
        })(popup);
        return cards.filter(function(card) {
            for (var node = card; node; node = node.parent) {
                if (!node.visible)
                    return false;
            }
            return true;
        });
    }

    function aiInsightsReady() {
        if (scenario === "ai-insights-error") {
            if (applet.aiInsightsErrorReason !== "network")
                return false;
            var error = findItem(visibleAnalysisAssistants()[0], "aiInsightsError");
            verifyScenario(error !== null && error.visible && error.plainText.indexOf("Ollama") >= 0,
                "the AI Insights failure must be visible and actionable");
            verifyScenario(applet.providers.length === 2 && applet.providers[0].rows.length === 2,
                "an AI Insights failure must not change usage data");
            return analysisAssistantVisible() === 1;
        }
        if (applet.aiInsightsCacheState !== "current")
            return false;
        var popup = applet.fullRepresentationItem;
        var displayed = hasVisibleText(popup, "Analisi IA") ? "it" : (hasVisibleText(popup, "AI Insights") ? "en" : "");
        console.log("SMOKE_AI_LANGUAGE:" + applet.aiInsightsLanguage + " displayed:" + displayed + " locale:" + Qt.locale().name);
        var expected = scenario === "ai-insights-it" ? "it" : (scenario === "ai-insights-mismatch" ? displayed : "en");
        verifyScenario(displayed === expected && applet.aiInsightsLanguage === expected,
            "insight language must follow the displayed interface language");
        verifyScenario(applet.aiInsightsCache.summary.indexOf("[" + expected + "]") >= 0,
            "the generation request did not carry the interface language");
        verifyScenario(applet.aiInsightsCache.summary.indexOf("Leak check passed") >= 0,
            "the AI snapshot contained account or provider identity");
        if (scenario === "ai-insights-mismatch") {
            verifyScenario(Qt.locale().name.indexOf(displayed) !== 0,
                "the fixture must make Qt.locale() disagree with the displayed language");
        }
        if (scenario === "ai-insights-single") {
            verifyScenario(!applet.overviewAvailable,
                "single-provider navigation changed");
        }
        var assistant = visibleAnalysisAssistants()[0];
        verifyScenario(assistant && assistant.answerExpanded && assistant.showsAnswer,
            "the integrated assistant must retain its answer");
        verifyScenario(hasVisibleText(assistant, applet.aiInsightsCache.highlights[0]),
            "the integrated answer must expose its highlights");
        return true;
    }

    function verifySubscriptionDates() {
        var popup = applet.fullRepresentationItem;
        var section = findItem(popup, "subscriptionDatesSection");
        if (subscriptionDatesStep === 0) {
            var dates = applet.presentedProviderData.subscriptionDates;
            verifyScenario(dates.length === 2 && section && section.visible,
                "subscription dates disappeared in the popup adapter");
            verifyScenario(hasVisibleText(section, applet.subscriptionDateText(dates[0]))
                && hasVisibleText(section, i18n("Plan expires on %1", new Date(2026, 10, 30, 12).toLocaleDateString(Qt.locale(), Locale.ShortFormat))),
                "subscription labels are missing or a calendar date gained a time/day shift");
            settingsProviderSnapshot = applet.providers;
            applet.Plasmoid.configuration.privacyMode = true;
            subscriptionDatesStep = 1;
            return false;
        }
        if (subscriptionDatesStep === 1) {
            verifyScenario(!section.visible && applet.presentedProviderData.subscriptionDates.length === 0
                && applet.providers === settingsProviderSnapshot,
                "privacy exposed subscription dates or mutated live snapshots");
            applet.Plasmoid.configuration.privacyMode = false;
            subscriptionDatesStep = 2;
            return false;
        }
        if (subscriptionDatesStep === 2) {
            applet.failUsageRefresh("Synthetic subscription refresh timeout");
            verifyScenario(applet.providers[0].usageStale && applet.providers[0].rows.length === 2
                && applet.providers[0].subscriptionDates.length === 0,
                "failed refresh retained subscription enrichment or dropped healthy quotas");
            applet.commitUsageSnapshot(settingsProviderSnapshot);
            var datesOnly = applet.normalizeProvider({provider: "codex", usage: {
                updatedAt: "2020-01-01T00:00:00Z", subscriptionExpiresAt: "2026-11-30T00:00:00Z"}});
            applet.replaceProviderSnapshot("codex", datesOnly);
            verifyScenario(applet.providers[0].rows.length === 0 && applet.providers[0].placeholder === ""
                && applet.providers[0].subscriptionDates.length === 1 && !applet.providers[0].usageStale
                && applet.overviewProviders().length === 2,
                "useful quota-empty subscription snapshot was suppressed");
            applet.commitUsageSnapshot(settingsProviderSnapshot);
            applet.loadAccounts("codex");
            subscriptionDatesStep = 3;
            return false;
        }
        if (subscriptionDatesStep === 3) {
            if (applet.accountLoadingForProvider("codex")) return false;
            var options = applet.accountOptionsForProvider("codex");
            verifyScenario(options.length === 2 && options[1].subscriptionDates.length === 2,
                "account discovery dropped subscription dates");
            applet.replaceProviderSnapshot("codex", applet.presentProviderSnapshot(options[1]));
            verifyScenario(applet.providers[0].account === "second-demo@example.com"
                && applet.providers[0].subscriptionDates.length === 2,
                "cached account selection lost subscription dates");
            applet.commitUsageSnapshot(settingsProviderSnapshot);
            subscriptionDatesStep = 4;
            return false;
        }
        return section && section.visible && applet.presentedProviderData.subscriptionDates.length === 2;
    }

    function analysisReady() {
        if (applet.loading || applet.costLoading) return false;
        var view = findItem(applet.fullRepresentationItem, "popupSpendView");
        var chart = findItem(view, "analysisHistoryChart");
        if (!view || !chart || chart.points.length === 0) return false;
        if (analysisStep === 0) {
            verifyScenario(chart.kind === "line" && chart.lineSeries.length > 0
                && chart.lineSeries[0].points.length === chart.points.length, "provider line series missing");
            chart.selectedIndex = 0;
            verifyScenario(view.selectedDay === chart.points[0].label, "selected day lost");
            findItem(view, "analysisProviderFilter").activated(1);
            verifyScenario(view.providerCosts.length === 1 && view.selectedDay === "", "provider filter scope is wrong");
            settingsProviderSnapshot = view.selectedProvider;
            applet.setCostHistoryDays(7);
            analysisStep = 1;
            return false;
        }
        if (analysisStep === 1) {
            verifyScenario(view.selectedProvider === settingsProviderSnapshot
                && findItem(view, "analysisProviderFilter").currentValue === settingsProviderSnapshot,
                "changing the history range cleared the provider filter");
            findItem(view, "analysisMetricToggle").activated(1);
            verifyScenario(applet.costHistoryShowsTokens, "token selection did not update the metric");
            findItem(view, "analysisProviderFilter").activated(0);
            if (scenario !== "usage-analysis-narrow") findItem(view, "analysisExpandButton").clicked();
            analysisStep = 2;
            return false;
        }
        verifyScenario(view.expandedView === (scenario !== "usage-analysis-narrow") && view.selectedProvider === "" && view.providerCosts.length === view.allProviderCosts.length, "expanded comparison lost providers");
        verifyScenario(!applet.aiInsightsBusy, "analysis navigation started AI generation");
        if (scenario === "usage-analysis" && analysisStep === 2) {
            verifyScenario(!view.activityExpanded, "daily activity must start collapsed");
            applet.setCostHistoryDays(90);
            analysisStep = 3;
            return false;
        }
        if (scenario === "usage-analysis") {
            view.activityExpanded = true;
            var calendar = findItem(view, "spendHeatmap");
            if (!calendar || calendar.cells.length === 0) return false;
            calendar.selectDay(chart.points[chart.points.length - 2].label, Qt.OtherFocusReason);
            verifyScenario(view.selectedDay === calendar.selectedDay
                && chart.points[chart.selectedIndex].label === calendar.selectedDay,
                "calendar selection did not reach the chart and provider details");
            verifyScenario(calendar.months.length > 1 && calendar.readout.length > 0,
                "calendar months or fixed readout missing");
        }
        if (scenario === "usage-analysis-models") {
            if (analysisStep === 2) {
                view.expandedModelProviders = ["codex", "claude"];
                verifyScenario(view.selectedProvider === "", "model disclosure changed the chart filter");
                view.expandedModelProviders = [];
                findItem(view, "analysisMetricToggle").activated(0);
                chart.selectedIndex = chart.points.length - 1;
                findItem(view, "analysisCompareModelsToggle").clicked();
                analysisStep = 3;
                return false;
            }
            var comparison = findItem(view, "analysisModelComparison");
            if (!comparison || !comparison.visible || comparison.models.rows.length !== 2) return false;
            verifyScenario(comparison.models.rows.every(function(row) { return row.spendShare > 0; })
                && comparison.models.rows[0].provider !== comparison.models.rows[1].provider,
                "daily model spend shares or provider identities missing");
            view.revealHistoryItem(findItem(view, "analysisCompareModelsToggle"), comparison);
        }
        return true;
    }

    function scenarioReady() {
        if (scenario.indexOf("usage-analysis") === 0) return analysisReady();
        if (scenario === "detail-severity") {
            if (applet.loading || applet.selectedProviderID !== "codex") return false;
            var severityIcons = [];
            var detailValues = [];
            (function collect(item) {
                if (item.objectName === "detailSeverityIcon" && item.visible) severityIcons.push(item);
                if (item.objectName === "detailValue" && item.visible) detailValues.push(item);
                for (var child of item.children || []) collect(child);
            })(applet.fullRepresentationItem);
            if (detailSeverityPrivacyStep === 1) {
                if (!applet.privacyMode) return false;
                verifyScenario(severityIcons.length === 0, "privacy exposed detail severity");
                verifyScenario(applet.providers[0].providerDetails[0].rows[2].severity === "critical",
                    "privacy mutated the normalized severity");
                applet.Plasmoid.configuration.privacyMode = false;
                detailSeverityPrivacyStep = 2;
                return false;
            }
            if (applet.privacyMode) return false;
            verifyScenario(severityIcons.length === 2, "detail severity was dropped or inferred from progress");
            verifyScenario(detailValues.some(function(item) { return item.Accessible.description === i18n("Warning"); })
                && detailValues.some(function(item) { return item.Accessible.description === i18n("Critical"); }),
                "detail severity is not localized for assistive technology");
            for (var icon of severityIcons) {
                verifyScenario(ThemeContrast.contrastRatio(icon.color, icon.Kirigami.Theme.backgroundColor) >= 3,
                    "detail severity has insufficient theme contrast");
            }
            for (var value of detailValues.filter(function(item) { return item.Accessible.description.length > 0; })) {
                verifyScenario(ThemeContrast.contrastRatio(value.color, value.Kirigami.Theme.backgroundColor) >= 4.5,
                    "detail severity text has insufficient theme contrast");
            }
            if (detailSeverityPrivacyStep === 0) {
                applet.Plasmoid.configuration.privacyMode = true;
                detailSeverityPrivacyStep = 1;
                return false;
            }
            return true;
        }
        if (scenario.indexOf("identified-") === 0) {
            var popup = applet.fullRepresentationItem;
            var schema2 = scenario.indexOf("identified-schema2") === 0;
            var remote = scenario === "identified-ssh-failure" || schema2;
            if (!identifiedRequested) {
                var button = findItem(popup, remote ? "identifiedSshButton" : "identifiedLocalButton");
                if (!button || !button.visible || applet.costLoading) return false;
                verifyScenario(applet.identifiedTokensSnapshot === null && !applet.identifiedTokensLoading,
                    "identified collection started without a manual action");
                costSnapshot = JSON.stringify(applet.tokenCosts);
                button.clicked();
                identifiedRequested = true;
                return false;
            }
            if (scenario === "identified-schema-mismatch") {
                if (applet.identifiedTokensLoading || applet.identifiedTokensErrorKind.length === 0) return false;
                verifyScenario(applet.identifiedTokensSnapshot === null && applet.identifiedTokensErrorKind === "schemaMismatch",
                    "schema mismatch did not keep a distinct failure");
                verifyScenario(hasVisibleText(popup, i18n("The identified-token schema is incompatible. The widget supports schemas 1 and 2. Use a compatible codexbar version on each selected source.")),
                    "schema mismatch guidance is missing");
                return true;
            }
            if (applet.identifiedTokensLoading || !applet.identifiedTokensSnapshot) return false;
            var value = applet.identifiedTokensSnapshot;
            verifyScenario(value.totalTokens === (scenario === "identified-partial" ? 210 : 320), "wrong identified subtotal");
            verifyScenario(value.allSourcesAvailable === !remote, "wrong identified availability");
            verifyScenario(value.requestsPartial === (scenario === "identified-partial"), "wrong identified request quality");
            verifyScenario(JSON.stringify(applet.tokenCosts) === costSnapshot && !applet.costLoading, "identified scan changed generic costs");
            verifyScenario(!/records|reports|build@host|costUSD/.test(JSON.stringify(value)), "identified result leaked wire data");
            verifyScenario(hasVisibleText(popup, i18n("This subtotal includes only the identified requests in the available history.")),
                "identified scope caption is missing");
            if (!value.allSourcesAvailable) {
                verifyScenario(hasVisibleText(popup, value.localAvailable
                    ? i18n("SSH unavailable. Showing local data only.")
                    : i18n("Local data unavailable. Showing SSH data only.")),
                    "source warning must remain visible beside the retained subtotal");
            }
            if (value.requestsPartial)
                verifyScenario(hasVisibleText(popup, i18n("Some requests could not be included. This subtotal is partial.")),
                    "partial-request warning must remain visible");
            var estimate = findItem(popup, "identifiedTokensEstimate");
            var unpriced = findItem(popup, "identifiedTokensUnpriced");
            verifyScenario(estimate && estimate.visible === (schema2 && scenario !== "identified-schema2-unpriced"), "wrong estimate visibility");
            verifyScenario(unpriced && unpriced.visible === (scenario === "identified-schema2-unpriced"), "wrong unpriced visibility");
            if (schema2) {
                var expectedPrice = scenario === "identified-schema2-subcent" ? 0.004
                    : scenario === "identified-schema2-zero" ? 0 : scenario === "identified-schema2" ? 0.0125 : null;
                verifyScenario(value.apiEstimateUSD === expectedPrice, "wrong CLI estimate");
                verifyScenario(value.unpricedRequestCount === (expectedPrice === null ? 1 : 0), "wrong unpriced count");
                if (scenario === "identified-schema2-subcent")
                    verifyScenario(hasVisibleText(popup, i18n("API-price estimate: less than %1.", applet.amountString(0.01, "USD"))),
                        "a positive subcent estimate must not appear as zero");
                if (scenario === "identified-schema2-zero")
                    verifyScenario(hasVisibleText(popup, i18n("API-price estimate: %1.", applet.amountString(0, "USD"))),
                        "a known zero estimate must remain zero");
            }
            var collectionDetails = findItem(popup, "identifiedCollectionDetails");
            var detailsButton = findItem(popup, "identifiedDetailsButton");
            verifyScenario(collectionDetails && !collectionDetails.visible && detailsButton && detailsButton.visible,
                "collection details must start collapsed and remain reachable");
            var window = findItem(popup, "identifiedTokensWindow");
            verifyScenario(window && !window.visible, "exact dates must start inside the disclosure");
            verifyScenario(hasVisibleText(popup, i18np("%1 UTC day", "%1 UTC days", value.historyDays)),
                "the compact range must describe the loaded snapshot");
            detailsButton.clicked();
            verifyScenario(collectionDetails.visible && window.visible && window.text.indexOf(
                new Date(value.endUnixMs).toISOString().replace("T", " ").slice(0, 19)) >= 0,
                "collection details must retain the exact UTC load time");
            if (remote)
                verifyScenario(hasVisibleText(popup, i18n("Check the SSH connection. Use the same supported codexbar version on both computers.")),
                    "SSH recovery guidance must remain available in details");
            detailsButton.clicked();
            verifyScenario(!collectionDetails.visible && !applet.identifiedTokensLoading
                && applet.identifiedTokensSnapshot === value && JSON.stringify(applet.tokenCosts) === costSnapshot,
                "collection disclosure must not reload or change any history");
            var section = findItem(popup, "identifiedTokensSection");
            verifyScenario(section !== null && section.mapToItem(popup, 0, 0).y < 200,
                "identified section must stay near the top when generic costs are disabled");
            if (scenario === "identified-only")
                verifyScenario(applet.spendAvailable && Object.keys(applet.tokenCosts).length === 0, "identified-only view started generic costs");
            return true;
        }
        if (scenario === "providers-0740") {
            var page = providerSettingsPage;
            if (!page || page.loading || page.providers.length !== 11) return false;
            page.selectedProviderID = "aerostack";
            var supported = ["tavily", "linkup", "aerostack", "sailresearch", "sofya"];
            var added = supported.concat(["tinyapi", "exa", "cosmic", "xapi"]);
            for (var provider of added) {
                var actions = page.providerActionRows({provider: provider, enabled: false});
                verifyScenario(actions.filter(function(action) { return action.action === "set-api-key"; }).length
                    === (supported.indexOf(provider) >= 0 ? 1 : 0), "incorrect API-key setup reachability for " + provider);
                verifyScenario(actions.filter(function(action) { return action.action === "docs"; }).length === 1
                    && actions.filter(function(action) { return action.action === "dashboard"; }).length === 1,
                    "missing documentation or dashboard for " + provider);
                verifyScenario(page.providerIconSource(provider).toString().indexOf(provider + ".svg") >= 0,
                    "generic icon still used for " + provider);
            }
            return true;
        }
        if (scenario.indexOf("ai-insights") === 0)
            return aiInsightsReady();
        if (scenario === "cost-period") {
            var periodCosts = applet.spendProviderCosts();
            return !applet.costLoading && periodCosts.length === 2 && periodCosts.every(function(item) {
                return item.period === "month-to-date" && item.windowLabel === "Month to date";
            });
        }
        if (scenario.indexOf("share-usage") === 0)
            return applet.shareUsageWindow && applet.shareUsageWindow.visible
                && applet.shareUsageWindow.snapshot.providers.length > 0;

        if (scenario === "cli-setup" || scenario === "cli-setup-unusable") {
            if (missingCliStep === 0) {
                if (applet.loading || !applet.commandPathFailed) return false;
                var setup = findItem(applet.fullRepresentationItem, "missingCommandPlaceholder");
                verifyScenario(setup && setup.visible && setup.helpfulAction.enabled,
                    "missing CLI must offer direct preparation");
                setup.helpfulAction.trigger();
                verifyScenario(applet.cliSetupBusy && !setup.helpfulAction.enabled,
                    "preparation must show progress and prevent duplicate activation");
                missingCliStep++;
                return false;
            }
            if (scenario === "cli-setup-unusable") {
                var rejected = findItem(applet, "popupManagedCliController");
                return !applet.cliSetupBusy && !applet.loading && applet.commandPathFailed
                    && rejected.result.status === "unusable" && applet.providers.length === 0
                    && applet.commandPath.indexOf("/codexbar-not-installed") > 0
                    && findItem(applet.fullRepresentationItem, "popupCliSetupStatus").visible;
            }
            return !applet.cliSetupBusy && !applet.loading && !applet.commandPathFailed
                && applet.commandPath.indexOf("/codexbar-plasma/cli/current/codexbar") > 0
                && applet.providers.length === 2;
        }
        if (scenario === "cli-missing") {
            if (applet.loading || !applet.commandPathFailed)
                return false;
            var missing = findItem(applet.fullRepresentationItem, "missingCommandPlaceholder");
            verifyScenario(missing && missing.visible && missing.parent.visible
                && missing.helpfulAction && missing.helpfulAction.enabled,
                "missing CLI guidance must remain actionable on every tab");
            verifyScenario(missing.plainExplanation.indexOf(applet.commandPath) >= 0
                && findItem(applet.fullRepresentationItem, "popupCliSetupSettings").visible
                && missing.helpfulAction.text === i18n("Install and use CLI"),
                "missing CLI guidance must identify the command and existing-install recovery");
            verifyScenario(!findItem(applet.fullRepresentationItem, "popupSpendView").visible
                && !findItem(applet.fullRepresentationItem, "sessionsView").visible,
                "generic cost/session errors must not replace missing CLI guidance");
            if (missingCliStep < 2) {
                applet.selectGlobalView(missingCliStep === 0 ? "spend" : "sessions");
                missingCliStep++;
                return false;
            }
            return applet.sessionsSelected;
        }
        if (scenario === "empty-providers") {
            var empty = findItem(applet.fullRepresentationItem, "emptyProvidersPlaceholder");
            return !applet.loading && applet.providers.length === 0 && empty && empty.visible
                && empty.helpfulAction && empty.helpfulAction.enabled && empty.plainExplanation.length > 0;
        }
        if (scenario === "usage-error") {
            var error = findItem(applet.fullRepresentationItem, "globalErrorMessage");
            return !applet.loading && applet.providers.length === 0 && error && error.visible
                && error.actions.length === 2 && error.actions[0].enabled
                && error.plainText.indexOf("Synthetic connection failure") >= 0;
        }
        if (scenario === "usage-recovery") {
            if (applet.loading || applet.costLoading || applet.providers.length !== 2)
                return false;
            if (recoveryStep === 0) {
                recoveryCostSnapshot = applet.tokenCosts;
                applet.openProviderFromPanel("codex");
                applet.failUsageRefresh("Synthetic network failure. Try again.");
                recoveryUsageSnapshot = applet.providers;
                recoveryStep = 1;
                return false;
            }
            if (recoveryStep === 1) {
                var message = findItem(applet.fullRepresentationItem, "providerErrorMessage");
                if (!message || !message.visible)
                    return false;
                verifyScenario(applet.providers[0].usageStale && applet.providers[0].rows.length === 2,
                    "recovery actions erased retained quotas");
                message.actions[0].trigger();
                var serial = usageLifecycle.commandRunSerial;
                verifyScenario(applet.loading && !message.actions[0].enabled,
                    "Retry did not start a refresh or stayed enabled while busy");
                message.actions[0].trigger();
                applet.retryUsage();
                verifyScenario(usageLifecycle.commandRunSerial === serial && applet.providers === recoveryUsageSnapshot
                    && applet.tokenCosts === recoveryCostSnapshot,
                    "repeated retry restarted work, changed retained usage, or scanned cost history");
                recoveryStep = 2;
                return false;
            }
            verifyScenario(applet.providers.every(function(item) { return !item.usageStale && !item.error; })
                && applet.tokenCosts === recoveryCostSnapshot,
                "successful retry did not restore fresh usage or reloaded cost history");
            return true;
        }
        if (scenario === "usage-cache-restart") {
            if (applet.providers.length !== 2)
                return false;
            if (cacheRestart) {
                verifyScenario(applet.providers.every(function(item) {
                    return item.usageStale === true && item.account === "" && item.rows.length === 2;
                }), "restarted process did not restore redacted stale quotas");
                verifyScenario(applet.loading && usageLifecycle.usageLastCompletedAtMs < 0,
                    "restored cache was counted as a successful refresh");
                return true;
            }
            if (applet.loading || !Plasmoid.configuration.usageCache)
                return false;
            if (!cacheSavedAtMs)
                cacheSavedAtMs = Date.now();
            // Allow Plasma's deferred KConfig sync to reach disk before exiting.
            return Date.now() - cacheSavedAtMs > 6000;
        }
        if (scenario === "usage-retention") {
            if (navigationVerified)
                return true;
            if (applet.loading || applet.costLoading || applet.providers.length !== 2)
                return false;
            if (!costRetentionChecked) {
                if (costRetentionProviders === null) {
                    costRetentionProviders = applet.providers;
                    var retainedProviders = applet.providers.slice();
                    retainedProviders[1] = applet.copyObject(retainedProviders[1]);
                    retainedProviders[1].usageStale = true;
                    retainedProviders[1].tokenCost = null;
                    applet.providers = retainedProviders;
                    verifyScenario(applet.refreshCost(true), "retention cost refresh did not start");
                    return false;
                }
                verifyScenario(applet.costErrorText.length > 0 && applet.providers[1].tokenCost === null,
                    "failed cost refresh reattached costs to stale usage");
                applet.commitUsageSnapshot(costRetentionProviders);
                costRetentionChecked = true;
            }
            var previous = applet.providers;
            var measuredAt = previous[0].lastGoodAtMs;
            for (var includePrimary of [true, false]) {
                var extraPayload = {provider: "codex", usage: {
                    updatedAt: new Date(measuredAt).toISOString(),
                    extraRateWindows: [
                        {title: "Private extra A", window: {usedPercent: 90}},
                        {title: "Private extra B", window: {usedPercent: 0}}
                    ]
                }};
                if (includePrimary)
                    extraPayload.usage.primary = {usedPercent: 72};
                applet.commitUsageSnapshot([applet.normalizeProvider(extraPayload)]);
                for (var restart = 0; restart < 2; restart++) {
                    applet.providers = [];
                    applet.restoreUsageCache();
                    var extraRows = applet.providers[0].rows.filter(function(row) { return row.lane === "extra"; });
                    verifyScenario(extraRows.length === 2 && extraRows[0].usedPercent === 90
                        && extraRows[1].usedPercent === 0 && applet.providers[0].usageStale
                        && applet.providers[0].rows.length === (includePrimary ? 3 : 2),
                        "cache restoration lost extra-only, multiple, or measured-zero quota windows");
                    verifyScenario(Plasmoid.configuration.usageCache.indexOf("Private extra") < 0,
                        "extra quota cache persisted provider prose");
                }
            }
            applet.commitUsageSnapshot(previous);
            var savedQuotas = Plasmoid.configuration.usageCache;
            usageLifecycle.parseOutput(JSON.stringify([{provider: "cli", source: "cli",
                error: {kind: "args", code: 1, message: "Invalid source"}}]), "", 1);
            verifyScenario(applet.providers.length === previous.length && applet.providers.every(function(item, index) {
                return item.provider === previous[index].provider && item.usageStale
                    && item.lastGoodAtMs === previous[index].lastGoodAtMs && item.rows.length === previous[index].rows.length;
            }) && savedQuotas && Plasmoid.configuration.usageCache === savedQuotas,
                "rejected CLI arguments replaced the provider roster or changed saved quotas");
            applet.commitUsageSnapshot(previous);
            usageLifecycle.parseOutput("{", "Synthetic malformed response", 0);
            verifyScenario(applet.providers.length === 2 && applet.providers[0].rows.length === 2,
                "a malformed refresh erased the last valid quotas");
            verifyScenario(applet.providers[0].usageStale && applet.providers[0].lastGoodAtMs === measuredAt,
                "a failed refresh changed the measurement time");
            verifyScenario(applet.notificationObservations().every(function(item) { return item.pending; }),
                "retained usage is eligible for notifications");
            verifyScenario(applet.panelToolTipText().indexOf(applet.lastGoodUsageText(applet.providers[0])) >= 0,
                "panel tooltip presents retained usage as current");
            var emptyMeter = applet.normalizeProvider({provider: "codex"});
            emptyMeter.usageStale = true;
            emptyMeter.lastGoodAtMs = measuredAt;
            verifyScenario(applet.panelMeterDescription(emptyMeter) === applet.lastGoodUsageText(emptyMeter),
                "missing retained quota adds an orphan separator to its accessible description");
            var statusFailure = applet.providerErrorPayload("codex", "Synthetic account failure");
            statusFailure.status = {indicator: "major", incidentId: "synthetic-incident", description: "Synthetic outage"};
            applet.setNotificationProviderRefreshPending("codex", true);
            applet.commitUsageSnapshot([applet.normalizeProvider(statusFailure), previous[1]]);
            var statusObservation = applet.notificationObservations()[0];
            verifyScenario(applet.providers[0].usageStale && applet.providers[0].rows.length === 2
                && applet.providers[0].hasIncident && statusObservation.statusKnown
                && statusObservation.statusActive && !statusObservation.pending && statusObservation.rows.length === 0,
                "retained quotas hid a fresh incident or supplied stale notification evidence");
            statusFailure.status = {indicator: "none", description: "Operational"};
            applet.commitUsageSnapshot([applet.normalizeProvider(statusFailure), previous[1]]);
            statusObservation = applet.notificationObservations()[0];
            verifyScenario(applet.providers[0].usageStale && !applet.providers[0].hasIncident
                && statusObservation.statusKnown && !statusObservation.statusActive && !statusObservation.pending,
                "a fresh incident resolution was lost during quota failure");
            applet.expireStaleUsage(measuredAt + 24 * 60 * 60 * 1000 + 1);
            verifyScenario(applet.providers[0].rows.length === 0 && applet.providers[0].statusKnown
                && applet.providers[0].status === "Operational", "quota expiry erased fresh service status");
            applet.commitUsageSnapshot(previous);
            usageLifecycle.parseOutput("null", "", 0);
            verifyScenario(applet.providers[0].rows.length === 2, "invalid envelope erased quotas");
            verifyScenario(applet.notificationObservations().every(function(item) { return item.pending; }),
                "retained service status was promoted to a fresh observation");
            var sourceName = usageLifecycle.commandWithRunNonce("synthetic timeout");
            var descriptor = usageLifecycle.buildCommandDescriptor("providerConfig", "");
            var descriptors = {};
            descriptors[sourceName] = descriptor;
            usageLifecycle.activeCommandDescriptors = descriptors;
            usageLifecycle.handleCommandTimeout(sourceName, descriptor);
            verifyScenario(applet.providers[0].rows.length === 2, "timeout erased quotas");
            applet.commitUsageSnapshot([previous[0],
                applet.normalizeProvider(applet.providerErrorPayload("claude", "Synthetic provider timeout"))]);
            applet.applyTokenCosts();
            verifyScenario(!applet.providers[0].usageStale && applet.providers[1].usageStale,
                "partial refresh did not distinguish current and retained providers");
            verifyScenario(applet.providerTokenCost("codex") !== null && applet.providerTokenCost("claude") !== null,
                "retention fixture needs cost snapshots for both providers");
            verifyScenario(applet.providers[0].tokenCost !== null && applet.providers[1].tokenCost === null,
                "provider fallback reattached token costs to retained usage");
            applet.applyTokenCosts();
            verifyScenario(applet.providers[1].tokenCost === null,
                "cost projection reattached token costs to retained usage");
            var retainedHistoryDays = applet.costHistoryDays;
            applet.setCostHistoryDays(7);
            applet.setCostHistoryDays(retainedHistoryDays);
            verifyScenario(applet.providers[0].tokenCost !== null && applet.providers[1].tokenCost === null,
                "range selection reattached token costs to retained usage");
            applet.commitUsageSnapshot(previous);
            verifyScenario(applet.providers.every(function(item) { return !item.usageStale && !item.error; }),
                "successful refresh did not clear stale state");
            verifyScenario(applet.providers.every(function(item) { return item.tokenCost !== null; }),
                "successful usage refresh did not restore token costs");
            var ancientAccount = applet.copyObject(previous[0]);
            ancientAccount.updatedAt = new Date(Date.now() - 25 * 60 * 60 * 1000).toISOString();
            applet.replaceProviderSnapshot("codex", ancientAccount);
            verifyScenario(applet.providers[0].usageStale && applet.providers[0].tokenCost === null,
                "account selection attached token costs to an ancient measurement");
            applet.commitUsageSnapshot(previous);
            for (var creditBalance of [0, 12]) {
                var oldCreditTime = new Date(Date.now() - 25 * 60 * 60 * 1000).toISOString();
                var creditOnly = applet.normalizeProvider({provider: "codex",
                    credits: {remaining: creditBalance, updatedAt: oldCreditTime}});
                verifyScenario(creditOnly.updatedAt === oldCreditTime && creditOnly.rows.length === 0,
                    "credits-only fixture did not use the supplemental timestamp");
                applet.commitUsageSnapshot([creditOnly, previous[1]]);
                verifyScenario(!applet.providers[0].usageStale && applet.providers[0].credits === creditBalance
                    && applet.providers[0].rows.length === 0 && applet.providers[0].error === ""
                    && applet.lastUpdatedText.indexOf("Showing last known usage") < 0,
                    "a successful credits-only response entered quota retention or lost its balance");
                applet.expireStaleUsage(Date.now() + 60000);
                verifyScenario(applet.providers[0].credits === creditBalance && applet.providers[0].error === ""
                    && JSON.parse(Plasmoid.configuration.usageCache).snapshots.length === 1
                    && JSON.parse(Plasmoid.configuration.usageCache).snapshots[0].provider === "claude",
                    "quota expiry erased current credits or cached a provider without measured quotas");
            }
            applet.commitUsageSnapshot(previous);
            var saved = Plasmoid.configuration.usageCache;
            verifyScenario(saved.length > 0 && saved.indexOf("demo@example.com") < 0
                && saved.indexOf("Example team") < 0 && saved.indexOf("pace") < 0,
                "persisted cache is missing or contains identity/forecast data");
            var oldCache = JSON.parse(saved);
            oldCache.snapshots[0].windows.primary.usedPercent = 9;
            var configStamp = applet.providerConfigStamp;
            for (var initialCache of ["", "{broken", JSON.stringify(oldCache)]) {
                applet.providerConfigStamp = "";
                Plasmoid.configuration.usageCache = initialCache;
                applet.providers = [];
                applet.commitUsageSnapshot(previous);
                var earlyUpdateLabel = applet.lastUpdatedText;
                verifyScenario(Plasmoid.configuration.usageCache === initialCache,
                    "usage overwrote saved quotas before the configuration context was known");
                applet.handleProviderConfigObservation(configStamp, true);
                verifyScenario(Plasmoid.configuration.usageCache.length > 0
                    && JSON.parse(Plasmoid.configuration.usageCache).snapshots[0].windows.primary.usedPercent
                        === previous[0].rows[0].usedPercent,
                    "late checksum did not persist the first successful refresh or left an older cache");
                verifyScenario(applet.lastUpdatedText === earlyUpdateLabel,
                    "late checksum erased the successful early refresh label");
            }
            applet.providerConfigStamp = "";
            Plasmoid.configuration.usageCache = saved;
            applet.providers = [];
            applet.commitUsageSnapshot([previous[0]]);
            applet.handleProviderConfigObservation(configStamp, true);
            verifyScenario(applet.providers.length === 2 && !applet.providers[0].usageStale
                && applet.providers[1].usageStale && applet.providers[1].rows.length > 0
                && applet.providers[1].lastGoodAtMs === previous[1].lastGoodAtMs
                && JSON.parse(Plasmoid.configuration.usageCache).snapshots.length === 2,
                "partial early refresh evicted an unrefreshed provider from memory or disk cache");
            verifyScenario(applet.lastUpdatedText === i18n("Showing last known usage"),
                "partial early refresh did not mark the restored provider as last known");
            applet.providerConfigStamp = "";
            Plasmoid.configuration.usageCache = saved;
            applet.providers = [];
            applet.commitUsageSnapshot([previous[0],
                applet.normalizeProvider(applet.providerErrorPayload("claude", "Early failure"))]);
            applet.handleProviderConfigObservation(configStamp, true);
            verifyScenario(!applet.providers[0].usageStale && applet.providers[1].usageStale
                && JSON.parse(Plasmoid.configuration.usageCache).snapshots.length === 2,
                "late checksum failed to merge and save partial success with retained quotas");
            applet.providers = [];
            applet.restoreUsageCache();
            verifyScenario(applet.providers.length === 2 && applet.providers[0].account === ""
                && applet.providers[0].usageStale && applet.providers[0].lastGoodAtMs === measuredAt,
                "cache restoration lost quotas, freshness, or redaction");
            verifyScenario(applet.providers.every(function(item) { return item.tokenCost === null; }),
                "cache restoration attached token costs to retained quotas");
            applet.providers = [applet.normalizeProvider(applet.providerErrorPayload("codex", "Early failure")), previous[1]];
            applet.restoreUsageCache();
            verifyScenario(applet.providers[0].usageStale && applet.providers[0].rows.length === 2
                && !applet.providers[1].usageStale, "late checksum discarded early failures or replaced healthy data");
            var healthy = applet.providers[1];
            applet.expireStaleUsage(measuredAt + 24 * 60 * 60 * 1000 + 1);
            verifyScenario(applet.providers[0].rows.length === 0 && applet.providers[0].error === "Early failure"
                && applet.providers[1] === healthy && applet.lastUpdatedText === "",
                "in-memory expiry kept old quotas, lost the error, or replaced healthy usage");
            verifyScenario(applet.providerUsageTimestamp(applet.providers[0]) === ""
                && applet.providers[0].lastGoodAtMs === 0 && applet.providers[0].usageStale === false,
                "an expired provider displays another provider's update time");
            applet.providers = [];
            Plasmoid.configuration.usageCache = saved;
            applet.restoreUsageCache();
            applet.expireStaleUsage(Math.max(applet.providers[0].lastGoodAtMs, applet.providers[1].lastGoodAtMs)
                + 24 * 60 * 60 * 1000 + 1);
            verifyScenario(applet.providers.every(function(item) { return item.rows.length === 0 && item.error.length > 0; })
                && Plasmoid.configuration.usageCache === "", "expired restart data survived in memory or on disk");
            applet.commitUsageSnapshot(previous);
            applet.selectedProviderID = "codex";
            applet.selectionInitialized = true;
            applet.invalidateUsageData("codex");
            verifyScenario(applet.providers.length === 2 && applet.providers[0].rows.length === 0
                && applet.providers[1].rows.length === 2 && applet.selectedProviderID === "codex"
                && JSON.parse(Plasmoid.configuration.usageCache).snapshots.length === 1
                && JSON.parse(Plasmoid.configuration.usageCache).snapshots[0].provider === "claude",
                "account invalidation reused quotas, moved selection, or dropped healthy cache");
            applet.providers = [];
            Plasmoid.configuration.usageCache = saved;
            applet.providerConfigStamp = "changed configuration";
            applet.restoreUsageCache();
            verifyScenario(applet.providers.length === 0 && Plasmoid.configuration.usageCache === "",
                "changed configuration restored another scope's usage");
            applet.commitUsageSnapshot(previous);
            usageLifecycle.startProviderFallbackForProviders([]);
            verifyScenario(applet.providers.length === 0 && Plasmoid.configuration.usageCache === ""
                && applet.errorText === "",
                "disabling every provider retained cached quotas");
            applet.commitUsageSnapshot(previous);
            applet.failUsageRefresh("Synthetic network failure. Try again.");
            applet.selectedProviderID = "codex";
            applet.selectionInitialized = true;
            navigationVerified = true;
            return true;
        }
        if (readmeScenario && !readmePanelScenario) {
            if (!prepared || applet.loading || applet.costLoading || applet.providers.length !== 3)
                return false;
            if (scenario === "readme-sessions")
                return applet.sessionsSelected && !applet.sessionsLoading && applet.sessions.length === 4;
            if (scenario === "readme-spend")
                return applet.spendSelected && applet.spendProviderCosts().length === 2;
            if (scenario === "readme-codex")
                return applet.selectedProviderID === "codex" && !!applet.tokenCosts.codex;
            return applet.overviewSelected;
        }
        if (settingsScenario)
            return settingsReady();
        return popupReady();
    }

    // Keep page checks in separate functions. Analyzing them all in
    // scenarioReady exhausted memory in qmllint on a 4 GiB machine.
    function settingsReady() {
        var preview = configurationPreview.item as SettingsPreview;
        if (preview === null || !preview.ready)
            return false;

        function generalReady() {
            if (!navigationVerified) {
                var managed = findItem(preview.page, "managedCliController");
                verifyScenario(managed !== null, "General must expose the managed CLI controller");
                if (scenario.indexOf("settings-general-updates") === 0 && settingsBehaviorStep === 0) {
                    if (managed.busy) return false;
                    settingsCommandSerial = managed.serial;
                    applet.Plasmoid.configuration.managedCliRevision += 1;
                    settingsBehaviorStep = 1;
                    return false;
                }
                if (scenario.indexOf("settings-general-updates") === 0 && settingsBehaviorStep === 1) {
                    if (managed.serial === settingsCommandSerial || managed.busy) return false;
                    verifyScenario(managed.activeAction === "status",
                        "General must refresh installed versions after a background managed CLI change");
                    settingsBehaviorStep = 2;
                }
                verifyGeneralDefaults(preview.page);
                preview.page.cfg_commandPath = "/home/demo/.local/share/codexbar-plasma/cli/current/codexbar";
                managed.retire();
                managed.activeAction = "status";
                managed.activeSource = "synthetic-managed";
                managed.accept("synthetic-managed", {"exit code": 0, stdout: JSON.stringify({
                    status: "ready", version: "0.61.0", previous: "0.60.4", path: preview.page.cfg_commandPath})});
                verifyScenario(managed.selected && preview.page.cfg_cliAutomaticUpdates,
                    "Managed CLI selection must keep automatic updates enabled by default");
                var releaseChecker = findItem(preview.page, "cliReleaseController");
                verifyScenario(releaseChecker !== null, "General must expose CLI release checks");
                releaseChecker.activeSource = "synthetic-release";
                releaseChecker.accept("synthetic-release", {"exit code": 0, stdout: JSON.stringify({
                    status: "available", version: "0.61.0", path: preview.page.cfg_commandPath,
                    manager: "managed", latest: "0.62.0", tag: "v0.62.0"})});
                if (scenario.indexOf("settings-general-updates") === 0) {
                    findItem(preview.page, "widgetUpdatesDisclosure").clicked();
                    findItem(preview.page, "cliUpdatesDisclosure").clicked();
                    preview.page.cfg_identifiedTokensEnabled = true;
                    var rollback = findItem(preview.page, "rollbackManagedCliButton");
                    rollback.clicked();
                    verifyScenario(managed.activeSource.indexOf("--expected-previous '0.60.4'") >= 0,
                        "rollback must send the version displayed by its button");
                    managed.accept(managed.activeSource, {"exit code": 0, stdout: JSON.stringify({
                        status: "stale", version: "0.62.0", previous: "0.61.0", path: preview.page.cfg_commandPath})});
                    verifyScenario(rollback.text.indexOf("0.61.0") >= 0 && managed.result.status === "stale",
                        "a stale rollback must refresh the displayed target and explain why it did not restore");
                    verifyScenario(managed.statusText.indexOf("0.62.0") >= 0 && !releaseChecker.checked,
                        "a stale rollback must show the current version and invalidate older release feedback");
                }
                navigationVerified = true;
                return false;
            } else {
                var generalForm = findItem(preview.page, "generalSettingsForm");
                verifyScenario(generalForm !== null, "General form must be available");
                var formPosition = generalForm.mapToItem(preview.page, 0, 0);
                verifyScenario(formPosition.x >= -1 && formPosition.x + generalForm.width <= preview.page.width + 1,
                    "General form exceeds the settings viewport: " + formPosition.x + " + "
                    + generalForm.width + " > " + preview.page.width);
                var pendingLabels = [generalForm];
                while (pendingLabels.length > 0) {
                    var generalItem = pendingLabels.pop();
                    if (!generalItem.visible) continue;
                    if (generalItem.toString().indexOf("PlainControlsLabel") >= 0) {
                        var labelPosition = generalItem.mapToItem(preview, 0, 0);
                        verifyScenario(labelPosition.x >= -1 && labelPosition.x + generalItem.width <= preview.width + 1,
                            "General text exceeds the viewport: " + generalItem.text + " ("
                            + labelPosition.x + " + " + generalItem.width + " > " + preview.width + ")");
                    }
                    var generalChildren = generalItem.children || [];
                    for (var childIndex = 0; childIndex < generalChildren.length; childIndex++)
                        pendingLabels.push(generalChildren[childIndex]);
                }
            }
            return true;
        }

        function providersReady() {
            if (scenario === "settings-providers-linux-setup") {
                var guidancePage = preview.page;
                if (!guidancePage.providerByID("azureopenai") || guidancePage.providerSourcesLoading) return false;
                if (!navigationVerified) {
                    guidancePage.selectedProviderID = "azureopenai";
                    findItem(guidancePage, "providerSettingsToggle").expanded = true;
                    navigationVerified = true;
                    return false;
                }
                verifyScenario(hasVisibleText(guidancePage, "potentially billable validation request")
                    && hasVisibleText(guidancePage, i18n("Required input: %1 (%2)", "api-key", "AZURE_OPENAI_API_KEY"))
                    && hasVisibleText(guidancePage, i18n("Required input: %1 (%2)", "endpoint", "AZURE_OPENAI_ENDPOINT"))
                    && hasVisibleText(guidancePage, i18n("Required input: %1 (%2)", "deployment", "AZURE_OPENAI_DEPLOYMENT_NAME")),
                    "Azure OpenAI setup must explain the request and all three prerequisites");
                return true;
            } else if (scenario.indexOf("settings-providers-0840") === 0) {
                var setupPage = preview.page;
                if (setupPage.providers.length !== 4 || setupPage.loading || setupPage.providerSourcesLoading) return false;
                var setupTarget = scenario.endsWith("-keys") ? "siliconflow"
                    : scenario.endsWith("-cookie") ? "workbuddy" : "claudeplatform";
                if (!navigationVerified) {
                    setupPage.selectedProviderID = setupTarget;
                    navigationVerified = true;
                    return false;
                }
                // Check every provider even though each capture selects only one.
                for (var setupID of ["siliconflow", "tripo", "workbuddy", "claudeplatform"]) {
                    var setupAction = setupID === "claudeplatform" ? "import-session"
                        : setupID === "workbuddy" ? "set-cookie" : "set-api-key";
                    verifyScenario(setupPage.providerActionRows(setupPage.providerByID(setupID)).some(function(row) {
                        return row.action === setupAction && row.enabled;
                    }), "missing 0.84.0 action for " + setupID);
                }
                verifyScenario(hasVisibleText(setupPage, setupTarget === "claudeplatform" ? i18n("Validate and import session…")
                    : setupTarget === "workbuddy" ? i18n("Set cookie…") : i18n("Set API key…")), "setup action is not visible");
                return true;
            } else if (scenario.indexOf("settings-providers-keys") === 0) {
                var keyPage = preview.page;
                if (keyPage.providers.length !== 3 || !keyPage.abliterationChatboxKeySetupSupported) return false;
                var target = scenario.endsWith("soniox") ? "soniox" : "chatbox";
                if (!navigationVerified) {
                    keyPage.selectedProviderID = target;
                    findItem(keyPage, "providerSettingsToggle").expanded = true;
                    navigationVerified = true;
                    return false;
                }
                for (var keyID of ["soniox", "abliteration", "chatbox"]) {
                    verifyScenario(keyPage.supportsApiKeySetup(keyID), "new key setup is missing for " + keyID);
                    verifyScenario(keyPage.providerDocsUrl(keyID).endsWith("/" + keyID + ".md"), "missing key documentation");
                }
                verifyScenario(hasVisibleText(keyPage, target === "chatbox" ? i18n("Set license key…") : i18n("Set API key…")),
                    "key action has incorrect wording");
                verifyScenario(hasVisibleText(keyPage, keyPage.apiKeyPrompt(target)), "key guidance is not visible");
                return true;
            } else if (scenario.indexOf("settings-providers-auth") === 0) {
                var authPage = preview.page;
                var legacy = scenario === "settings-providers-auth-legacy";
                if (authPage.providers.length !== 7 || !authPage.providerSourceSetupSupported || authPage.providerSourcesLoading) return false;
                var authBox = findItem(authPage, "providerSourceBox");
                var authSave = findItem(authPage, "providerSourceSaveButton");
                if (providerAuthenticationStep === 0) {
                    authPage.selectedProviderID = "openrouter";
                    findItem(authPage, "providerSettingsToggle").expanded = true;
                    providerAuthenticationStep = 1;
                    return false;
                }
                if (providerAuthenticationStep === 1) {
                    verifyScenario(authBox.count === (legacy ? 5 : 2) && authBox.currentText === i18n("Automatic") && !authSave.enabled,
                        "inventory source choices or initial selection are incorrect");
                    verifyScenario(authPage.supportsApiKeySetup("openrouter")
                        && authPage.supportsApiKeySetup("moonshot") === legacy
                        && !authPage.supportsApiKeySetup("flora") && !authPage.supportsApiKeySetup("future-provider"),
                        "inventory API-key flags bypassed the curated Linux gates");
                    authBox.currentIndex = legacy ? 1 : 0;
                    authBox.activated(authBox.currentIndex);
                    authPage.updateProviderEnabled("moonshot", true);
                    providerAuthenticationStep = 2;
                    return false;
                }
                if (providerAuthenticationStep === 2) {
                    verifyScenario(authBox.currentIndex === (legacy ? 1 : 0),
                        "an unrelated provider reply cleared the unsaved source choice");
                    authSave.clicked();
                    providerAuthenticationStep = 3;
                    return false;
                }
                if (providerAuthenticationStep === 3) {
                    if (authPage.isPending("openrouter") || authPage.statusText.length === 0) return false;
                    verifyScenario(authPage.errorText.length === 0 && authBox.currentText === "API" && !authSave.enabled,
                        "the source writer did not use the selected inventory mode");
                    authPage.reload(true);
                    providerAuthenticationStep = 30;
                    return false;
                }
                if (providerAuthenticationStep === 30) {
                    if (authPage.loading || authPage.providerSourcesLoading) return false;
                    verifyScenario(authBox.currentText === "API" && !authSave.enabled,
                        "reload did not restore the source confirmed by the CLI");
                    authPage.statusText = "";
                    authPage.selectedProviderID = "helmcode";
                    providerAuthenticationStep = 4;
                    return false;
                }
                var legacyModes = ["auto", "api", "cli", "oauth", "web"];
                if (providerAuthenticationStep === 4) {
                    verifyScenario(JSON.stringify(authPage.selectedProviderSourceModes)
                        === JSON.stringify(legacy ? legacyModes : ["auto", "web"])
                        && authBox.count === (legacy ? 5 : 2) && authBox.currentText === i18n("Automatic")
                        && authBox.textAt(0) === i18n("Automatic")
                        && authBox.textAt(legacy ? 4 : 1) === i18n("Web"),
                        "Helmcode selection retained another provider's mode values or unsaved choice");
                    authBox.currentIndex = legacy ? 4 : 1;
                    authPage.selectedProviderID = "copilot";
                    providerAuthenticationStep = 5;
                    return false;
                }
                verifyScenario(JSON.stringify(authPage.selectedProviderSourceModes)
                    === JSON.stringify(legacy ? legacyModes : ["api", "auto"])
                    && authBox.count === (legacy ? 5 : 2) && authBox.currentText === i18n("Automatic")
                    && authBox.textAt(legacy ? 1 : 0) === "API"
                    && authBox.textAt(legacy ? 0 : 1) === i18n("Automatic"),
                    "Copilot selection retained another provider's mode values or unsaved choice");
                var hints = authPage.providerSettingsRows(authPage.selectedProvider).map(function(row) { return row.value; });
                verifyScenario((hints.indexOf("COPILOT_API_TOKEN") >= 0) === !legacy
                    && (hints.indexOf("GitHub accounts") >= 0) === !legacy
                    && (hints.indexOf("codexbar config login --provider copilot") >= 0) === !legacy,
                    "read-only authentication hints are missing or fabricated for the legacy CLI");
                return true;
            } else {
                var providersPage = preview.page;
                if (scenario === "settings-providers-error") {
                    if (providersPage.errorText.length === 0 || providersPage.providers.length !== 0
                            || providersPage.loading)
                        return false;
                    var failedMessage = findItem(providersPage, "providerListFailedMessage");
                    verifyScenario(failedMessage !== null && failedMessage.visible
                        && failedMessage.helpfulAction !== null && failedMessage.helpfulAction.enabled,
                        "A failed provider list must offer an enabled Reload placeholder");
                    return true;
                }
                if (providersPage.providers.length !== 12)
                    return false;
                if (!providersPage.providerSourceSetupSupported || providersPage.providerSourcesLoading)
                    return false;
                var sourceBox = findItem(providersPage, "providerSourceBox");
                var sourceSave = findItem(providersPage, "providerSourceSaveButton");
                verifyScenario(sourceBox !== null && sourceSave !== null
                    && sourceBox.currentText === i18n("Automatic") && !sourceSave.enabled,
                    "Provider source selection must show the saved CLI value");
                if (scenario === "settings-providers-default")
                    return true;
                if (scenario === "settings-providers-wide") {
                    var providerList = findItem(providersPage, "providerListScroll");
                    var providerDetail = findItem(providersPage, "selectedProviderSurface");
                    if (!providerDetail.visible) {
                        providersPage.selectedProviderID = "codex";
                        return false;
                    }
                    var listBottom = providerList.mapToItem(providersPage, 0, providerList.height).y;
                    var detailBottom = providerDetail.mapToItem(providersPage, 0, providerDetail.height).y;
                    verifyScenario(Math.abs(listBottom - detailBottom) <= 1
                        && providersPage.flickable.contentHeight <= providersPage.flickable.height + 1,
                        "Side-by-side provider panes must share the visible page height without scrolling");
                    verifyScenario(providerDetail.width <= Kirigami.Units.gridUnit * 44 + 1,
                        "Provider details must keep a readable width in wide windows");
                    return true;
                }
                if (!navigationVerified) {
                    var settingsToggle = findItem(providersPage, "providerSettingsToggle");
                    verifyScenario(settingsToggle !== null, "Providers must expose the provider settings toggle");
                    providersPage.selectedProviderID = "codex";
                    settingsToggle.expanded = true;
                    providersPage.loadProviderSettings("codex");
                    navigationVerified = true;
                    return false;
                }
                return !providersPage.providerDiagnosticLoadingFor("codex")
                    && providersPage.providerDiagnosticFor("codex") !== null;
            }
        }

        function otherSettingsReady() {
            if (scenario.indexOf("settings-diagnostics") === 0 && !navigationVerified) {
                var widgetVersionLabel = findItem(preview.page, "widgetVersionLabel");
                verifyScenario(widgetVersionLabel !== null
                    && widgetVersionLabel.text === String(applet.Plasmoid.metaData.version),
                    "Diagnostics must display the installed widget version");
                var commandPathField = findItem(preview.page, "commandPathField");
                verifyScenario(commandPathField !== null
                    && commandPathField.Accessible.name.length > 0
                    && commandPathField.parent.Kirigami.FormData.buddyFor === commandPathField,
                    "Diagnostics must label the command path and target the field with its label");
                preview.page.cfg_commandPath = "/home/demo/.local/share/codexbar-plasma/cli/current/codexbar";
                var versions = findItem(preview.page, "cliVersionsController");
                verifyScenario(versions !== null, "Diagnostics must expose the local versions controller");
                versions.activeSource = "synthetic-versions";
                versions.accept("synthetic-versions", {"exit code": 0, stdout: JSON.stringify({
                    status: "local", version: "0.73.0",
                    path: "/home/demo/.local/share/codexbar-plasma/cli/current/codexbar", manager: "managed"})});
                if (scenario === "settings-diagnostics-error") {
                    preview.page.diagnosticOutput = JSON.stringify([{provider: "codex", source: "cli",
                        auth: {configured: true, modes: ["oauth"]}, fetchAttempts: [{status: "timeout"}]}], null, 2);
                    preview.page.diagnosticError = "Synthetic provider timeout. Try again.";
                }
                preview.page.collectSupportReport();
                navigationVerified = true;
                return false;
            }
            if (scenario.indexOf("settings-diagnostics") === 0) {
                if (preview.page.supportBusy) return false;
                var commandField = findItem(preview.page, "commandPathField");
                var pathRowBounds = commandField.parent.mapToItem(preview.page, 0, 0);
                verifyScenario(pathRowBounds.x >= -1
                    && pathRowBounds.x + commandField.parent.width <= preview.page.width + 1
                    && commandField.parent.width <= Kirigami.Units.gridUnit * 24 + 1,
                    "Diagnostics must keep the command path and Use PATH inside the page");
                verifyScenario(preview.page.supportFacts.valid, "support report did not accept the synthetic offline facts");
                verifyScenario(preview.page.supportReport.indexOf("0.73.0") >= 0
                    && preview.page.supportReport.indexOf("codex, claude") >= 0
                    && preview.page.supportReport.indexOf("/home/demo") < 0
                    && preview.page.supportReport.indexOf("synthetic-private-home") < 0
                    && preview.page.supportReport.indexOf("/usr/bin/codexbar") < 0,
                    "support report must include allowlisted facts and omit filesystem paths");
                var copyReport = findItem(preview.page, "copySupportReportButton");
                verifyScenario(copyReport !== null && copyReport.enabled, "support report has no ready copy action");
                var reportViewport = findItem(preview.page, "supportReportScrollView");
                verifyScenario(reportViewport !== null && reportViewport.clip
                    && reportViewport.height <= Kirigami.Units.gridUnit * 14 + 1,
                    "support preview must clip its scrollable text before other form sections");
                if (scenario !== "settings-diagnostics-narrow") {
                    var reportPreview = findItem(preview.page, "supportPreviewDisclosure");
                    if (reportPreview !== null) reportPreview.expanded = true;
                }
            }
            if (scenario.indexOf("settings-popup") === 0 && !navigationVerified) {
                var savedSections = JSON.stringify([
                    {provider: "codex", section: "v1:" + Qt.md5("Generic details")},
                    {provider: "codex", section: "v1:" + Qt.md5("Older section")},
                    {provider: "claude", section: "v1:" + Qt.md5("Generic details")}
                ]);
                preview.page.cfg_popupHiddenDetailSections = savedSections;
                var hiddenDisclosure = findItem(preview.page, "hiddenItemsDisclosure");
                verifyScenario(hiddenDisclosure !== null && !hiddenDisclosure.expanded,
                    "hidden item restore actions must start collapsed");
                var restoreAll = findItem(preview.page, "restoreProviderDetailSectionsButton");
                verifyScenario(restoreAll !== null, "hidden provider sections have no restore action");
                verifyScenario(!restoreAll.visible, "collapsed hidden items expose restore actions");
                hiddenDisclosure.clicked();
                verifyScenario(restoreAll.visible && preview.page.cfg_popupHiddenDetailSections === savedSections,
                    "expanding hidden items must reveal actions without changing pending values");
                restoreAll.clicked();
                verifyScenario(preview.page.hiddenDetailProviders.length === 1
                    && preview.page.hiddenDetailProviders[0] === "claude",
                    "restore all did not clear only the chosen provider");
                verifyScenario(applet.Plasmoid.configuration.popupHiddenDetailSections === "",
                    "settings restore saved before Apply");
                var pendingSections = preview.page.cfg_popupHiddenDetailSections;
                hiddenDisclosure.clicked();
                verifyScenario(!hiddenDisclosure.expanded
                    && preview.page.cfg_popupHiddenDetailSections === pendingSections,
                    "collapsing hidden items lost a pending restore");
                preview.page.cfg_popupHiddenDetailSections = savedSections;
                navigationVerified = true;
                return false;
            }
            if (scenario.indexOf("settings-ai-insights") === 0) {
                var insightsPage = preview.page;
                if (!navigationVerified) {
                    verifyScenario(!insightsPage.cfg_aiInsightsEnabled && insightsPage.cfg_aiInsightsIntervalHours === 0
                        && insightsPage.cfg_aiInsightsModel === "" && insightsPage.keyStatus === "",
                        "AI Insights must default to disabled, manual, without a model or wallet lookup");
                    insightsPage.cfg_aiInsightsEnabled = true;
                    insightsPage.cfg_aiInsightsModel = "llama3.2:3b";
                    insightsPage.selectProvider("openrouter");
                    verifyScenario(insightsPage.cfg_aiInsightsModel === "",
                        "a model must not carry over to another AI provider");
                    insightsPage.selectProvider("ollama");
                    verifyScenario(insightsPage.cfg_aiInsightsModel === "llama3.2:3b",
                        "switching back must restore the provider's model");
                    insightsPage.selectProvider("openrouter");
                    navigationVerified = true;
                    return false;
                }
                // The synthetic helper answers the local wallet lookup only;
                // the wide scenario shows the longer stored-key row.
                var keyExpected = scenario === "settings-ai-insights" || scenario === "settings-ai-insights-stored-narrow" ? "present" : "absent";
                if (insightsPage.keyStatus !== keyExpected || insightsPage.busy)
                    return false;
                var keyRow = findItem(insightsPage, "aiInsightsKeyRow");
                verifyScenario(keyRow !== null && keyRow.width <= Kirigami.Units.gridUnit * 24 + 1,
                    "the API key row must stay within the form width so the form does not shift");
                var keyPosition = keyRow.mapToItem(insightsPage, 0, 0);
                verifyScenario(keyPosition.x >= 0 && keyPosition.x + keyRow.width <= insightsPage.width + 1,
                    "the API key controls exceed the settings viewport");
                if (scenario !== "settings-ai-insights")
                    return true;
                // A long model list must open as a bounded, scrolling menu.
                var modelCombo = findItem(insightsPage, "aiInsightsModelCombo");
                if (insightsPage.availableModels.length === 0) {
                    insightsPage.run("models");
                    return false;
                }
                if (settingsBehaviorStep === 0) {
                    verifyScenario(insightsPage.actionText.length > 0, "the model listing has no verdict");
                    insightsPage.cfg_aiInsightsModel = "unlisted-model";
                    verifyScenario(insightsPage.actionText === "", "a model edit retained the old verdict");
                    verifyScenario(insightsPage.run("models"), "a second model listing did not start");
                    var retiredSource = insightsPage.activeSource;
                    insightsPage.cfg_aiInsightsEnabled = false;
                    verifyScenario(!insightsPage.busy && !insightsPage.run("models"),
                        "disabled settings kept or started a helper");
                    insightsPage.accept(retiredSource, {stdout: JSON.stringify({status: "ok", models: []})});
                    verifyScenario(insightsPage.actionText === "", "disabled settings accepted a late verdict");
                    insightsPage.cfg_aiInsightsModel = "";
                    insightsPage.cfg_aiInsightsEnabled = true;
                    settingsBehaviorStep++;
                    return false;
                }
                if (!modelCombo.popup.opened) {
                    modelCombo.popup.open();
                    return false;
                }
                verifyScenario(insightsPage.availableModels.length > 16
                    && modelCombo.popup.height <= Kirigami.Units.gridUnit * 16 + 1,
                    "the model list must not grow past its height cap");
                return true;
            }
            if (scenario.indexOf("settings-panel") === 0 && !navigationVerified) {
                verifySettingsPanelPreview(preview.page);
                if (scenario === "settings-panel-advanced") {
                    preview.page.advancedExpanded = true;
                    preview.page.cfg_panelQuotaLane = "secondary";
                    preview.page.cfg_panelVisibilityRules = '{"meters":{"condition":"usageAtLeast","usedPercent":70}}';
                    preview.page.cfg_showPercentInPanel = true;
                    findItem(preview.page, "panelSettingsPreview").scenario = "nearLimit";
                } else if (scenario === "settings-panel-narrow") {
                    preview.page.additionalExpanded = true;
                    preview.page.cfg_showProviderInPanel = true;
                    preview.page.cfg_showPercentInPanel = true;
                    preview.page.cfg_showCreditsInPanel = true;
                } else if (scenario === "settings-panel-information") {
                    preview.page.additionalExpanded = true;
                    preview.page.cfg_showPercentInPanel = true;
                } else if (scenario === "settings-panel-scrolled") {
                    preview.page.additionalExpanded = true;
                    preview.page.advancedExpanded = true;
                    preview.page.cfg_showPercentInPanel = true;
                }
                navigationVerified = true;
                return false;
            }
            if (scenario.indexOf("settings-panel") === 0) {
                if (scenario === "settings-panel-scrolled") {
                    var endY = preview.page.flickable.contentHeight - preview.page.flickable.height;
                    if (preview.page.flickable.contentY < endY - 1) {
                        preview.page.flickable.contentY = endY;
                        return false;
                    }
                    var pinnedPreview = findItem(preview.page, "panelSettingsPreview");
                    var previewTop = pinnedPreview.mapToItem(preview.page, 0, 0).y;
                    verifyScenario(previewTop >= 0 && previewTop + pinnedPreview.height <= preview.page.height,
                        "panel preview disappeared while scrolling the advanced options");
                }
                var tracks = namedItems(preview.page, "panelMeterTrack");
                var renderer = findItem(preview.page, "panelPreviewRenderer");
                var expectedTracks = scenario === "settings-panel-advanced" ? 2 : 4;
                verifyScenario(tracks.length === expectedTracks, "settings preview lost its quota capsules");
                for (var i = 0; i < tracks.length; i++) {
                    var end = tracks[i].mapToItem(renderer, tracks[i].width, tracks[i].height);
                    verifyScenario(tracks[i].width > 0 && tracks[i].height >= 3
                        && end.x <= renderer.width + 1 && end.y <= renderer.height + 1,
                        "settings preview clipped a quota capsule");
                }
                var labels = namedItems(preview.page, "panelProviderText").filter(function(item) { return item.visible; });
                if (preview.page.cfg_showPercentInPanel) {
                    verifyScenario(renderer.inlinePrimaryText && !renderer.showPrimaryIdentity && labels.length === 1,
                        "settings preview did not group selected text with its meter");
                    var label = labels[0];
                    verifyScenario(label.width > 0 && label.mapToItem(renderer, label.width, 0).x <= renderer.width + 1,
                        "settings preview clipped the selected provider text");
                }
            }
            return true;
        }

        if (scenario.indexOf("settings-general") === 0)
            return generalReady();
        if (scenario.indexOf("settings-providers") === 0)
            return providersReady();
        return otherSettingsReady();
    }

    function popupReady() {
        if (scenario === "provider-settings") {
            var page = providerSettingsPage;
            if (!page || page.loading || page.providers.length !== 5)
                return false;
            if (!navigationVerified) {
                var bar = findItem(page, "providerFilterBar");
                var search = findItem(page, "providerSearchField");
                var serial = page.commandRunSerial;
                var selected = page.selectedProviderID;
                bar.setCurrentIndex(1);
                verifyScenario(page.visibleProviders.length === 2, "enabled provider filter failed");
                bar.setCurrentIndex(2);
                verifyScenario(page.visibleProviders.length === 3, "disabled provider filter failed");
                search.text = "missing-provider";
                verifyScenario(page.visibleProviders.length === 0, "empty provider search failed");
                page.clearProviderFilters();
                verifyScenario(page.visibleProviders.length === 5 && page.selectedProviderID === selected
                    && page.commandRunSerial === serial, "filters changed provider selection or executed a command");
                bar.setCurrentIndex(1);
                navigationVerified = true;
            }
            return true;
        }
        if (scenario === "tabs-icon-only") {
            if (!prepared || applet.loading || applet.providers.length === 0)
                return false;
            if (!navigationVerified) {
                var iconNavigation = findItem(applet.fullRepresentationItem, "popupTabStrip");
                var providerFocus = iconNavigation.focusableTabs(iconNavigation.selectedTab)
                    .filter(function(item) { return item.parent && item.parent.modelData; })[0];
                verifyScenario(providerFocus !== undefined, "icon-only provider tab is missing");
                providerFocus.forceActiveFocus(Qt.TabFocusReason);
                navigationTooltip = findToolTip(providerFocus.parent);
                var iconProvider = providerFocus.parent.modelData;
                verifyScenario(navigationTooltip !== null && navigationTooltip.plainText
                    === [iconProvider.title, applet.switcherDescription(iconProvider)]
                        .filter(function(part) { return part.length > 0; }).join("\n"),
                    "icon-only tab lost its provider name or quota description");
                navigationVerified = true;
            }
            return navigationTooltip.visible;
        }
        if (scenario === "tabs-overflow") {
            if (!prepared || applet.providers.length !== 10)
                return false;
            var strip = findItem(applet.fullRepresentationItem, "providerTabsFlickable");
            var next = findItem(applet.fullRepresentationItem, "nextTabsButton");
            if (!strip || !strip.interactive || !next || !next.visible)
                return false;
            if (!navigationVerified) {
                verifyTabNavigation();
                return false;
            }
            if (!navigationTooltipVerified) {
                if (!navigationTooltip.visible)
                    return false;
                var navigation = findItem(applet.fullRepresentationItem, "popupTabStrip");
                var target = providerTabWidths[1].tab;
                var targetControl = target.nextItemInFocusChain(true);
                targetControl.Accessible.pressAction();
                var targetX = targetControl.mapToItem(strip, 0, 0).x;
                verifyScenario(applet.selectedProviderID === target.modelData.provider && targetControl.activeFocus
                    && targetX >= -1 && targetX + targetControl.width <= strip.width + 1,
                    "an accessibility action did not reveal the targeted provider tab");
                var overviewControl = navigation.focusableTabs(targetControl)[0];
                overviewControl.Accessible.pressAction();
                verifyScenario(applet.overviewSelected && overviewControl.activeFocus && strip.contentX === 0,
                    "an accessibility action did not reveal Overview immediately");
                navigationTooltipVerified = true;
                applet.fullRepresentationItem.forceActiveFocus(Qt.OtherFocusReason);
            }
            if (!verifyProviderTabSelectionWidths())
                return false;
            if (applet.overviewProviderIDsRaw.length === 0) {
                applet.Plasmoid.configuration.overviewProviderIDs = applet.providers
                    .map(function(provider) { return provider.provider; }).join(",");
                return false;
            }
            return verifyManualOverview();
        }
        if (scenario === "loading")
            return applet.loading && applet.providers.length === 0;
        if (applet.loading || applet.costLoading || applet.providers.length !== expectedProviderCount)
            return false;
        var codex = applet.providers[applet.providerIndexForID("codex")];
        var claude = applet.providers[applet.providerIndexForID("claude")];
        if (!codex || codex.rows.length !== (scenario === "monthly-allowance" ? 3 : 2) || codex.error.length > 0)
            return false;
        if (panelAppearanceScenario) {
            if (scenario === "estimated-panel" || scenario === "unknown-panel") {
                if (!compactPanelItem) return false;
                var confidenceMarkers = namedItems(compactPanelItem, "panelConfidenceMarker").filter(function(item) { return item.visible; });
                verifyScenario(confidenceMarkers.length === 1 && confidenceMarkers[0].text === (scenario === "unknown-panel" ? "?" : "~"),
                    "non-exact meter lost its visible confidence marker");
                var percent = i18n("%1% %2", 95, i18n("used"));
                var qualified = scenario === "unknown-panel"
                    ? i18n("%1 (confidence unknown)", percent) : i18n("%1 (estimated)", percent);
                verifyScenario(applet.panelMeterDescription(codex).indexOf(qualified) >= 0,
                    "non-exact panel tooltip is unqualified");
            }
            if (scenario === "percent-only-panel") {
                if (!compactPanelItem) return false;
                var limitedMarkers = namedItems(compactPanelItem, "panelConfidenceMarker").filter(function(item) { return item.visible; });
                verifyScenario(limitedMarkers.length === 0,
                    "percent-only meter unexpectedly shows a confidence marker");
                var note = i18n("The source provides usage percentages; some details may be unavailable.");
                verifyScenario(applet.panelProviderToolTipText(claude).split(note).length === 2,
                    "percent-only provider tooltip must explain missing details exactly once");
                var claudeMeters = namedItems(compactPanelItem, "panelProviderMeter").filter(function(item) {
                    return item.visible && item.modelData.provider === "claude";
                });
                verifyScenario(claudeMeters.length === 1 && claudeMeters[0].Accessible.description.split(note).length === 2,
                    "percent-only accessible description must explain missing details exactly once");
            }
            var expectedClaudeRows = scenario === "panel-dual-edge" ? 1 : 2;
            if (expectedProviderCount >= 2 && (!claude || claude.error.length > 0 || claude.rows.length !== expectedClaudeRows))
                return false;
            verifyScenario(applet.providers === panelUsageSnapshot, "panel preset reloaded usage");
            verifyScenario(applet.minimalPanel === !standardPanelScenario, "panel style did not reach the renderer");
            if (panelInformationScenario) {
                if (!compactPanelItem) return false;
                var labels = namedItems(compactPanelItem, "panelProviderText").filter(function(item) { return item.visible; });
                verifyScenario(compactPanelItem.inlinePrimaryText && !compactPanelItem.showPrimaryIdentity && labels.length === 1,
                    "selected panel text duplicated or lost its provider identity");
                verifyScenario(labels[0].text === applet.compactText() && labels[0].width > 0,
                    "selected panel text is missing");
                verifyCapsulePanel();
            } else {
                verifyScenario(applet.compactText() === "", "minimal preset left panel text visible");
            }
            return panelPreview.item !== null && applet.compactProviders().length === expectedProviderCount;
        }
        if (panelDefaultsScenario) {
            if (prepared)
                verifyScenario(applet.providers === panelUsageSnapshot, "panel defaults reloaded usage");
            return prepared && panelPreview.item !== null && applet.compactText() === ""
                && applet.compactProviders().length === expectedProviderCount;
        }
        if (!claude)
            return false;
        if (scenario === "partial-error")
            return applet.selectedProviderID === "claude" && claude.error.indexOf("Synthetic provider timeout") >= 0;
        if (claude.error.length > 0 || claude.rows.length !== 2)
            return false;
        if (scenario === "popup-cost-refresh-error")
            return verifyCostRefreshError();
        if (scenario === "popup-cost-missing-tokens" || scenario === "popup-cost-partial-models")
            return verifyCostCoverage();
        if (scenario.indexOf("popup-cost-") === 0)
            return applet.selectedProviderID === "codex" && verifyCostDetails();
        if (scenario === "subscription-dates")
            return applet.selectedProviderID === "codex" && verifySubscriptionDates();
        if (scenario === "estimated-usage") {
            verifyScenario(codex.rows[0].dataConfidence === "estimated", "confidence disappeared in the root adapter");
            verifyScenario(applet.quotaSeverity(codex.rows[0]) === "" && applet.quotaWarningMarkers(codex.rows[0]).length === 0,
                "estimated quota gained warning colours or threshold markers");
            verifyScenario(applet.autoSelectedProviderIndex(applet.providers) === applet.providerIndexForID("claude"),
                "estimated quota won automatic selection");
            verifyScenario(applet.notificationObservations().filter(function(item) { return item.providerID === "codex"; })[0].rows[0].dataConfidence === "estimated",
                "notification adapter discarded confidence");
            return applet.selectedProviderID === "codex"
                && hasVisibleText(applet.fullRepresentationItem, i18n("%1 (estimated)", i18n("%1% %2", 95, i18n("used"))))
                && hasVisibleText(applet.fullRepresentationItem, i18n("This value is a usage estimate. It does not show a measured account quota."));
        }
        if (scenario === "percent-only-usage" || scenario === "percent-only-pace") {
            verifyScenario(claude.rows[0].dataConfidence === "percentOnly", "limited confidence disappeared in the root adapter");
            verifyScenario(applet.quotaSeverity(claude.rows[1]) === "" && applet.quotaWarningMarkers(claude.rows[1]).length === 0,
                "limited-detail quota gained warning colours or threshold markers");
            var claudeObservation = applet.notificationObservations().filter(function(item) { return item.providerID === "claude"; })[0];
            verifyScenario(claudeObservation.rows[0].dataConfidence === "percentOnly",
                "notification adapter discarded limited confidence");
            verifyScenario(applet.resetTextForRow(claude.rows[0]) === i18n("Reset time unavailable") && applet.resetTextForRow(claude.rows[1]).length > 0,
                "reported weekly reset disappeared or missing session reset was not explained");
            if (scenario === "percent-only-pace") {
                verifyScenario(applet.paceMarkerPercent(claude.rows[1]) === 43,
                    "reported pace marker disappeared");
                verifyScenario(applet.runOutTextForRow(claude.rows[1]).length > 0 && claudeObservation.rows[1].paceActive === false,
                    "reported panel ETA disappeared or enabled automated pace warnings");
                verifyScenario(hasVisibleText(applet.fullRepresentationItem, applet.usagePaceText(claude.rows[1])),
                    "reported pace summary disappeared");
                if (!navigationVerified) {
                    applet.Plasmoid.configuration.privacyMode = true;
                    navigationVerified = true;
                    return false;
                }
                var privateClaude = applet.providerPresentation(claude);
                verifyScenario(privateClaude.rows[1].pace.length > 0
                    && hasVisibleText(applet.fullRepresentationItem, applet.usagePaceText(privateClaude.rows[1]))
                    && !hasVisibleText(applet.fullRepresentationItem, "demo@example.com"),
                    "private popup lost structured pace or exposed account identity");
            } else {
                verifyScenario(applet.usagePaceText(claude.rows[1]) === "", "missing forecast was invented");
            }
            return applet.selectedProviderID === "claude"
                && hasVisibleText(applet.fullRepresentationItem, i18n("%1% %2", 0, i18n("used")))
                && hasVisibleText(applet.fullRepresentationItem, i18n("%1% %2", scenario === "percent-only-pace" ? 80 : 100, i18n("used")))
                && hasVisibleText(applet.fullRepresentationItem, i18n("Reset time unavailable"))
                && namedItems(applet.fullRepresentationItem, "usageConfidenceLabel").every(function(item) { return !item.visible; });
        }
        if (scenario === "popup-content")
            return verifyPopupContent();
        if (scenario === "popup-hidden-rows")
            return verifyHiddenUsageRows();
        if (scenario === "popup-hidden-sections")
            return verifyHiddenDetailSections();
        if (scenario === "refresh-on-open")
            return verifyRefreshOnOpen();
        if (scenario.indexOf("privacy-") === 0)
            return verifyPrivacy();
        if (scenario.indexOf("localization-") === 0) {
            var language = scenario.substring("localization-".length);
            var expected = {
                it: ["Panoramica", "Sessioni", "1 ora", "2 ore"],
                fr: ["Vue d'ensemble", "Sessions", "1 heure", "2 heures"],
                de: ["Übersicht", "Sitzungen", "1 Stunde", "2 Stunden"],
                es: ["Resumen", "Sesiones", "1 hora", "2 horas"],
                pt_BR: ["Visão geral", "Sessões", "1 hora", "2 horas"]
            }[language];
            verifyScenario(i18n("Overview") === expected[0], "package catalog did not load");
            verifyScenario(i18n("Sessions") === expected[1], "session label did not translate");
            verifyScenario(i18np("%1 hour", "%1 hours", 1) === expected[2], "singular translation failed");
            verifyScenario(i18np("%1 hour", "%1 hours", 2) === expected[3], "plural translation failed");
            if (language === "pt_BR")
                verifyScenario(i18np("%1 hour", "%1 hours", 0) === "0 hora", "Brazilian Portuguese zero form failed");
            var countLabels = {
                it: [["token", "token"], ["richiesta", "richieste"], ["punto", "punti"]],
                fr: [["jeton", "jetons"], ["requête", "requêtes"], ["point", "points"]],
                de: [["Token", "Tokens"], ["Anfrage", "Anfragen"], ["Punkt", "Punkte"]],
                es: [["token", "tokens"], ["solicitud", "solicitudes"], ["punto", "puntos"]],
                pt_BR: [["token", "tokens"], ["requisição", "requisições"], ["ponto", "pontos"]]
            }[language];
            var countUnits = ["tokens", "requests", "points"];
            for (var unitIndex = 0; unitIndex < countUnits.length; unitIndex++) {
                var singular = countLabels[unitIndex][0];
                var plural = countLabels[unitIndex][1];
                var unit = countUnits[unitIndex];
                verifyScenario(applet.usageCountText(0, unit) === "0 "
                    + (language === "fr" || language === "pt_BR" ? singular : plural), "zero count translation failed");
                verifyScenario(applet.dashboardPartText({kind: unit, value: 1}) === "1 " + singular,
                    "singular dashboard count translation failed");
                verifyScenario(applet.usageCountText(2, unit) === "2 " + plural, "plural count translation failed");
                verifyScenario(applet.usageCountText(1000, unit) === "1K " + plural, "compact count translation failed");
                verifyScenario(applet.usageCountText(4294967297, unit) === "4" + Qt.locale().decimalPoint + "3B " + plural,
                    "large count overflowed the plural argument");
            }
            var oneToken = "1 " + countLabels[0][0];
            verifyScenario(applet.costValueLine(1, 1, "USD") === applet.amountString(1, "USD") + " \u00b7 " + oneToken,
                "cost summary lost the singular token count");
            verifyScenario(applet.costLine("Example", 1, 1, "USD") === i18n("%1: %2", "Example",
                applet.amountString(1, "USD") + " \u00b7 " + oneToken), "labeled cost summary lost the singular token count");
            verifyScenario(hasText(applet.fullRepresentationItem, expected[0]), "translated popup label missing");
            if (settingsPreview.status !== Loader.Ready)
                return false;
            verifyScenario(hasText(settingsPreview.item, i18n("Fetch provider service status")),
                "translated settings label missing");
            var sessionLabels = {
                it: ["Attiva", "Inattiva", "Applicazione desktop", "Riga di comando"],
                fr: ["Active", "Inactive", "Application de bureau", "Ligne de commande"],
                de: ["Aktiv", "Inaktiv", "Desktop-Anwendung", "Befehlszeile"],
                es: ["Activa", "Inactiva", "Aplicación de escritorio", "Línea de comandos"],
                pt_BR: ["Ativa", "Inativa", "Aplicativo de desktop", "Linha de comando"]
            }[language];
            if (localizationStep === 0) {
                if (!applet.overviewSelected)
                    return false;
                applet.openProviderFromPanel("codex");
                localizationStep = 1;
                return false;
            }
            if (localizationStep === 1) {
                if (applet.selectedProviderID !== "codex")
                    return false;
                var expectedPace = i18np("%1 percentage point above expected", "%1 percentage points above expected", 13) + " \u00b7 "
                    + i18n("Expected so far: %1%", 30) + " \u00b7 "
                    + i18n("Limit expected in %1", expected[2]);
                verifyScenario(codex.rows[0].pace === expectedPace, "pace summary did not translate");
                if (!hasText(applet.fullRepresentationItem, expectedPace))
                    return false;
                applet.selectGlobalView("sessions");
                localizationStep = 2;
                return false;
            }
            if (!applet.sessionsSelected || applet.sessionsLoading || applet.sessions.length !== 2)
                return false;
            for (var labelIndex = 0; labelIndex < 2; labelIndex++) {
                if (!hasText(applet.fullRepresentationItem, sessionLabels[labelIndex]))
                    return false;
            }
            var cardLabels = findItem(applet.fullRepresentationItem, "sessionsView").labels;
            verifyScenario(cardLabels.sessionSourceText("desktopApp") === sessionLabels[2], "desktop source did not translate");
            verifyScenario(cardLabels.sessionSourceText("cli") === sessionLabels[3], "command line source did not translate");
            return true;
        }
        if (scenario === "legacy-dashboard") {
            if (applet.selectedProviderID !== "codex")
                return false;
            var dashboard = codex.usageDashboard;
            var dashboardSection = findItem(applet.fullRepresentationItem, "usageDashboardSection");
            verifyScenario(dashboard !== null && dashboard.rows.length === 4, "legacy dashboard rows missing");
            verifyScenario(dashboard.kpis.length === 2, "legacy dashboard must exercise both KPI columns");
            verifyScenario(dashboard.kpis[0].value === "0", "legacy dashboard lost explicit zero");
            verifyScenario(dashboard.rows[0].label === "Credits remaining", "legacy label adapter failed");
            verifyScenario(dashboard.rows[1].value === "$1.25 · 1.2K tokens", "legacy period formatting changed");
            verifyScenario(dashboard.rows[2].value === new Array(9).join("Example model ").trim()
                + " (0 requests)", "legacy top model formatting changed");
            var topModel = findItem(dashboardSection, "usageDashboardValue2");
            verifyScenario(topModel !== null && topModel.truncated,
                "the long dashboard value was not elided");
            verifyScenario(topModel.width <= topModel.parent.width / 2 + 1
                && topModel.mapToItem(dashboardSection, topModel.width, 0).x <= dashboardSection.width + 1,
                "the dashboard value escaped the popup width");
            var modelTip = findToolTip(topModel);
            verifyScenario(modelTip !== null && modelTip.plainText === topModel.text,
                "the elided dashboard value lost its complete text");
            verifyScenario(claude.usageDashboard === null && claude.providerDetails.length === 1,
                "legacy dashboard overrode generic details");
            return dashboardSection !== null && dashboardSection.visible && dashboardSection.rows.length === 4;
        }
        if (scenario === "panel-rules") {
            verifyScenario(applet.providers === panelUsageSnapshot, "panel settings reloaded usage");
            return panelPreview.item !== null && applet.compactProviders().length === 2;
        }
        if (scenario === "long-text")
            return applet.selectedProviderID === "codex" && !applet.accountLoadingForProvider("codex") && applet.accountOptionsForProvider("codex").length === 2 && codex.account.length > 50;
        if (scenario === "monthly-allowance") {
            return applet.selectedProviderID === "codex"
                && hasVisibleText(applet.fullRepresentationItem,
                    i18n("%1% per day until reset", (4).toLocaleString(Qt.locale(), "f", 2)));
        }
        if (scenario.indexOf("provider-header") === 0)
            return applet.selectedProviderID === "codex" && codex.hasIncident;
        if (scenario.indexOf("project-") === 0) {
            if (applet.spendSelected || applet.selectedProviderID !== "codex" || !applet.tokenCosts.codex)
                return false;
            var providerScroll = findItem(applet.fullRepresentationItem, "providerScroll");
            var costSection = findItem(providerScroll, "providerLocalCostSection");
            if (!costSection || !costSection.tokenCost)
                return false;
            if (!costSection.detailsExpanded) {
                costSection.detailsExpanded = true;
                return false;
            }
            var section = findItem(costSection, "projectCostSection");
            if (!section || section.projectData.rows.length !== 4)
                return false;
            var rows = section.projectData.rows;
            var expectedFirst = scenario === "project-tokens" ? "Documentation site"
                : (scenario === "project-long-text"
                    ? "Example project with a long display name for the engineering and documentation team"
                    : "CodexBar Plasma");
            var expectedCost = scenario === "project-range" ? 2.75 : 5.5;
            if (rows[0].label !== expectedFirst
                    || (scenario !== "project-tokens" && rows[0].cost !== expectedCost)
                    || JSON.stringify(rows).indexOf("/private/") >= 0) {
                console.error("SMOKE_FAILED: unexpected project presentation");
                return false;
            }
            return true;
        }
        return applet.overviewSelected;
    }

    function captureItem(item) {
        console.log("SMOKE_CAPTURE_START:" + capture.scenario);
        var accepted = item.grabToImage(function (result) {
            if (result.saveToFile(capture.imagePath))
                console.log("SMOKE_CAPTURED:" + capture.scenario);
            else
                console.error("SMOKE_FAILED: could not save popup screenshot");
        });
        if (!accepted)
            console.error("SMOKE_FAILED: could not capture popup");
    }

    function captureShareWindow(card) {
        var surface = capture.applet.shareUsageWindow.background;
        var accepted = surface.grabToImage(function (result) {
            if (!result.saveToFile(capture.imagePath.replace(/\.png$/, "-window.png"))) {
                console.error("SMOKE_FAILED: could not save share window screenshot");
                return;
            }
            capture.captureItem(card);
        });
        if (!accepted)
            console.error("SMOKE_FAILED: could not capture share window");
    }

    function findItem(item, name) {
        if (item.objectName === name)
            return item;
        for (var i = 0; i < item.children.length; i++) {
            var found = findItem(item.children[i], name);
            if (found)
                return found;
        }
        return null;
    }

    function findToolTip(item) {
        var data = item.data || [];
        for (var entry of data) {
            if (entry && entry.plainText !== undefined && entry.delay !== undefined)
                return entry;
        }
        for (var child of item.children) {
            var found = findToolTip(child);
            if (found)
                return found;
        }
        return null;
    }

    function hasVisibleText(item, text) {
        if (!item.visible)
            return false;
        if (typeof item.text === "string" && item.text.indexOf(text) >= 0)
            return true;
        for (var child of item.children) {
            if (hasVisibleText(child, text))
                return true;
        }
        return false;
    }

    function hasText(item, text) {
        if (item.text === text)
            return true;
        for (var i = 0; i < item.children.length; i++) {
            if (hasText(item.children[i], text))
                return true;
        }
        return false;
    }

    Timer {
        interval: 100
        running: true
        repeat: true
        onTriggered: {
            var popup = capture.applet.fullRepresentationItem;
            if (!popup || popup.width <= 0 || popup.height <= 0)
                return;
            if (!capture.prepared) {
                capture.applet.expanded = true;
                // Provider settings scenarios exercise only the page's own roster.
                if (capture.scenario !== "loading" && capture.scenario.indexOf("cli-setup") !== 0
                        && capture.scenario.indexOf("settings-providers") !== 0
                        && !(capture.scenario === "usage-cache-restart" && capture.cacheRestart)
                        && (capture.applet.loading || capture.applet.providers.length !== capture.expectedProviderCount))
                    return;
                if (capture.scenario.indexOf("identified-") === 0) {
                    popup.Window.window.width = 640;
                    popup.Window.window.height = 700;
                    capture.applet.selectGlobalView("spend");
                } else if (capture.scenario.indexOf("share-usage") === 0) {
                    if (capture.applet.costLoading || capture.applet.spendProviderCosts().length === 0)
                        return;
                    capture.applet.selectGlobalView("spend");
                    capture.applet.openShareUsage();
                    var share = capture.applet.shareUsageWindow;
                    if (capture.scenario === "share-usage-narrow") share.width = 420;
                    capture.verifyScenario(share.statisticsText.indexOf("github.com/Lucenx9/codexbar-plasma") !== -1,
                        "share attribution missing");
                    capture.verifyScenario(share.statisticsText.indexOf("demo@example.com") === -1,
                        "share contains account identity");
                } else if (capture.panelDefaultsScenario) {
                    if (capture.applet.costLoading || panelPreview.item === null || capture.compactPanelItem === null
                            || capture.compactPanelItem === undefined)
                        return;
                    capture.verifyPanelDefaults();
                } else if (capture.readmePanelScenario) {
                    capture.preparePanelAppearance();
                } else if (capture.readmeScenario) {
                    popup.Window.window.width = 640;
                    popup.Window.window.height = capture.scenario === "readme-overview" ? 540
                        : capture.scenario === "readme-sessions" ? 480 : 660;
                    if (capture.scenario === "readme-codex")
                        capture.applet.openProviderFromPanel("codex");
                    else
                        capture.applet.selectGlobalView(capture.scenario.substring("readme-".length));
                } else if (capture.scenario === "loading") {
                    capture.verifyEmptyPanelRules();
                } else if (capture.scenario === "tabs-icon-only") {
                    capture.applet.Plasmoid.configuration.showPopupTabLabels = false;
                    capture.applet.selectGlobalView("overview");
                } else if (capture.scenario === "tabs-overflow") {
                    var providers = capture.applet.providers.slice();
                    for (var i = 0; i < 8; i++) {
                        var provider = Object.assign({}, providers[0]);
                        provider.provider = "example-" + i;
                        provider.title = i === 7 ? "Example provider with a long display name" : "Example " + (i + 1);
                        providers.push(provider);
                    }
                    capture.applet.providers = providers;
                    capture.applet.selectGlobalView("overview");
                } else if (capture.scenario === "panel-rules") {
                    capture.preparePanelScenario();
                } else if (capture.panelAppearanceScenario) {
                    capture.preparePanelAppearance();
                } else if (capture.scenario === "long-text") {
                    capture.applet.openProviderFromPanel("codex");
                    capture.applet.loadAccounts("codex");
                } else if (capture.scenario.indexOf("popup-cost-") === 0) {
                    if (capture.applet.costLoading || !capture.applet.tokenCosts.codex)
                        return;
                    popup.Window.window.width = 640;
                    popup.Window.window.height = 880;
                    capture.applet.openProviderFromPanel("codex");
                } else if (capture.scenario === "monthly-allowance") {
                    capture.applet.Plasmoid.configuration.showMonthlyDailyAllowance = true;
                    capture.applet.openProviderFromPanel("codex");
                } else if (capture.scenario === "percent-only-usage" || capture.scenario === "percent-only-pace") {
                    capture.applet.openProviderFromPanel("claude");
                } else if (capture.scenario === "detail-severity" || capture.scenario === "subscription-dates" || capture.scenario === "estimated-usage" || capture.scenario === "popup-content" || capture.scenario === "popup-hidden-rows"
                        || capture.scenario === "popup-hidden-sections") {
                    capture.applet.openProviderFromPanel("codex");
                } else if (capture.scenario.indexOf("privacy-") === 0) {
                    if (capture.applet.costLoading || !capture.applet.tokenCosts.codex)
                        return;
                    capture.settingsProviderSnapshot = capture.applet.providers;
                    capture.settingsCostSnapshot = capture.applet.tokenCosts;
                    capture.applet.Plasmoid.configuration.privacyMode = true;
                    if (capture.scenario === "privacy-provider" || capture.scenario === "privacy-cost-details") {
                        capture.applet.openProviderFromPanel("codex");
                        if (capture.scenario === "privacy-provider") {
                            capture.applet.loadAccounts("codex");
                        } else {
                            popup.Window.window.width = 640;
                            popup.Window.window.height = 880;
                        }
                    } else {
                        capture.applet.selectGlobalView(capture.scenario.substring("privacy-".length));
                    }
                } else if (capture.scenario === "legacy-dashboard" || capture.scenario.indexOf("provider-header") === 0) {
                    capture.applet.openProviderFromPanel("codex");
                } else if (capture.scenario === "cost-period") {
                    if (capture.applet.costLoading || !capture.applet.tokenCosts.codex)
                        return;
                    capture.applet.selectGlobalView("spend");
                    capture.applet.setCostHistoryPeriod("month-to-date");
                    if (capture.applet.spendProviderCosts().length !== 0)
                        console.error("SMOKE_FAILED: the day range remained visible under a calendar period");
                } else if (capture.scenario.indexOf("project-") === 0) {
                    if (capture.applet.costLoading || !capture.applet.tokenCosts.codex)
                        return;
                    capture.applet.selectGlobalView("spend");
                    capture.verifyScenario(capture.findItem(
                        capture.findItem(popup, "spendHistoryScroll"), "projectCostSection") === null,
                        "Usage & Spend duplicates provider projects");
                    capture.applet.openProviderFromPanel("codex");
                    if (capture.scenario === "project-range") {
                        capture.applet.setCostHistoryDays(7);
                        if (capture.applet.spendProviderCosts().length !== 0)
                            console.error("SMOKE_FAILED: stale project range remained visible");
                    } else if (capture.scenario === "project-tokens") {
                        var previousCosts = capture.applet.tokenCosts;
                        capture.applet.setCostHistoryMetric("tokens");
                        if (capture.applet.costLoading || capture.applet.tokenCosts !== previousCosts)
                            console.error("SMOKE_FAILED: metric switch reloaded project history");
                    }
                } else if (capture.scenario.indexOf("usage-analysis") === 0) {
                    popup.Window.window.width = capture.scenario === "usage-analysis-narrow" ? 640 : 960;
                    popup.Window.window.height = 760;
                    capture.applet.selectGlobalView("spend");
                } else if (capture.scenario.indexOf("ai-insights") === 0) {
                    popup.Window.window.height = 760;
                    if (capture.applet.globalNavigationAvailable)
                        capture.applet.selectGlobalView("spend");
                    capture.verifyScenario(!capture.applet.aiInsightsBusy && capture.applet.aiInsightsCacheState === "none",
                        "analysis navigation must not generate in manual mode");
                    var assistant = capture.visibleAnalysisAssistants()[0];
                    capture.verifyScenario(assistant !== undefined, "integrated assistant is missing");
                    if (capture.scenario === "ai-insights-no-history") {
                        capture.verifyScenario(assistant.answerExpanded
                            && capture.findItem(popup, "spendHistoryScroll").visible
                            && !capture.findItem(popup, "analysisHistoryChart").visible
                            && !capture.findItem(popup, "analysisExpandButton").visible
                            && !capture.findItem(popup, "analysisProviderFilter").visible
                            && Object.keys(capture.applet.tokenCosts).length === 0,
                            "assistant-only analysis must open without history controls or scans");
                    }
                    assistant.answerExpanded = true;
                    var generate = capture.findItem(assistant, "aiInsightsGenerateButton");
                    generate.requested();
                    capture.verifyScenario(capture.applet.aiInsightsBusy, "manual generation did not start");
                    capture.applet.generateAiInsight();
                } else if (capture.scenario === "normal" || capture.scenario.indexOf("localization-") === 0)
                    capture.applet.selectGlobalView("overview");
                else if (capture.scenario === "partial-error")
                    capture.applet.openProviderFromPanel("claude");
                capture.prepared = true;
            }
            if (capture.scenarioReady()) {
                if (capture.scenario === "legacy-dashboard") {
                    var dashboard = capture.findItem(popup, "usageDashboardSection");
                    capture.findItem(popup, "providerScroll").contentItem.contentY = dashboard.y;
                }
                if (capture.scenario.indexOf("project-") === 0) {
                    var scroll = capture.findItem(popup, "providerScroll");
                    var section = capture.findItem(scroll, "projectCostSection");
                    scroll.contentItem.contentY = section.mapToItem(scroll.contentItem.contentItem, 0, 0).y;
                }
                console.log("SMOKE_READY:" + capture.scenario);
                stop();
                settle.start();
            }
        }
    }

    Timer {
        id: settle

        // Let layout and tab animations settle after the state is established.
        interval: 600
        onTriggered: {
            if (!capture.scenarioReady()) {
                console.error("SMOKE_FAILED: scenario changed before capture");
                return;
            }
            if (capture.scenario === "normal") {
                capture.verifyScenario(!capture.applet.aiInsightsEnabled && capture.analysisAssistantVisible() === 0
                    && capture.applet.aiInsightsSnapshot.text === "" && !capture.applet.aiInsightsBusy,
                    "AI Insights must stay hidden and idle by default");
                var next = capture.findItem(capture.applet.fullRepresentationItem, "nextTabsButton");
                capture.verifyScenario(next !== null && !next.visible, "scroll controls appear when tabs fit");
            }
            if (capture.panelAppearanceScenario) capture.verifyCapsulePanel();
            var popup = capture.settingsScenario ? configurationPreview.item
                : capture.scenario === "panel-rules" || capture.panelAppearanceScenario || capture.panelDefaultsScenario
                ? panelPreview.item : (capture.scenario === "provider-settings" || capture.scenario === "providers-0740"
                    ? providerSettingsPreview.item : capture.applet.fullRepresentationItem);
            if (capture.scenario.indexOf("share-usage") === 0) {
                popup = capture.findItem(capture.applet.shareUsageWindow.contentItem, "shareUsageCard");
                capture.captureShareWindow(popup);
                return;
            }
            capture.captureItem(popup);
        }
    }
}
