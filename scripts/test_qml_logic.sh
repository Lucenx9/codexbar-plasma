#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
QMLTESTRUNNER="${QMLTESTRUNNER:-/usr/lib/qt6/bin/qmltestrunner}"

if [[ ! -x "$QMLTESTRUNNER" ]]; then
  echo "qmltestrunner not found: $QMLTESTRUNNER" >&2
  exit 1
fi

TEST_OUTPUT="$(mktemp)"
trap 'rm -f "$TEST_OUTPUT"' EXIT

run_qml_tests() {
  "$QMLTESTRUNNER" "$@" | tee "$TEST_OUTPUT"
  if [[ "${QML_TEST_REQUIRE_NO_SKIPS:-0}" == 1 ]] && grep -q '^SKIP[[:space:]]' "$TEST_OUTPUT"; then
    echo "QML tests were skipped; the CI environment must provide the KDE QML modules." >&2
    exit 1
  fi
}

case "${1:-all}" in
  all|default|desktop) ;;
  *) echo "Expected all, default or desktop" >&2; exit 2 ;;
esac

if [[ "${1:-all}" != desktop ]]; then
  TZ=America/Los_Angeles QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
    run_qml_tests -input "$ROOT_DIR/tests"

  # Panel previews and chart readouts must use regional number separators.
  for preview_locale in de_DE.UTF-8 it_IT.UTF-8; do
    LC_ALL="$preview_locale" QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
      run_qml_tests -input "$ROOT_DIR/tests/tst_panel_preview_surface.qml" \
      PanelPreviewSurface::test_spendOnlyPreviewUsesPendingSettingAndHidesUnavailableBudget
    LC_ALL="$preview_locale" QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
      run_qml_tests -input "$ROOT_DIR/tests/tst_interactive_chart.qml" \
      InteractiveChart::test_numericReadoutUsesRegionalFormatting
  done

  # An RTL application must not reverse the inherited action-row mirroring twice.
  QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
    run_qml_tests -reverse -input "$ROOT_DIR/tests/tst_identified_tokens_section.qml"

  # The main run covers Los Angeles. Calendar-only subscription dates must also
  # preserve the same day in UTC, Rome, and across Apia's skipped civil day.
  for subscription_timezone in UTC Europe/Rome Pacific/Apia; do
    TZ="$subscription_timezone" QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
      run_qml_tests -input "$ROOT_DIR/tests/tst_subscription_dates.qml"
  done
fi

if [[ "${1:-all}" == default ]]; then
  exit 0
fi

# Plasma KCMs use the desktop controls style, whose native buttons do not have
# a QML content item and whose scrollbars reserve layout space. Exercise both
# paths as well as the default test style.
QT_PATHS_TOOL="${QT_PATHS_TOOL:-$(dirname "$QMLTESTRUNNER")/qtpaths}"
if [[ -x "$QT_PATHS_TOOL" ]] \
    && [[ -f "$("$QT_PATHS_TOOL" --query QT_INSTALL_QML)/org/kde/desktop/qmldir" ]]; then
  QT_QUICK_CONTROLS_STYLE=org.kde.desktop \
    QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
    run_qml_tests -input "$ROOT_DIR/tests/tst_plain_text_controls.qml" \
    PlainTextControls::test_buttonUsesActiveStyleLabelPath \
    PlainTextControls::test_checkBoxPreservesVisibleText
  QT_QUICK_CONTROLS_STYLE=org.kde.desktop QT_QPA_PLATFORMTHEME=kde \
    QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
    run_qml_tests -input "$ROOT_DIR/tests/tst_visual_layout.qml" \
    VisualLayout::test_longAccountButtonsFitAndKeepFullAccessibleNames \
    VisualLayout::test_providerResetCountdownDoesNotTruncate \
    VisualLayout::test_providerResetPlacement \
    VisualLayout::test_providerUsageMetadataAdaptsToAvailableWidth
  QT_QUICK_CONTROLS_STYLE=org.kde.desktop QT_QPA_PLATFORMTHEME=kde \
    QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
    run_qml_tests -input "$ROOT_DIR/tests/tst_panel_settings_geometry.qml"
  QT_QUICK_CONTROLS_STYLE=org.kde.desktop QT_QPA_PLATFORMTHEME=kde \
    QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
    run_qml_tests -input "$ROOT_DIR/tests/tst_overview_settings.qml" \
    OverviewSettings::test_compactSectionHeadings
  QT_QUICK_CONTROLS_STYLE=org.kde.desktop QT_QPA_PLATFORMTHEME=kde \
    QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
    run_qml_tests -input "$ROOT_DIR/tests/tst_popup_notifications_geometry.qml"
  QT_QUICK_CONTROLS_STYLE=org.kde.desktop QT_QPA_PLATFORMTHEME=kde \
    QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
    run_qml_tests -input "$ROOT_DIR/tests/tst_global_view_errors.qml"
  QT_QUICK_CONTROLS_STYLE=org.kde.desktop QT_QPA_PLATFORMTHEME=kde \
    QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
    run_qml_tests -input "$ROOT_DIR/tests/tst_settings_pages.qml" \
    SettingsPages::test_generalRtlLoadsWithoutWarnings \
    SettingsPages::test_formInputsHaveAccessibleNames \
    SettingsPages::test_diagnosticsCommandPathTabNavigation \
    SettingsPages::test_customRefreshStaysVisibleWhileTypingAPresetPrefix
  QT_QUICK_CONTROLS_STYLE=org.kde.desktop QT_QPA_PLATFORMTHEME=kde \
    QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
    run_qml_tests -input "$ROOT_DIR/tests/tst_provider_filters.qml"
  # The desktop style commits each keystroke and regroups digits as they arrive.
  QT_QUICK_CONTROLS_STYLE=org.kde.desktop QT_QPA_PLATFORMTHEME=kde \
    QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
    run_qml_tests -input "$ROOT_DIR/tests/tst_panel_rule_editor.qml"
else
  if [[ "${QML_TEST_REQUIRE_NO_SKIPS:-0}" == 1 ]]; then
    echo "org.kde.desktop is required for the desktop-style checks." >&2
    exit 1
  fi
  echo "org.kde.desktop is unavailable; desktop-style checks skipped."
fi
