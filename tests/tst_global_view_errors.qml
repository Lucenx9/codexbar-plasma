import QtQuick
import QtTest
import "../contents/ui/ProviderOrder.js" as ProviderOrder
import "../contents/ui/CostCurrency.mjs" as CostCurrency
import "../contents/ui/ThemeContrast.js" as ThemeContrast

TestCase {
    id: testCase
    name: "GlobalViewErrors"
    when: windowShown
    visible: true
    width: 540
    height: 504

    property var holders: []
    property int escaped: 0
    Keys.onEscapePressed: function(event) { escaped++; event.accepted = true; }
    readonly property string longError: Array(17).join("Synthetic local scan failed. ")

    function i18n(text, value, second) {
        var result = value === undefined ? text : text.replace("%1", value);
        return second === undefined ? result : result.replace("%2", second);
    }

    function i18nc(context, text) {
        return text;
    }

    function i18np(singular, plural, count) {
        return (count === 1 ? singular : plural).replace("%1", count);
    }

    function i18ncp(context, singular, plural, count) {
        return i18np(singular, plural, count);
    }

    QtObject {
        id: applet
        property bool aiInsightsEnabled: false
        property bool aiInsightsConfigured: false
        property bool aiInsightsBusy: false
        property var aiInsightsCache: null
        property string aiInsightsCacheState: "none"
        property string aiInsightsErrorReason: ""
        property var aiInsightsSnapshot: ({sufficient: false})
        property var presentedProviders: []
        property var costNumberFormat: ({group: ",", decimal: "."})
        property double panelClockMs: 0
        function aiInsightsErrorText(reason) { return reason; }
        property bool privacyMode: false
        property real secondaryTextOpacity: 0.7
        property real valueTextOpacity: 0.8
        property real roundedSurfaceRadius: 8
        property real nestedSurfaceRadius: 4
        property bool costUsageEnabled: true
        property bool costLoading: false
        property string costErrorText: ""
        property int costHistoryDays: 30
        property string costHistoryPeriod: ""
        property string costHistoryMetric: "cost"
        readonly property bool costHistoryShowsTokens: costHistoryMetric === "tokens"
        property var dailyPoints: []
        property var costs: []
        property string providerTitle: "Codex"
        property string providerOrderRaw: ""
        property var sessions: []
        readonly property var presentedSessions: sessions
        property bool sessionsLoading: false
        property string sessionsErrorText: ""
        property string sessionsLastUpdatedText: "Updated just now"
        property bool sessionHostsVary: false
        property int refreshes: 0

        function spendProviderCosts() {
            var items = costs.length > 0 ? costs : dailyPoints.length > 0 ? [{provider: "codex"}] : [];
            return items.map(function(item) {
                return Object.assign({}, item, {daily: item.daily || dailyPoints.map(function(point) {
                    return {label: point.label, cost: point.value, tokens: point.value, currency: "USD"};
                })});
            });
        }
        function presentedSpendProviderCosts(items) {
            return ProviderOrder.orderedItems(items, providerOrderRaw);
        }
        function spendCurrency(items) {
            return CostCurrency.spendCurrency(items);
        }
        function spendTotalLine() {
            return "Synthetic local history";
        }
        function amountString(value) {
            return "$" + value.toFixed(2);
        }
        function usageCountText(value) {
            return value + " tokens";
        }
        function qualifiedCostValue(value) {
            return value;
        }
        function privateErrorText(text) {
            return privacyMode ? "Private scan failure" : text;
        }
        function providerDisplayTitle() {
            return providerTitle;
        }
        function providerReadableColor() {
            return "blue";
        }
        function readableAccentColor(color) {
            return color;
        }
        function providerIconSource() {
            return "system-run-symbolic";
        }
        function providerIconIsMask() {
            return true;
        }
        function elapsedText() {
            return "just now";
        }
        function withAlpha(color, alpha) {
            return Qt.rgba(color.r, color.g, color.b, alpha);
        }
        function canvasColor(color) {
            return String(color);
        }
        function refreshCost() {
            refreshes++;
        }
        function setCostHistoryMetric(metric) {
            costHistoryMetric = metric;
        }
        function refreshSessions() {
            refreshes++;
        }
    }

    function createView(type, initialWidth = width, initialHeight = height) {
        var holder;
        try {
            holder = Qt.createQmlObject('import QtQuick; import org.kde.kirigami as Kirigami; ' + 'import "../contents/ui/components" as Components; ' + 'QtObject { property Component subject: Component { Components.' + type + ' { } } }', testCase, Qt.resolvedUrl("GlobalViewErrorsTest.qml"));
        } catch (error) {
            if (/module "org\.kde\.[^"]+" is not installed/.test(String(error))) {
                skip("Global popup views need the optional KDE QML modules");
                return null;
            }
            throw error;
        }
        holders.push(holder);
        failOnWarning(/.*/);
        var view = createTemporaryObject(holders[holders.length - 1].subject, testCase, {
            applet: applet,
            width: initialWidth,
            height: initialHeight
        });
        verify(view !== null);
        var message = findItem(view, function (item) {
            return typeof item.plainText === "string" && item.plainText.indexOf(longError) >= 0;
        });
        if (message) {
            var label = findItem(message, function (item) {
                return item.font !== undefined && item.text === message.text;
            });
            verify(label !== null);
            label.font = Qt.font({
                pointSize: 24
            });
        }
        waitForRendering(view);
        return view;
    }

    function test_spendControlsPolishAndProviderRowStates() {
        var models = Array.from({length: 2}, function(_, index) {
            return {label: "Model " + index, cost: 2 - index, tokens: index + 1, currency: "USD"};
        });
        var daily = {label: "2026-10-16", cost: 3, tokens: 20, currency: "USD", models: models};
        var incompleteDay = {label: daily.label, cost: 4, tokens: 20, currency: "EUR", models: []};
        applet.costs = [
            {provider: "codex", currency: "USD", totals: daily, daily: [daily], models: models},
            {provider: "claude", currency: "USD", totals: daily, daily: [daily], models: models},
            {provider: "gemini", currency: "EUR", totals: incompleteDay, daily: [incompleteDay], models: []}
        ];
        var view = createView("SpendView");
        if (!view)
            return;
        var themeProbe = createTemporaryQmlObject(
            'import QtQuick; import org.kde.kirigami as Kirigami; QtObject { property font smallFont: Kirigami.Theme.smallFont; property color backgroundColor: Kirigami.Theme.backgroundColor }',
            view);
        verify(themeProbe !== null);
        var smallWeightBefore = themeProbe.smallFont.weight;
        var providerFilter = findChild(view, "analysisProviderFilter");
        var metricToggle = findChild(view, "analysisMetricToggle");
        var rangeCombo = findItem(view, function (item) {
            return item.parent === providerFilter.parent
                && item.currentText !== undefined
                && item !== providerFilter;
        });
        verify(providerFilter !== null && metricToggle !== null && rangeCombo !== null);
        verify(providerFilter.height >= metricToggle.implicitHeight);
        fuzzyCompare(providerFilter.height, rangeCombo.height, 1);

        var chart = findChild(view, "analysisHistoryChart");
        chart.focusPlot(Qt.TabFocusReason);
        keyClick(Qt.Key_Home);
        var allDays = findChild(view, "analysisAllDaysButton");
        verify(allDays !== null && allDays.visible);
        verify(allDays.flat);
        compare(allDays.icon.name, "view-calendar-symbolic");

        var card = findChild(view, "analysisProviderToggle-codex");
        verify(card !== null);
        verify(card.leftPadding > card.rightPadding,
            "Provider row chevrons must share the disclosures' leading inset");
        var scroll = findChild(view, "spendHistoryScroll");
        verify(scroll !== null && scroll.contentItem !== null);
        var flick = scroll.contentItem;
        flick.contentY = Math.max(0, Math.round(card.mapToItem(flick.contentItem, 0, card.height / 2).y - flick.height / 2));
        verify(waitForPolish(view));
        mouseMove(testCase, testCase.width - 1, testCase.height - 1);
        tryCompare(card, "hovered", false);
        var restingColor = String(card.background.color);
        compare(card.background.border.width, 0);

        mouseMove(card, card.width / 2, card.height / 2);
        tryCompare(card, "hovered", true);
        var hoveredColor = String(card.background.color);
        verify(hoveredColor !== restingColor, "Hovering a collapsed provider row must confirm hover");

        mouseMove(testCase, testCase.width - 1, testCase.height - 1);
        tryCompare(card, "hovered", false);
        card.forceActiveFocus(Qt.TabFocusReason);
        verify(card.visualFocus);
        verify(card.background.border.width > 0);
        verify(ThemeContrast.contrastRatio(card.background.border.color,
            Qt.tint(themeProbe.backgroundColor, card.background.color)) >= 3);
        verify(ThemeContrast.contrastRatio(card.background.border.color, themeProbe.backgroundColor) >= 3);
        var focusedColor = String(card.background.color);
        verify(focusedColor !== restingColor);

        keyClick(Qt.Key_Space);
        verify(card.checked);
        verify(card.background.border.width > 0);
        verify(ThemeContrast.contrastRatio(card.background.border.color,
            Qt.tint(themeProbe.backgroundColor, card.background.color)) >= 3);
        verify(ThemeContrast.contrastRatio(card.background.border.color, themeProbe.backgroundColor) >= 3);
        var checkedFocusedColor = String(card.background.color);
        testCase.forceActiveFocus(Qt.OtherFocusReason);
        verify(!card.visualFocus);
        var checkedRestingColor = String(card.background.color);
        verify(checkedRestingColor !== restingColor && checkedRestingColor !== hoveredColor,
            "Expanded provider row must stay visually distinct from collapsed hover");

        mouseMove(card, card.width / 2, card.height / 2);
        tryCompare(card, "hovered", true);
        var checkedHoveredColor = String(card.background.color);
        verify(checkedHoveredColor !== checkedRestingColor,
            "Hovering an expanded provider row must still provide feedback");

        mousePress(card, card.width / 2, card.height / 2);
        var downColor = String(card.background.color);
        verify(downColor !== checkedHoveredColor && downColor !== checkedFocusedColor);
        mouseRelease(card, card.width / 2, card.height / 2);
        mouseMove(testCase, testCase.width - 1, testCase.height - 1);

        if (!card.checked)
            card.clicked();
        verify(card.checked);
        var modelsSection = findChild(view, "analysisModels");
        verify(modelsSection !== null && modelsSection.visible);
        var modelsHeading = findItem(modelsSection, function (item) {
            return item.text === "Models";
        });
        verify(modelsHeading !== null);
        compare(modelsHeading.font.weight, Font.DemiBold);
        compare(modelsHeading.font.pixelSize, themeProbe.smallFont.pixelSize);
        compare(themeProbe.smallFont.weight, smallWeightBefore);

        var contrastPalettes = [
            { tag: "breeze-light", bg: "#eff0f1", text: "#232629", focus: "#3daee9" },
            { tag: "breeze-dark", bg: "#1b1e20", text: "#fcfcfc", focus: "#3daee9" },
            { tag: "mid-gray-desktop", bg: "#5c6057", text: "#ffffff", focus: "#191919" },
            { tag: "round2-gray", bg: "#696e64", text: "#ffffff", focus: "#191919" }
        ];
        for (var i = 0; i < contrastPalettes.length; i++) {
            var palette = contrastPalettes[i];
            var bgColor = Qt.color(palette.bg);
            var themedHolder = Qt.createQmlObject(
                'import QtQuick; import org.kde.kirigami as Kirigami; ' +
                'import "../contents/ui/components" as Components; ' +
                'QtObject { property Component subject: Component { Components.SpendView { ' +
                'Kirigami.Theme.inherit: false; ' +
                'Kirigami.Theme.backgroundColor: "' + palette.bg + '"; ' +
                'Kirigami.Theme.textColor: "' + palette.text + '"; ' +
                'Kirigami.Theme.focusColor: "' + palette.focus + '" } } }',
                testCase, Qt.resolvedUrl("SpendViewContrast_" + palette.tag + ".qml"));
            holders.push(themedHolder);
            var themedView = createTemporaryObject(themedHolder.subject, testCase, {
                applet: applet,
                width: width,
                height: height
            });
            verify(themedView !== null);
            waitForRendering(themedView);
            var themedCard = findChild(themedView, "analysisProviderToggle-codex");
            verify(themedCard !== null);
            var themedScroll = findChild(themedView, "spendHistoryScroll");
            verify(themedScroll !== null && themedScroll.contentItem !== null);
            var themedFlick = themedScroll.contentItem;
            themedFlick.contentY = Math.max(0, Math.round(themedCard.mapToItem(themedFlick.contentItem, 0, themedCard.height / 2).y - themedFlick.height / 2));
            verify(waitForPolish(themedView));
            themedCard.forceActiveFocus(Qt.TabFocusReason);
            verify(themedCard.visualFocus);
            verify(themedCard.background.border.width > 0);
            verify(ThemeContrast.contrastRatio(themedCard.background.border.color,
                Qt.tint(bgColor, themedCard.background.color)) >= 3,
                "Collapsed focused card border must maintain 3:1 contrast against fill in " + palette.tag);
            verify(ThemeContrast.contrastRatio(themedCard.background.border.color, bgColor) >= 3,
                "Collapsed focused card border must maintain 3:1 contrast against surrounding background in " + palette.tag);
            keyClick(Qt.Key_Space);
            verify(themedCard.checked && themedCard.visualFocus);
            verify(themedCard.background.border.width > 0);
            verify(ThemeContrast.contrastRatio(themedCard.background.border.color,
                Qt.tint(bgColor, themedCard.background.color)) >= 3,
                "Expanded focused card border must maintain 3:1 contrast against fill in " + palette.tag);
            verify(ThemeContrast.contrastRatio(themedCard.background.border.color, bgColor) >= 3,
                "Expanded focused card border must maintain 3:1 contrast against surrounding background in " + palette.tag);
            findChild(themedView, "analysisCompareModelsToggle").clicked();
            var comparison = findChild(themedView, "analysisModelComparison");
            var share = findItem(comparison, item => item.visible && item.text === "33% of USD spend");
            verify(share !== null);
            var foreground = Qt.tint(bgColor, Qt.rgba(share.color.r, share.color.g, share.color.b, share.opacity));
            verify(ThemeContrast.contrastRatio(foreground, bgColor) >= 4.5, palette.tag + " model spend share contrast");
            compare(share.font.features.tnum, 1);
            var notice = findItem(comparison, item => item.visible
                && item.text === "Spend shares unavailable for EUR because pricing or model data is incomplete.");
            verify(notice !== null);
            var noticeColor = Qt.tint(bgColor, Qt.rgba(notice.color.r, notice.color.g, notice.color.b,
                notice.color.a * notice.opacity));
            verify(ThemeContrast.contrastRatio(noticeColor, bgColor) >= 4.5, palette.tag + " incomplete spend share notice contrast");
        }
        testCase.forceActiveFocus(Qt.OtherFocusReason);
    }

    function cleanup() {
        applet.dailyPoints = [];
        applet.costHistoryDays = 30;
        applet.costHistoryPeriod = "";
        applet.costHistoryMetric = "cost";
        applet.costs = [];
        applet.providerTitle = "Codex";
        applet.providerOrderRaw = "";
        applet.sessions = [];
        applet.costErrorText = "";
        applet.sessionsErrorText = "";
        applet.costUsageEnabled = true;
        applet.costLoading = false;
        applet.sessionsLoading = false;
        applet.privacyMode = false;
        applet.refreshes = 0;
    }

    function cleanupTestCase() {
        for (var holder of holders)
            holder.destroy();
    }

    function findItem(item, predicate) {
        if (predicate(item))
            return item;
        for (var child of item.children || []) {
            var found = findItem(child, predicate);
            if (found)
                return found;
        }
        return null;
    }

    function test_providerModelsExpandWithoutFilteringAndKeepFocus() {
        var rows = Array.from({length: 5}, function(_, index) {
            return {label: "Model " + index, cost: 5 - index, tokens: index + 1, currency: "USD"};
        });
        applet.costs = [{provider: "codex", models: rows, totals: {cost: 15, tokens: 15, currency: "USD"}}];
        var view = createView("SpendView");
        if (!view) return;
        var section = findChild(view, "analysisModels");
        verify(!section.expanded);
        var card = findChild(view, "analysisProviderToggle-codex");
        card.forceActiveFocus(Qt.TabFocusReason);
        var restingColor = String(card.background.color);
        var restingHeight = card.height;
        keyPress(Qt.Key_Space);
        verify(card.down);
        verify(String(card.background.color) !== restingColor, "Pressing must provide immediate feedback");
        compare(card.height, restingHeight);
        verify(!section.expanded, "Disclosure commits on release");
        keyRelease(Qt.Key_Space);
        verify(section.expanded);
        compare(view.selectedProvider, "");
        verify(card.activeFocus);
        verify(waitForPolish(view));
        compare(section.models.rows.length, 5);
        var more = findChild(section, "analysisModelsShowMore");
        verify(more.visible);
        compare(findItem(section, function(item) { return item.text === "Model 4"; }), null);
        more.forceActiveFocus(Qt.TabFocusReason);
        keyClick(Qt.Key_Space);
        verify(section.showAll);
        verify(more.activeFocus);
        verify(findItem(section, function(item) { return item.text === "Model 4"; }) !== null);
        keyClick(Qt.Key_Space);
        verify(!section.showAll);
        verify(more.activeFocus);
        compare(findItem(section, function(item) { return item.text === "Model 4"; }), null);
        section.selectedDay = "2026-11-13";
        verify(!more.visible);
        verify(card.activeFocus);
        keyClick(Qt.Key_Space);
        verify(!section.visible);
        compare(view.selectedProvider, "");
    }

    function test_spendDisclosureRevealsItsContents_data() {
        return [
            {tag: "provider", toggle: "analysisProviderToggle-codex", details: "analysisModels"},
            {tag: "calendar", toggle: "analysisActivityToggle", details: "spendActivitySummary"}
        ];
    }

    function test_spendDisclosureRevealsItsContents(data) {
        applet.dailyPoints = Array.from({length: 14}, (_, i) => day("2026-10-" + (10 + i), i + 1));
        applet.costs = [{provider: "codex", totals: {cost: 105, tokens: 105, currency: "USD"},
            models: Array.from({length: 3}, (_, i) => ({
                label: "Long synthetic model name ".repeat(5) + i, cost: 36 - i, currency: "USD"
            }))}];
        var view = createView("SpendView", 460, 360);
        if (!view) return;
        var toggle = findChild(view, data.toggle);
        var details = findChild(view, data.details);
        var flick = findChild(view, "spendHistoryScroll").contentItem;
        toggle.forceActiveFocus(Qt.TabFocusReason);
        tryVerify(() => toggle.mapToItem(flick, 0, toggle.height).y <= flick.height + 1);
        verify(!details.visible);
        keyClick(Qt.Key_Space);
        verify(waitForRendering(view));
        tryVerify(() => {
            var top = toggle.mapToItem(flick, 0, 0).y;
            var bottom = details.mapToItem(flick, 0, details.height).y;
            return details.visible && details.height > 0 && top >= -1
                && (bottom <= flick.height + 1 || top <= 1);
        }, 1000, "Opening a disclosure should reveal the content that fits below the focused header");
        verify(toggle.activeFocus);
        keyClick(Qt.Key_Space);
        verify(!details.visible && toggle.activeFocus);
    }

    function test_newFocusSupersedesOpeningDisclosure() {
        applet.dailyPoints = Array.from({length: 14}, (_, i) => day("2026-10-" + (10 + i), i + 1));
        var view = createView("SpendView", 460, 360);
        if (!view) return;
        var toggle = findChild(view, "analysisActivityToggle");
        var flick = findChild(view, "spendHistoryScroll").contentItem;
        toggle.forceActiveFocus(Qt.TabFocusReason);
        tryVerify(() => toggle.mapToItem(flick, 0, toggle.height).y <= flick.height + 1);
        toggle.clicked();
        var previous = findChild(view, "analysisCompareModelsToggle");
        previous.forceActiveFocus(Qt.BacktabFocusReason);
        verify(waitForRendering(view));
        verify(previous.activeFocus && previous.mapToItem(flick, 0, 0).y >= -1);
    }

    function test_modelListRefreshPreservesAllRowsAndKeyboardFocus() {
        var rows = Array.from({length: 5}, function(_, index) {
            return {label: "Model " + index, cost: 5 - index, tokens: index + 1, currency: "USD"};
        });
        var cost = {provider: "codex", models: rows, totals: {cost: 15, tokens: 15, currency: "USD"}};
        applet.costs = [cost];
        var view = createView("SpendView");
        if (!view) return;
        findChild(view, "analysisProviderToggle-codex").clicked();
        findChild(view, "analysisModelsShowMore").forceActiveFocus(Qt.TabFocusReason);
        keyClick(Qt.Key_Space);
        applet.costs = [Object.assign({}, cost, {totals: {cost: 16, tokens: 16, currency: "USD"}})];
        var section = findChild(view, "analysisModels");
        verify(section.showAll);
        tryCompare(findChild(section, "analysisModelsShowMore"), "activeFocus", true);
        verify(findItem(section, function(item) { return item.text === "Model 4"; }) !== null);
        applet.costs = [Object.assign({}, cost, {models: rows.slice(0, 2)})];
        tryCompare(findChild(view, "analysisProviderToggle-codex"), "activeFocus", true);
        verify(findChild(view, "analysisProviderToggle-codex").visualFocus);
        applet.costs = [cost];
        findChild(view, "analysisModelsShowMore").forceActiveFocus(Qt.TabFocusReason);
        applet.costs = [{provider: "claude", models: rows, totals: cost.totals}];
        tryCompare(findChild(view, "analysisProviderFilter"), "activeFocus", true);
    }

    function test_shareUsesAllLoadedProviders() {
        applet.costs = [{provider: "codex", totals: {cost: 2, currency: "USD"}}];
        var view = createView("SpendView");
        if (!view) return;
        view.selectedProvider = "claude";
        compare(view.providerCosts.length, 0);
        var share = findChild(view, "shareUsageButton");
        verify(share.enabled);
        applet.costLoading = true;
        verify(!share.enabled);
        applet.costLoading = false;
        applet.costs = [];
        verify(!share.enabled);
    }

    function test_calendarKeysUseInspectedDay_data() {
        return [
            {tag: "return", key: Qt.Key_Return, expected: "2026-10-28"},
            {tag: "space", key: Qt.Key_Space, expected: "2026-10-28"},
            {tag: "up", key: Qt.Key_Up, expected: "2026-10-27"},
            {tag: "escape", key: Qt.Key_Escape, expected: "2026-10-28"}
        ];
    }

    function test_calendarKeysUseInspectedDay(data) {
        applet.dailyPoints = Array.from({length: 30}, function(_, index) {
            return day("2026-10-" + String(index + 1).padStart(2, "0"), index + 1);
        });
        var view = createView("SpendView");
        if (!view) return;
        view.activityExpanded = true;
        var calendar = findChild(view, "spendHeatmap");
        calendar.forceActiveFocus(Qt.TabFocusReason);
        keyClick(Qt.Key_End);
        keyClick(Qt.Key_Return);
        compare(view.selectedDay, "2026-10-30");

        var cell = findChild(view, "activityDay-2026-10-28");
        verify(waitForPolish(view));
        mouseMove(cell, cell.width / 2, cell.height / 2);
        tryCompare(calendar, "hoveredDay", "2026-10-28");
        keyClick(data.key);
        mouseMove(testCase, 0, 0);
        compare(calendar.inspectedCell.label, data.expected);
        if (data.key === Qt.Key_Escape || data.key === Qt.Key_Up) {
            compare(view.selectedDay, data.key === Qt.Key_Escape ? "" : "2026-10-30");
            keyClick(Qt.Key_Return);
        }
        compare(view.selectedDay, data.expected);
        testCase.forceActiveFocus(Qt.OtherFocusReason);
    }

    function test_calendarEscapeClearsPinThenPropagates() {
        applet.dailyPoints = Array.from({length: 30}, function(_, index) {
            return day("2026-10-" + String(index + 1).padStart(2, "0"), index + 1);
        });
        var view = createView("SpendView");
        if (!view) return;
        view.activityExpanded = true;
        var calendar = findChild(view, "spendHeatmap");
        verify(calendar !== null);
        calendar.forceActiveFocus(Qt.TabFocusReason);
        keyClick(Qt.Key_Return);
        verify(view.selectedDay.length > 0);
        escaped = 0;
        keyClick(Qt.Key_Escape);
        compare(view.selectedDay, "");
        compare(escaped, 0);
        keyClick(Qt.Key_Escape);
        compare(escaped, 1);
        testCase.forceActiveFocus(Qt.OtherFocusReason);
    }

    function test_providerHeaderRefreshKeepsFocus_data() {
        var rows = [];
        [false, true].forEach(function(expanded) {
            [Qt.TabFocusReason, Qt.BacktabFocusReason, Qt.MouseFocusReason, Qt.OtherFocusReason].forEach(function(reason) {
                rows.push({tag: (expanded ? "open-" : "closed-") + reason, expanded: expanded, reason: reason});
            });
        });
        return rows;
    }

    function test_providerHeaderRefreshKeepsFocus(data) {
        var cost = {provider: "codex", totals: {cost: 2, tokens: 20, currency: "USD"},
            models: Array.from({length: 5}, function(_, index) {
                return {label: "Model " + index, cost: 0.4, currency: "USD"};
            })};
        applet.costs = [cost];
        var view = createView("SpendView");
        if (!view) return;
        var card = findChild(view, "analysisProviderToggle-codex");
        if (data.expanded) card.clicked();
        card.forceActiveFocus(data.reason);
        var visualFocus = card.visualFocus;
        applet.costs = [Object.assign({}, cost, {totals: {cost: 3, tokens: 30, currency: "USD"}})];
        card = findChild(view, "analysisProviderToggle-codex");
        tryCompare(card, "activeFocus", true);
        compare(card.checked, data.expanded);
        compare(card.visualFocus, visualFocus);
        compare(card.focusReason, data.reason);
        applet.costs = [{provider: "claude", totals: cost.totals}];
        tryCompare(findChild(view, "analysisProviderFilter"), "activeFocus", true);
    }

    function test_modelCostPreservesSmallPositiveAmounts_data() {
        return [{tag: "zero", value: 0, text: "$0.00"},
            {tag: "sub-cent", value: 0.004, text: "< $0.01"},
            {tag: "ordinary", value: 12.5, text: "$12.50"}];
    }

    function test_modelCostPreservesSmallPositiveAmounts(data) {
        applet.costs = [{provider: "codex", totals: {cost: data.value, currency: "USD"},
            models: [{label: "Measured model", cost: data.value, currency: "USD"}]}];
        var view = createView("SpendView");
        if (!view) return;
        findChild(view, "analysisProviderToggle-codex").clicked();
        var models = findChild(view, "analysisModels");
        verify(findItem(models, function(item) { return item.text === data.text; }) !== null);
    }

    function test_compareModelsFollowsProviderDayAndPriceCoverage() {
        var model = {label: "Period model", cost: 5, currency: "USD"}
        var day = {label: "2026-11-13", cost: 2, currency: "USD",
            models: [{label: "Day model", cost: 2, currency: "USD"}]}
        var cost = {provider: "codex", totals: model, daily: [day], models: [model]}
        applet.costs = [cost, Object.assign({}, cost, {provider: "pi"})]
        var view = createView("SpendView")
        if (!view) return
        var toggle = findChild(view, "analysisCompareModelsToggle")
        verify(toggle !== null)
        toggle.forceActiveFocus(Qt.TabFocusReason)
        keyClick(Qt.Key_Space)
        var list = findChild(view, "analysisModelComparison")
        verify(list.visible)
        compare(list.models.rows.length, 2)
        verify(findItem(list, item => item.visible && item.text === "50% of USD spend") !== null)
        findChild(view, "analysisHistoryChart").selectedIndex = 0
        compare(list.models.rows[0].label, "Day model")
        compare(toggle.plainText.indexOf("Compare models on "), 0)
        view.selectedProvider = "pi"
        compare(list.models.rows.length, 1)
        compare(list.models.rows[0].provider, "pi")
        compare(list.models.rows[0].label, "Period model")
        applet.costErrorText = "Synthetic scan failure"
        compare(list.models.rows[0].spendShare, null)
        verify(findItem(list, item => item.visible && item.text ===
            "Spend shares unavailable for USD because pricing or model data is incomplete.") !== null)
    }

    function test_compactComparisonRevealsRowsAndKeepsAmountsReadable() {
        var longLabel = Array(5).join("Long synthetic model name ")
        applet.providerTitle = "Synthetic provider"
        var models = Array.from({length: 4}, (_, i) => ({
            label: longLabel + i, cost: 123456789012, currency: "EUR"
        }))
        applet.costs = [{provider: "pi", totals: {cost: 493827156048, currency: "EUR"},
            models: models}]
        var view = createView("SpendView", 360, 350)
        if (!view) return
        var toggle = findChild(view, "analysisCompareModelsToggle")
        var flick = findChild(view, "spendHistoryScroll").contentItem
        toggle.forceActiveFocus(Qt.TabFocusReason)
        tryVerify(() => toggle.mapToItem(flick, 0, toggle.height).y <= flick.height + 1)
        keyClick(Qt.Key_Space)
        var comparison = findChild(view, "analysisModelComparison")
        var more = findChild(comparison, "analysisModelsShowMore")
        verify(toggle.activeFocus && toggle.Accessible.checked)
        tryVerify(() => more.visible && more.height > 0 && more.mapToItem(flick, 0, 0).y >= -1
            && more.mapToItem(flick, 0, more.height).y <= flick.height + 1,
            1000, "Opening the comparison must reveal its contents in a compact popup")
        var title = "Synthetic provider: " + longLabel + "0"
        var amount = findItem(comparison, item => item.Accessible.name === title + ": EUR 123,456,789,012.00")
        verify(amount !== null)
        amount.font.pointSize = 18
        verify(waitForPolish(view))
        verify(!amount.truncated && amount.contentWidth <= amount.width + 1)
        compare(amount.Accessible.name, title + ": " + amount.text)
        compare(amount.Accessible.description, "25% of EUR spend")
        keyClick(Qt.Key_Tab)
        verify(more.activeFocus)
        keyClick(Qt.Key_Space)
        verify(comparison.showAll && more.activeFocus)
        keyClick(Qt.Key_Space)
        verify(!comparison.showAll && more.activeFocus)
        applet.costs = [{provider: "pi", totals: {cost: 0, currency: "EUR"}, models: []}]
        tryVerify(() => toggle.visualFocus)
        verify(findItem(comparison, item => item.visible && item.text === "No model data for this period.") !== null)
        keyClick(Qt.Key_Space)
        verify(!comparison.visible && toggle.activeFocus)
        applet.costs = []
        tryCompare(findChild(view, "analysisProviderFilter"), "activeFocus", true)
    }

    function test_openProviderModelsFollowDayAndRefresh() {
        var daily = {label: "2026-11-13", cost: 2, tokens: 20, currency: "USD",
            models: [{label: "Day model", cost: 2, tokens: 20, currency: "USD"}]};
        var cost = {provider: "codex", currency: "USD", totals: daily, daily: [daily],
            models: [{label: "Period model", cost: 4, tokens: 40, currency: "USD"}]};
        applet.costs = [cost, {provider: "claude", totals: daily}];
        var view = createView("SpendView");
        if (!view) return;
        findChild(view, "analysisProviderToggle-codex").clicked();
        verify(findChild(view, "analysisProviderToggle-codex").checked);
        verify(!findChild(view, "analysisProviderToggle-claude").checked);
        compare(findChild(view, "analysisModels").models.rows[0].label, "Period model");
        findChild(view, "analysisHistoryChart").selectedIndex = 0;
        verify(findChild(view, "analysisProviderToggle-codex").checked);
        compare(findChild(view, "analysisModels").models.rows[0].label, "Day model");
        applet.costs = [Object.assign({}, cost, {daily: [Object.assign({}, daily, {models: []})]})];
        verify(findChild(view, "analysisProviderToggle-codex").checked);
        compare(findChild(view, "analysisModels").models.rows.length, 0);
        compare(view.selectedProvider, "");
    }

    function test_longErrorKeepsBodyReachable_data() {
        return [
            {
                tag: "spend-retained",
                type: "SpendView",
                retained: true
            },
            {
                tag: "spend-empty",
                type: "SpendView",
                retained: false
            },
            {
                tag: "sessions-retained",
                type: "SessionsView",
                retained: true
            },
            {
                tag: "sessions-empty",
                type: "SessionsView",
                retained: false
            }
        ];
    }

    function test_longErrorKeepsBodyReachable(data) {
        if (data.type === "SpendView") {
            applet.costErrorText = longError;
            applet.costs = data.retained ? [
                {
                    provider: "codex",
                    totals: {cost: 2, tokens: 100, currency: "USD"},
                    valueMode: "plain"
                }
            ] : [];
        } else {
            applet.sessionsErrorText = longError;
            applet.sessions = data.retained ? [
                {
                    provider: "codex",
                    projectName: "Synthetic project",
                    sessionName: "",
                    state: "active",
                    host: "",
                    source: "cli",
                    dialect: "",
                    activityMs: 1
                }
            ] : [];
        }
        var view = createView(data.type);
        if (!view)
            return;
        var scroll = findItem(view, function (item) {
            return item.objectName === (data.type === "SpendView" ? "spendHistoryScroll" : "sessionsBodyScroll");
        });
        verify(scroll !== null, "The body must remain scrollable without retained data");
        tryVerify(function () {
            return scroll.visible && scroll.height > 100;
        }, 1000, "Long errors must leave a usable body viewport; height=" + scroll.height);
        var position = scroll.mapToItem(view, 0, 0);
        verify(position.y >= 0 && position.y + scroll.height <= view.height + 1, "The body must fit inside the popup");
        var error = findItem(view, function (item) {
            return typeof item.plainText === "string" && item.plainText.indexOf(longError) >= 0;
        });
        verify(error !== null);
        tryVerify(function () {
            return scroll.contentItem.contentHeight > scroll.height;
        });
        var header = findItem(view, function (item) {
            return item.label === "Refresh sessions" || item.label === "Refresh local history";
        });
        verify(header !== null);
        var headerPosition = header.mapToItem(view, 0, 0);
        scroll.contentItem.contentY = scroll.contentItem.contentHeight - scroll.height;
        waitForRendering(view);
        compare(header.mapToItem(view, 0, 0).y, headerPosition.y);
        var refreshButton = findItem(header, function (item) {
            return typeof item.clicked === "function";
        });
        verify(refreshButton !== null);
        refreshButton.forceActiveFocus(Qt.TabFocusReason);
        keyClick(Qt.Key_Space);
        compare(applet.refreshes, 1);
        if (data.retained) {
            var text = data.type === "SpendView" ? "$2.00" : "Synthetic project";
            var row = findItem(view, function (item) {
                return item.text === text;
            });
            verify(row !== null);
            var rowPosition = row.mapToItem(scroll, 0, 0);
            verify(rowPosition.y >= 0 && rowPosition.y + row.height <= scroll.height + 1, "Retained data must be reachable by scrolling past the error");
        }
        applet.privacyMode = true;
        tryVerify(function () {
            return error.plainText.indexOf("Private scan failure") >= 0;
        });
        verify(error.plainText.indexOf(longError) < 0);
    }

    function test_emptyAndLoadingStates_data() {
        return [
            {
                tag: "spend",
                type: "SpendView",
                emptyText: "No local token or cost history"
            },
            {
                tag: "sessions",
                type: "SessionsView",
                emptyText: "No local agent sessions found"
            }
        ];
    }

    function test_emptyAndLoadingStates(data) {
        var view = createView(data.type);
        if (!view)
            return;
        var placeholder = findItem(view, function (item) {
            return item.plainText === data.emptyText;
        });
        verify(placeholder !== null);
        tryVerify(function () {
            return placeholder.visible && placeholder.height > 0;
        });
        var position = placeholder.mapToItem(view, 0, 0);
        verify(position.y > 0 && position.y + placeholder.height <= view.height + 1);
        if (data.type === "SpendView")
            applet.costLoading = true;
        else
            applet.sessionsLoading = true;
        tryCompare(placeholder, "visible", false);
        var spinner = findItem(view, function (item) {
            return item.running === true && item.visible && item.implicitHeight > 0;
        });
        verify(spinner !== null);
        tryVerify(function () {
            var point = spinner.mapToItem(view, 0, 0);
            return point.y > 0 && point.y + spinner.height <= view.height + 1;
        });
        if (data.type === "SpendView")
            applet.costLoading = false;
        else
            applet.sessionsLoading = false;
        tryCompare(placeholder, "visible", true);
    }

    function test_shortSessionStartsAtTop() {
        applet.sessions = [
            {
                provider: "codex",
                projectName: "Synthetic project",
                sessionName: "",
                state: "active",
                host: "",
                source: "cli",
                dialect: "",
                activityMs: 1
            }
        ];
        var view = createView("SessionsView");
        if (!view)
            return;
        var scroll = findChild(view, "sessionsBodyScroll");
        var card = findItem(view, function (item) {
            return item.activeSession !== undefined;
        });
        verify(scroll !== null && card !== null);
        tryCompare(card, "y", 0);
        verify(card.height < 100, "A short session must retain its content height");
    }

    function test_shortSpendKeepsContentHeight() {
        applet.costs = [
            {
                provider: "codex",
                totals: {cost: 2, tokens: 100, currency: "USD"},
                valueMode: "plain"
            }
        ];
        var view = createView("SpendView");
        if (!view)
            return;
        var scroll = findChild(view, "spendHistoryScroll");
        verify(scroll !== null);
        tryVerify(function () {
            return scroll.contentItem.contentHeight < scroll.availableHeight;
        }, 1000, "Short spend content must stay at its natural height");
        var value = findItem(view, function (item) {
            return item.text === "$2.00";
        });
        verify(value !== null);
        verify(value.mapToItem(scroll, 0, 0).y < scroll.availableHeight / 2, "Short provider totals must stay near the top of the body");
    }

    function test_selectionKeepsGeometryAndReturnsVisibleFocus() {
        applet.dailyPoints = [day("2026-10-16", 2), day("2026-10-17", 3)];
        var view = createView("SpendView");
        if (!view) return;
        var chart = findChild(view, "analysisHistoryChart");
        var y = chart.mapToItem(view, 0, 0).y;
        chart.focusPlot(Qt.TabFocusReason);
        keyClick(Qt.Key_End);
        verify(waitForPolish(view));
        compare(chart.mapToItem(view, 0, 0).y, y);
        var reset = findChild(view, "analysisAllDaysButton");
        reset.forceActiveFocus(Qt.TabFocusReason);
        keyClick(Qt.Key_Space);
        compare(chart.selectedIndex, -1);
        verify(!reset.activeFocus);
        keyClick(Qt.Key_Home);
        compare(chart.selectedIndex, 0);
        keyClick(Qt.Key_Escape);
        compare(chart.selectedIndex, -1);
    }

    function test_unavailableChartDaysInspectWithoutPinning_data() {
        return [
            {
                tag: "missing-gap",
                costs: [{
                    provider: "codex",
                    currency: "USD",
                    totals: {cost: 2, tokens: 20, currency: "USD"},
                    daily: [
                        {label: "2026-11-11", cost: 2, tokens: 20, currency: "USD"},
                        {label: "2026-11-13", cost: 0, tokens: 0, currency: "USD"}
                    ]
                }],
                expectedPeriodCost: 2
            },
            {
                tag: "duplicate-date",
                costs: [
                    {
                        provider: "codex",
                        currency: "USD",
                        totals: {cost: 5, tokens: 50, currency: "USD"},
                        daily: [
                            {label: "2026-11-11", cost: 2, tokens: 20, currency: "USD"},
                            {label: "2026-11-12", cost: 3, tokens: 30, currency: "USD"},
                            {label: "2026-11-13", cost: 0, tokens: 0, currency: "USD"}
                        ]
                    },
                    {
                        provider: "claude",
                        currency: "USD",
                        totals: {cost: 4, tokens: 40, currency: "USD"},
                        daily: [
                            {label: "2026-11-11", cost: 1, tokens: 10, currency: "USD"},
                            {label: "2026-11-12", cost: 1, tokens: 10, currency: "USD"},
                            {label: "2026-11-12", cost: 2, tokens: 20, currency: "USD"},
                            {label: "2026-11-13", cost: 0, tokens: 0, currency: "USD"}
                        ]
                    }
                ],
                expectedPeriodCost: 5
            }
        ];
    }

    function test_unavailableChartDaysInspectWithoutPinning(data) {
        applet.costs = data.costs;
        var view = createView("SpendView");
        if (!view) return;
        compare(view.dailyPoints.length, 3);
        compare(view.dailyPoints[1].label, "2026-11-12");
        compare(view.dailyPoints[1].value, null);
        var chart = findChild(view, "analysisHistoryChart");
        var allDays = findChild(view, "analysisAllDaysButton");
        var readout = findChild(chart, "chartPointValue");
        var plot = chart.nextItemInFocusChain(true).parent;

        // Keyboard inspection crosses the unavailable day without pinning it.
        chart.focusPlot(Qt.TabFocusReason);
        keyClick(Qt.Key_Home);
        compare(chart.selectedIndex, 0);
        compare(view.selectedDay, "2026-11-11");
        verify(allDays.visible);

        keyClick(Qt.Key_Right);
        compare(chart.selectedIndex, 1);
        compare(readout.text, "Unavailable");
        compare(view.selectedDay, "");
        verify(!allDays.visible);
        compare(view.presentedProviderCosts[0].totals.cost, data.expectedPeriodCost);

        // Measured zero days remain pinnable.
        keyClick(Qt.Key_Right);
        compare(chart.selectedIndex, 2);
        compare(view.selectedDay, "2026-11-13");
        verify(allDays.visible);

        // Clicking an unavailable day inspects it without pinning or carrying
        // a latent pin across a refresh that later populates that date.
        mouseClick(plot, plot.width / 2, plot.height / 2);
        compare(chart.selectedIndex, 1);
        compare(readout.text, "Unavailable");
        compare(view.selectedDay, "");
        verify(!allDays.visible);

        applet.costs = [{
            provider: "codex",
            currency: "USD",
            totals: {cost: 7, tokens: 70, currency: "USD"},
            daily: [
                {label: "2026-11-11", cost: 2, tokens: 20, currency: "USD"},
                {label: "2026-11-12", cost: 5, tokens: 50, currency: "USD"},
                {label: "2026-11-13", cost: 0, tokens: 0, currency: "USD"}
            ]
        }];
        compare(chart.selectedIndex, -1);
        compare(view.selectedDay, "");
    }

    function test_assistantAndKeyboardUseOneScrollViewport() {
        applet.dailyPoints = [day("2026-10-16", 2), day("2026-10-17", 3)];
        var view = createView("SpendView");
        if (!view) return;
        var scroll = findChild(view, "spendHistoryScroll");
        var toggle = findChild(view, "analysisAssistantToggle");
        var height = scroll.height;
        toggle.forceActiveFocus(Qt.TabFocusReason);
        tryVerify(function() {
            var pos = toggle.mapToItem(scroll, 0, 0);
            return pos.y >= 0 && pos.y + toggle.height <= scroll.height + 1;
        });
        keyClick(Qt.Key_Space);
        verify(waitForPolish(view));
        compare(scroll.height, height);
        var assistant = findChild(view, "analysisAssistant");
        verify(assistant.answerExpanded);
        tryVerify(function() {
            var top = assistant.mapToItem(scroll, 0, 0).y;
            return top >= -1 && top + Math.min(assistant.height, scroll.height) <= scroll.height + 1;
        }, 1000, "Opening the assistant reveals its content after layout, not only its toggle: "
            + JSON.stringify({top: assistant.mapToItem(scroll, 0, 0).y, height: assistant.height,
                viewport: scroll.height, available: scroll.availableHeight, content: scroll.contentItem.contentHeight,
                offset: scroll.contentItem.contentY}));
    }

    function test_providerFilterRetainsVisibleFocusAfterRowRebuild() {
        applet.costs = [{provider: "codex", totals: {cost: 2, tokens: 10, currency: "USD"}},
            {provider: "claude", totals: {cost: 3, tokens: 20, currency: "USD"}}];
        var view = createView("SpendView");
        if (!view) return;
        var filter = findChild(view, "analysisProviderFilter");
        filter.forceActiveFocus(Qt.TabFocusReason);
        filter.activated(2);
        compare(view.selectedProvider, "claude");
        verify(findChild(view, "analysisProviderFilter").activeFocus);
        applet.costs = [applet.costs[0]];
        var empty = findItem(view, function(item) { return item.plainText === "No history for this provider"; });
        verify(empty !== null && empty.visible);
        empty.helpfulAction.trigger();
        compare(view.selectedProvider, "");
        verify(findChild(view, "analysisProviderFilter").activeFocus);
    }

    function test_providerFilterSurvivesRangeReplacement() {
        var codex = {provider: "codex", totals: {cost: 2, tokens: 100, currency: "USD"}, valueMode: "plain"};
        var claude = {provider: "claude", totals: {cost: 3, tokens: 200, currency: "USD"}, valueMode: "plain"};
        applet.costs = [codex, claude];
        var view = createView("SpendView");
        if (!view)
            return;
        var filter = findChild(view, "analysisProviderFilter");
        filter.activated(2);
        compare(view.selectedProvider, "claude");
        applet.costHistoryDays = 7;
        applet.costs = [];
        compare(view.selectedProvider, "claude");
        compare(filter.currentValue, "claude");
        compare(view.providerCosts.length, 0);
        applet.costs = [codex, claude];
        compare(view.providerCosts.length, 1);
        compare(view.providerCosts[0].provider, "claude");
        applet.costHistoryPeriod = "month-to-date";
        applet.costs = [codex];
        compare(filter.currentValue, "claude");
        compare(view.providerCosts.length, 0);
        filter.activated(0);
        compare(view.selectedProvider, "");
        compare(view.providerCosts.length, 1);
        compare(applet.refreshes, 0);
    }

    function test_providerPickKeepsComboInSyncWithDisclosureAndReset() {
        applet.costs = [{provider: "codex", totals: {cost: 2, tokens: 10, currency: "USD"}},
            {provider: "claude", totals: {cost: 3, tokens: 20, currency: "USD"}}];
        var view = createView("SpendView");
        if (!view) return;
        var filter = findChild(view, "analysisProviderFilter");
        var icon = findChild(view, "analysisSelectedProviderIcon");
        verify(icon.visible);
        compare(icon.source, "view-list-symbolic");
        filter.incrementCurrentIndex();
        filter.activated(filter.currentIndex);
        compare(view.selectedProvider, "codex");
        compare(icon.provider, "codex");
        compare(icon.source, applet.providerIconSource("codex"));
        compare(filter.Accessible.description, filter.currentText);
        var card = findItem(view, function(item) { return item.modelData && item.modelData.provider === "codex" && item.checked !== undefined; });
        card.forceActiveFocus(Qt.TabFocusReason);
        keyClick(Qt.Key_Space);
        compare(view.selectedProvider, "codex");
        compare(filter.currentIndex, 1);
        applet.costs = [applet.costs[1]];
        var empty = findItem(view, function(item) { return item.plainText === "No history for this provider"; });
        empty.helpfulAction.trigger();
        compare(view.selectedProvider, "");
        compare(filter.currentIndex, 0);
        compare(icon.provider, "");
        compare(icon.source, "view-list-symbolic");
    }

    function test_providerFilterRevealsTruncatedSelection() {
        applet.costs = [{provider: "codex", totals: {cost: 2, tokens: 10, currency: "USD"}}];
        var view = createView("SpendView");
        if (!view) return;
        view.width = 320;
        mouseMove(view, view.width - 1, view.height - 1);
        var filter = findChild(view, "analysisProviderFilter");
        filter.activated(1);
        filter.forceActiveFocus(Qt.TabFocusReason);
        verify(waitForPolish(view));
        var tip = findChild(filter, "analysisProviderFilterToolTip");
        verify(tip !== null);
        verify(!tip.visible, "A fitting name needs no tooltip");
        applet.providerTitle = "Long <provider> & identity ".repeat(5);
        tryCompare(tip, "visible", true);
        compare(tip.plainText, applet.providerTitle);
        verify(tip.text.indexOf("&lt;provider&gt;") >= 0);
        var refresh = findChild(view, "analysisRefreshButton");
        refresh.forceActiveFocus(Qt.TabFocusReason);
        tryCompare(tip, "visible", false);
        mouseMove(filter, filter.width / 2, filter.height / 2);
        tryCompare(tip, "visible", true);
        mouseMove(view, view.width - 1, view.height - 1);
        tryCompare(tip, "visible", false);
        filter.forceActiveFocus(Qt.TabFocusReason);
        tryCompare(tip, "visible", true);
        filter.popup.open();
        tryCompare(tip, "visible", false);
        filter.popup.close();
        filter.forceActiveFocus(Qt.TabFocusReason);
        tryCompare(tip, "visible", true);
        compare(view.selectedProvider, "codex");
        compare(applet.refreshes, 0);
    }

    function test_providerMenuRevealsKeyboardHighlightedName() {
        applet.costs = [{provider: "codex", totals: {cost: 2, tokens: 10, currency: "USD"}}];
        applet.providerTitle = "Long <provider> & identity ".repeat(5);
        var view = createView("SpendView");
        if (!view) return;
        view.width = 320;
        var filter = findChild(view, "analysisProviderFilter");
        filter.activated(1);
        mouseMove(view, view.width - 1, view.height - 1);
        filter.forceActiveFocus(Qt.TabFocusReason);
        keyClick(Qt.Key_Space);
        tryCompare(filter.popup, "visible", true);
        tryCompare(filter.popup, "opened", true);
        tryCompare(filter, "highlightedIndex", 1);
        var option = findItem(filter.popup.contentItem, function(item) {
            return item.plainText === applet.providerTitle && item.highlighted === true;
        });
        verify(option !== null);
        var tip = findChild(option, "analysisProviderOptionToolTip");
        verify(tip !== null);
        tryCompare(tip, "visible", true);
        compare(tip.plainText, applet.providerTitle);
        compare(tip.delay, 0);
        verify(tip.text.indexOf("&lt;provider&gt;") >= 0);
        filter.forceActiveFocus(Qt.TabFocusReason);
        keyClick(Qt.Key_Up);
        tryCompare(tip, "visible", false);
        keyClick(Qt.Key_Down);
        tryCompare(tip, "visible", true);
        filter.popup.close();
        tryCompare(tip, "visible", false);
        applet.providerTitle = "Codex";
        filter.forceActiveFocus(Qt.TabFocusReason);
        keyClick(Qt.Key_Space);
        tryCompare(filter.popup, "opened", true);
        option = findItem(filter.popup.contentItem, function(item) {
            return item.plainText === "Codex" && item.highlighted === true;
        });
        verify(option !== null);
        tip = findChild(option, "analysisProviderOptionToolTip");
        verify(tip !== null);
        tryCompare(tip, "visible", false);
        filter.popup.close();
        compare(applet.refreshes, 0);
    }

    function test_providerMenuHidesRetainedPointerHighlight() {
        applet.costs = [{provider: "codex", totals: {cost: 2, tokens: 10, currency: "USD"}}];
        applet.providerTitle = "Long <provider> & identity ".repeat(5);
        var view = createView("SpendView");
        if (!view) return;
        view.width = 320;
        var filter = findChild(view, "analysisProviderFilter");
        filter.activated(1);
        mouseMove(view, view.width - 1, view.height - 1);
        mouseClick(filter, filter.width / 2, filter.height / 2);
        tryCompare(filter.popup, "opened", true);
        // Input needs settled geometry; an idle popup need not swap another frame.
        verify(waitForPolish(filter.popup.contentItem.Window.window));
        mouseMove(view, view.width - 1, view.height - 1);
        var option = findItem(filter.popup.contentItem, function(item) {
            return item.plainText === applet.providerTitle;
        });
        verify(option !== null);
        var tip = findChild(option, "analysisProviderOptionToolTip");
        verify(tip !== null);
        var allOption = findItem(filter.popup.contentItem, function(item) {
            return item.plainText === "All providers";
        });
        verify(allOption !== null);
        mouseMove(allOption, allOption.width / 2, allOption.height / 2);
        tryCompare(filter, "highlightedIndex", 0);
        mouseMove(option, option.width / 2, option.height / 2);
        tryCompare(option, "hovered", true);
        verify(tip.delay > 0, "Pointer reveal keeps the native delay");
        // A visible tooltip can still be entering and generating hover events.
        tryCompare(tip, "opened", true);
        filter.forceActiveFocus(Qt.TabFocusReason);
        keyClick(Qt.Key_Up);
        verify(option.hovered, "The pointer remains on the previous option");
        tryCompare(tip, "visible", false, 1000);
        keyClick(Qt.Key_Down);
        tryCompare(tip, "opened", true);
        compare(tip.delay, 0);
        mouseMove(option, option.width / 2 + 2, option.height / 2);
        tryVerify(function() { return tip.delay > 0; });
        mouseMove(view, view.width - 1, view.height - 1);
        tryCompare(option, "hovered", false);
        verify(option.highlighted, "The native menu retains the pointer highlight");
        tryCompare(tip, "visible", false, 1000);
        filter.forceActiveFocus(Qt.TabFocusReason);
        keyClick(Qt.Key_Up);
        keyClick(Qt.Key_Down);
        tryCompare(tip, "opened", true);
        compare(tip.delay, 0, "Keyboard inspection resumes without a pointer delay");
        filter.popup.close();
    }

    function test_closedProviderKeysDoNotStartMenuInspection_data() {
        return [
            {tag: "up", key: Qt.Key_Up}, {tag: "down", key: Qt.Key_Down},
            {tag: "home", key: Qt.Key_Home}, {tag: "end", key: Qt.Key_End},
            {tag: "return", key: Qt.Key_Return}, {tag: "enter", key: Qt.Key_Enter}
        ];
    }
    function test_closedProviderKeysDoNotStartMenuInspection(data) {
        applet.costs = [{provider: "codex", totals: {cost: 2, tokens: 10, currency: "USD"}}];
        applet.providerTitle = "Long <provider> & identity ".repeat(5);
        var view = createView("SpendView");
        if (!view) return;
        view.width = 320;
        var filter = findChild(view, "analysisProviderFilter");
        filter.activated(1);
        mouseMove(view, view.width - 1, view.height - 1);
        filter.forceActiveFocus(Qt.TabFocusReason);
        keyClick(data.key);
        verify(!filter.popup.visible, "Closed-combo selection keys must not open the menu");
        mouseClick(filter, filter.width / 2, filter.height / 2);
        tryCompare(filter.popup, "opened", true);
        var option = findItem(filter.popup.contentItem, function(item) {
            return item.plainText === applet.providerTitle;
        });
        verify(option !== null);
        var tip = findChild(option, "analysisProviderOptionToolTip");
        verify(tip !== null);
        verify(tip.delay > 0, "A pointer-opened menu must retain the native tooltip delay");
        if (!option.hovered) verify(!tip.visible);
        filter.popup.close();
        compare(applet.refreshes, 0);
    }

    function test_providerFilterKeepsWidthAcrossAnalysisModes() {
        applet.costs = [{provider: "codex", totals: {cost: 2, tokens: 10, currency: "USD"}}];
        var view = createView("SpendView");
        if (!view) return;
        var filter = findChild(view, "analysisProviderFilter");
        var expand = findChild(view, "analysisExpandButton");
        // Leave room for the desktop style's wider range combo. Width may
        // shrink when constrained; stability applies when the cap can fit.
        view.width = 800;
        verify(waitForPolish(view));
        filter.activated(1);
        var compactWidth = filter.width;
        // Native styles may size the menu to its contents independently;
        // the closed filter must keep its width across analysis modes.
        expand.clicked();
        view.width = 900;
        verify(waitForPolish(view));
        compare(filter.width, compactWidth);
        compare(view.selectedProvider, "codex");
        expand.clicked();
        view.width = 800;
        verify(waitForPolish(view));
        compare(filter.width, compactWidth);
        view.width = 612;
        verify(waitForPolish(view));
        verify(filter.width <= compactWidth);
        view.width = 320;
        verify(waitForPolish(view));
        verify(filter.width <= view.width);
        compare(view.selectedProvider, "codex");
    }

    function test_providerOrderDoesNotChangeChartCurrency() {
        function cost(provider, currency, amount, tokens) {
            var day = {label: "2026-11-13", cost: amount, tokens: tokens, currency: currency};
            return {provider: provider, currency: currency, totals: day, daily: [day]};
        }
        applet.costs = [cost("claude", "USD", 3, 100), cost("codex", "EUR", 90, 200),
            cost("gemini", "USD", 7, 300)];
        applet.providerOrderRaw = "codex,gemini,claude";
        var view = createView("SpendView");
        if (!view) return;
        var chart = findItem(view, function(item) { return item.lineSeries !== undefined; });
        compare(view.spendCurrency, "USD");
        verify(findItem(view, function(item) { return item.text === "Cost (USD subtotal)"; }) !== null);
        compare(view.dailyPoints[0].value, 10);
        compare(chart.lineSeries.map(function(series) { return series.provider; }), ["gemini", "claude"]);
        compare(chart.lineSeries.map(function(series) { return series.points[0].value; }), [7, 3]);
        verify(chart.axisLabels[0].indexOf("$") === 0);
        applet.providerOrderRaw = "claude,codex,gemini";
        compare(chart.lineSeries.map(function(series) { return series.provider; }), ["claude", "gemini"]);
        compare(view.dailyPoints[0].value, 10);
        applet.providerOrderRaw = "codex,gemini,claude";
        applet.costHistoryMetric = "tokens";
        compare(view.dailyPoints[0].value, 600);
        compare(chart.lineSeries.map(function(series) { return series.provider; }), ["codex", "gemini", "claude"]);
        compare(chart.lineSeries.map(function(series) { return series.points[0].value; }), [200, 300, 100]);
    }

    function test_incompleteProviderQualifiesDailyReadouts_data() {
        return [
            {tag: "missing-money", metric: "cost", currency: "USD", expected: "$0.00 (partial)"},
            {tag: "foreign-money", metric: "cost", currency: "EUR", expected: "$0.00"},
            {tag: "foreign-tokens", metric: "tokens", currency: "EUR", expected: "7 (partial)"}
        ];
    }

    function test_incompleteProviderQualifiesDailyReadouts(data) {
        var recorded = {label: "2026-11-03", cost: 0, tokens: 7, currency: "USD"};
        var later = {label: "2026-11-13", cost: 2, tokens: 9, currency: data.currency};
        applet.costHistoryMetric = data.metric;
        applet.costs = [
            {provider: "claude", totals: recorded, daily: [recorded]},
            {provider: "codex", totals: later, daily: [later], historyCoverageEstablished: false}
        ];
        var view = createView("SpendView");
        if (!view) return;
        var chart = findChild(view, "analysisHistoryChart");
        chart.selectedIndex = 0;
        compare(view.selectedDay, recorded.label);
        compare(chart.points[0].value, data.metric === "tokens" ? 7 : 0);
        compare(findChild(chart, "chartPointValue").text, data.expected);
        view.activityExpanded = true;
        var heatmap = findChild(view, "spendHeatmap");
        heatmap.hoveredDay = recorded.label;
        compare(heatmap.inspectedValue, data.expected.replace("7 ", "7 tokens "));
        compare(view.presentedProviderCosts[0].totals.cost, 0);
        compare(view.presentedProviderCosts[1].totals.cost, null);
    }

    function test_providerLineQualifiesOnlyDaysWithExcludedRequests() {
        var partial = {label: "2026-11-12", cost: 2, tokens: 7, currency: "USD", incompleteRequests: 1};
        var complete = {label: "2026-11-13", cost: 2, tokens: 7, currency: "USD"};
        applet.costs = [{provider: "codex", totals: complete, daily: [partial, complete]}];
        var view = createView("SpendView");
        if (!view) return;
        var chart = findChild(view, "analysisHistoryChart");
        var preview = findChild(chart, "chartLinePreview");
        for (var metric of ["cost", "tokens"]) {
            applet.costHistoryMetric = metric;
            var value = metric === "cost" ? "$2.00" : "7";
            compare(chart.pointInspectionText(0).split("\n")[1], "Codex: " + value + " (partial)");
            compare(chart.pointInspectionText(1).split("\n")[1], "Codex: " + value);
            mouseMove(preview.parent, chart.lineMarkerInset + 1, preview.parent.height / 2);
            tryCompare(preview, "visible", true);
            var total = findChild(preview, "chartPreviewTotal");
            var provider = findItem(preview, function(item) { return item !== total && item.text === value + " (partial)"; });
            verify(provider !== null);
            tryCompare(provider, "truncated", false);
            tryCompare(total, "truncated", false);
            mouseMove(testCase, 0, 0);
        }
    }

    function test_missingDailyHistoryOffersTokensAndKeepsFocus() {
        applet.costs = [{provider: "codex", currency: "USD", daily: [],
            totals: {cost: 2, tokens: 10, currency: "USD"}}];
        var view = createView("SpendView");
        if (!view) return;
        var emptyChart = findChild(view, "analysisChartEmptyState");
        var action = findChild(view, "analysisShowTokensButton");
        verify(emptyChart.visible);
        verify(action.visible);
        action.forceActiveFocus(Qt.TabFocusReason);
        keyClick(Qt.Key_Space);
        compare(applet.costHistoryMetric, "tokens");
        verify(!action.visible);
        var toggle = findChild(view, "analysisMetricToggle");
        var tokensChoice = findItem(toggle, function(item) { return item.text === "Tokens" && item.activeFocus; });
        verify(tokensChoice !== null);
        compare(applet.refreshes, 0);
    }

    function test_weeklyComparisonHelpStaysUnderItsValue() {
        applet.costs = [{provider: "codex", daily: [], totals: {cost: 2, tokens: 10, currency: "USD"}}];
        var view = createView("SpendView", 960);
        if (!view) return;
        var comparison = findItem(view, function(item) { return item.text === "Unavailable" && item.activeFocusOnTab; });
        verify(comparison !== null);
        var help = findItem(view, function(item) { return item.text === comparison.Accessible.description; });
        verify(help !== null && help.visible);
        var cost = findItem(view, function(item) { return item.text === "Cost" && item.parent === comparison.parent; });
        verify(cost !== null);

        verify(waitForPolish(view));
        verify(comparison.x > 0);
        verify(Math.abs(comparison.width - cost.width) <= 1);
        compare(help.x, comparison.x);
        compare(help.width, comparison.width);
        verify(help.y >= comparison.y + comparison.height);

        var label = findItem(view, item => item.text === "Last 7 days vs previous 7");
        label.text = "Last 7 days vs previous 7 ".repeat(4);
        verify(waitForRendering(view));
        tryVerify(() => label.height > cost.height + 1);
        fuzzyCompare(cost.y + cost.height, label.y + label.height, 1,
            "Wrapped captions should keep the last line next to the values");

        view.width = 320;
        tryCompare(comparison, "x", 0);
        compare(help.x, comparison.x);
        compare(help.width, comparison.width);
        verify(help.y >= comparison.y + comparison.height);
    }

    function test_tokenExclusionsKeepTheSummaryQualified_data() {
        return [
            {tag: "token-only", costs: [{provider: "codex", daily: [], totals: {cost: null, tokens: 20},
                trust: {incompleteRequests: 2}}]},
            {tag: "mixed-currencies", costs: [
                {provider: "codex", daily: [], totals: {cost: 1, tokens: 10, currency: "USD"}},
                {provider: "claude", daily: [], totals: {cost: 2, tokens: 20, currency: "EUR"},
                    trust: {incompleteRequests: 2}}
            ]}
        ];
    }

    function test_tokenExclusionsKeepTheSummaryQualified(data) {
        applet.costs = data.costs;
        var view = createView("SpendView");
        if (!view) return;
        verify(findItem(view, function(item) { return item.text === "Tokens (partial)"; }) !== null);
        var value = findItem(view, function(item) { return item.Accessible.description === "2 incomplete requests excluded"; });
        verify(value !== null);
        var indicator = findChild(value, "summaryFocusIndicator");
        verify(indicator !== null && !indicator.visible);
        value.forceActiveFocus(Qt.TabFocusReason);
        verify(value.activeFocus);
        verify(indicator.visible && indicator.width > 0);
        var tip = findChild(value, "analysisSummaryValueToolTip");
        verify(tip !== null);
        tryVerify(function() { return tip.visible; });
        keyClick(Qt.Key_Tab);
        verify(!indicator.visible);
    }

    function test_incompleteScanQualifiesTokensAcrossCurrencies() {
        applet.costs = [
            {provider: "claude", totals: {cost: 1, tokens: 10, currency: "USD"}, daily: []},
            {provider: "codex", totals: {cost: 2, tokens: 20, currency: "EUR"}, daily: [],
                historyCoverageEstablished: false}
        ];
        var view = createView("SpendView");
        if (!view) return;
        verify(findItem(view, function(item) { return item.text === "Tokens (partial)"; }) !== null);
        verify(findItem(view, function(item) {
            return item.Accessible.description === "The local history scan is incomplete.";
        }) !== null);
    }

    function spendChart(points) {
        applet.dailyPoints = points;
        var view = createView("SpendView");
        if (!view)
            return null;
        var chart = findItem(view, function (item) {
            return item.selectedIndex !== undefined && item.plotHeight !== undefined;
        });
        verify(chart !== null);
        return chart;
    }

    function day(label, value) {
        return { label: label, value: value, displayValue: "$" + value };
    }

    function test_spendSelectionFollowsDateAfterRefresh_data() {
        return [
            { tag: "same-days", points: [day("2026-10-16", 2), day("2026-10-17", 9)] },
            { tag: "older-day-arrives", points: [day("2026-10-15", 1), day("2026-10-16", 2), day("2026-10-17", 9)] },
            { tag: "older-day-expires", points: [day("2026-10-17", 9)] },
            { tag: "selected-day-disappears", points: [day("2026-10-16", 2), day("2026-10-18", 4)], missing: true },
            { tag: "selected-day-duplicated", points: [day("2026-10-16", 2), day("2026-10-17", 3), day("2026-10-17", 4)], missing: true },
            { tag: "empty-history", points: [], missing: true }
        ];
    }

    function test_spendSelectionFollowsDateAfterRefresh(data) {
        var chart = spendChart([day("2026-10-16", 2), day("2026-10-17", 3)]);
        if (!chart)
            return;
        chart.selectedIndex = 1;
        chart.hoveredIndex = 0;
        applet.dailyPoints = data.points;
        if (data.missing) {
            compare(chart.selectedIndex, -1);
        } else {
            verify(chart.selectedIndex >= 0);
            compare(chart.points[chart.selectedIndex].label, "2026-10-17");
            compare(chart.pointDisplayValue(chart.points[chart.selectedIndex]), "$9.00");
        }
        compare(chart.hoveredIndex, -1);
        compare(applet.refreshes, 0);
    }

    function test_spendContextChangeClearsSelection_data() {
        return [
            { tag: "metric", property: "costHistoryMetric", value: "tokens" },
            { tag: "days", property: "costHistoryDays", value: 7 },
            { tag: "period", property: "costHistoryPeriod", value: "month-to-date" }
        ];
    }

    function test_spendContextChangeClearsSelection(data) {
        var chart = spendChart([day("2026-10-16", 2), day("2026-10-17", 3)]);
        if (!chart)
            return;
        chart.selectedIndex = 1;
        chart.hoveredIndex = 0;
        applet[data.property] = data.value;
        compare(chart.selectedIndex, -1);
        compare(chart.hoveredIndex, -1);
        applet.dailyPoints = [day("2026-10-16", 2), day("2026-10-17", 9)];
        compare(chart.selectedIndex, -1);
        compare(applet.refreshes, 0);
    }

    function test_shortErrorStartsAtTop_data() {
        return [
            {
                tag: "spend",
                type: "SpendView"
            },
            {
                tag: "sessions",
                type: "SessionsView"
            }
        ];
    }

    function test_shortErrorStartsAtTop(data) {
        if (data.type === "SpendView")
            applet.costErrorText = "Synthetic short failure";
        else
            applet.sessionsErrorText = "Synthetic short failure";
        var view = createView(data.type);
        if (!view)
            return;
        var message = findItem(view, function (item) {
            return typeof item.plainText === "string" && item.plainText.indexOf("Synthetic short failure") >= 0;
        });
        verify(message !== null);
        tryCompare(message, "y", 0);
    }

    function test_disablingCostHistoryCollapsesExpandedView() {
        var view = createView("SpendView");
        if (!view)
            return;
        var expandButton = findChild(view, "analysisExpandButton");
        verify(expandButton !== null && expandButton.visible);
        verify(!view.expandedView);
        expandButton.clicked();
        verify(view.expandedView);
        applet.costUsageEnabled = false;
        verify(!expandButton.visible);
        verify(!view.expandedView);
        applet.costUsageEnabled = true;
        verify(expandButton.visible);
        verify(!view.expandedView);
    }

    function test_dailyActivitySummaryHidesOnShortRange() {
        var longRange = Array.from({length: 10}, function(_, index) {
            return day("2026-10-" + (10 + index), index + 1);
        });
        applet.dailyPoints = longRange;
        var view = createView("SpendView");
        if (!view)
            return;
        var toggle = findChild(view, "analysisActivityToggle");
        var summary = findChild(view, "spendActivitySummary");
        verify(toggle !== null && summary !== null);
        verify(toggle.visible && !summary.visible);
        toggle.clicked();
        verify(view.activityExpanded && summary.visible);
        applet.dailyPoints = longRange.slice(0, 7);
        verify(!toggle.visible);
        verify(!summary.visible);
        applet.dailyPoints = longRange;
        verify(toggle.visible && summary.visible);
    }
}
