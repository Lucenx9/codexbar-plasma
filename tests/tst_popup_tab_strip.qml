import QtQuick
import QtQuick.Controls as Controls
import QtTest
import org.kde.kirigami as Kirigami
import "../contents/ui/components" as Components
import "../contents/ui/ThemeContrast.js" as ThemeContrast

TestCase {
    id: testCase
    name: "PopupTabStrip"
    when: windowShown
    visible: true
    width: 620
    height: 130

    QtObject {
        id: appearance
        readonly property real roundedSurfaceRadius: 8
        function withAlpha(color, alpha) {
            return Qt.rgba(color.r, color.g, color.b, alpha);
        }
        function readableAccentColor(accent) {
            return accent;
        }
    }

    Component {
        id: stripFactory
        Components.PopupTabStrip {
            id: host
            width: 280
            surfaceRadius: appearance.roundedSurfaceRadius
            function i18n(text) {
                return text;
            }
            property int selectedIndex: 0
            property bool showLabels: true
            property string firstTitle: "First tab"
            property string lastTitle: "Synthetic tab 7"
            property bool mirrored: false
            LayoutMirroring.enabled: mirrored
            LayoutMirroring.childrenInherit: true

            Repeater {
                model: 8
                Components.GlobalTab {
                    required property int index
                    objectName: "tab" + index
                    applet: appearance
                    title: index === 0 ? host.firstTitle
                        : (index === 7 ? host.lastTitle : "Synthetic tab " + index)
                    iconName: "view-grid-symbolic"
                    tabHeight: host.tabHeight
                    tabStrip: host
                    showLabel: host.showLabels
                    selected: index === host.selectedIndex
                    onActivated: host.selectedIndex = index
                }
            }
        }
    }

    Component {
        id: outsideButtonFactory
        Controls.Button {
            y: 80
            text: "Outside navigation"
        }
    }

    function createStrip() {
        failOnWarning(/ReferenceError|TypeError|SyntaxError|Binding loop|Detected recursive rearrange/);
        var host = createTemporaryObject(stripFactory, testCase);
        verify(host !== null);
        tryVerify(function () {
            return findChild(host, "tab7").width > 0;
        });
        wait(0);
        return host;
    }

    function focusFor(host, index) {
        return findChild(host, "tab" + index).nextItemInFocusChain(true);
    }

    function verifyRevealed(host, index) {
        var viewport = findChild(host, "providerTabsFlickable");
        var tab = findChild(host, "tab" + index);
        var x = tab.mapToItem(viewport, 0, 0).x;
        verify(x >= -1, "tab starts before viewport: " + x);
        verify(tab.width > viewport.width || x + tab.width <= viewport.width + 1, "tab ends after viewport: " + x + " + " + tab.width + " > " + viewport.width);
    }

    function test_keyboardWrapsAndJumpsWithoutSelectingUntilActivation() {
        var host = createStrip();
        var first = focusFor(host, 0);
        var last = focusFor(host, 7);
        first.forceActiveFocus(Qt.TabFocusReason);
        keyClick(Qt.Key_Left);
        verify(last.activeFocus);
        verifyRevealed(host, 7);
        compare(host.selectedIndex, 0);
        keyClick(Qt.Key_Right);
        verify(first.activeFocus);
        keyClick(Qt.Key_End);
        verify(last.activeFocus);
        keyClick(Qt.Key_Return);
        compare(host.selectedIndex, 7);
        keyClick(Qt.Key_Home);
        verify(first.activeFocus);
        verifyRevealed(host, 0);
        keyClick(Qt.Key_Up);
        verify(first.activeFocus);
        keyClick(Qt.Key_Space);
        compare(host.selectedIndex, 0);
    }

    function test_keyboardFocusRemainsVisibleAfterFlick_data() {
        return [
            { tag: "next", from: 0, to: 1, key: Qt.Key_Right, velocity: -1300 },
            { tag: "reactivate", from: 0, to: 0, key: Qt.Key_Space, velocity: -1300 },
            { tag: "already-first", from: 0, to: 0, key: Qt.Key_Home, velocity: -1300 },
            { tag: "already-last", from: 7, to: 7, key: Qt.Key_End, velocity: 1300 }
        ];
    }

    function test_keyboardFocusRemainsVisibleAfterFlick(data) {
        var host = createStrip();
        host.width = 510;
        wait(0);
        var viewport = findChild(host, "providerTabsFlickable");
        focusFor(host, data.from).forceActiveFocus(Qt.TabFocusReason);
        verifyRevealed(host, data.to);

        viewport.flick(data.velocity, 0);
        verify(viewport.flicking);
        keyClick(data.key);
        tryCompare(viewport, "flicking", false);
        verify(focusFor(host, data.to).activeFocus);
        verifyRevealed(host, data.to);
        compare(host.selectedIndex, 0);
    }

    function test_globalTabLabelContrast_data() {
        return [
            { tag: "light", background: "#eff0f1", text: "#232629" },
            { tag: "dark", background: "#232629", text: "#eff0f1" },
            { tag: "muted", background: "#eff0f1", text: "#555555" },
            { tag: "translucent", background: "#eff0f1", text: "#e9616161" }
        ];
    }

    function test_globalTabLabelContrast(data) {
        var host = createStrip();
        host.Kirigami.Theme.inherit = false;
        host.Kirigami.Theme.backgroundColor = data.background;
        host.Kirigami.Theme.textColor = data.text;
        host.Kirigami.Theme.focusColor = "#3daee9";
        var tab = findChild(host, "tab1");
        function verifyLabelContrast() {
            var surface = Qt.tint(host.surfaceColor, tab.color);
            var ratio = ThemeContrast.contrastRatio(Qt.tint(surface, tab.foreground), surface);
            verify(ratio >= 4.5, "Global tab label contrast: " + ratio);
        }
        verifyLabelContrast();
        focusFor(host, 1).forceActiveFocus(Qt.TabFocusReason);
        verifyLabelContrast();
        keyClick(Qt.Key_Return);
        verifyLabelContrast();
    }

    function test_largeLabelsStayCenteredInTheTab() {
        var host = createStrip();
        var tab = findChild(host, "tab0");
        var label = findLabel(tab);
        verify(label !== null);
        // Shrinking the strip stands in for a label that outgrows its insets.
        host.height = label.height + Kirigami.Units.smallSpacing;
        tryVerify(function () {
            return tab.height < label.height + Kirigami.Units.smallSpacing * 2;
        });
        tryVerify(function () {
            return Math.abs(label.mapToItem(tab, 0, label.height / 2).y - tab.height / 2) <= 1;
        }, 1000, "the label drifted off center");
    }

    function findLabel(item) {
        for (var i = 0; i < item.children.length; i++) {
            var child = item.children[i];
            if (child.visible && child.text !== undefined && child.elide !== undefined)
                return child;
            var nested = findLabel(child);
            if (nested)
                return nested;
        }
        return null;
    }

    function test_keyboardRingContrastsWithTheStripAndTheSelectedTab() {
        var host = createStrip();
        host.Kirigami.Theme.inherit = false;
        host.Kirigami.Theme.backgroundColor = "#eff0f1";
        host.Kirigami.Theme.textColor = "#232629";
        host.Kirigami.Theme.focusColor = "#3daee9";
        var tab = findChild(host, "tab1");
        focusFor(host, 1).forceActiveFocus(Qt.TabFocusReason);
        for (var selected of [0, 1]) {
            host.selectedIndex = selected;
            compare(tab.border.width, 1);
            verify(ThemeContrast.contrastRatio(tab.border.color, host.surfaceColor) >= 3);
            verify(ThemeContrast.contrastRatio(tab.border.color, Qt.tint(host.surfaceColor, tab.color)) >= 3);
        }
    }

    function test_pressAndKeyboardFeedbackIsImmediate() {
        var host = createStrip();
        var tab = findChild(host, "tab1");
        var focus = focusFor(host, 1);
        focus.forceActiveFocus(Qt.TabFocusReason);
        compare(tab.color, appearance.withAlpha(Kirigami.Theme.focusColor, 0.06));
        keyClick(Qt.Key_Space);
        compare(host.selectedIndex, 1);
        compare(tab.color, appearance.withAlpha(Kirigami.Theme.focusColor, 0.18));
        mousePress(tab, tab.width / 2, tab.height / 2);
        compare(tab.scale, 0.985);
        compare(tab.color, appearance.withAlpha(Kirigami.Theme.focusColor, 0.24));
        mouseRelease(tab, tab.width / 2, tab.height / 2);
        tryCompare(tab, "scale", 1);
        tryCompare(tab, "color", appearance.withAlpha(Kirigami.Theme.focusColor, 0.18));
    }

    function test_overflowControlsAndWheelKeepScrollBounded_data() {
        return [
            { tag: "ltr-pointer", mirrored: false, keyboard: false },
            { tag: "rtl-pointer", mirrored: true, keyboard: false },
            { tag: "ltr-keyboard", mirrored: false, keyboard: true },
            { tag: "rtl-keyboard", mirrored: true, keyboard: true }
        ];
    }

    function test_overflowControlsAndWheelKeepScrollBounded(data) {
        var host = createStrip();
        host.mirrored = data.mirrored;
        waitForPolish(findChild(host, "tab0").parent);
        wait(0);
        focusFor(host, 0).forceActiveFocus(Qt.TabFocusReason);
        var viewport = findChild(host, "providerTabsFlickable");
        var previous = findChild(host, "previousTabsButton");
        var next = findChild(host, "nextTabsButton");
        verify(host.tabsOverflow);
        verify(previous.visible && next.visible);
        var leftButton = data.mirrored ? next : previous;
        var rightButton = data.mirrored ? previous : next;
        verify(leftButton.x + leftButton.width <= viewport.x);
        verify(rightButton.x >= viewport.x + viewport.width);
        compare(leftButton.icon.name, "go-previous-symbolic");
        compare(rightButton.icon.name, "go-next-symbolic");
        verify(!previous.enabled && next.enabled);
        var start = viewport.contentX;
        if (data.keyboard) {
            next.forceActiveFocus(Qt.TabFocusReason);
            keyClick(Qt.Key_Space);
        } else {
            mouseClick(next);
        }
        tryVerify(function () {
            return data.mirrored ? viewport.contentX < start : viewport.contentX > start;
        });
        if (data.keyboard) {
            previous.forceActiveFocus(Qt.TabFocusReason);
            keyClick(Qt.Key_Space);
        } else {
            mouseClick(previous);
        }
        tryCompare(viewport, "contentX", start);
        compare(next.visualFocus, data.keyboard);
        if (data.keyboard) {
            // Keep paging from the recovered focus to the opposite edge.
            for (var distance = 0; distance < viewport.contentWidth && next.enabled; distance += host.tabPageStep) {
                keyClick(Qt.Key_Space);
            }
            verify(!next.enabled);
            verify(previous.visualFocus);
        }
        host.scrollTo(0, true);
        mouseWheel(viewport, viewport.width / 2, viewport.height / 2, 0, -120);
        tryVerify(function () {
            return viewport.contentX > 0;
        });
        host.scrollBy(100000, true);
        compare(viewport.contentX, viewport.contentWidth - viewport.width);
        compare(previous.enabled, !data.mirrored);
        compare(next.enabled, data.mirrored);
        host.scrollBy(-100000, true);
        compare(viewport.contentX, 0);
        compare(previous.enabled, data.mirrored);
        compare(next.enabled, !data.mirrored);
    }

    function test_overflowActivationUsesCurrentInput_data() {
        return [{tag: "keyboard-after-pointer", keyboard: true}, {tag: "pointer-after-keyboard", keyboard: false}];
    }

    function test_overflowActivationUsesCurrentInput(data) {
        var host = createStrip();
        var viewport = findChild(host, "providerTabsFlickable");
        var next = findChild(host, "nextTabsButton");
        var previous = findChild(host, "previousTabsButton");
        if (data.keyboard) {
            mouseClick(next);
            verify(next.activeFocus);
        } else {
            next.forceActiveFocus(Qt.TabFocusReason);
            verify(next.visualFocus);
        }
        host.scrollTo(viewport.contentWidth - viewport.width - 5, true);
        if (data.keyboard) keyClick(Qt.Key_Space);
        else mouseClick(next);
        tryCompare(next, "enabled", false);
        compare(previous.visualFocus, data.keyboard);
    }

    function test_pointerPagingClearsEarlierKeyboardFocus() {
        var host = createStrip();
        var next = findChild(host, "nextTabsButton");
        var viewport = findChild(host, "providerTabsFlickable");
        next.forceActiveFocus(Qt.TabFocusReason);
        keyClick(Qt.Key_Space);
        verify(next.visualFocus);
        mouseClick(next);
        verify(next.activeFocus && !next.visualFocus);
        mouseWheel(viewport, viewport.width / 2, viewport.height / 2, 0, -2400);
        verify(!next.enabled);
        verify(!findChild(host, "previousTabsButton").visualFocus);
    }

    function test_autoSelectionKeepsKeyboardFocusedTabVisible() {
        var host = createStrip();
        var focusedTab = focusFor(host, 7);
        focusedTab.forceActiveFocus(Qt.TabFocusReason);
        verifyRevealed(host, 7);

        host.selectedIndex = 1;

        compare(host.selectedTab, findChild(host, "tab1"));
        verify(focusedTab.visualFocus);
        verifyRevealed(host, 7);
    }

    function test_autoSelectionSurvivesRelayoutAfterClick_data() {
        return [{tag: "resize", rename: false}, {tag: "label-growth", rename: true}];
    }

    function test_autoSelectionSurvivesRelayoutAfterClick(data) {
        var host = createStrip();
        var first = focusFor(host, 0);
        mouseClick(findChild(host, "tab0"));
        verify(first.activeFocus && !first.visualFocus);
        host.selectedIndex = 7;
        verifyRevealed(host, 7);

        if (data.rename)
            host.firstTitle = "First tab with a much longer title";
        else
            host.width -= 1;
        waitForPolish(findChild(host, "tab0").parent);
        wait(0);
        verify(first.activeFocus && !first.visualFocus);
        verifyRevealed(host, 7);
    }

    function test_accessibleActivationRevealsAndFocusesTheTargetTab() {
        var host = createStrip();
        focusFor(host, 0).forceActiveFocus(Qt.TabFocusReason);
        var target = focusFor(host, 7);

        target.Accessible.pressAction();

        compare(host.selectedIndex, 7);
        verify(target.activeFocus);
        verifyRevealed(host, 7);

        host.scrollTo(0, true);
        target.Accessible.pressAction();
        verifyRevealed(host, 7);
    }

    function test_assistivePressOnMouseFocusedTabShowsFocus() {
        var host = createStrip();
        var target = focusFor(host, 7);
        target.forceActiveFocus(Qt.MouseFocusReason);
        verify(target.activeFocus && !target.visualFocus);

        target.Accessible.pressAction();

        compare(host.selectedIndex, 7);
        verify(target.visualFocus);
        host.selectedIndex = 0;
        verifyRevealed(host, 7);
    }

    function test_selectionAndResizeRevealTheCurrentTab() {
        var host = createStrip();
        host.selectedIndex = 7;
        verifyRevealed(host, 7);
        host.width = 240;
        wait(0);
        verifyRevealed(host, 7);
        host.selectedIndex = 0;
        verifyRevealed(host, 0);
        var first = focusFor(host, 0);
        first.forceActiveFocus(Qt.TabFocusReason);
        host.firstTitle = "Updated synthetic title";
        wait(0);
        compare(focusFor(host, 0), first);
        verify(first.activeFocus);
        verifyRevealed(host, 0);
    }

    function test_keyboardRevealsWideTabThatFitsWithoutBothMargins_data() {
        return [
            { tag: "ltr-tight-fit", mirrored: false, spareWidth: 4, key: Qt.Key_Right },
            { tag: "rtl-exact-fit", mirrored: true, spareWidth: 0, key: Qt.Key_Left }
        ];
    }

    function test_keyboardRevealsWideTabThatFitsWithoutBothMargins(data) {
        var host = createStrip();
        host.mirrored = data.mirrored;
        var viewport = findChild(host, "providerTabsFlickable");
        var tab = findChild(host, "tab3");
        host.width -= viewport.width - tab.width - data.spareWidth;
        waitForPolish(tab.parent);
        wait(0);
        fuzzyCompare(viewport.width, tab.width + data.spareWidth, 0.001);

        focusFor(host, 2).forceActiveFocus(Qt.TabFocusReason);
        keyClick(data.key);
        verify(focusFor(host, 3).activeFocus);
        compare(host.selectedIndex, 0);
        var left = tab.mapToItem(viewport, 0, 0).x;
        verify(left >= -0.001, "tab starts before viewport: " + left);
        verify(left + tab.width <= viewport.width + 0.001, "tab ends after viewport");
    }

    function test_selectionAtEitherEdgeTransfersKeyboardFocus_data() {
        return [{tag: "ltr", mirrored: false}, {tag: "rtl", mirrored: true}];
    }

    function test_selectionAtEitherEdgeTransfersKeyboardFocus(data) {
        var host = createStrip();
        host.mirrored = data.mirrored;
        waitForPolish(findChild(host, "tab0").parent);
        wait(0);
        var previous = findChild(host, "previousTabsButton");
        var next = findChild(host, "nextTabsButton");
        next.forceActiveFocus(Qt.TabFocusReason);
        verify(next.visualFocus);
        host.selectedIndex = 7;
        verify(!next.enabled);
        verify(previous.visualFocus);
        host.selectedIndex = 0;
        verify(!previous.enabled);
        verify(next.visualFocus);
    }

    function test_flickToEdgeTransfersKeyboardFocus() {
        var host = createStrip();
        var viewport = findChild(host, "providerTabsFlickable");
        var next = findChild(host, "nextTabsButton");
        host.scrollTo(viewport.contentWidth - viewport.width - 30, true);
        next.forceActiveFocus(Qt.TabFocusReason);
        viewport.flick(-1300, 0);
        tryCompare(next, "enabled", false);
        verify(findChild(host, "previousTabsButton").visualFocus);
    }

    function test_wheelAtEitherEdgeTransfersKeyboardFocus_data() {
        return [{tag: "ltr", mirrored: false}, {tag: "rtl", mirrored: true}];
    }

    function test_wheelAtEitherEdgeTransfersKeyboardFocus(data) {
        var host = createStrip();
        host.mirrored = data.mirrored;
        waitForPolish(findChild(host, "tab0").parent);
        wait(0);
        var viewport = findChild(host, "providerTabsFlickable");
        var previous = findChild(host, "previousTabsButton");
        var next = findChild(host, "nextTabsButton");
        var end = viewport.contentWidth - viewport.width;
        var delta = data.mirrored ? 120 : -120;
        host.scrollTo(data.mirrored ? 5 : end - 5, true);
        next.forceActiveFocus(Qt.TabFocusReason);
        verify(next.visualFocus);
        mouseWheel(viewport, viewport.width / 2, viewport.height / 2, 0, delta);
        verify(!next.enabled);
        verify(previous.visualFocus);
        host.scrollTo(data.mirrored ? end - 5 : 5, true);
        mouseWheel(viewport, viewport.width / 2, viewport.height / 2, 0, -delta);
        verify(!previous.enabled);
        verify(next.visualFocus);
    }

    function test_rapidWheelStepsScrollImmediatelyAndAccumulate() {
        var host = createStrip();
        var viewport = findChild(host, "providerTabsFlickable");
        var x = viewport.width / 2;
        var y = viewport.height / 2;
        var step = Kirigami.Units.gridUnit * 5;
        verify(viewport.contentWidth - viewport.width > 2 * step);
        focusFor(host, 0).forceActiveFocus(Qt.TabFocusReason);

        mouseWheel(viewport, x, y, 0, -120);
        compare(viewport.contentX, step);
        mouseWheel(viewport, x, y, 0, -120);
        compare(viewport.contentX, 2 * step);

        mouseWheel(viewport, x, y, 0, 120);
        compare(viewport.contentX, step);
        compare(host.selectedIndex, 0);
        keyClick(Qt.Key_Return);
        verifyRevealed(host, 0);
    }

    function test_sameTabFocusFollowsInputMethod() {
        var host = createStrip();
        var tab = findChild(host, "tab0");
        var viewport = findChild(host, "providerTabsFlickable");
        var control = focusFor(host, 0);
        control.forceActiveFocus(Qt.MouseFocusReason);
        keyClick(Qt.Key_Return);
        verify(control.visualFocus);
        host.scrollTo(tab.width - 6, true);
        mouseClick(viewport, 3, viewport.height / 2);
        verify(control.activeFocus && !control.visualFocus);
        verifyRevealed(host, 0);
        keyClick(Qt.Key_Home);
        verify(control.visualFocus);
    }

    function test_clickPartiallyVisibleTab_data() {
        return [
            { tag: "inside", visibleWidth: 4, releaseOutside: false },
            { tag: "edge", visibleWidth: 1.25, releaseOutside: false },
            { tag: "outside", visibleWidth: 4, releaseOutside: true }
        ];
    }

    function test_clickPartiallyVisibleTab(data) {
        var host = createStrip();
        var viewport = findChild(host, "providerTabsFlickable");
        var tab = findChild(host, "tab3");
        host.scrollTo(tab.x - viewport.width + data.visibleWidth, true);
        compare(tab.mapToItem(viewport, 0, 0).x, viewport.width - data.visibleWidth);

        var x = viewport.width - 1;
        var y = viewport.height / 2;
        var releaseX = data.releaseOutside ? viewport.width + 2 : x;
        mousePress(viewport, x, y);
        if (data.releaseOutside) {
            mouseMove(viewport, releaseX, y + 1);
            tryCompare(tab, "scale", 1);
            mouseMove(viewport, x, y + 1);
            compare(tab.scale, 0.985);
        }
        mouseMove(viewport, releaseX, y + 1);
        mouseRelease(viewport, releaseX, y + 1);

        compare(host.selectedIndex, data.releaseOutside ? 0 : 3);
        if (!data.releaseOutside)
            verifyRevealed(host, 3);
    }

    function test_clickInterruptsTabPageScroll() {
        var host = createStrip();
        var viewport = findChild(host, "providerTabsFlickable");
        var tab = findChild(host, "tab2");
        host.scrollTo(tab.x + 4, true);

        var x = Math.floor(tab.width / 3);
        var y = Math.floor(viewport.height / 2);
        var nextPage = viewport.contentX + host.tabPageStep;
        mouseClick(findChild(host, "nextTabsButton"));
        if (Kirigami.Units.shortDuration <= 0) {
            compare(viewport.contentX, nextPage);
            return;
        }
        mousePress(viewport, x, y);
        wait(Kirigami.Units.shortDuration + 20);
        mouseMove(viewport, x, y + 1);
        mouseRelease(viewport, x, y + 1);

        compare(host.selectedIndex, 2);
        verifyRevealed(host, 2);
    }

    function test_rapidPageClicksAccumulate_data() {
        return [
            { tag: "ltr", mirrored: false, direction: 1 },
            { tag: "rtl", mirrored: true, direction: -1 }
        ];
    }

    function test_rapidPageClicksAccumulate(data) {
        var host = createStrip();
        host.mirrored = data.mirrored;
        waitForPolish(findChild(host, "tab0").parent);
        wait(0);
        focusFor(host, 0).forceActiveFocus(Qt.TabFocusReason);
        var viewport = findChild(host, "providerTabsFlickable");
        var next = findChild(host, "nextTabsButton");
        var previous = findChild(host, "previousTabsButton");
        var start = viewport.contentX;
        var distance = 2 * data.direction * host.tabPageStep;
        var end = data.mirrored ? 0 : viewport.contentWidth - viewport.width;
        verify(Math.abs(end - start) > Math.abs(distance));
        verify(next.enabled);
        verify(!previous.enabled);

        mouseClick(next);
        verify(previous.enabled);
        mouseClick(previous);
        verify(!previous.enabled);
        tryCompare(viewport, "contentX", start);

        mouseClick(next);
        mouseClick(next);
        tryCompare(viewport, "contentX", start + distance);

        mouseClick(previous);
        mouseClick(previous);
        tryCompare(viewport, "contentX", start);
        compare(host.selectedIndex, 0);
    }

    function test_tabsCanFitByTighteningPadding_data() {
        return [{tag: "ltr", mirrored: false}, {tag: "rtl", mirrored: true}];
    }

    function test_tabsCanFitByTighteningPadding(data) {
        var host = createStrip();
        host.mirrored = data.mirrored;
        var viewport = findChild(host, "providerTabsFlickable");
        var preferred = viewport.contentWidth;
        host.width = preferred - Kirigami.Units.smallSpacing * 2;
        waitForPolish(findChild(host, "tab0").parent);
        wait(0);
        verify(!host.tabsOverflow);
        verify(!viewport.interactive);
        verifyRevealed(host, 0);
        verifyRevealed(host, 7);
        for (var i = 0; i < 8; ++i) {
            var tab = findChild(host, "tab" + i);
            var width = tab.width;
            host.selectedIndex = i;
            waitForPolish(findChild(host, "tab0").parent);
            compare(tab.width, width);
            verify(!tab.textTruncated);
        }

        host.width = 280;
        tryCompare(host, "tabsOverflow", true);
        tryCompare(viewport, "contentWidth", preferred);
        waitForPolish(findChild(host, "tab0").parent);
        wait(0);
        verify(viewport.interactive);
        verifyRevealed(host, 7);
    }

    function test_aFittingIconStripHidesControlsAndRejectsForeignFocus() {
        var host = createStrip();
        findChild(host, "nextTabsButton").forceActiveFocus(Qt.TabFocusReason);
        host.width = 600;
        host.showLabels = false;
        wait(0);
        tryCompare(host, "tabsOverflow", false);
        verify(!findChild(host, "previousTabsButton").visible);
        verify(!findChild(host, "nextTabsButton").visible);
        verify(focusFor(host, 0).visualFocus);
        verify(!host.navigateFromTab(testCase, Qt.Key_Right));
        host.ensureVisible(testCase);
        compare(findChild(host, "providerTabsFlickable").contentX, 0);
    }

    function test_navigationSkipsHiddenAndDisabledTabs() {
        var host = createStrip();
        var first = focusFor(host, 0);
        var third = focusFor(host, 3);
        findChild(host, "tab1").visible = false;
        findChild(host, "tab2").enabled = false;
        wait(0);
        first.forceActiveFocus(Qt.TabFocusReason);
        keyClick(Qt.Key_Right);
        verify(third.activeFocus, "Right must skip unavailable tabs");
        keyClick(Qt.Key_Left);
        verify(first.activeFocus, "Left must skip unavailable tabs");
    }

    function test_layoutKeepsTheFocusedUnselectedTabVisible_data() {
        return [
            { tag: "resize", rename: false },
            { tag: "label-growth", rename: true }
        ];
    }

    function test_layoutKeepsTheFocusedUnselectedTabVisible(data) {
        var host = createStrip();
        var last = focusFor(host, 7);
        last.forceActiveFocus(Qt.TabFocusReason);
        verifyRevealed(host, 7);
        if (data.rename) {
            host.firstTitle = "A much longer synthetic tab title after a refresh";
        } else {
            host.width = 240;
        }
        waitForPolish(findChild(host, "tab0").parent);
        wait(0);
        verify(last.activeFocus);
        compare(host.selectedIndex, 0);
        verifyRevealed(host, 7);
    }

    function test_resizeRevealsSelectionWithoutTakingOutsideFocus() {
        var host = createStrip();
        var outside = createTemporaryObject(outsideButtonFactory, testCase);
        verify(outside !== null);
        focusFor(host, 7).forceActiveFocus(Qt.TabFocusReason);
        outside.forceActiveFocus(Qt.TabFocusReason);
        host.width = 240;
        waitForPolish(findChild(host, "tab0").parent);
        wait(0);
        verify(outside.activeFocus);
        compare(host.selectedIndex, 0);
        verifyRevealed(host, 0);
    }

    function test_labelChangesRevealFocusWhenTotalWidthStaysTheSame() {
        var host = createStrip();
        host.lastTitle = "A much longer synthetic tab title after a refresh";
        waitForPolish(findChild(host, "tab0").parent);
        wait(0);
        var focused = focusFor(host, 6);
        focused.forceActiveFocus(Qt.TabFocusReason);
        verifyRevealed(host, 6);
        var viewport = findChild(host, "providerTabsFlickable");
        var width = viewport.contentWidth;
        var firstTitle = host.firstTitle;
        host.firstTitle = host.lastTitle;
        host.lastTitle = firstTitle;
        waitForPolish(findChild(host, "tab0").parent);
        wait(0);
        verify(Math.abs(viewport.contentWidth - width) < 1);
        verify(focused.activeFocus);
        compare(host.selectedIndex, 0);
        verifyRevealed(host, 6);
    }

    function test_arrowsFollowMirroredTabPositions() {
        var host = createStrip();
        host.mirrored = true;
        wait(0);
        var first = focusFor(host, 0);
        var second = focusFor(host, 1);
        tryVerify(function () {
            return findChild(host, "tab0").x > findChild(host, "tab1").x;
        });
        first.forceActiveFocus(Qt.TabFocusReason);
        keyClick(Qt.Key_Left);
        verify(second.activeFocus, "Left must move to the visually adjacent RTL tab");
        compare(host.selectedIndex, 0);
        verifyRevealed(host, 1);
        keyClick(Qt.Key_Right);
        verify(first.activeFocus);
        keyClick(Qt.Key_Right);
        verify(focusFor(host, 7).activeFocus, "Right wraps at the RTL start");
        verifyRevealed(host, 7);
        keyClick(Qt.Key_Left);
        verify(first.activeFocus, "Left wraps at the RTL end");
        keyClick(Qt.Key_End);
        verify(focusFor(host, 7).activeFocus);
        keyClick(Qt.Key_Return);
        compare(host.selectedIndex, 7);
        keyClick(Qt.Key_Home);
        verify(first.activeFocus);
        compare(host.selectedIndex, 7);
        keyClick(Qt.Key_Space);
        compare(host.selectedIndex, 0);
    }

    function test_overflowSeparatorsTrackScrollEdges() {
        var host = createStrip();
        var prevSep = findChild(host, "previousTabsSeparator");
        var nextSep = findChild(host, "nextTabsSeparator");
        verify(prevSep !== null && nextSep !== null);
        verify(!prevSep.visible, "start edge has no previous overflow");
        verify(nextSep.visible, "overflowing end edge shows separator");

        host.selectedIndex = 7;
        tryVerify(function () { return prevSep.visible && !nextSep.visible; });

        host.width = 1600;
        tryVerify(function () { return !prevSep.visible && !nextSep.visible; });
    }

    function test_stoppingOverflowAndWideningClampScrollPosition() {
        var host = createStrip();
        var viewport = findChild(host, "providerTabsFlickable");

        host.selectedIndex = 7;
        verifyRevealed(host, 7);
        verify(viewport.contentX > 0);

        // Widening while still overflowing must not leave blank space on the right.
        host.width = 400;
        waitForPolish(findChild(host, "tab0").parent);
        wait(0);
        verify(host.tabsOverflow);
        verify(viewport.contentX <= viewport.contentWidth - viewport.width + 0.5);
        verifyRevealed(host, 7);

        // Stopping overflow by hiding labels must reset contentX to 0 so leftmost tabs stay reachable.
        host.showLabels = false;
        waitForPolish(findChild(host, "tab0").parent);
        wait(0);
        tryCompare(host, "tabsOverflow", false);
        compare(viewport.contentX, 0);
        verifyRevealed(host, 0);

        // Stopping overflow by widening the strip while a scroll animation is
        // active must stop the scroll and reset contentX to 0.
        host.showLabels = true;
        host.width = 280;
        waitForPolish(findChild(host, "tab0").parent);
        wait(0);
        host.selectedIndex = 7;
        verifyRevealed(host, 7);
        verify(viewport.contentX > 0);
        host.scrollTo(viewport.contentWidth - viewport.width, false);
        host.width = 1600;
        waitForPolish(findChild(host, "tab0").parent);
        wait(0);
        tryCompare(host, "tabsOverflow", false);
        compare(viewport.contentX, 0);
        verifyRevealed(host, 0);

        // Widening during an active flick must still clamp contentX within the
        // new upper bound rather than leaving blank space past the last tab.
        host.width = 280;
        waitForPolish(findChild(host, "tab0").parent);
        wait(0);
        host.selectedIndex = 7;
        verifyRevealed(host, 7);
        viewport.flick(-200, 0);
        host.width = 420;
        waitForPolish(findChild(host, "tab0").parent);
        wait(0);
        verify(viewport.contentX <= Math.max(0, viewport.contentWidth - viewport.width) + 0.5);
    }
}
