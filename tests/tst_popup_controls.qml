import QtQuick
import QtTest
import "../contents/ui/components" as Components

TestCase {
    id: testCase

    name: "PopupControls"
    when: windowShown
    width: 620
    height: 300
    visible: true

    property var componentHolders: []
    readonly property var provider: ({
            provider: "codex",
            title: "Codex",
            account: "demo@example.com",
            planText: "Pro",
            hasIncident: false
        })

    Components.UsageWindowText {
        id: usageLabels
        function i18n(source) {
            for (var i = 1; i < arguments.length; i++)
                source = source.replace("%" + i, String(arguments[i]));
            return source;
        }
    }

    QtObject {
        id: applet

        property bool loading: false
        property string lastUpdatedText: "Updated 12:00"
        property string providerUpdatedText: "Provider updated 11:55"
        property real secondaryTextOpacity: 0.7
        property real valueTextOpacity: 0.85
        property real roundedSurfaceRadius: 8
        property real nestedSurfaceRadius: 4
        property real compactMeterTrackHeight: 5

        function providerColor() {
            return Qt.rgba(0.2, 0.6, 0.7, 1);
        }
        function providerUsageTimestamp(item) {
            return item && item.lastGoodAtMs > 0 ? providerUpdatedText : "";
        }
        function providerReadableColor() {
            return providerColor();
        }
        function readableAccentColor(accent, background) {
            return accent;
        }
        function providerIconSource() {
            return "view-statistics";
        }
        function providerIconIsMask() {
            return true;
        }
        function withAlpha(color, alpha) {
            return Qt.rgba(color.r, color.g, color.b, alpha);
        }
        function switcherMetricRow(item) {
            return item.testRow || null;
        }
        function overviewMeterRows(item) {
            return item.testRows || [];
        }
        function resetTextForRow(row) {
            return row.reset ? resetLabel(row.reset) : "";
        }
        function quotaDescription(row) {
            var reset = resetTextForRow(row);
            var text = row.label + ": " + usagePercentText(row);
            return reset.length > 0 ? text + " - " + reset : text;
        }
        function displayPercent(row) {
            return row.leftPercent;
        }
        function resetLabel(value) {
            return "Resets " + value;
        }
        function lastGoodUsageText() {
            return "Last known usage, 8 minutes ago";
        }
        function usagePercentText(row) { return usageLabels.percentText(row, false); }
        function usageConfidenceText(row) { return usageLabels.confidenceText(row); }
        function statusBadgeText() {
            return "Issue";
        }
        function statusBadgeColor() {
            return "red";
        }
        function quotaMeterColor() {
            return providerColor();
        }
        property bool accountsLoading: false
        property var accountOptions: []
        property string accountsError: ""
        property string selectedAccountKey: ""
        property string accountAvailability: ""
        property string accountNotice: ""
        property string requestedAccountProvider: ""
        function accountLoadingForProvider() {
            return accountsLoading;
        }
        function accountAvailabilityForProvider() {
            return accountAvailability;
        }
        function accountNoticeForProvider() {
            return accountNotice;
        }
        function accountOptionsForProvider() {
            return accountOptions;
        }
        function accountErrorForProvider() {
            return accountsError;
        }
        function selectedAccountForProvider() {
            return selectedAccountKey;
        }
        function accountDisplayLabel(item) {
            return item.label;
        }
        function accountSubtitle(item) {
            return item.subtitle || "";
        }
        function accountIsSelected(item) {
            return !!item.selected;
        }
        function accountKey(item) {
            return item.key;
        }
        function selectAccount(providerID, key) {
            selectedAccountKey = key;
        }
        function loadAccounts(providerID) {
            requestedAccountProvider = providerID;
        }
    }

    SignalSpy {
        id: actionSpy
    }

    function createControl(type, properties, parentItem) {
        var holder;
        try {
            holder = Qt.createQmlObject('import QtQuick; import "../contents/ui/components" as Components; ' + 'QtObject { property Component control: Component { Components.' + type + ' { function i18n(text) { return text } } } }', testCase, Qt.resolvedUrl("PopupControlsTest.qml"));
        } catch (error) {
            if (/module "org\.kde\.(kirigami|plasma\.components)" is not installed/.test(String(error))) {
                skip("Popup controls need the optional KDE QML modules");
                return null;
            }
            throw error;
        }
        componentHolders.push(holder);
        var control = createTemporaryObject(holder.control, parentItem || testCase, properties);
        verify(control !== null);
        return control;
    }

    function cleanup() {
        actionSpy.target = null;
        actionSpy.signalName = "";
        actionSpy.clear();
        applet.lastUpdatedText = "Updated 12:00";
        applet.providerUpdatedText = "Provider updated 11:55";
        applet.accountsLoading = false;
        applet.accountOptions = [];
        applet.accountsError = "";
        applet.selectedAccountKey = "";
        applet.accountAvailability = "";
        applet.accountNotice = "";
        applet.requestedAccountProvider = "";
    }

    function cleanupTestCase() {
        for (var i = 0; i < componentHolders.length; i++) {
            componentHolders[i].destroy();
        }
    }

    function findText(item, text) {
        if (item.text === text)
            return item;
        var children = item.children || [];
        for (var i = 0; i < children.length; i++) {
            var found = findText(children[i], text);
            if (found)
                return found;
        }
        return null;
    }

    function test_refreshKeepsSizeAndCannotRepeatWhileBusy() {
        var control = createControl("RefreshButton", {
            label: "Refresh"
        });
        if (!control)
            return;
        actionSpy.target = control;
        actionSpy.signalName = "requested";
        var idleWidth = control.width;
        var idleHeight = control.height;
        verify(idleWidth > 0 && idleHeight > 0);
        mouseClick(control, idleWidth / 2, idleHeight / 2);
        compare(actionSpy.count, 1);
        control.busy = true;
        compare(control.width, idleWidth);
        compare(control.height, idleHeight);
        mouseClick(control, idleWidth / 2, idleHeight / 2);
        compare(actionSpy.count, 1);
        control.busy = false;
        mouseClick(control, idleWidth / 2, idleHeight / 2);
        compare(actionSpy.count, 2);
    }

    function test_overviewShowsKeyboardFocusOnlyForKeyboardNavigation() {
        var row = createControl("OverviewProviderRow", {
            applet: applet,
            modelData: provider,
            width: 540
        });
        if (!row)
            return;
        actionSpy.target = row;
        actionSpy.signalName = "selected";
        row.nextItemInFocusChain(true).forceActiveFocus(Qt.TabFocusReason);
        tryCompare(row, "keyboardFocusVisible", true);
        keyClick(Qt.Key_Space);
        compare(actionSpy.count, 1);
        compare(actionSpy.signalArguments[0][0].provider, "codex");
        mouseClick(row, row.width / 2, row.height / 2);
        compare(actionSpy.count, 2);
        tryCompare(row, "keyboardFocusVisible", false);
    }

    // Each quota window is named beside its own meter, so a short session
    // window can never stand in for an exhausted weekly one.
    function test_overviewNamesEveryQuotaWindow_data() {
        return [
            {tag: "ltr", mirrored: false, width: 540},
            {tag: "rtl", mirrored: true, width: 540},
            {tag: "narrow-ltr", mirrored: false, width: 240},
            {tag: "narrow-rtl", mirrored: true, width: 240}
        ];
    }

    function test_overviewNamesEveryQuotaWindow(data) {
        failOnWarning(/Qt Quick Layouts: Detected recursive rearrange/);
        var measured = Object.assign({}, provider, {
            testRows: [
                {label: "Session", hasPercent: true, leftPercent: 57, reset: "in 2h"},
                {label: "Weekly", hasPercent: true, leftPercent: 0}
            ]
        });
        var row = createControl("OverviewProviderRow", {
            applet: applet, modelData: measured, width: data.width
        });
        if (!row)
            return;
        row.LayoutMirroring.enabled = data.mirrored;
        row.LayoutMirroring.childrenInherit = true;
        waitForRendering(row);
        verify(findText(row, "Session") !== null);
        verify(findText(row, "Resets in 2h") !== null);
        verify(findText(row, "57% left") !== null);
        verify(findText(row, "Weekly") !== null);
        verify(findText(row, "0% left") !== null);
        var caption = findText(row, "Session");
        var reset = findText(row, "Resets in 2h");
        var percent = findText(row, "57% left");
        verify(caption.width >= caption.implicitWidth);
        verify(reset.width >= reset.implicitWidth);
        // Quotas span the card inset below the identity, without reserving
        // side columns for the provider icon and navigation affordance.
        var title = findText(row, "Codex");
        var identityHeader = title.parent.parent;
        var quotaHeader = caption.parent;
        compare(quotaHeader.width, identityHeader.width);
        compare(quotaHeader.mapToItem(row, 0, 0).x, identityHeader.mapToItem(row, 0, 0).x);
        verify(quotaHeader.mapToItem(row, 0, 0).y
            >= identityHeader.mapToItem(row, 0, identityHeader.height).y);
        if (data.mirrored) {
            verify(percent.x + percent.width <= reset.x);
            verify(reset.x + reset.width <= caption.x);
        } else {
            verify(caption.x + caption.width <= reset.x);
            verify(reset.x + reset.width <= percent.x);
        }
    }

    function test_overviewQuotaFontsStayInsideTheirHeader_data() {
        return [
            {tag: "large-caption", caption: 60, reset: 60, percent: 20},
            {tag: "large-percent", caption: 20, reset: 20, percent: 60},
            {tag: "large-reset", caption: 12, reset: 54, percent: 20}
        ];
    }

    function test_overviewQuotaFontsStayInsideTheirHeader(data) {
        failOnWarning(/Binding loop|recursive rearrange/);
        var row = createControl("OverviewProviderRow", {
            applet: applet, width: 540,
            modelData: Object.assign({}, provider, {testRows: [
                {label: "Session", hasPercent: true, leftPercent: 57, reset: "in 2h"}
            ]})
        });
        if (!row) return;
        waitForRendering(row);
        var caption = findText(row, "Session");
        var reset = findText(row, "Resets in 2h");
        var percent = findText(row, "57% left");
        caption.font = Qt.font({family: caption.font.family, pixelSize: data.caption});
        reset.font = Qt.font({family: reset.font.family, pixelSize: data.reset});
        percent.font = Qt.font({family: percent.font.family, pixelSize: data.percent});
        wait(0);
        verify(waitForPolish(row));
        var header = caption.parent;
        tryCompare(header, "height", header.implicitHeight);
        for (var label of [caption, reset, percent]) {
            verify(label.y >= -0.5, "Quota text extends above its header");
            verify(label.y + label.height <= header.height + 0.5,
                "Quota text extends below its header: " + JSON.stringify({
                    y: label.y, height: label.height, implicitHeight: label.implicitHeight,
                    baseline: label.baselineOffset, headerHeight: header.height,
                    headerImplicitHeight: header.implicitHeight}));
            fuzzyCompare(label.y + label.baselineOffset,
                percent.y + percent.baselineOffset, 0.5);
        }
    }

    // The meters and resets are only visual; the row's accessible description
    // must follow the drawn order: detail line, then each named window.
    function test_overviewDescribesItsQuotaToAssistiveTools() {
        var measured = Object.assign({}, provider, {
            testRows: [
                {label: "Session", hasPercent: true, leftPercent: 42.4, reset: "in 2h"},
                {label: "Weekly", hasPercent: true, leftPercent: 80}
            ]
        });
        var row = createControl("OverviewProviderRow", {
            applet: applet, modelData: measured, width: 540
        });
        if (!row)
            return;
        var focus = row.nextItemInFocusChain(true);
        compare(focus.Accessible.name, "Codex");
        compare(focus.Accessible.description,
            "demo@example.com. Session: 42% left - Resets in 2h. Weekly: 80% left");
        row.modelData = {provider: "claude", title: "Claude", account: ""};
        compare(focus.Accessible.description, "");
        row.modelData = provider;
        compare(focus.Accessible.description, "demo@example.com");
    }

    // A stale row keeps its account beside the freshness note, joined with
    // the separator the other popup header lines use.
    function test_overviewStaleDetailKeepsItsContext() {
        var row = createControl("OverviewProviderRow", {
            applet: applet, modelData: Object.assign({}, provider, {usageStale: true}), width: 540
        });
        if (!row)
            return;
        compare(row.detail, "demo@example.com \u00b7 Last known usage, 8 minutes ago");
        row.modelData = Object.assign({}, provider, {account: "", usageStale: true});
        compare(row.detail, "Last known usage, 8 minutes ago");
        row.modelData = provider;
        compare(row.detail, "demo@example.com");
    }

    function findToolTip(item) {
        var data = item.data || [];
        for (var i = 0; i < data.length; i++) {
            if (data[i] && data[i].plainText !== undefined && data[i].delay !== undefined)
                return data[i];
        }
        return null;
    }

    // Elided title or detail text must stay readable on hover, and a row whose
    // text fits must not grow a redundant tooltip.
    function test_overviewRevealsTruncatedTextOnHover() {
        var longAccount = "a-very-long-account-name-that-cannot-fit@example.com";
        var row = createControl("OverviewProviderRow", {
            applet: applet,
            modelData: Object.assign({}, provider, {account: longAccount}),
            width: 180
        });
        if (!row)
            return;
        var tip = findToolTip(row);
        verify(tip !== null);
        tryVerify(function () { return row.textTruncated; });
        compare(tip.plainText, "Codex\n" + longAccount);
        mouseMove(row, row.width / 2, row.height / 2);
        tryCompare(tip, "visible", true);
        mouseMove(testCase, testCase.width - 1, testCase.height - 1);
        tryCompare(tip, "visible", false);
        row.width = 600;
        tryVerify(function () { return !row.textTruncated; });
        mouseMove(row, row.width / 2, row.height / 2);
        wait(tip.delay + 100);
        verify(!tip.visible);
    }

    // A quota caption cut short by a narrow popup joins the tooltip text.
    function test_overviewRevealsTruncatedQuotaCaption() {
        var row = createControl("OverviewProviderRow", {
            applet: applet,
            modelData: Object.assign({}, provider, {
                account: "",
                testRows: [{label: "Weekly", hasPercent: true, leftPercent: 10,
                            reset: "on Saturday 18 October 2026 at 23:59"}]
            }),
            width: 600
        });
        if (!row)
            return;
        tryVerify(function () { return !row.textTruncated; });
        row.width = 200;
        tryVerify(function () { return row.textTruncated; });
        compare(findToolTip(row).plainText,
            "Codex\nWeekly \u00b7 Resets on Saturday 18 October 2026 at 23:59");
    }

    // Keyboard users reach the same full text as pointer users, as tabs do.
    function test_overviewRevealsTruncatedTextOnKeyboardFocus() {
        var row = createControl("OverviewProviderRow", {
            applet: applet,
            modelData: Object.assign({}, provider, {
                account: "a-very-long-account-name-that-cannot-fit@example.com"
            }),
            width: 180
        });
        if (!row)
            return;
        var tip = findToolTip(row);
        tryVerify(function () { return row.textTruncated; });
        row.nextItemInFocusChain(true).forceActiveFocus(Qt.TabFocusReason);
        tryCompare(tip, "visible", true);
        row.nextItemInFocusChain(true).focus = false;
        tryCompare(tip, "visible", false);
    }

    function test_refreshSupportsKeyboardActivation() {
        var control = createControl("RefreshButton", {
            label: "Refresh"
        });
        if (!control)
            return;
        actionSpy.signalName = "requested";
        actionSpy.target = control;
        var button = control.nextItemInFocusChain(true);
        button.forceActiveFocus(Qt.TabFocusReason);
        control.requested.connect(function () {
            control.busy = true;
        });
        keyClick(Qt.Key_Space);
        compare(actionSpy.count, 1);
        verify(control.busy);
        verify(button.visible);
        verify(button.enabled);
        verify(button.activeFocus);
        verify(button.visualFocus);
        keyClick(Qt.Key_Space);
        keyClick(Qt.Key_Return);
        mouseClick(control, control.width / 2, control.height / 2);
        compare(actionSpy.count, 1);
        control.busy = false;
        verify(button.activeFocus);
        keyClick(Qt.Key_Space);
        compare(actionSpy.count, 2);
        // Completion must not steal focus if the user has moved elsewhere.
        testCase.forceActiveFocus(Qt.TabFocusReason);
        control.busy = false;
        verify(!button.activeFocus);
    }

    function test_iconActionLabelsFollowKeyboardFocus_data() {
        return [
            {tag: "refresh", type: "RefreshButton", properties: {label: "Refresh usage"}, label: "Refresh usage"},
            {tag: "copy", type: "CopyableValue", properties: {text: "42", copyAccessibleName: "Copy quota"}, label: "Copy quota"}
        ];
    }

    function test_iconActionLabelsFollowKeyboardFocus(data) {
        var control = createControl(data.type, data.properties);
        if (!control)
            return;
        mouseMove(testCase, testCase.width - 1, testCase.height - 1);
        var button = control.nextItemInFocusChain(true);
        var tip = findToolTip(button);
        verify(tip !== null);
        compare(tip.plainText, data.label);
        button.forceActiveFocus(Qt.TabFocusReason);
        tryCompare(tip, "visible", true, tip.delay + 1000);
        testCase.forceActiveFocus(Qt.TabFocusReason);
        tryCompare(tip, "visible", false);
        // Pointer focus alone must not leave the keyboard label open.
        button.forceActiveFocus(Qt.MouseFocusReason);
        wait(tip.delay + 100);
        verify(!tip.visible);
        if (data.type === "CopyableValue") {
            button.forceActiveFocus(Qt.TabFocusReason);
            control.copied = true;
            tryCompare(tip, "visible", false);
        }
    }

    function test_overviewPointerSelectionMovesKeyboardFocusToTheClickedRow() {
        var first = createControl("OverviewProviderRow", {
            applet: applet, modelData: provider, width: 260
        });
        var second = createControl("OverviewProviderRow", {
            applet: applet, modelData: {provider: "claude", title: "Claude"},
            x: 280, width: 260
        });
        if (!first || !second)
            return;
        var firstFocus = first.nextItemInFocusChain(true);
        var secondFocus = second.nextItemInFocusChain(true);
        firstFocus.forceActiveFocus(Qt.TabFocusReason);
        verify(first.keyboardFocusVisible);
        actionSpy.target = second;
        actionSpy.signalName = "selected";
        mouseClick(second, second.width / 2, second.height / 2);
        verify(!firstFocus.activeFocus);
        verify(secondFocus.activeFocus);
        verify(!first.keyboardFocusVisible && !second.keyboardFocusVisible);
        keyClick(Qt.Key_Space);
        compare(actionSpy.count, 2);
        compare(actionSpy.signalArguments[1][0].provider, "claude");
    }

    function test_headerTimestampRequiresAnObservedUpdate() {
        var measured = Object.assign({}, provider, {lastGoodAtMs: 1});
        var header = createControl("ProviderHeader", {
            applet: applet, providerData: measured, width: 540
        });
        if (!header)
            return;
        var timestamp = findText(header, applet.providerUpdatedText);
        verify(timestamp !== null);
        applet.lastUpdatedText = "Another provider updated 12:05";
        compare(timestamp.text, "Provider updated 11:55");
        header.providerData = provider;
        tryCompare(timestamp, "visible", false);
        header.providerData = measured;
        applet.providerUpdatedText = "Last known usage, 8 minutes ago";
        tryCompare(timestamp, "visible", true);
        compare(timestamp.text, "Last known usage, 8 minutes ago");
    }

    function test_headerMetadataSharesABaseline() {
        var header = createControl("ProviderHeader", {
            applet: applet, providerData: provider, width: 540
        });
        if (!header)
            return;
        var account = findText(header, provider.account);
        var plan = findText(header, provider.planText);
        account.font.pixelSize = 30;
        plan.font.pixelSize = 18;
        tryVerify(function () {
            return Math.abs(account.mapToItem(header, 0, account.baselineOffset).y
                - plan.mapToItem(header, 0, plan.baselineOffset).y) < 1;
        });
    }

    function test_headerMetadataAdaptsToWidth_data() {
        return [
            {tag: "normal", large: false, mirrored: false},
            {tag: "large", large: true, mirrored: false},
            {tag: "mirrored", large: false, mirrored: true},
            {tag: "large-mirrored", large: true, mirrored: true}
        ];
    }

    // Elided header labels must stay readable on hover, and labels that
    // fit must not grow a redundant tooltip.
    function test_headerRevealsTruncatedLabelsOnHover() {
        var longAccount = "engineering-with-an-unusually-long-account-name@example.com";
        var longPlan = "Enterprise Pro Plan Extra Long";
        var longTitle = "Codex Provider Title That Is Very Long";
        var longUpdated = "Last known usage, 8 minutes ago - Stale measurement from 2026-09-27 12:34:56";
        applet.providerUpdatedText = longUpdated;
        var header = createControl("ProviderHeader", {
            applet: applet,
            providerData: {
                provider: "codex",
                title: longTitle,
                account: longAccount,
                planText: longPlan,
                hasIncident: false,
                lastGoodAtMs: 1
            },
            width: 200
        });
        if (!header)
            return;
        var texts = [longAccount, longPlan, longTitle, longUpdated];
        var labels = [];
        var tips = [];
        for (var i = 0; i < texts.length; i++) {
            var label = findText(header, texts[i]);
            verify(label !== null);
            // tryVerify runs to completion inside this iteration, so the
            // closure below always observes the current label.
            tryVerify(function () { return label.truncated; });
            var tip = findToolTip(label);
            verify(tip !== null);
            compare(tip.plainText, texts[i]);
            labels.push(label);
            tips.push(tip);
        }
        for (var h = 0; h < labels.length; h++) {
            // Park the virtual mouse away first, flushing the move:
            // back-to-back moves compress into one, which cannot be relied
            // on to enter the label from an unknown start position.
            mouseMove(testCase, testCase.width - 1, testCase.height - 1);
            wait(300);
            mouseMove(labels[h], labels[h].width / 2, labels[h].height / 2);
            tryCompare(tips[h], "visible", true);
            mouseMove(testCase, testCase.width - 1, testCase.height - 1);
            tryCompare(tips[h], "visible", false);
        }
        // Swap in short data for the negative case and widen first:
        // at 200px the fixed chrome (icon, Refresh button) can
        // squeeze short labels below their implicit width on some font
        // metrics, leaving them truncated.
        header.width = 600;
        header.providerData = {
            provider: "codex",
            title: "Codex",
            account: "a@b.co",
            planText: "Pro",
            hasIncident: false,
            lastGoodAtMs: 1
        };
        applet.providerUpdatedText = "Updated 11:55";
        for (var n = 0; n < labels.length; n++) {
            var fitted = labels[n];
            tryVerify(function () { return !fitted.truncated; });
            mouseMove(fitted, fitted.width / 2, fitted.height / 2);
            wait(tips[n].delay + 100);
            verify(!tips[n].visible);
        }
    }

    function test_headerMetadataAdaptsToWidth(data) {
        failOnWarning(/Qt Quick Layouts: Detected recursive rearrange|Binding loop detected/);
        var layout = createTemporaryQmlObject(
            'import QtQuick; import QtQuick.Layouts; ColumnLayout { '
            + 'LayoutMirroring.enabled: ' + data.mirrored + '; LayoutMirroring.childrenInherit: true }',
            testCase, String(Qt.resolvedUrl("HeaderMetadataLayoutTest.qml")));
        layout.width = 1200;
        var metadata = Object.assign({}, provider, {account: "engineering-workspace@example.com"});
        var header = createControl("ProviderHeader", {
            applet: applet, providerData: metadata
        }, layout);
        if (!header)
            return;
        var account = findText(header, metadata.account);
        var plan = findText(header, provider.planText);
        var separator = findText(header, "·");
        if (data.large) {
            account.font.pixelSize *= 2;
            plan.font.pixelSize *= 2;
        }
        tryVerify(function () {
            return !account.truncated && !plan.truncated && separator.visible
                && Math.abs(account.mapToItem(header, 0, account.baselineOffset).y
                    - plan.mapToItem(header, 0, plan.baselineOffset).y) < 1;
        });
        var wideHeight = header.implicitHeight;
        layout.width = 240;
        tryVerify(function () {
            return !separator.visible && !plan.truncated
                && plan.mapToItem(header, 0, 0).y >= account.mapToItem(header, 0, account.height).y;
        });
        tryVerify(function () { return header.implicitHeight > wideHeight; });
        for (var label of [account, plan]) {
            verify(label.width > 0);
            verify(label.mapToItem(header, 0, 0).x >= -1);
            verify(label.mapToItem(header, label.width, 0).x <= header.width + 1);
        }
        // A data refresh, privacy change or provider switch must not leave a
        // blank metadata line or a separator without two adjacent values.
        header.providerData = Object.assign({}, metadata, {account: ""});
        tryVerify(function () { return !account.visible && plan.visible && !separator.visible; });
        header.providerData = Object.assign({}, metadata, {planText: ""});
        tryVerify(function () { return account.visible && !plan.visible && !separator.visible; });
        header.providerData = Object.assign({}, metadata, {account: "", planText: ""});
        tryVerify(function () { return !account.parent.visible; });
        header.providerData = metadata;
        layout.width = 1200;
        tryVerify(function () {
            return separator.visible && !account.truncated && !plan.truncated
                && Math.abs(header.implicitHeight - wideHeight) < 1;
        });
        // Sweep the tight boundary, including the filler gap and fractional
        // font metrics: inline metadata must never abbreviate either value.
        var chromeWidth = layout.width - account.parent.width;
        var textWidth = account.implicitWidth + plan.implicitWidth + separator.implicitWidth;
        var gap = account.parent.columnSpacing;
        for (var extra = 0; extra <= gap * 4; extra++) {
            layout.width = Math.ceil(chromeWidth + textWidth + extra);
            wait(20);
            verify(!separator.visible || (!account.truncated && !plan.truncated),
                "Inline metadata truncates at width " + layout.width);
        }
    }

    function test_incidentBadgeYieldsToTheStatusBanner() {
        var header = createControl("ProviderHeader", {
            applet: applet, width: 540,
            providerData: {provider: "codex", title: "Codex", account: "", planText: "",
                hasIncident: true, statusSeverity: "minor", status: "Partial outage"}
        });
        if (!header)
            return;
        var label = findText(header, "Issue");
        verify(label !== null);
        // Production status text names the severity even without a CLI
        // description, so an incident always reaches the banner instead.
        verify(!label.parent.visible, "an incident with banner text already has its banner");
        header.providerData = {provider: "codex", title: "Codex", account: "", planText: "",
            hasIncident: true, statusSeverity: "minor", status: ""};
        tryVerify(function () { return label.parent.visible; });
    }

    function test_incidentBadgeGrowsWithItsText() {
        var header = createControl("ProviderHeader", {
            applet: applet, width: 540,
            providerData: {provider: "codex", title: "Codex", account: "", planText: "",
                hasIncident: true, statusSeverity: "minor"}
        });
        if (!header)
            return;
        var label = findText(header, "Issue");
        verify(label !== null && label.visible);
        label.font.pixelSize = 40;
        tryVerify(function () {
            return label.parent.height > label.implicitHeight
                && label.y > 0 && label.y + label.height < label.parent.height;
        });
    }

    function test_headerIdentityAppearsAfterDataAndPopupBecomeVisible() {
        var header = createControl("ProviderHeader", {
            applet: applet,
            providerData: null,
            width: 540,
            visible: false
        });
        if (!header)
            return;
        header.providerData = provider;
        header.visible = true;
        var account = findText(header, provider.account);
        var plan = findText(header, provider.planText);
        verify(account !== null && plan !== null);
        tryCompare(account, "visible", true);
        tryCompare(plan, "visible", true);
        header.visible = false;
        header.visible = true;
        compare(account.visible, true);
        compare(plan.visible, true);
    }

    function findAccountButton(item) {
        if (item.fullLabel !== undefined)
            return item;
        var children = item.children || [];
        for (var i = 0; i < children.length; i++) {
            var found = findAccountButton(children[i]);
            if (found)
                return found;
        }
        return null;
    }

    function findByObjectName(item, name) {
        if (item.objectName === name)
            return item;
        var children = item.children || [];
        for (var i = 0; i < children.length; i++) {
            var found = findByObjectName(children[i], name);
            if (found)
                return found;
        }
        return null;
    }

    // A truncated account label must stay readable on hover, and a label
    // that fits must not grow a redundant tooltip.
    function test_accountsRevealTruncatedLabelOnHover() {
        applet.accountOptions = [{
            key: "work",
            label: "engineering-with-an-unusually-long-account-name@example.com",
            subtitle: "Production",
            provider: "codex"
        }];
        var panel = createControl("ProviderAccountsPanel", {
            applet: applet, providerData: {provider: "codex"}, width: 220
        });
        if (!panel)
            return;
        var button = findAccountButton(panel);
        verify(button !== null);
        tryVerify(function () { return button.textTruncated; });
        var tip = findToolTip(button);
        verify(tip !== null);
        compare(tip.plainText, button.fullLabel);
        // Park the virtual mouse away first, flushing the move: back-to-back
        // moves compress into one, which cannot be relied on to enter the
        // button from an unknown start position.
        mouseMove(testCase, testCase.width - 1, testCase.height - 1);
        wait(300);
        mouseMove(button, button.width / 2, button.height / 2);
        tryCompare(tip, "visible", true);
        mouseMove(testCase, testCase.width - 1, testCase.height - 1);
        tryCompare(tip, "visible", false);
        panel.width = 640;
        tryVerify(function () { return !button.textTruncated; });
        mouseMove(button, button.width / 2, button.height / 2);
        wait(tip.delay + 100);
        verify(!tip.visible);
    }

    function test_accountReloadKeepsKeyboardFocusWhileBusy() {
        applet.accountOptions = [{key: "work", label: "Work", provider: "codex"}];
        var panel = createControl("ProviderAccountsPanel", {
            applet: applet, providerData: {provider: "codex"}, width: 400
        });
        if (!panel) return;
        var reload = findByObjectName(panel, "reloadAccountsButton");
        reload.forceActiveFocus(Qt.TabFocusReason);
        keyClick(Qt.Key_Space);
        compare(applet.requestedAccountProvider, "codex");

        applet.accountsLoading = true;
        verify(reload.activeFocus && reload.visualFocus);
        applet.requestedAccountProvider = "";
        keyClick(Qt.Key_Space);
        compare(applet.requestedAccountProvider, "");

        applet.accountsLoading = false;
        verify(reload.activeFocus && reload.visualFocus);
        keyClick(Qt.Key_Space);
        compare(applet.requestedAccountProvider, "codex");
    }

    // The loading indicator holds its place while idle so the reload action
    // does not jump when a scan starts or finishes.
    function test_accountsHoldTheReloadActionPlaceWhileLoading() {
        applet.accountOptions = [{key: "work", label: "Work", provider: "codex"}];
        var panel = createControl("ProviderAccountsPanel", {
            applet: applet, providerData: {provider: "codex"}, width: 400
        });
        if (!panel)
            return;
        var indicator = findByObjectName(panel, "accountsBusyIndicator");
        var reload = findByObjectName(panel, "reloadAccountsButton");
        verify(indicator !== null && reload !== null);
        tryVerify(function () { return indicator.width > 0 && reload.width > 0; });
        verify(indicator.visible);
        var idleX = reload.mapToItem(panel, 0, 0).x;
        applet.accountsLoading = true;
        tryVerify(function () { return indicator.running; });
        verify(Math.abs(reload.mapToItem(panel, 0, 0).x - idleX) < 1);
        applet.accountsLoading = false;
        tryVerify(function () { return !indicator.running; });
        verify(Math.abs(reload.mapToItem(panel, 0, 0).x - idleX) < 1);
        verify(indicator.visible);
    }

    function test_largeAccountListsStartCollapsed_data() {
        return [{tag: "four", count: 4}, {tag: "twenty", count: 20}];
    }

    function test_largeAccountListsStartCollapsed(data) {
        var options = [];
        for (var index = 0; index < data.count; index++)
            options.push({key: "account-" + index, label: "Account " + index, provider: "codex"});
        applet.accountOptions = options;
        var panel = createControl("ProviderAccountsPanel", {
            applet: applet, providerData: {provider: "codex"}, width: 220
        });
        if (!panel)
            return;
        var toggle = findByObjectName(panel, "accountsDisclosureButton");
        var choices = findByObjectName(panel, "accountChoices");
        tryCompare(toggle, "visible", true);
        compare(choices.visible, false);
        var collapsedHeight = panel.implicitHeight;
        toggle.forceActiveFocus();
        keyClick(Qt.Key_Space);
        tryCompare(choices, "visible", true);
        verify(toggle.Accessible.checked);
        tryVerify(function() { return panel.implicitHeight > collapsedHeight; });

        // Refreshing the same roster must not interrupt account browsing.
        applet.accountOptions = options.slice();
        compare(choices.visible, true);
        var buttons = [];
        for (var child of choices.children) {
            if (child.fullLabel !== undefined)
                buttons.push(child);
        }
        compare(buttons.length, data.count);
        buttons[buttons.length - 1].forceActiveFocus(Qt.TabFocusReason);
        keyClick(Qt.Key_Space);
        tryCompare(applet, "selectedAccountKey", "account-" + (data.count - 1));
        compare(choices.visible, false);
        compare(toggle.Accessible.checked, false);
        verify(toggle.activeFocus);
        verify(toggle.visualFocus);

        // Collapsing never hides account errors or the reload action.
        applet.accountsError = "Synthetic account discovery error";
        tryCompare(findText(panel, applet.accountsError), "visible", true);
        verify(findByObjectName(panel, "reloadAccountsButton").visible);
        toggle.clicked();
        compare(choices.visible, true);
        var useDefault = findByObjectName(panel, "clearAccountOverrideButton");
        useDefault.forceActiveFocus(Qt.TabFocusReason);
        keyClick(Qt.Key_Space);
        compare(applet.selectedAccountKey, "");
        compare(choices.visible, false);
        verify(toggle.activeFocus);
        verify(toggle.visualFocus);
        toggle.clicked();
        panel.providerData = {provider: "claude"};
        compare(choices.visible, false);
    }

    function test_smallAccountListsRemainInlineAndDoNotKeepExpansion() {
        applet.accountOptions = [{key: "one", label: "One", provider: "codex"}];
        var panel = createControl("ProviderAccountsPanel", {
            applet: applet, providerData: {provider: "codex"}, width: 220
        });
        if (!panel)
            return;
        var choices = findByObjectName(panel, "accountChoices");
        var toggle = findByObjectName(panel, "accountsDisclosureButton");
        compare(choices.visible, true);
        compare(toggle.visible, false);
        applet.accountOptions = new Array(3).fill(applet.accountOptions[0]);
        compare(choices.visible, true);
        applet.accountOptions = new Array(4).fill(applet.accountOptions[0]);
        compare(choices.visible, false);
        toggle.clicked();
        compare(choices.visible, true);
        applet.accountOptions = applet.accountOptions.slice(0, 3);
        compare(choices.visible, true);
        compare(toggle.visible, false);
        applet.accountOptions = new Array(20).fill(applet.accountOptions[0]);
        compare(choices.visible, false);
    }

    function test_useDefaultAccountPreservesFocusAcrossListSizes_data() {
        return [
            {tag: "single", count: 1},
            {tag: "three", count: 3},
            {tag: "four", count: 4}
        ];
    }

    function test_useDefaultAccountPreservesFocusAcrossListSizes(data) {
        var options = [];
        for (var index = 0; index < data.count; index++)
            options.push({key: "account-" + index, label: "Account " + index, provider: "codex"});
        applet.accountOptions = options;
        applet.selectedAccountKey = "account-0";
        var panel = createControl("ProviderAccountsPanel", {
            applet: applet, providerData: {provider: "codex"}, width: 400
        });
        if (!panel)
            return;
        var toggle = findByObjectName(panel, "accountsDisclosureButton");
        var useDefault = findByObjectName(panel, "clearAccountOverrideButton");
        var reload = findByObjectName(panel, "reloadAccountsButton");
        verify(toggle !== null && useDefault !== null && reload !== null);
        tryCompare(useDefault, "visible", true);

        // Keyboard activation moves focus to a visible control in the header.
        useDefault.forceActiveFocus(Qt.TabFocusReason);
        verify(useDefault.activeFocus && useDefault.visualFocus);
        keyClick(Qt.Key_Space);
        wait(0);
        compare(applet.selectedAccountKey, "");
        compare(useDefault.visible, false);
        var expectedTarget = data.count > 3 ? toggle : reload;
        verify(expectedTarget.visible && expectedTarget.enabled);
        verify(expectedTarget.activeFocus, "Focus was lost after clearing account override");
        verify(expectedTarget.visualFocus, "Keyboard focus indicator was lost after clearing account override");

        // Pointer activation still clears the override without forcing keyboard focus visuals.
        applet.selectedAccountKey = "account-0";
        tryCompare(useDefault, "visible", true);
        testCase.forceActiveFocus(Qt.OtherFocusReason);
        mouseClick(useDefault, useDefault.width / 2, useDefault.height / 2);
        wait(0);
        compare(applet.selectedAccountKey, "");
        compare(useDefault.visible, false);
        verify(!toggle.visualFocus && !reload.visualFocus);
    }

    // A finished discovery without named accounts explains the result instead
    // of leaving the requested panel hidden.
    function test_emptyAccountDiscoveryExplainsTheResult() {
        var panel = createControl("ProviderAccountsPanel", {
            applet: applet, providerData: {provider: "claude"}, width: 400
        });
        if (!panel)
            return;
        var message = findByObjectName(panel, "accountsAvailabilityMessage");
        var reload = findByObjectName(panel, "reloadAccountsButton");
        compare(panel.visible, false);
        applet.accountNotice = "none";
        tryCompare(panel, "visible", true);
        compare(message.visible, true);
        verify(message.text.indexOf("CodexBar has no named accounts configured for this provider.") === 0);
        compare(reload.enabled, true);
        // A still-selected account is not the default account.
        applet.selectedAccountKey = "work";
        compare(message.visible, false);
        applet.selectedAccountKey = "";
        // A newer failure replaces the explanation instead of contradicting it.
        applet.accountsError = "Synthetic account discovery error";
        compare(message.visible, false);
        applet.accountsError = "";
        applet.accountNotice = "unsupported";
        compare(message.visible, true);
        verify(message.text.indexOf("cannot switch accounts") > 0);
        // Retrying stays possible, for example after an in-place CLI upgrade.
        compare(reload.enabled, true);
        applet.accountOptions = [{key: "work", label: "Work", provider: "claude"}];
        applet.accountNotice = "named";
        compare(message.visible, false);
    }

    function test_unsupportedAccountDiscoveryCanBeRetriedAfterNoticeDismissal() {
        applet.accountAvailability = "unsupported";
        applet.accountNotice = "unsupported";
        var panel = createControl("ProviderAccountsPanel", {
            applet: applet, providerData: {provider: "gemini"}, width: 400
        });
        if (!panel)
            return;
        var message = findByObjectName(panel, "accountsAvailabilityMessage");
        var reload = findByObjectName(panel, "reloadAccountsButton");
        verify(message.visible);
        applet.accountNotice = "";
        verify(!message.visible);
        verify(reload.visible && reload.enabled, "Reload should stay available after the notice is dismissed");
        reload.clicked();
        compare(applet.requestedAccountProvider, "gemini");
        applet.accountAvailability = "";
        compare(panel.visible, false);
    }

    function test_accountActionsExplainKeyboardFocus() {
        applet.selectedAccountKey = "work";
        var panel = createControl("ProviderAccountsPanel", {
            applet: applet, providerData: {provider: "codex"}, width: 400
        });
        if (!panel)
            return;
        for (var name of ["clearAccountOverrideButton", "reloadAccountsButton"]) {
            var button = findByObjectName(panel, name);
            var tip = findToolTip(button);
            verify(tip !== null);
            button.forceActiveFocus(Qt.TabFocusReason);
            tryCompare(tip, "visible", true);
            compare(tip.plainText, button.Accessible.name);
            testCase.forceActiveFocus(Qt.OtherFocusReason);
            tryCompare(tip, "visible", false);
        }
    }

    function test_globalTabSelectionKeepsWidth() {
        var tab = createControl("GlobalTab", {
            applet: applet,
            title: "Usage & Spend",
            iconName: "office-chart-bar",
            tabHeight: 32
        });
        if (!tab)
            return;
        var initialWidth = tab.implicitWidth;
        tab.selected = true;
        compare(tab.implicitWidth, initialWidth, "Selecting a tab must not shift its neighbours");
        tab.selected = false;
        compare(tab.implicitWidth, initialWidth);
        tab.title = "A longer translated history title";
        verify(tab.implicitWidth > initialWidth);
        var translatedWidth = tab.implicitWidth;
        tab.selected = true;
        compare(tab.implicitWidth, translatedWidth);
    }

    function test_globalTabActivationAndNavigation() {
        var strip = {
            tabRadius: 6,
            surfaceColor: "#eff0f1",
            focusBorderColor: function() { return "#3daee9"; },
            minimumTabWidth: function(labelWidth, preferredWidth) { return preferredWidth; },
            claimed: null,
            claimSelectedTab: function(tabItem, selected) {
                if (selected)
                    strip.claimed = tabItem;
            },
            ensureVisible: function(item) {},
            stopPageScroll: function() {},
            containsPointer: function() { return true; }
        };
        var tab = createControl("GlobalTab", {
            applet: applet,
            title: "Sessions",
            iconName: "system-run-symbolic",
            tabHeight: 32,
            width: 120,
            height: 32,
            tabStrip: strip
        });
        if (!tab)
            return;
        actionSpy.target = tab;
        actionSpy.signalName = "activated";

        compare(tab.selected, false);
        compare(tab.showLabel, true);

        // Dragging out disarms the press; re-entering restores its feedback.
        mousePress(tab, tab.width / 2, tab.height / 2);
        compare(tab.scale, 0.985);
        var pressedColor = String(tab.color);
        mouseMove(tab, tab.width + 20, tab.height / 2);
        tryCompare(tab, "scale", 1);
        verify(String(tab.color) !== pressedColor);
        mouseMove(tab, tab.width / 2, tab.height / 2);
        compare(tab.scale, 0.985);
        compare(String(tab.color), pressedColor);
        mouseMove(tab, tab.width + 20, tab.height / 2);
        mouseRelease(tab, tab.width + 20, tab.height / 2);
        compare(actionSpy.count, 0);

        // Click activates the tab
        mouseClick(tab, tab.width / 2, tab.height / 2);
        compare(actionSpy.count, 1);

        // Keyboard navigation
        var focusItem = tab.nextItemInFocusChain(true);
        testCase.forceActiveFocus(Qt.OtherFocusReason);
        focusItem.forceActiveFocus(Qt.TabFocusReason);
        tryCompare(tab, "keyboardFocusVisible", true);
        keyClick(Qt.Key_Space);
        compare(actionSpy.count, 2);
        keyClick(Qt.Key_Return);
        compare(actionSpy.count, 3);

        // Claim selected tab
        tab.selected = true;
        compare(strip.claimed, tab);
    }

    function test_globalTabRevealsTruncatedTitleOnHover() {
        var tab = createControl("GlobalTab", {
            applet: applet,
            title: "Usage & Spend",
            iconName: "office-chart-bar",
            tabHeight: 32,
            width: 32,
            height: 32,
            showLabel: false
        });
        if (!tab)
            return;
        var tip = findToolTip(tab);
        verify(tip !== null);
        compare(tip.plainText, "Usage & Spend");

        var focusItem = tab.nextItemInFocusChain(true);
        focusItem.forceActiveFocus(Qt.TabFocusReason);
        tryCompare(tip, "visible", true);
        testCase.forceActiveFocus(Qt.OtherFocusReason);
        tryCompare(tip, "visible", false);

        mouseMove(testCase, testCase.width - 1, testCase.height - 1);
        wait(300);
        mouseMove(tab, tab.width / 2, tab.height / 2);
        tryCompare(tip, "visible", true);

        mouseMove(testCase, testCase.width - 1, testCase.height - 1);
        tryCompare(tip, "visible", false);

        tab.showLabel = true;
        tab.width = 300;
        tryVerify(function () { return !tab.textTruncated; });
        mouseMove(tab, tab.width / 2, tab.height / 2);
        wait(tip.delay + 100);
        verify(!tip.visible);

        tab.width = 30;
        tryVerify(function () { return tab.textTruncated; });
        mouseMove(tab, tab.width / 2, tab.height / 2);
        tryCompare(tip, "visible", true);
    }
}
