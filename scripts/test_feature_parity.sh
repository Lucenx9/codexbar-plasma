#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
. "${ROOT_DIR}/scripts/lib/qml_surfaces.sh"
# Parity rules use require_in_surface so extracting popup UI or a controller out
# of main.qml does not need an edit here. The per-component variables below stay
# file-scoped: those are delegate contracts about one specific component.
GENERAL_QML="${ROOT_DIR}/contents/ui/configGeneral.qml"
PROVIDERS_QML="${ROOT_DIR}/contents/ui/configProviders.qml"
SESSIONS_COMPONENT_QML="${ROOT_DIR}/contents/ui/components/SessionsView.qml"
README_MD="${ROOT_DIR}/README.md"
CONFIG_XML="${ROOT_DIR}/contents/config/main.xml"
MAKEFILE="${ROOT_DIR}/Makefile"

reject_in_file "$PROVIDERS_QML" "stdoutText + \"\\n\" + stderrText"
reject_in_file "$PROVIDERS_QML" "return field.options.length > 0 ? 0 : -1"

python3 - "$PROVIDERS_QML" <<'PY'
import pathlib
import sys

text = pathlib.Path(sys.argv[1]).read_text(encoding="utf-8")
start = text.index("    function supportsApiKeySetup(providerID)")
end = text.index("    function providerDocsUrl(providerID)", start)
body = text[start:end]
if "ProviderCapabilities.supportsApiKey(" not in body:
    print("the Providers page must delegate API-key capability policy", file=sys.stderr)
    sys.exit(1)

for function_name in ("setEnabled", "setApiKey", "loadProviderSettings", "providerCliCommandText"):
    marker = f"    function {function_name}("
    start = text.index(marker)
    end = text.find("\n    function ", start + len(marker))
    body = text[start:end if end >= 0 else len(text)]
    if "var cliProviderID = providerCliArgument(providerID)" not in body:
        print(f"{function_name} does not convert the provider ID to its CLI argument", file=sys.stderr)
        sys.exit(1)

PY

# Cost presentation modules own the pure policy. Assert the delegation so the
# maths cannot quietly grow a second copy back inside main.qml.
require_in_surface applet "CostTrust.costTrustSummary("
# The locale separator wiring is unobservable in executed tests: the
# costNumberFormat property initializer cannot be extracted, so fixtures
# declare the format themselves and swapping the separators keeps every cost
# test green. This stays as the only pin on the locale wiring.
require_in_surface applet "CostAmounts.numberFormat("
require_in_file "$ROOT_DIR/contents/ui/controllers/UsageController.qml" 'parts.push("--all-accounts")'
require_in_file "$ROOT_DIR/contents/ui/controllers/UsageController.qml" 'parts.push("--account")'
# The menu-bar mode and reset-time initializers read Plasmoid.configuration,
# which is absent under test (fixtures declare these properties themselves),
# so no executed test can pin the wiring: hardcoding either value keeps every
# panel test green. Mode routing through these values is covered by the
# MenuBarText executed tests.
require_in_file "$ROOT_DIR/contents/ui/main.qml" 'property string menuBarDisplayMode: PanelDisplay.safeMode(Plasmoid.configuration.menuBarDisplayMode)'
require_in_file "$ROOT_DIR/contents/ui/main.qml" 'property bool resetTimesShowAbsolute: Plasmoid.configuration.resetTimesShowAbsolute === true'
require_in_surface applet 'import "PanelDisplay.js" as PanelDisplay'
# The run-out token reports a duration only when the CLI predicts exhaustion,
# so it must stay tied to the pace forecast instead of the percent used.
require_in_surface applet "id: panelClockTimer"
require_in_surface applet "root.panelClockMs = Date.now()"
reject_in_surface applet "onResetTimesShowAbsoluteChanged: Qt.callLater(refreshNow)"
# Quota thresholds are user-configurable and shared by the notifications and the
# markers drawn on the usage bars, so they must come from one bounded source.
require_in_file "$CONFIG_XML" 'name="quotaWarningPercent"'
require_in_file "$CONFIG_XML" 'name="quotaCriticalPercent"'
# Kept: the import, the readonly Plasmoid-backed bounds and their reset
# handlers below have no executed pin — every fixture declares its own
# threshold values, so renaming the import or zeroing either bound keeps
# all naming modules green.
require_in_surface applet 'import "QuotaThresholds.js" as QuotaThresholds'
require_in_surface applet "readonly property int quotaWarningPercent: QuotaThresholds.warningPercent("
require_in_surface applet "readonly property int quotaCriticalPercent: QuotaThresholds.criticalPercent("
require_in_surface applet "onQuotaWarningPercentChanged: resetNotificationMemo()"
require_in_surface applet "onQuotaCriticalPercentChanged: resetNotificationMemo()"
# Kept: the Plasmoid-backed state defaults and declarative change handlers
# kept below have no executed pin — fixtures declare their own values, so
# flipping any default or no-opping any handler keeps all naming modules
# green. The logic behind them is pinned by the selection/pipeline tests.
require_in_file "$ROOT_DIR/contents/ui/main.qml" 'property bool enableNotifications: Plasmoid.configuration.enableNotifications !== false'
require_in_file "$ROOT_DIR/contents/ui/main.qml" 'property bool autoSelectProvider: Plasmoid.configuration.autoSelectProvider === true'
require_in_surface applet "property string selectedProviderID"
require_in_surface applet "readonly property int selectedProviderIndex: providerIndexForID(selectedProviderID)"
require_in_file "$ROOT_DIR/contents/ui/main.qml" 'property string overviewProviderIDsRaw: Plasmoid.configuration.overviewProviderIDs || ""'
require_in_surface applet "onOverviewProviderIDsRawChanged: updateSelectedProvider()"
require_in_surface applet "Math.max(0, Number(Plasmoid.configuration.refreshInterval))"
require_in_surface applet "property var notificationMemo"
# Kept: main.qml's Plasmoid-backed copy has no executed pin — every fixture
# declares its own flag, so flipping the default keeps all naming modules
# green. The cost controller's own copy is proven covered by executed tests
# (deleting it turns test_startupRunsWhileHiddenAndReentryKeepsFreshData
# red: no command can start when the guard property is missing).
require_in_file "$ROOT_DIR/contents/ui/main.qml" 'property bool costUsageEnabled: Plasmoid.configuration.costUsageEnabled !== false'
require_in_surface applet "property int costHistoryDays"
# Cost and tokens both come from one cost payload: switching the plotted metric
# must never add a CLI call, and the bars must rescale with the choice.
require_in_file "$ROOT_DIR/contents/ui/main.qml" 'property string costHistoryMetric: safeCostHistoryMetric(Plasmoid.configuration.costHistoryMetric)'
# The 365-day clamp is unobservable in executed tests: the property
# initializer reads Plasmoid.configuration, which is absent under test, so
# fixtures declare their own day count and 365 -> 30 keeps every naming test
# green. This stays as the only pin on the bound.
require_in_surface applet "Math.max(1, Math.min(365, Number(Plasmoid.configuration.costHistoryDays)"

# The 500-char truncation cap is unobservable in executed tests: the
# readonly Plasmoid-backed error is always empty without a host, so 500 -> 5
# keeps every settings test green. This stays as the only pin on the bound,
# and the rejection keeps the runtime-owned error out of the saved config.
require_in_file "$GENERAL_QML" "widgetUpdateLastError.slice(0, 500)"
reject_in_file "$GENERAL_QML" "cfg_widgetUpdateLastError"

grep -qx 'translations:' "$MAKEFILE"
require_in_file "$ROOT_DIR/scripts/test_qml_hardening.sh" 'QMLLINT_FLAGS:---unqualified disable'
require_in_file "$MAKEFILE" "update:"

require_in_file "$CONFIG_XML" "autoSelectProvider"
require_in_file "$CONFIG_XML" "notifyLimitResets"
require_in_file "$CONFIG_XML" "notifyPredictivePaceWarnings"
require_in_file "$CONFIG_XML" "panelElementOrder"
require_in_file "$CONFIG_XML" 'name="panelQuotaLane"'
require_in_file "$CONFIG_XML" 'name="panelVisibilityRules"'
# The lane and rules normalizers are unobservable in executed tests: both
# readonly initializers read Plasmoid.configuration, which is absent under
# test, so fixtures declare their own lane and rules and bogus replacements
# keep every naming test green. These stay as the only pins on the wiring;
# routing through these values is covered by the menu-bar and compact
# provider selection tests.
require_in_surface applet "PanelDisplay.safeLane(Plasmoid.configuration.panelQuotaLane)"
require_in_surface applet "PanelRules.normalizedRules(Plasmoid.configuration.panelVisibilityRules)"
reject_in_surface applet "onPanelQuotaLaneChanged: Qt.callLater(refreshNow)"
reject_in_surface applet "onPanelVisibilityRulesChanged: Qt.callLater(refreshNow)"
# Session cards must never carry filesystem paths: transcript locations and
# working directories would leak local paths into the view and persisted
# state. Absence has no runtime equivalent, so these rejections stay.
reject_in_file "$SESSIONS_COMPONENT_QML" "transcriptPath"
reject_in_file "$SESSIONS_COMPONENT_QML" "cwd"
require_in_file "$CONFIG_XML" "updateChecksEnabled"
require_in_file "$CONFIG_XML" "updateNotificationsEnabled"
require_in_file "$CONFIG_XML" "autoUpdateEnabled"
require_in_file "$CONFIG_XML" "autoUpdateIntervalHours"
require_in_file "$CONFIG_XML" "autoUpdateLastCheck"
require_in_file "$CONFIG_XML" "widgetUpdateLastStatus"
require_in_file "$CONFIG_XML" "widgetUpdateLastError"
require_in_file "$CONFIG_XML" "costUsageEnabled"
require_in_file "$CONFIG_XML" "costHistoryDays"
require_in_file "$CONFIG_XML" "overviewProviderIDs"

require_in_file "$README_MD" "kpackagetool6 -t Plasma/Applet -i codexbar-plasma.plasmoid"
require_in_file "$README_MD" "kpackagetool6 -t Plasma/Applet -u codexbar-plasma.plasmoid"
require_in_file "$README_MD" "make install"
reject_in_file "$README_MD" "kpackagetool6 -t Plasma/Applet -u ."
require_in_file "$README_MD" "systemctl --user restart plasma-plasmashell.service"
require_in_file "$README_MD" "codexbar usage --provider codex --all-accounts --format json --json-only"

reject_in_surface applet "console.log(\"CodexBar"
reject_in_surface providers "console.log(\"CodexBar"

echo "KDE plasmoid feature parity checks passed."
