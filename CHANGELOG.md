# Changelog

Notable changes to the standalone Plasma widget are recorded here, following
[Keep a Changelog](https://keepachangelog.com/en/2.0.0/).
The upstream `codexbar` CLI has its own release history.

This file starts with version 0.2.35, summarized from its
[published notes](https://github.com/Lucenx9/codexbar-plasma/releases/tag/v0.2.35).
For earlier versions, see [GitHub Releases](https://github.com/Lucenx9/codexbar-plasma/releases).

## Unreleased

### Changed

- Skip unnecessary package manager queries during daily CLI checks and when
  checking installed versions in General and Diagnostics.
- Reduce CPU use when checking alerts for providers with many quota windows.
- Reduce pauses when saving last known quotas for many providers with multiple
  quota windows.
- Apply custom provider order faster when refreshing large provider lists.
- Reduce CPU use when refreshing a selected Codex account among many accounts.
- Reduce memory use and idle CPU time after loading account lists by formatting
  usage details only for the account you select.
- Skip background managed CLI polling and helper launches when using `codexbar`
  from PATH or a custom command outside the managed launcher layout.

### Fixed

- Keep **Use managed CLI** offline if the prepared copy disappears. Installing
  a replacement still requires a separate action.
- Keep quota and pace warnings from repeating when a quota label changes,
  and preserve reset alerts across the same change.
- Keep new or worsening incident alerts working when a provider is missing
  during a notification settings change.
- Hide forecasts and suppress quota alerts for measurements older than
  24 hours even when the provider also reports an error.
- Preserve whole cents in partial quota-week totals when adding daily costs.
- Avoid duplicate version and package checks in Diagnostics when using
  `codexbar` from PATH. Discard pending comparisons when the command changes.
- Preserve helper paths and executable permissions in widget packages built
  without CMake or zip.
- Reject contradictory Copilot login results and show unknown service status
  for malformed components.
- Clear stale source-read warnings after a confirmed provider save.
- Keep quota weeks visible when an earlier weekly quota lacks a usable reset.
- Include the selected scenario in the panel preview's accessible name and
  indicate unavailable model data in copied usage statistics.
- Detect config changes when the checksum tool escapes a filename containing
  a newline or backslash.
- Reduce lag when hovering over long Usage & Spend charts or moving between
  days with the arrow keys.
- Keep the latest quota when you select the same account again, even if the
  next refresh fails.
- Avoid repeated quota alerts for unchanged readings across many providers or
  quota windows on Qt 6.10.
- Stop offering a widget update in General after the same or a newer version
  has been installed another way.
- Resume an interrupted release check for a newly selected CLI when daily
  checks are turned back on.
- Keep a previous CLI version available for rollback after repairing a damaged
  managed installation.

## 0.2.62 - 2026-12-24

### Changed

- Give provider page sections more room above their dividers, and separate
  detail rows that have meters, so each meter reads with its own label.
- Align popup cards, quota bars and header buttons with the right edge of the
  tab strip. Content now makes room for a scroll bar only when one is shown.
- Hide the divider between general and provider tabs when a tab next to it is
  selected.
- Show every session state at the same text size. Color and weight still set
  active sessions apart.

### Fixed

- Exclude providers whose usage refresh failed from AI Insights, even when
  their weekly history or some quota readings are available.
- Round weekly changes consistently in Usage & Spend and AI Insights. For
  example, a 14.5% increase now reads as 15% for both spend and tokens.
- Keep older history labels such as weekday names in their original order
  in Usage & Spend charts. A duplicate day no longer erases partial-coverage
  warnings on other days.
- Avoid a layout loop when the popup shortens long account names.
- After a clock or time zone change moves the local date backward, wait for a
  current-day scan before showing weekly comparisons in Usage & Spend and
  AI Insights.
- Warn again about predicted exhaustion in a new quota window even if the
  previous warning arrived without a reset date.
- Keep general and provider tab labels on the same line at large font sizes.
- Keep content clear of the scroll bar in right-to-left layouts.
- Keep the seven-day comparison in Usage & Spend on the current day when no
  provider quotas are available.
- Hide "No usage yet" beside a visible cost section in privacy mode too, and
  keep "Limits not available" for providers that report no limits.
- Run a due automatic widget update check within about an hour of the
  computer waking up. Previously, time spent asleep postponed it further.
  Retries after a failed check keep their existing delay.

[Full diff](https://github.com/Lucenx9/codexbar-plasma/compare/v0.2.61...v0.2.62)

## 0.2.61 - 2026-12-19

### Fixed

- Release completed refresh requests so their history does not keep growing
  and slowing down Plasma panels during long sessions.
- Move the quota reset time below the forecast when the two labels would
  otherwise cut off the last digits at large font sizes.
- Keep the last known quotas when the CLI rejects a refresh or returns
  malformed usage. Invalid quota windows no longer hide a valid reading
  from the same refresh. A credit balance's timestamp can no longer make
  a new quota expire early.
- Show the CLI's diagnostic when an aggregate refresh fails before returning
  any provider records.
- Keep the automatically selected tab in view when labels or popup width
  change after a click. Clicking the visible edge of the active tab brings
  it back into view.
- Keep all popup tabs in view when reducing the space around their labels
  is enough. Improve the contrast of tab labels on muted themes
  and of quota bars and keyboard focus outlines on light themes.
- In **Usage & Spend**, keep wrapped captions close to their totals and
  separate chart labels at large font sizes. Scroll newly opened provider
  models and the **Daily activity** calendar into view.
- Keep cleared quotas from reappearing during startup after a partial refresh,
  an account change, or a failed retry that omits the account.
- Bring a scrolled-out tab back into view when reactivating it with the keyboard.
  Show keyboard focus when switching from mouse to keyboard. Preserve it when
  automatic selection or scrolling reaches either end of the strip, or when
  resizing hides the scroll buttons.

[Full diff](https://github.com/Lucenx9/codexbar-plasma/compare/v0.2.60...v0.2.61)

## 0.2.60 - 2026-12-12

### Changed

- Remove the **About these costs** notice from provider tabs and Usage & Spend.
  Amounts still show pricing qualifiers, and incomplete totals keep their warning.
- Give the Usage & Spend daily history chart a taller plot, five value
  gridlines, a middle date, provider areas that fade toward zero, and a
  separated total in the hover preview.
- Clarify quota forecasts, cost estimates, and recovery instructions in the
  popup in English and all five translations. Shorten forecast, AI Insights,
  and CLI setup text to fit the compact popup.

### Fixed

- Clarify which quotas appear with rings or capsules, when the panel hides
  the spend budget, and when the widget starts using a newly installed CLI.
  Correct provider labels, update instructions, and quota notifications
  across all five translations. Clarify missing reset times and daily cost
  data in the popup.
- Hide **Quota weeks** when a history limit leaves only one of two measurements
  for the same date, preventing misleading weekly cost and token totals.
- Refresh cost history when changing time zones moves the local date forward
  or backward, even within an hour of the previous scan.
- Show reported quota forecasts in privacy mode and keep their popup countdowns
  current.
- Keep the Daily activity calendar's keyboard actions on the day shown in
  the readout after moving the pointer across the grid.
- Preserve keyboard focus and clicks on panel meters during value-only quota
  refreshes.
- Keep the selected provider's pace or run-out forecast in its panel tooltip
  and accessible description when the quota name is hidden.
- Mark daily cost and token amounts for each provider as partial in the
  Usage & Spend chart when the scan excluded requests for that day, including
  exclusions reported in a separate record for the same provider and date.
- Keep the focused copy action visible when tabbing through a long Sessions list.
- Keep dates with duplicate usage records unavailable in Usage & Spend and
  AI Insights weekly comparisons when only one record fits in the daily
  history window.
- Refresh quotas after reconnecting when an earlier refresh already failed
  because of a connection error.
- Show command-path setup guidance when the path is unset after a CLI launch
  failure.
- Scroll provider tabs to keep controls visible when moving keyboard focus with
  Tab or Shift+Tab.
- Keep the keyboard-focused popup tab visible when automatic provider selection
  changes during a refresh, and bring tabs into view when activated with
  assistive technology.

- Omit ambiguous dates in the provider's cost and token chart and mark daily
  chart amounts as partial when the scan excluded requests.
- Preserve keyboard focus while reloading accounts and move focus to the
  provider header when an account change closes Provider actions.

- Apply the 25% threshold for AI Insights weekly spend and token signals before
  rounding. Show weekly increases above 300% as multiples in AI Insights and
  Usage & Spend.

- Keep partial quota-week cost and token totals from rounding above the
  amounts the widget can verify.

[Full diff](https://github.com/Lucenx9/codexbar-plasma/compare/v0.2.59...v0.2.60)

## 0.2.59 - 2026-11-28

### Added

- Read Linux setup hints and required inputs in **Providers → Settings and
  diagnostics** when the CLI declares them.

- Compare models across providers in **Usage & Spend** for a period or a
  selected day. Spend shares use separate currencies and require complete
  pricing and model data.

### Changed

- Choose more than three providers for the popup Overview in manual mode.
  Automatic mode still shows the first three eligible providers, and the
  Overview scrolls to keep keyboard-focused provider cards in view.

- Select more than four providers for the panel. A larger manual selection
  shows complete indicators that fit the widget's space and retains all saved
  choices when the panel shrinks.

### Fixed

- Show the translated quota reset label consistently for countdowns and clock
  times, including dates outside the next six days.

- Reinstall the managed CLI when its active copy was deleted or lost its
  receipt, including when that release is still the latest. Installation
  previously downloaded the release and then failed on every retry.

- Show the `(partial)` qualifier on Usage & Spend provider token totals when
  excluded requests exist, switch provider model details and truncation notices
  with the **Cost** / **Tokens** toggle, format sub-cent local costs cleanly in
  usage exports and partial quota-week bounds, and title incomplete token-only
  history notices **Partial data**.

- Keep keyboard focus in the provider popup after using the default account or
  hiding and restoring usage rows and detail sections.

- Keep feedback when the current Providers or Diagnostics settings page is
  temporarily hidden. Show the critical threshold color for 100% in the
  Notifications legend.

- Include the selected value in the screen reader labels for panel visibility,
  provider options and source, and the AI Insights question.

- Keep freshly received quotas visible when their measurement timestamp is
  invalid, and preserve the retention deadline for fractional timestamps.

- Keep the last measured day in cost history when a scan finishes just before
  local midnight. Show distinct, accurate token scale labels in Usage & Spend.

- Keep gaps in cost history unknown when a daily record is unreadable, so
  daily averages use only measured days.

- Return keyboard focus to the provider cost chart after activating **All days**
  so Home, End, and the arrow keys can select another day immediately.

- Keep subscription expirations, renewals, and quota resets on the correct day
  when a timestamp falls within the last millisecond before midnight.

- Keep the focused popup tab visible when switching from a swipe to keyboard
  navigation while the tab strip is still scrolling.

- Keep keyboard-focused popup tabs fully visible when they fit within the
  scroll area with a smaller margin.

- Keep keyboard focus on a visible control when opening a provider from
  Overview or reaching the end of the tab strip with a scroll button.
  Clearing a pinned day in Daily activity also keeps the inspected day
  ready to select again.

- Suppress duplicate incident notifications when an intervening status update
  lacks a recognized indicator.

- Stop logging a deprecated signal-parameter warning whenever the widget
  loads, and a Qt 6.8 binding-loop warning whenever **Providers** settings
  open.

- Close the open popup when you click the panel widget, its icon, or the meter
  of the provider it shows, instead of reopening it immediately.

- Align the expand arrows of **Usage & Spend** provider rows with the
  **Compare models**, **Daily activity**, and **AI Insights** disclosures.

- Clamp the popup tab strip's scroll position when resizing or hiding labels
  reduces or removes overflow, accept integer-string exit codes and arm the
  timeout before connecting in the widget updater, sanitize control characters
  in provider detail text, redact uppercase `HTTP:`/`HTTPS:`/`FILE:` schemes in
  shared usage labels, and abort descriptor secret prompts when the credential
  helper command is unavailable.

- Polish popup visual hierarchy and geometry: dim model spend-share sublabels
  and incomplete-currency notices in **Usage & Spend**, tighten Overview card
  title-to-detail spacing, add hairline framing to the segmented metric toggle
  and overflowing tab-strip edges, keep the provider **Cost details** header
  height stable when clearing a selected day, mirror the provider status pill
  in right-to-left layouts, and use tabular digits on chart endpoints and
  cost-history summary lines.

- Prevent **Defaults** in **Providers** and **Popup** settings from resetting
  other pages' settings or the configured CLI path, and keep immediate provider
  changes from marking **Apply** dirty.

- Require a zero process exit code before publishing fetched status-page
  components.

- Inspect and select the day under the pointer in dense daily history bar charts.

- Identify the Sessions copy action as **Copy session title** and show the
  title in its tooltip.

- Keep the Plasma reload prompt or logout guidance after a successful widget
  upgrade when private CLI setup fails.

- Show reported LiteLLM spend without a budget and display prepaid balances
  from providers such as Grok and Neuralwatt in provider details.

- Mark totals from incomplete local history as partial and leave unobserved
  days out of charts and daily averages.

- Show positive cost estimates from the CLI in Antigravity totals, including
  periods with some unpriced models.

- Allow quota selection for panel text visibility when **Spend budget** is the
  only enabled panel item.

- Keep Panel, Popup Overview, AI Insights provider, and managed CLI update
  settings controls synchronized when presets or **Defaults** are applied after
  changing them.

- Prevent **Usage dashboard** row labels and values from overlapping in
  right-to-left layouts.

- Preserve the restored **Quota critical** threshold in Notifications settings
  when **Defaults** lowers it alongside a higher **Quota warning** threshold.

- Preserve exact day-level model spend shares in **Usage & Spend** when pinning
  a clean day in a period that has excluded requests on another day.

- Avoid QML runtime errors in **Sessions** when a rescan returns fewer sessions
  than before.

- Report an invalid provider override in Diagnostics as a refresh error and
  allow usage to recover when the override is corrected.

- Keep the applet usable when the optional sharing window cannot load. Shared
  usage reports omit currency totals that exceed the supported range and show
  **Cost unavailable** if no valid total remains.

- Collapse the expanded **Usage & Spend** layout when local usage history is
  disabled and hide the **Daily activity** container when switching to a
  7-day range.

- Tighten the spacing between sections in Popup settings so the provider and
  hidden-item controls take less scrolling, especially at larger text sizes.

- Align inline reset separators with reset labels, tint the provider header
  icon tile with the contrast-adjusted accent, give **Provider actions**
  breathing room below its separator, style provider cost-detail model notices
  consistently, and use tabular numerals on live popup timestamps, reset
  countdowns, and selected-day cost summaries.

- Show the weekly comparison requirements directly below the comparison in
  **Usage & Spend** when it is unavailable.

[Full diff](https://github.com/Lucenx9/codexbar-plasma/compare/v0.2.58...v0.2.59)

## 0.2.58 - 2026-11-22

### Fixed

- Open provider details when a click ends just inside the edge of an Overview card.

- Show keyboard focus immediately on Usage & Spend summary values that offer
  more information.

- Align the Usage & Spend provider filter height with neighboring controls,
  make the selected-day `All days` reset flat, distinguish collapsed hover,
  expanded, and focused provider rows, vertically center detail severity
  icons, keep hover-revealed row actions immediately visible on keyboard focus,
  and use tabular numerals across popup numeric tables and chart readouts.

- Open partially visible popup tabs on the first click without shifting them
  under the pointer before release.

- Hide the collapsed "Quota, order and visibility" summary label in Panel
  settings when that disclosure section is expanded.

- Report missing `kdialog` or GNU `timeout` tools as unavailable during cookie
  and session-import setup, and reject non-numeric exit codes when probing
  provider CLI capabilities.

- Discard all fields from a rejected Diagnostics support-report payload instead
  of keeping environment and CLI facts when provider validation fails.

- Distinguish the selected CLI from a separate PATH installation in Diagnostics
  and support reports when their displayed paths look identical.

- Refresh usage after network reconnection even if the system clock moved back
  since the previous refresh attempt.

- Hide unread Codex credit balances while preserving confirmed zero balances
  and monthly credit limits.

- Release memory held by dismissed or expired widget and CLI update
  notifications during long-running Plasma sessions.

- Respect the quota and Sessions retry intervals when a refresh fails after
  the system clock moves back and the popup or tab is reopened.

- Resume AI Insights automatic retries and manual requests after a rate limit
  when the system clock moves back instead of waiting for the earlier clock time.

- Keep a panel visibility rule's threshold when its number field is cleared
  or mistyped, and clamp a typed reset window above one week instead of saving
  its first digit.

- Resume automatic CLI release checks and managed CLI update checks after the
  system clock moves back instead of waiting for the earlier clock time.

- Offer CLI installation in an empty popup when the configured command cannot
  run, including when Diagnostics limits usage to specific providers.

- Reject partial and truncated service status responses when curl is unavailable.

- Place month labels over the correct weeks in Daily activity when the first
  days in the visible range have no measurement for the selected metric.

- Avoid pinning unavailable or duplicate dates from the Usage & Spend history
  chart while keeping them inspectable in the chart readout.

- Include enabled provider IDs in support reports when recent CLI releases
  return a larger provider list with authentication metadata.

- Make quick setup wait for an in-progress widget installation and upgrade
  an older release that another installer finishes installing during the download.

- Reuse a managed CLI installed by another widget instance while preparing
  the same installation, even if GitHub is unavailable.

- Keep account discovery retryable after reopening the popup for a provider
  without token-account support.

- Update or roll back the shared managed CLI only when its launcher is selected.
  Selecting a fixed release path or finding the CLI through PATH keeps new-release
  notifications available.

- Report unreadable compressed release archives as failed verification during
  managed CLI installation and updates.

- Keep popup tab scroll buttons, directional icons, and action labels consistent
  with tab order in right-to-left layouts.

- Apply every mouse wheel step immediately when scrolling overflowing popup
  tabs, including steps in quick succession.

- Count each rapid click on the popup tab scroll buttons while the strip is
  still moving.

- Return keyboard focus to the Hidden items summary after restoring a row or a
  provider's detail sections in Popup settings.

- Preserve positive local-history costs below one cent in provider, project,
  daily, model, and chart readouts. Partial quota weeks retain the precise
  known minimum.

- Keep the warning beside retained cost history while a retry is running.

- Keep the scan error visible beside retained sessions until a retry succeeds.

- Hide private provider aliases from the panel identity's accessible name when
  personal information is hidden, while preserving provider navigation.

- Keep incident badges hidden when a provider's service status is unknown.

- Exclude impossible calendar dates from cost history, daily averages, and model
  totals while preserving valid history and legacy labels.

### Changed

- Simplify the README installation path, feature overview, and update instructions.
  Link provider requirements and detailed settings to the usage guide.

[Full diff](https://github.com/Lucenx9/codexbar-plasma/compare/v0.2.57...v0.2.58)

## 0.2.57 - 2026-11-15

### Added

- Add a linked `llms.txt` index for agents that need installation and usage
  documentation.

- Add optional concentric quota rings around panel provider icons, independently
  of Provider colors or Monochrome. Keep capsules as the default and preview
  pending shape changes in Panel settings.

### Changed

- Shorten user and contributor guides, organize CLI evidence behind a research
  index, and reduce agent instructions while preserving safety and delivery rules.

- Keep failed provider tabs legible when selected, hovered, or keyboard-focused.
  Clear the pressed appearance of popup tabs and Overview rows when dragging
  outside, and restore it when moving back inside before release.

- Replace informational message surfaces with contextual text. Show cost
  provenance and exclusion explanations on demand below the qualified totals,
  keep excluded-token totals marked partial for the actual day or period across
  currencies, name mixed-currency subtotals, and place
  missing daily history in the chart area with a Tokens action.

- Keep chart dates aligned with their plotted values in right-to-left layouts.
  Preserve provider-header focus and its input method across history refreshes,
  and show positive
  model costs below one cent as less than one cent instead of zero. Align inline
  model amounts with provider totals, fix RTL calendar month labels, let Escape
  leave an unselected calendar, and keep sharing available when a provider
  filter has no history but other providers do.

- Shorten popup and settings explanations, standardize action labels, and align
  all five translations while retaining privacy, cost, and save guidance.

- Keep the selected provider icon visible in the closed Usage & Spend filter.

- Turn the Usage & Spend heatmap into a selectable Daily activity calendar.
  Add month labels and a fixed date/value readout below the grid. Clicking a
  measured day or pressing Enter/Space selects it in the chart and provider
  details; Escape clears the selection. Keep the calendar collapsed initially.

- Simplify Usage & Spend notes and use one AI Insights heading, matching settings.
  Use a metric-neutral daily peak label and align translated selection hints,
  token terminology and assistant status text.
  Preserve model-list expansion and keyboard focus when history refreshes.

- Remove the recurring collecting-history banner from Usage & Spend; retain
  specific missing-data, partial-cost and scan-error explanations.

- Expand each provider row in Usage & Spend to inspect its models inline,
  with three ranked rows initially and an option to show more. Keep chart
  filtering in the provider dropdown and token composition in provider details.
  Provider dropdown entries now include their identity icons, and the field
  keeps a consistent width when expanding or compacting the analysis.

- Keep project breakdowns in provider details instead of duplicating them in
  Usage & Spend. Codex projects remain available in its local history details.

- Replace the separate AI Insights card and page with guided analysis inside
  Usage & Spend. Add provider filters, daily provider lines, day-specific provider
  and model details, complete-week comparisons (also in privacy mode), and an
  optional wider layout. AI can summarize usage, explain weekly
  changes or headroom, and suggest evidence to investigate, using the existing
  aggregated-data boundary. Provider filters survive range changes, weekly
  changes retain sub-cent precision, and scheduled generation preserves guided
  answers while the underlying evidence is unchanged.

### Fixed

- Show provider setup and clear cached quotas when aggregate usage returns no
  providers with an explicit source override, instead of reporting a refresh
  error and retaining old usage.

- Make popup tabs and Overview rows respond immediately to presses and keyboard
  focus. Keep only the brief scale recovery after releasing the pointer.

- Truncated labels in the popup's Provider actions now show their full text
  on hover or keyboard focus.

- Center panel-ring hover, pressed, and keyboard-focus feedback on the ring
  instead of including the empty confidence-marker slot. Keep marker clicks
  and provider text within the existing provider interaction area.

- Tighten panel-ring margins between providers and around confidence markers
  while retaining stable marker slots and the existing capsule spacing.

- Keep panel-ring confidence markers outside the quota arcs, strengthen empty
  ring tracks in light and dark themes, and reduce the unused panel space
  around a single ring without moving providers when confidence changes.

- Keep weekly token comparisons available when pricing is partial but daily
  token counts are complete. Missing counts and excluded incomplete requests
  still make the comparison unavailable.

- Preserve AI Insights rate limits and HTTP error reasons when reading a slow
  error response times out, so manual retries still respect `Retry-After`.

- Accept large AI Insights model catalogs during Test connection instead of
  reporting a valid response as unreadable. Keep the 500-model limit and the
  smaller limits for generated answers and wallet replies.

- Format numeric chart readouts with regional separators and bounded precision
  instead of exposing floating-point arithmetic tails. Keep long quota
  percentages and confidence qualifiers readable below their titles when space
  is tight, including enlarged text and right-to-left layouts.

- Explain when the Usage & Spend activity calendar shows only the most recent
  days that fit its width. Reveal truncated provider-menu names when highlighted
  with the keyboard. Pointer tooltips keep their normal delay and close on exit.

- Rank Usage & Spend models by tokens before limiting the list in Tokens mode,
  keeping high-token models with low or unavailable costs visible for both the
  selected period and individual days, including in privacy mode.

- Keep General settings help within narrow windows with longer translations,
  and size the AI Insights frequency selector to its translated choices.

- Reveal truncated Usage & Spend provider names and amounts on keyboard focus,
  including the selected provider filter, and give provider rows distinct press
  feedback without changing their layout.

- Position Usage & Spend hover previews beside the inspected day, switching
  sides near the plot edge so the guide and provider markers remain visible.
  Add small provider icons, aligned amounts and a separate daily total.

- Keep Usage & Spend day selection stable, restore visible keyboard focus after
  filtering or clearing a day, and reveal focused controls in one shared scroll
  area with the optional assistant. Confine pointer previews to the chart, keep
  RTL axes visible, distinguish sub-cent spend from zero, strengthen heatmap
  focus, and retain legacy labelled history. Adapt filters and summaries to
  enlarged text and distinguish an empty provider filter from missing history.

- Keep aggregate daily chart readouts unavailable when an eligible provider has
  duplicate records for that date, matching its line and day details. Clear a
  pinned day that becomes ambiguous after a refresh. Validate all 256 supported
  snapshots even beyond the chart's 128-series limit. Keep the provider dropdown
  synchronized after card selections, and preserve line contrast over fills.
- Keep chart lines in the aggregate currency when provider tabs or saved order
  place a different-currency provider first; presentation order no longer
  changes the amounts plotted against the axis.

- Keep Usage & Spend summary values aligned with wrapped labels and show full
  comparison status text. Show history requirements for unavailable comparisons
  and give expanded charts more height. Draw smooth provider lines with subtle
  fills, readable scales, and gaps for missing days; keep provider-page bars.
  Keep current quotas in Overview and
  provider details instead of duplicating them in an analysis Limits view;
  the assistant opens directly when history is disabled.

- Process local cost history in the background to reduce popup stalls on long
  histories. Keep loading active until results are ready and discard superseded
  work when settings change or a newer refresh starts.

- Keep the focused popup tab visible when the popup resizes or tab labels
  change, even before that tab is activated. Left and Right now follow the
  visual tab order in right-to-left layouts.

- Reduce UI pauses when loading long cost histories by projecting daily models
  only for retained chart days, omitting model work from daily averages, and
  reusing validated model labels within each normalization call. Model summaries
  also validate their shared currency once instead of repeating it per model.

- Keep predictive quota notifications consistent when a refresh omits a reset
  date: an ongoing forecast no longer repeats its warning, and a confirmed
  recovery still allows a later warning. Equivalent reset timestamps no longer
  count as different quota windows.

[Full diff](https://github.com/Lucenx9/codexbar-plasma/compare/v0.2.56...v0.2.57)

## 0.2.56 - 2026-11-12

### Added

- Show Grok and xAI service components inside the expandable Status Page
  action, using xAI's public feed. Informational notices have their own label;
  missing or unrecognized states remain unknown.

### Changed

- Configure a seven-day Dependabot cooldown for GitHub Actions and Docker
  version updates; supported security updates remain exempt. Docker digest
  refreshes follow the version-update policy.
- Keep provider icons and incident markers visible during usage refreshes without
  continuously rotating the panel icon. Loading feedback remains in the tooltip
  and popup.
- Check upstream CLI releases daily by default and notify once per new version,
  so CLI installations from PATH learn about releases the widget may rely on.
  A selected managed copy with automatic updates on is not announced, because
  it updates itself. Saved preferences are preserved; instances without a saved
  value adopt the new default.
- Enable daily updates for the widget-managed CLI by default, only while that
  copy is selected. Saved preferences are preserved; instances without a saved
  value adopt the new default. System and package-manager CLI installations
  continue to use their original update method.
- Space the provider Cost section more evenly: keep the Cost/Tokens switch
  clear of the divider and separate daily history from the summary figures
  and from its source note.
- Align settings disclosure labels and their summaries with the text of
  neighbouring check boxes, center the quota color preview on its label, keep
  the threshold note beside its legend, and give the Providers page notice
  room below its filter tabs.
- Polish settings layout: align the AI Insights provider label with its first
  option, give the Diagnostics command path the full field width with Use PATH
  below it, separate Providers diagnostics from source mode and move Inspect
  redacted settings into that disclosure, and separate the Panel icons-and-meters
  preset from the panel-style note.
- Give Sessions and Usage & Spend provider cards the same corner radius and
  side inset as Overview cards, show Overview quota names at the same weight
  as on provider pages, and outline Overview provider icons like the header.

### Fixed

- Avoid QML errors when a container holding dynamic provider detail sections
  is destroyed; progress tracks keep their existing theme color and opacity.
- Avoid long waits while loading service status when some IPv6 endpoints are
  unreachable, using `curl` when installed to try alternative connections promptly.
- Keep popup disclosure buttons, including Show details and Provider actions,
  inside the scrollable viewport so their keyboard-focus frames are not clipped.
  Settings disclosures retain their alignment with neighbouring check boxes.
- Validate session activity and start timestamps before calculating ages or
  sorting cards. Invalid activity dates fall back to a valid start time;
  sessions with neither remain visible without an invented age.

- Keep invalid or ambiguous reset dates as literal text instead of showing
  invented countdowns or formatted dates. Omit those resets from saved and
  restored quota caches while preserving valid percentages.

- Stop invalid or ambiguous reset dates from defining Quota weeks or reaching
  AI Insights as a reset time. Such a date previously rolled into a later day,
  splitting cost history at the wrong instant; quota percentages are unaffected.

- Bind managed-CLI rollback to the version shown in settings. If a background
  update changes the previous version, refuse the stale request and show the
  current versions instead of restoring a different release. Open settings
  refresh their installation status after this widget's background updates.

- Reject invalid calendar dates, times, and timezone offsets in panel reset-within
  visibility rules instead of activating them from silently normalized dates.

- Reject impossible or ambiguous reset timestamps when calculating the remaining
  monthly quota per day, including in privacy mode, instead of silently moving
  invalid dates into the next month.

[Full diff](https://github.com/Lucenx9/codexbar-plasma/compare/v0.2.55...v0.2.56)

## 0.2.55 - 2026-11-10

### Added

- Add optional monetary spend budgets to panel text and remaining monthly quota
  per local calendar day to the popup. Both options default to off. Panel budgets
  require an explicitly reported currency and preserve the complete compact pace
  fallback when all optional text is enabled. Settings previews use the live
  panel's regional number format, and the minimal preset describes all hidden text.
- Prioritize fresh, authoritative exhausted quotas and explicit CLI run-out forecasts
  for automatic panel text and tab gauges, preserving manual lanes, dual
  capsules and provider-specific alternate-pool choices. Retained measurements
  keep the ordinary quota preference.
- Add SiliconFlow and Tripo secure key setup, dedicated icons, brand colors and
  fallback names/links with CLI
  0.84.0 or later, plus Claude Platform session import that validates before saving.
- Publish one updating CI comment per pull request from `codexbar-review-bot`,
  with job status, popup outcomes, panel capture counts, and comparable smoke
  timings when a matching base-branch measurement is available.
- Optionally name the quota chosen by Automatic panel text when multiple
  windows are available. Crowded panels omit the name before shortening usage;
  the full text remains available to assistive technology and in tooltips.
- Bundle dedicated SiliconFlow, Tripo, Soniox, Trae CN, Chatbox AI, abliteration.ai,
  and OpenDesign icons and identity metadata, covering the official CLI 0.84.0 registry.
- Offer secure manual-cookie setup for 15 verified Linux providers and
  confirmation before clearing stored keys/cookies with CLI 0.82.0 or later.
  OpenDesign requires 0.83.0 and WorkBuddy 0.84.0; Gemini remains excluded pending
  Web quota verification.
- Add on-demand Copilot GitHub device sign-in with CLI 0.80.0 or later,
  a private native dialog, cancellation, expiry and conflict handling. Keep
  API-key setup available and refresh usage after successful setup.

### Changed

- Center each popup tab's icon and label within the tab, end the Overview
  row chevron on the same edge as its percentages, and start the Usage & Spend
  heatmap on the same line as the first provider row.
- Rename the panel styles to **Provider colors** and **Monochrome**. Label the
  separate preset **Show only icons and meters** and explain that it switches
  to monochrome, enables meters, and hides names, usage text, and credits.

- Group the identified Codex subtotal in a quiet Usage & Spend surface, with
  clearer token totals, shorter labels and source warnings, and separate load
  actions. Move exact UTC dates, source information and SSH guidance behind
  Show details. Keep API-price estimates and SSH/partial-data warnings visible,
  and let load actions follow inherited right-to-left mirroring.

- Refine popup tab corners to follow their container inset, use body-size
  quota names with clearer spacing in Overview, and soften provider section
  dividers. Give the popup more breathing room at its edges, align caption-to-meter
  spacing across views, and separate inline resets with quieter, better-spaced rules.
- Give the Cost/Tokens switch even inner margins and space the provider
  header's account and plan like other popup metadata.
- Keep Popup settings focused on content and provider navigation. Move hidden
  detail sections and usage rows to a collapsed **Hidden items** section at the
  bottom, with live counts and pending restores preserved. Show the Overview
  provider checklist and its limit only in manual mode.
  Align the provider-order label with its first row, keeping empty-list messages
  top-aligned, and give provider names the full content width before the move buttons.
  Keep the automatic Overview hint below its choice in both modes so switching
  does not move the radio buttons; align manual options with the radio text in
  both layout directions.

- Clarify the usage-sharing window's actions: emphasize Copy image, group
  export commands separately from Close, and keep short copy/save feedback
  from resizing the preview. Long labels adapt to narrow windows.

- Match the height of the Usage & Spend range selector to its metric switch,
  announce its selected range to screen readers, and use tabular digits for
  project cost and token amounts.

- Align popup quota names, inline resets and percentages on a shared text
  baseline, and tighten the gap above the first quota in Overview cards.

- Refine panel provider groups with larger, contrast-adjusted icons, slimmer
  outlined quota tracks, clearer spacing, and regular tabular text. Vertical
  panels stack icons above readable quota tracks. Tiny readings no longer
  appear quarter-full, and exhausted remaining quotas stay visibly empty.
  Keep current incident and confidence markers readable beside stale quotas;
  shorten crowded usage/pace text to complete readings. Normalize Gemini and
  Grok artwork padding and render Gemini as a vector.

- Simplify all seven settings pages: group update controls on demand, place
  provider selection beside its settings, make automatic Overview selection
  explicit, and lead Diagnostics with the CLI connection. Clarify the panel
  preview, keep its heading readable in narrow windows, and separate AI billing
  guidance from expandable privacy details. Preserve existing settings and
  keyboard navigation, with updated translations in all five languages.

- Let Provider settings use the full window height, with the provider list and
  details ending together. Keep details at a readable width in wide windows,
  place docs, dashboard and account links beside the provider name with an
  overflow menu, and list credential clearing after the setup actions.

- Show the All days reset beside a selected day's provider cost details as a
  flat calendar action, so it no longer outweighs the figures it qualifies.

- Clarify popup navigation with compact quota gauges under provider
  icons, independently of tab selection. Emphasize cost summaries and show the
  peak daily amount above resting cost charts. Group square heatmap cells with
  their legend, distinguish unavailable days, and place provider totals beside
  short ranges when the popup is wide enough. Keep account and link commands
  available through a collapsed Provider actions disclosure. Place the local-log
  source note directly below the provider cost chart it qualifies.

- Refine Sessions with a count of active sessions before the update time,
  smaller labels for idle and other inactive states, and clearer spacing between
  text lines. Keyboard focus
  highlights the card and reveals a truncated title in the copy action's tooltip;
  accessible descriptions include session state and activity age. Active-state
  text keeps readable contrast in light and dark themes.

### Fixed

- Omit All history daily cost averages with invalid currencies in privacy mode
  instead of relabelling them as USD; keep token averages available.
- Restore CI report publication on Python 3.14 hosted runners by accepting
  either safe JSON rejection mode in the malformed-artifact test.
- Keep measured costs and token counts when a CLI reply repeats a provider
  with an empty snapshot, regardless of record order.
- Finish credential process cleanup even when repeated cancellation signals arrive.

- Tidy the Popup settings provider lists: keep the order buttons near each
  provider name and on the same edge as the restore actions, separate provider
  order from the Overview choice, and keep the Automatic hint with its option.
- Keep the provider's saved source mode visible after saving and when reopening
  settings. Read the current value through the CLI, preserve pending choices
  during background reads, and keep the confirmed value visible during reloads.
  Explain when Save is needed and offer a retry if the saved source cannot be read.

- Omit subscription dates whose UTC offset falls outside the real-world
  `-14:00` through `+14:00` range instead of displaying a malformed CLI value.
- Avoid false quota warnings when startup first returns a window without a
  percentage or forecast: the first usable measurement now establishes the
  notification baseline silently.
- Keep translated period labels beside legacy billing-dashboard amounts when
  optional CLI labels are blank or malformed.
- Keep a successful empty provider list authoritative during startup: clear
  saved quotas before delayed cache verification can restore removed providers.
  Failed startup refreshes still restore last-known usage.
- Preserve the `all` and `both` provider overrides during automatic usage
  refreshes and account selection. Show separate provider results instead of
  an empty aggregate-provider card, and keep roster caches separate when the
  override changes.
- Keep direct usage replies scoped to the requested provider when a source
  override is set. Reject other providers and accept legacy replies that omit
  the provider instead of replacing the filtered view with unrelated usage.
- Remove the full-height tint behind Provider settings so the details share
  the page background in all KDE color schemes.
- Keep missing-CLI recovery actions reachable by scrolling long setup messages
  and revealing keyboard-focused actions. Keep the content centered when it fits.
- Redact Windows paths from shared support-report errors, including drive roots,
  UNC shares, relative paths, quoted paths with final separators and escaped
  JSON forms. Preserve ordinary JSON message escapes in shared errors.

- Redact private UNC network paths from model labels in shared usage images and
  statistics, including quoted paths and share names containing spaces.

- Return a structured managed-CLI error for oversized persisted update timestamps
  instead of terminating the helper with an unhandled numeric overflow.

- Reject usage and account records that explicitly name a different provider,
  instead of showing their quotas or accounts under the requested provider.

- Preserve dashboard summaries and no-usage explanations when optional provider
  detail charts contain no usable title, unit, or points.

- Keep cost-trust notices open when switching tabs or closing the popup. Only
  pressing Close dismisses the same warning across refreshes and reopenings.

- Keep short reset countdowns complete beside pace forecasts in provider popups,
  and preserve quota titles at the inline-reset fit boundary with KDE desktop fonts.

- Polish the Providers settings page: end the selected provider's highlight
  before its switch, tighten stacked diagnostic label/value pairs, and offer a
  centered **Reload** when the provider list cannot load, including after the
  error is dismissed.

- Show chart focus outlines only for keyboard navigation, while keeping mouse
  day selection and arrow-key inspection available.

- Bound hung notification processes and their children after UI deadlines or
  widget removal, including notifications with a release-page action. Keep the
  forced kill for CLI descendants when their parent exits on the first signal.

- Stop CLI wrapper descendants after cookie saves and credential clears finish,
  time out, or are interrupted, including when their timeout owner disappears.

- Keep dark provider indicators readable in usage-sharing previews and exported
  images, including abliteration.ai and OpenDesign, while preserving brand colors
  where they already have sufficient contrast.

- Remove the empty project container below expanded provider cost history when
  no project breakdown is available, while retaining reported project rows and
  truncation notices.

- Keep provider icons centered in icon-only popup tabs and return keyboard
  focus to Provider actions when an account change collapses a focused action.
  Keep the activity layout breakpoint independent of its own size hints.

- Keep quota-marker tooltips reachable just outside thin meter tracks. The
  meter's paint clipping no longer cuts off its hover margin.

- Move popup provider-tab quota gauges from a bright gray pill beside the icon to
  a short, faint provider-tinted bar under it, centered together with the icon.
  Unselected tabs dim icon and gauge together, including empty gauges. Icon-only
  tabs keep their icons centered with small fonts.

[Full diff](https://github.com/Lucenx9/codexbar-plasma/compare/v0.2.54...v0.2.55)

## 0.2.54 - 2026-11-05

### Changed

- Distinguish selected popup tabs with the theme focus tint, separate inline
  resets from quota names, and use tabular digits for quota percentages and
  primary cost figures without shrinking the text.

- Make Overview quota percentages as readable as provider details, with more
  space between cards and between provider identity and quotas. Keep provider
  resets beside their quota titles when the text fits without a pace forecast
  or summary. Provider tabs reveal their quota on hover and keyboard focus,
  and meter tooltips explain warning thresholds as percent used. Optional
  provider cost-quality notices now precede the totals they qualify.

### Added

- Inspect the Usage & Spend heatmap with the keyboard through one Tab stop,
  arrow keys and Home/End. A stable readout shows the selected date and value;
  refreshes preserve the date and unavailable days remain unselectable. Focus
  scrolls the grid and readout into view in shorter popups.

- Show optional CLI warning and critical severity in provider detail rows with
  symbols in theme colors, readable text and localized accessible descriptions.
  Keep severity independent of progress and preserve detail privacy/retention rules.

- Secure key setup for Soniox with CLI 0.80.0 or later, and abliteration.ai
  and Chatbox AI with CLI 0.81.0 or later. Explain Soniox organization keys
  and Chatbox license keys in the prompt and provider settings, with setup
  documentation links and license-key labels for Chatbox.

### Fixed

- Keep OpenAI service names visible with unknown states when the feed's
  affected-component collection is malformed, instead of hiding the list or
  incorrectly reporting services as operational.

- Keep valid OpenAI service components visible when another group's component
  list is malformed. Show that group's state as unknown instead of operational.

- Preserve last-known quotas when a CLI usage response has a malformed error
  field. Such records show the generic failure and cannot hide a healthy
  duplicate provider or named account.

- Show an encryption icon on provider "Set API key…", "Set license key…" and
  descriptor "Set…" buttons instead of the hide-password glyph, matching the
  AI Insights key button.

- Use the CLI's provider authentication inventory to limit source choices and
  gate API-key setup, while preserving older CLI behavior and complete Linux
  setup checks. Show bounded account setup, environment-variable and Copilot
  CLI sign-in hints without starting authentication automatically.

- Load identified Codex token subtotals from CLI 0.83.0 schema 2 while retaining
  schema 1 support. Show CLI API-price estimates separately from spend totals,
  preserve available local data after SSH failures, and explain schema mismatches.

- Give Settings number editors, selectors, the identified-token SSH host, and
  the Ollama address their form labels as screen-reader names. Selectors also
  announce their current choice as it changes.

[Full diff](https://github.com/Lucenx9/codexbar-plasma/compare/v0.2.53...v0.2.54)

## 0.2.53 - 2026-10-30

### Added

- Refresh usage shortly after the network connection returns instead of
  waiting for the refresh interval, using Qt's `QtNetwork` QML module when
  available. Network timeouts and missing connections get a localized
  explanation above the CLI message and show as warnings instead of errors.

### Changed

- Give Overview quotas the full card content width below the provider identity,
  leaving more room for reset labels and meters. Center the navigation arrow
  beside the identity and point it toward the reading direction.

- Separate README installation methods and first-run setup, group feature
  dependencies, and show the automatic widget-update default beside setup.
  The interactive terminal command now propagates download failures.

- Draw the Cost/Tokens history switch as one segmented control, with both
  choices on a shared track, so the unselected metric no longer reads as a
  caption beside a single button.

### Fixed

- Reject an AI Insights Ollama address with port 0 as invalid instead of
  silently sending the request to the default HTTP or HTTPS port.

- Preserve the last session list and timestamp when a scan returns only unreadable
  records, instead of silently clearing the Sessions tab.

- Report the Diagnostics support check as failed when its helper exit code is
  missing or malformed, instead of accepting partial support facts.

- Reject incomplete or malformed AI Insights helper exit results instead of
  accepting an unconfirmed insight, API-key status, or model list.

- Align top-level service component labels in the status components list when
  groups and leaf components are mixed.

- Preserve healthy service-status components when another feed entry is malformed,
  and show OpenAI components without a usable ID as unknown instead of operational.

- Reject incomplete or malformed CLI-helper exit results instead of announcing
  a successful release check or selecting an unconfirmed managed CLI.

- Keep the Cost/Tokens labels in Usage & Spend readable on dark color schemes;
  they were drawn in black on the dark track.

- Preserve an OpenAI status group's outage severity when the affected component
  falls beyond the displayed child limit.
- Keep wrapped service status loading and error messages clear of the popup's
  right edge, matching the component rows.
- Keep the Status Page component list within the widget's 256 KiB reader limit,
  dropping trailing components instead of showing a valid page as unavailable.

[Full diff](https://github.com/Lucenx9/codexbar-plasma/compare/v0.2.52...v0.2.53)

## 0.2.52 - 2026-10-26

### Added

- Preview quota warning and critical color ranges in Notifications settings
  while editing thresholds, before applying them, with a color swatch beside
  each threshold in the legend.
- Expand Status Page for Claude, Claude Platform, Codex, and OpenAI into the
  status of each service component read from the public status page, with
  OpenAI's grouped components collapsible, and open the page from the list.
- Add a **Less–More** key to the Usage & Spend activity heatmap, painted with
  the same shades as its cells, so the tint scale reads as spend or token volume.

### Changed

- Make Usage & Spend provider totals easier to compare: emphasize the selected
  Cost or Tokens metric, keep the other figure beneath it, and reveal truncated
  names and amounts on hover. Missing figures remain explicitly unavailable.
- Show each provider's share of tracked tokens in the shared usage card, as a
  colored bar under the totals and a percentage in each provider row and the
  copied statistics, and align the estimated cost with the token total.
- Show a **Choose a source** prompt in the provider Source mode selector instead
  of a blank field before a mode is selected.
- Enable automatic widget installation by default, including existing instances
  without a saved preference. Explicitly saved choices are preserved; to opt
  out, clear **General → Updates → Install widget updates automatically** and
  apply. Plasma may have omitted the old off value because it matched the
  previous default. Updates still require a Plasma restart or logout/login to
  take effect; Plasma is never restarted automatically.
- Switch cost history between Cost and Tokens with a one-click toggle in
  provider details and Usage & Spend, instead of a menu that repeated the
  section title.
- Keep pace and quota warning markers visible over the colored usage fill,
  and separate pace forecast parts with ` · ` like other popup metadata.
- Place the provider plan below the account when header text does not fit on
  one line, keeping both more readable in narrow popups and with larger fonts.
- Emphasize provider quota percentages and stack pace forecasts above reset
  metadata when the popup width or text size leaves too little room for both.
- Give session names more space with independent title and metadata rows, align
  provider icons with their titles, and use consistent inset spacing. Keep long
  session states and activity ages inside the card with full-text tooltips.
- Mark the inspected chart point with a vertical guide, including zero values,
  reveal abbreviated point labels and values in a tooltip, and show keyboard
  readouts immediately across cost, Usage & Spend, and provider detail charts.
- Make Overview quota names easier to distinguish from reset metadata, keep
  percentages aligned with their meters, and align provider icons with their
  names and accounts. Reveal usage-row hide actions immediately on hover or keyboard focus.

### Security

- Redact secret-key and secret-access-key assignments, including AWS environment
  variable and SDK spellings, in CLI messages, diagnostics, and shared support reports.
- Redact credentials inside JSON embedded as an escaped string in CLI errors,
  including multiply escaped JSON and quoted values with spaces or separators.
- Redact account, organization, workspace, and project IDs inside JSON embedded
  as an escaped string when sharing a support report.

### Fixed

- List **Usage & Spend** provider totals and project groups in the same order
  as the provider tabs, instead of alphabetically when no provider order is
  saved.
- Bound provider-settings CLI processes and their children after the request
  deadline, even when the settings page closes, instead of leaving hung
  commands running indefinitely. This uses GNU `timeout` when available.
- Omit AI Insights spending and token comparisons when duplicate dates make
  their history ambiguous, instead of deriving trends from whichever row came
  last. Current quotas and other providers remain available.
- Keep quota-week cost windows, cost-history day labels, and AI Insights 7-day
  comparisons accurate across days whose local midnight is skipped by a
  spring-forward transition.
- Use the generic session icon and theme highlight color when a session card has
  no provider instead of falling back to the Codex icon and brand color.
- Keep keyboard focus on Overview provider rows and provider action rows when
  refreshed usage or account-loading state updates their values.
- Keep the Status Page disclosure arrow inside the highlighted action row for
  Claude and OpenAI providers, with consistent spacing and keyboard focus.
- Keep automatic provider selection in saved order when usage is tied and a
  service-status fetch fails, instead of treating its unknown state as an incident.
- Preserve the currency on quota-week cost totals when privacy mode is enabled.
- Verify a prepared managed CLI before selecting it in General settings, keeping
  the current command when the copy is damaged, non-executable, or has the wrong
  version, consistently with setup from the popup. Restoring defaults also
  cancels pending selection so a late reply cannot override the reset command.
- Keep Overview quota names and reset times visible in right-to-left layouts.
- Close the service-status list and retire its pending request when opening
  AI Insights, so returning to the provider requires a fresh expansion.
- Compare widget updates launched from a checkout against the installed package,
  including after downloading, to avoid downgrades, redundant reinstalls, and
  skipped upgrades caused by an unrelated checkout version. Wait for an ongoing
  installation before validating the initial installed metadata.
- Keep the working managed CLI active when its previous copy is damaged,
  non-executable, or fails its offline version check during rollback.
- Keep keyboard focus on a provider tab when refreshed usage changes its values
  without changing the provider order.
- Repaint chart guide lines when the theme text color changes, including when
  the provider accent stays the same.
- Bound hung usage, cost, session, account, and provider-list CLI processes and
  their children with GNU `timeout`, including after cancelling a request or
  closing the widget, so repeated refreshes do not leave them running indefinitely.
- Preserve a provider's selected cost-history day and expanded details when
  Month to date or All history gains another day during a refresh.
- Avoid false incident notifications when a provider's status page cannot be
  reached, including repeated network failures and startup without status data.
- Keep managed CLI installation and selection working when the data directory
  contains parent segments or symbolic links.
- Recognize installed Ollama models from registries with a port in AI Insights
  connection tests when the model name omits its default `:latest` tag.
- Preserve the managed CLI rollback copy when reinstalling a retained release
  fails while moving the verified files into place.
- Keep the full hover and keyboard-focus outline visible on provider popup
  actions with recent KDE desktop styles.
- Keep `LICENSE` as the unmodified MIT text so GitHub detects the license, and
  state the Poe icon's CC BY 4.0 exclusion in `NOTICE.md`.

[Full diff](https://github.com/Lucenx9/codexbar-plasma/compare/v0.2.51...v0.2.52)

## 0.2.51 - 2026-10-23

### Added

- Install or reuse and immediately select the private official CLI directly
  from the missing-CLI popup, with preparation progress, retryable failures,
  and a Settings action for existing external installations.

### Security

- Redact the entire shared model label when it contains a filesystem path,
  so spaces in directory names cannot expose the remaining path components.
- Keep AI Insights usage snapshots out of process arguments. Pass them through
  private one-use files, written only at the helper's validated private location
  and removed before wallet access or AI requests.
- Omit filesystem paths from shared support reports, including custom home
  directories and absolute, relative or tilde-qualified paths in Diagnostics errors.

### Fixed

- Display localized dates correctly in managed CLI settings and shared usage cards.
- Reveal the full Diagnostics "Resolved command" path on hover when the
  narrow settings page elides its middle directories.
- Hide the popup's "no named accounts" and "cannot switch accounts"
  explanations after the popup closes, instead of keeping them until the CLI
  or CodexBar configuration changes.
- Compare saved widget update versions without rounding large numeric components,
  preserving the updater's ordering for leading-zero ties, so restarting Plasma
  preserves newer offers and discards older ones correctly.
- Keep the AI Insights Back button inside narrow popups, with the full destination
  available on hover and keyboard focus. Truncated Overview, Usage & Spend and
  Sessions summaries, session names and metadata now reveal their full text on hover.
- Abbreviate long account choices in the middle, preserving their trailing identity,
  and use flat Restore actions for hidden popup rows and detail sections.
- Keep providers with valid detail sections or dashboard summaries eligible for
  Overview and automatic selection when the same response carries an error.
  Empty charts without labels or valid points do not occupy an Overview slot.
- Preserve the average cost per million tokens when large finite totals
  overflow an intermediate calculation. Omit rates that cannot be represented.
- Keep overflowing multi-provider cost and token sums unavailable in Usage &
  Spend, preserving calendar gaps and other valid amounts.
- Prevent quota-week cost calculations from freezing the popup when a missing
  history day coincides with a daylight-saving jump at local midnight.
- Establish the first authoritative quota notification baseline silently after
  estimated, percentage-only, or unknown readings.
- Keep the providers that fit in the quota cache when a large roster exceeds
  the 64 KiB save limit, instead of clearing every saved quota.
- Keep saving and restoring other providers' last known quotas after selecting
  an account, instead of losing the whole quota cache on the next restart.
  A selected account's quotas are never saved or restored as the default account's.
- Preserve older model totals and accurate daily averages in sparse All history
  scans spanning more than 2,048 calendar days.
- Honor AI Insights rate-limit deadlines supplied as HTTP dates, so generation
  does not become available before the provider-requested wait has elapsed.
- Keep stale pace and run-out forecasts hidden in privacy mode after a failed
  refresh or an expired quota measurement.
- Keep fractional quota percentages in AI Insights so nearly exhausted quotas
  and values just below the warning threshold do not trigger false signals.
- Accept localized digits and grouping separators in settings number fields,
  including Arabic, Persian, and Bengali numerals.
- Keep daily cost and token averages available when very large finite amounts
  would overflow an intermediate sum.
- Monetary amounts that round to zero no longer retain a negative sign.
- Preserve proportional cost-history bars for very large finite cost and token
  amounts instead of displaying every overflowing percentage as a full bar.
- Align Diagnostics support report preview button with the `DisclosureButton`
  primitive property contract.
- Verify an existing managed CLI before reusing it during preparation. Report
  unusable copies without selecting them or repeating a failed usage refresh.
- Give the Overview and Usage & Spend provider identity tiles the same subtle
  border as the provider header tile.
- Keep provider titles literal in the AI Insights Back button, including markup
  and ampersands.
- Correct translated provider-default labels, settings references, and grammar.
  Use consistent localized names for AI Insights, tokens, providers, and the CLI
  across the five shipped catalogs.

[Full diff](https://github.com/Lucenx9/codexbar-plasma/compare/v0.2.50...v0.2.51)

## 0.2.50 - 2026-10-18

### Added

- Add Future AGI and Munito provider names, icons, colors and links. Offer secure
  Munito API-key setup with CLI 0.77.0 or later; Future AGI setup remains blocked
  on an official Linux secret-key writer.

### Changed

- Keep AI Insights concise in Overview and open its full summary and highlights
  in a dedicated analysis view inside the popup. Returning restores the original
  view and scroll position; navigation never starts generation or a cost scan.

### Fixed

- State in settings that CodexBar saves provider changes immediately, and tell
  users to update external CLI installations through their original method.
- Reveal truncated quota-window titles, reset descriptions, and provider-chart
  titles and units on hover, keeping CLI text literal in their tooltips.
- Show Claude percentage-only quotas without repeated "limited detail" labels
  or a panel icon badge. Explain unavailable details once in the panel tooltip
  and accessible description. Name missing resets while preserving supplied
  resets and forecasts.
- Keep the selected Usage & Spend chart day attached to its date across
  refreshes. Clear the selection when that day disappears or the history range
  or metric changes.
- Keep Sessions cards in place across 30-second rescans with an unchanged
  session count, preserving hover and keyboard focus on the copy action.
  Session ages now follow the latest scan, and a
  `working` session is highlighted like other live states.
- Name each quota window in Overview: every provider row now shows labelled
  primary and secondary meters, such as Session and Weekly, with their resets,
  instead of one unlabelled percentage that could hide an exhausted weekly
  window. Keyboard focus also reveals a truncated row's full text.
- Explain account discovery results without named accounts instead of showing
  nothing after **Accounts…**: the popup says the provider's default account is
  used, or that CodexBar cannot switch accounts for that provider, in which case
  its **Accounts…** entry is disabled.
- Clarify that local Codex cost estimates do not follow the account selected
  in the widget; account selection changes the displayed quotas.
- Refresh selected Codex accounts through the supported account enumeration,
  avoiding the CLI's "codex does not support token accounts" error after an
  account click. Missing or failed selections never borrow another account's quotas.
- Keep quota warning and limit-reset notifications attached to each named usage
  window's CLI ID, so reordering windows with the same label cannot invent a
  quota crossing or report a reset for the wrong window.
- Show why a provider fetch failed in **Inspect redacted settings**: the
  redacted fetch error and each attempt's outcome now appear instead of only
  an attempt count.
- Stop a hung provider diagnostic in provider settings at the same 50-second
  shell bound as the Diagnostics page, so it no longer outlives the dialog.
- Keep escaped and unterminated quoted account, organization, workspace and
  project identifiers fully redacted in support reports.
- Treat a CLI process reply without an exit status as a failure in provider
  settings, provider rosters, Diagnostics and notification actions, so a
  missing status can no longer confirm a saved key or a clean diagnostic.
- Keep a provider write error visible when an in-flight provider list finishes
  after it, and clear an earlier AI Insights verdict when the API key prompt
  is cancelled.
- Keep empty cost records from displacing real days in the model cost history,
  and reject impossible calendar dates such as February 30 as a cost scan day
  instead of rolling them into the next month.
- Never split an emoji or other paired character when truncating notification
  titles and bodies, AI Insights summaries, cost labels, support reports, or
  other display text.
- Simplify terminal quick installation to `curl ... | bash` with a small
  bootstrap that downloads the full installer before execution, preserves
  interactive prompts, and supports other calling shells and headless setup.
  Bound the initial download and provide an unattended command that propagates
  download failures.
- Show a Close tooltip on dismissible notes for pointer hover and keyboard
  focus, matching every other icon-only ToolButton in the applet.
- Align popup Usage dashboard summaries in equal columns with the same label
  spacing as Cost summaries, and reveal truncated summary labels and values on hover.
  Match the identified Codex subtotal heading to other sections and emphasize
  its loaded total.
- Reject usage, cost, account and provider-list JSON from failed CLI processes
  without discarding the CLI's supported structured errors or healthy partial
  results. Failed refreshes preserve existing data under their retention rules,
  including cost argument errors and returning from an unsupported history range.
- Make terminal quick-install instructions easier to follow, clarify the
  required private CLI selection, and report setup progress, the installed
  widget version, and all missing command-line dependencies together before
  running platform and user checks.
- Report malformed private CLI setup replies as a CLI setup failure while
  preserving the successfully installed widget.
- Align provider icons across Popup settings lists, follow the theme's text
  color, and give stacked restore actions consistent spacing.
- Keep popup tabs at a stable width when selected. Use consistent small
  header metadata, section headings and provider-row padding, and align
  provider actions more closely with the content.
- Preserve every typed digit in Settings number fields with the KDE desktop
  style. Keep seconds, days, hours and percent-used units in their labels.
- Point provider source-override guidance to Diagnostics.
- Name provider option controls, override fields and diagnostic output for
  screen readers, including each field's Set and Save actions.
- Retire Settings provider-list requests immediately when the CLI path changes,
  and clear the previous CLI's list even while Panel providers is collapsed.
- Show the predictive-notification explanation on keyboard focus as well as hover.
- Preserve keyboard focus in provider rows while a toggle is pending and after
  the list refreshes, without moving focus away from another control.
- Clear outdated provider diagnostics after a successful configuration change,
  including API key setup, and ignore older diagnostic replies. Failed changes
  and cancelled prompts keep the last diagnostic result available.
- Keep known provider setup controls visible while reloading the same CLI,
  preserve a provider's enablement while its API key prompt is open, and report
  missing write replies as command failures.

[Full diff](https://github.com/Lucenx9/codexbar-plasma/compare/v0.2.49...v0.2.50)

## 0.2.49 - 2026-10-15

### Added

- Optional manual identified Codex token subtotals in Usage & Spend, with
  separate local and local + SSH actions, an independent UTC day window,
  source-availability and excluded-request notices, and no inferred prices.
  Requires official CLI 0.75.0 or later and GNU `timeout`, bounds the command's
  process group independently of the frontend deadline, and remains off by default.

### Fixed

- Complete Claude Platform fallback metadata from CodexBar 0.76.0, including
  its name, shared Claude icon and color, alias, and Console links. Linux cookie
  setup remains unavailable in the official CLI.
- Preserve an announced pace warning across incomplete readings with the same
  reset timestamp, preventing duplicate warnings when complete data returns.
- Restore CLI-reported reset countdowns, expected usage and run-out forecasts
  for Claude percentage-only readings in popup and panel views, including
  structured forecasts in privacy mode. Missing details
  stay omitted; estimated/unknown data and automatic quota safeguards keep their
  existing behavior.
- Recognize Claude CLI's `percentOnly` usage confidence as limited detail
  instead of unknown. Preserve it through privacy mode, retained usage and
  quota caches, with translated panel/popup text and a distinct panel badge.
  Existing protections for incomplete quota data remain in place.
- Accept the bounded third-party notice file shipped in official CLI 0.76.0
  archives, so managed updates can install the release without weakening the
  archive allowlist, checksum checks, or staged version probe.

[Full diff](https://github.com/Lucenx9/codexbar-plasma/compare/v0.2.48...v0.2.49)

## 0.2.48 - 2026-10-15

### Added

- Add fallback names, provider icons, colors, and links for Parallel,
  fal, and FLORA from CodexBar 0.75.0. Offer secure single API-key setup for
  Command Code and fal with CLI 0.75.0 or later; keep incomplete FLORA and
  unsupported Parallel key setup hidden.
- Show official CLI plan renewal and expiration dates separately from quota
  resets. Date-only values keep their calendar day without a time; privacy mode
  and retained quotas hide subscription dates. Missing or invalid dates stay omitted.
- Complete fallback names, provider artwork, colors, documentation and dashboard
  links for the nine providers added in CodexBar 0.74.0. Offer supported single
  API-key setup for Tavily, Linkup, Aerostack, Sail Research, and Sofya; keep
  incomplete or macOS-only setup actions hidden for the other four.

### Fixed

- Use the official CLI's usable Codex reset-credit inventory instead of its
  potentially stale legacy aggregate. A current zero hides expired credits;
  older payloads retain their existing fallback.
- Bound and redact provider settings JSON parsing errors through the shared
  reply protocol, preserving list, write, and diagnostic compatibility.
- Preserve the last notified quota threshold across estimated or unknown-confidence
  usage, so unchanged measured usage does not repeat a quota warning.
- Qualify CLI-estimated usage percentages in the panel and popup, preserving
  confidence through privacy mode, failed refreshes, and new quota caches.
  Treat explicitly empty confidence as unknown.
  Estimated and unknown-confidence rows no longer drive quota alerts, warning
  colors, reset/pace forecasts, conditional visibility, or automatic provider
  ranking; AI Insights omits them from account-quota facts.
- Keep the last successful provider settings diagnostic and show an error when
  its CLI process fails, times out, or returns an invalid response. Preserve
  useful diagnostic reports of failed provider fetches when the command succeeds.
- Keep the Diagnostics command path and Use PATH button inside narrow settings
  pages with larger text, so the form's explanations and fields are not clipped.
- Reject enabled-provider lists from failed CLI processes in Popup and Panel
  settings, and show the CLI error or exit code instead of selectable providers.
- Reveal truncated AI Insights metadata on hover and provider identities in
  settings on keyboard focus. Align the AI Insights enable hint with its label.
- Keep popup refreshes, update checks, and settings requests independent across
  widget instances and reopened pages. Matching local counters could make
  Plasma reuse another request's process and return its older result.
- Reject AI Insights success replies from failed helper processes in the popup
  and settings, including model lists and wallet-operation confirmations.
- Preserve the last successful session list when a failed CLI scan writes valid
  JSON, and reject widget updater success reports from failed processes.
- Keep provider detail sections visible and restorable when live usage arrives
  through Qt's native list representation.
- Draw the peak reference line for provider detail bar charts, matching local
  cost charts.
- Keep the default-account and reload button icons consistently sized beside
  the account loading indicator.
- Keep cost refreshes and legacy range labels usable when the CLI reports
  object or array period metadata. Healthy provider costs continue to update.
- Preserve cost refreshes when All history contains object or array date fields.
  Malformed dates no longer interrupt healthy providers or expand the range.
- Ignore dates after the reported scan day when sizing All history, so future
  cost records cannot add empty days or lower the daily cost and token averages.
- Keep hidden popup row and detail-section choices when long provider IDs
  require JSON escaping. A valid saved list could previously exceed the read
  limit and make every saved choice disappear.

[Full diff](https://github.com/Lucenx9/codexbar-plasma/compare/v0.2.47...v0.2.48)

## 0.2.47 - 2026-10-11

### Added

- **Providers → Settings and diagnostics** can save a provider's source mode
  with official CLI 0.73.0 or later. Automatic clears its saved override;
  unsupported modes show the CLI error, and General's global override keeps
  precedence for widget requests. Source saves wait for provider-list reloads
  and pending descriptor operations for the same provider; that provider's
  descriptor edits and actions wait for its source save, and a provider-list
  reload requested during a source save runs once the save finishes.
- Bundle a fallback name, an original icon, the dashboard and documentation
  links, and the brand color for Langdock, which official CodexBar 0.73.0 adds
  to the registry. It needs a macOS-only browser-profile web source on Linux,
  so it has no API-key setup action.
- **General → Updates** has a **Check for widget updates now** button that
  works even with automatic checks off, and an **Install update** button once a
  newer release is known, so an outdated widget can be updated by hand. The
  button disappears immediately after a successful installation, or after a
  restart once the widget runs that release or a newer one installed another
  way. Failed attempts keep the button available for retry. The last status and
  check time stay visible with automatic checks off.

### Changed

- Popup settings use small secondary text for helper notes. Icon actions in
  Panel, Popup and Providers settings and popup refresh, copy, share, hide and
  tab scrolling show their labels on keyboard focus as well as hover. Truncated
  provider detail section titles, row labels and values reveal their complete
  displayed text on hover.
- Polish popup visuals: provider detail section titles use the same heading
  style as sibling sections, detail meters use the compact meter height, usage
  rows keep whole-pixel spacing, Spend history menus use the plain-text menu
  items, the cost chart shows a focus ring when reached with Tab, and the cost
  "Show details" toggle uses the same disclosure arrow as the other popup
  sections.
- Follow the KDE text guidelines for ellipses: labels that open a dialog or
  report progress use the "…" character instead of three periods, the provider
  search field reads "Search providers", and the empty popup heading drops its
  trailing period. Existing translations keep matching.
- Popup placeholder titles drop their trailing period too: "CodexBar CLI not
  found", "No overview data available", "No local token or cost history", and
  "No local agent sessions found". The General settings CLI status sentence
  keeps its period.

### Fixed

- Give the provider header icon surface visual definition with a subtle
  theme-aware border, matching the identity tile styling in
  `OverviewProviderRow.qml`.
- Keep the Panel settings preview's scenario selector aligned with the rendered
  scenario after a keyboard or mouse choice followed by an external change.
- Compact token counts use the regional decimal mark, like the costs beside
  them: an Italian, German, French, Spanish, or Brazilian Portuguese locale
  shows "1,5K tokens" next to "$1.234,50" instead of "1.5K tokens".
- Keep a custom usage refresh interval of 1000 seconds or more. The settings
  field shows it with a locale group separator, such as "1,200 seconds", and
  leaving the field read only the leading "1", so the widget refreshed every
  second.
- Spell out and pluralize usage refresh intervals in General settings, such as
  "1 minute", "5 minutes", and "120 seconds", matching the "Check every" hours
  field instead of the abbreviated "5 min" and "120 s".
- Quiet days in the Usage & Spend activity heatmap no longer look emptier than
  the padded no-data cells: every slot shares the faint no-data base and a
  recorded day tints it, in light and dark themes.

[Full diff](https://github.com/Lucenx9/codexbar-plasma/compare/v0.2.46...v0.2.47)

## 0.2.46 - 2026-10-08

### Added

- Collect and copy an offline Diagnostics support report with installed widget,
  Plasma/Frameworks/Qt and CLI versions, selected/system CLI paths and management,
  enabled provider IDs, the latest Diagnostics error, and module/tool checks.
  Preview the report before sharing; home usernames and credentials are redacted.

### Changed

- Collapse popup account lists longer than three choices behind an Accounts
  disclosure, keeping quotas visible and closing the list after selection.
  Account action tooltips also appear on keyboard focus.

- Use a prebuilt minimal Plasma CI toolchain, skip runtime jobs for verified
  editorial-only changes while retaining fast checks and packaging, and build
  release archives without downloading the desktop image.
- Report CI static checks before the Plasma environment is ready, and run
  the full check and graphical smoke suites weekly and on manual requests.
- Check for GitHub Actions updates with Dependabot every Monday at 09:00
  (`Europe/Rome`) instead of monthly, keeping updates grouped in one PR.
- Show provider incidents in the popup as a compact pill tinted with the
  severity color instead of a full-width banner.
- Show cost-trust and Spend information notes as quiet footnotes with a small
  icon instead of colored banners; errors with recovery actions are unchanged.

### Fixed

- Show reset clocks, cost dates, and "Updated" times as formatted text again
  instead of the literal "[object Object]".
- Restore the previous widget package after a failed upgrade or invalid installed
  metadata, preserving the bundled helper needed to retry.
- Keep actionable CLI installation guidance visible across popup tabs when the
  executable is missing, including the Managed CLI setup route.
- Respect the widget update-check interval after restarting Plasma instead of
  forcing another check when the last successful check is still recent.

- Probe the selected CLI offline before offering its first managed installation,
  so a working external copy receives the promised confirmation without a prior
  release check. Changing the command dismisses stale confirmation details.
  Failed or unrecognized probes keep the first install disabled with an offline
  retry action.
- Retry failed CLI release checks after one hour even when a recent successful
  check belongs to the previous command, including malformed replies and timeouts.
- Avoid premature account-label truncation in provider headers by rounding
  its maximum width up to a whole pixel, consistently with the plan label.
- Stop AI Insights helpers and their wallet/dialog children when a request is
  cancelled, enforce HTTP deadlines even for trickled responses, and reject
  excessively nested JSON and malformed Ollama addresses with bounded errors.
  Report an unavailable wallet when its settings status check times out.

- Reveal truncated and icon-only popup tab names on keyboard focus, identify
  the Overview subset out of the full provider roster, and keep long legacy
  usage-dashboard values inside the popup with full-text hover tooltips.

- Keep dated cost-history rows inside the selected period when duplicate dates,
  malformed records or an incomplete scan disable calendar gap filling.
- Keep account lists, incident notices, and error messages scrollable in the
  popup so many accounts, long messages, or larger fonts cannot hide quotas
  and recovery actions outside the window.
- Start provider details at the top after switching provider or account,
  while keeping the scroll position during a refresh of the same account.
- Keep monthly credit amounts visible when popup pace text is disabled.
- Show the installed widget version in Diagnostics instead of "Unknown", and
  give its command-path field an accessible label and keyboard label target.
- Treat only valid 127/8 IPv4 addresses as local in the AI Insights Ollama
  privacy hint, so malformed numeric hosts are no longer described as keeping
  usage statistics on this device.
- Reject non-finite managed CLI state timestamps so corrupted `NaN` or infinity
  values cannot bypass the daily automatic-update throttle.
- Preserve unknown CLI status indicators such as `constructor` as literal status
  text instead of resolving inherited object properties while localizing known
  incident labels.

[Full diff](https://github.com/Lucenx9/codexbar-plasma/compare/v0.2.45...v0.2.46)

## 0.2.45 - 2026-10-07

### Added

- Bundle fallback names, original icons, dashboards, documentation links, and
  brand colors for the Muse, LithosAI, and WorkBuddy providers that official
  CodexBar 0.71.0 and 0.72.0 add to the registry. All three are cookie-only
  with a macOS-only web source on Linux, so they keep Documentation and
  Dashboard links without an API-key setup action.

### Changed

- Join the Overview header, an Overview row's account and freshness note, and
  the AI Insights source line with the same "·" separator the Sessions and
  Usage & Spend headers already use, instead of a hyphen.
- Hide the latest-day summary under a provider's cost chart while a day is
  selected: the chart readout and the "Details for" heading already name that
  day and its amount.

### Fixed

- Write reset clock times, cost quota weeks, and "Updated" times in the
  regional format: translated day and month names, the locale's 12- or
  24-hour clock, and each translation's word order, instead of English names
  such as "Wed 14:30" or "Oct 7, 14:30" in every language.
- Point the managed CLI guidance in General to the Managed CLI section below
  instead of telling the reader to open General, the page they are already on.
  Diagnostics still names General.
- Keep one standard popup height across every content section (Overview,
  provider tabs, Usage & Spend, Sessions) instead of resizing the dialog to
  each section's content. Short sections now leave scroll slack rather than
  shrinking the window; the loading, empty-setup, and missing-CLI states
  stay compact.
- Keep the minus sign of a negative change at the start of an AI Insights
  summary or highlight instead of removing it like a list bullet, which
  turned a drop such as "-45%" into an increase.
- Reveal truncated provider update timestamp in a tooltip on hover in the
  provider header, matching title, account, and plan labels.
- Reveal truncated Overview tab title in a tooltip on hover, matching provider
  tabs and other global tabs.
- Translate the advanced provider override to its CLI name for usage and cost
  requests. With CLI 0.67.0, an override such as `abacus` or
  `alibabatokenplan` previously returned Codex usage instead.
- Report an unidentified CLI installation as such in the CLI update check
  instead of "cannot be compared automatically".
- Keep the first successful account record when CLI account discovery returns
  duplicates, so an earlier failed record no longer hides valid quotas.
- Hide the empty Codex "Extra usage: Credits 0.00" section that CLI 0.67.0
  reports for accounts without a monthly credit cap. Purchased credits still
  appear in the Credits row, and capped accounts keep their allowance meter.
- Stop offering an ineffective API key setup action in provider settings for
  ten more providers whose released CLI rejects API-key configuration
  (Alibaba Token Plan, Bedrock, Command Code, DeepSeek, Grok, Manus, Mimo,
  Perplexity, StepFun, and Windsurf); they retain Documentation and Dashboard
  links, while settings show “Use provider login/source”.

[Full diff](https://github.com/Lucenx9/codexbar-plasma/compare/v0.2.44...v0.2.45)

## 0.2.44 - 2026-10-02

### Changed

- Restore hidden usage bars directly from the provider's popup tab, even when
  every bar is hidden. Popup settings still list saved rows that are not in the
  current provider result.

### Fixed

- Remove replaced managed CLI releases after one hour instead of seven days,
  keeping only the current and previous copies, so near-daily upstream updates
  no longer accumulate hundreds of megabytes on disk.
- Bound Diagnostics resolved command label, error message, and output scroll
  view to 24 grid units, matching the form width of other settings fields.
- Validate upstream CLI update release URLs with safeReleaseUrl and suppress
  the notification action button when the release URL is missing or untrusted.
- Reveal full provider plan text in the popup header without artificial
  middle-elision truncation when space is available.
- Stop offering an ineffective API key setup action in provider settings for
  Mistral and Abacus AI, whose released CLI rejects API-key configuration; they
  retain Documentation and Dashboard links, while settings show “Use provider
  login/source”.
- Disabling AI Insights in settings retires pending connection tests and wallet
  operations. Changing the model clears the previous connection-test result.
- Stop offering popup row hide actions when the saved hidden-row list is full;
  restoring a row makes the action available again.
- Show the generic icon for providers without bundled artwork instead of a
  blank space, and reveal truncated provider names and IDs on hover in settings.
- Align provider cost history heading and daily average text along their text
  baseline.
- Reveal full provider account text in the popup header without artificial
  middle-elision truncation when space is available.
- Action-less notifications whose text mentions `--action=` no longer wait on
  the clickable-notification deadline; only notifications with a real action
  use the longer timeout.
- Automatic cost scans run about once an hour again; the hourly timer could
  land just short of the cooldown and skip an hour, so scans came every two.
- An ongoing provider incident is no longer announced again after its status
  page could not be reached for one refresh.
- Hidden extra quota windows stay hidden when quotas are restored from the
  cache after a restart; the cache now keeps their CLI window IDs.

[Full diff](https://github.com/Lucenx9/codexbar-plasma/compare/v0.2.43...v0.2.44)

## 0.2.43 - 2026-09-27

### Added

- Hide titled provider detail sections in the popup. Restore individual sections
  from the popup's collapsed **Hidden detail sections** list or all sections for
  a provider from Popup settings, without saving CLI titles in preferences.

- **Usage & Spend** offers **Month to date** and **All history** ranges beside
  7, 30, and 90 days, using the calendar periods of CLI 0.67.0 or later. An
  older CLI shows which release they need, and the day ranges keep working.

- Hide individual usage rows from a provider tab in the popup with the button
  that appears beside their percentage on hover or keyboard focus, and restore
  them from **Popup → Hidden usage rows**. The hidden button does not shift the
  percentage, which stays aligned with the end of its meter. The panel,
  Overview, and notifications keep every row.
- Cost history rows, model rows, and a selected day in the provider cost
  details state how many incomplete requests the CLI excluded from their
  amounts.
- Bundle the fallback name, icon, documentation link, dashboard link, and
  brand color for the `Aixy`, `Raycast`, and `xKiro` providers that official
  CodexBar 0.67.0 adds to the registry. Aixy and xKiro offer the widget's
  API-key setup; Raycast needs a macOS-only web source. Aixy rows are titled
  "Budget" and "Secondary budget", and xKiro's row "Daily free tokens".

### Changed

- Usage rows of providers the widget has no translated title for use the
  CLI's own lane title, such as `Memory`, instead of a generic `Session`,
  `Weekly`, or `Opus`.

- Cost lines in Usage & Spend and provider cost sections separate the amount
  and token count with `·`.

- The Sessions tab rescans every 30 seconds while it is visible, or at the
  refresh interval when that is shorter, so a session no longer stays marked
  active minutes after it went idle, and ended sessions leave the list sooner.
- Session cards mark the active state with the theme's positive color instead
  of the provider color, and dim idle sessions. They keep one copy action,
  beside the title, and drop the copy action for the details line.
- Session details use `·` as the separator and show the host only when
  sessions come from more than one host.
- Provider popup polish: reset credits join the Credits group as a labeled row
  instead of a separate section, unselected provider tabs dim their icon while
  keeping the provider hue, the connection-error state centers a muted status
  glyph below its banner, account buttons show a tooltip only when their label
  is cut short, and the accounts header no longer shifts while loading.
- The shared usage card aligns the token and cost captions on one line, uses
  the same muted caption style for its Providers and Top models headings, and
  drops the outline from each row so the rows no longer read as nested cards.

### Fixed

- Reveal cut-short provider header titles, accounts, and plans in a tooltip on
  hover, matching tab and account delegate behavior.
- Expand the panel status dot hover target so hovering over the status
  indicator reliably shows its incident tooltip.
- Global popup tabs reveal their title in a tooltip when their text label is
  truncated on narrow layouts, matching provider tab behavior.
- Hardened panel settings preview against invalid credit balances, clamped
  preview container geometry against negative values, and ensured empty
  provider icon fallbacks resolve to `"view-statistics"` rather than invalid
  asset paths.
- Name the Plasma widget's author in its metadata and license notice while
  retaining CodexBar's upstream copyright notice for reused icons. The bundled
  Poe icon now has its separate CC BY 4.0 attribution in the package.
- **Diagnostics → Versions** no longer keeps showing the **System CLI (PATH)**
  row after the command path changes, before the selected command is checked
  again. The CLI version shows **Checking...** during its first check.
- Applying settings no longer undoes usage rows or detail sections hidden or
  restored in the popup while the settings window was open. Plasma writes every
  value of the current page, and the General and Popup pages now follow the
  popup's changes while keeping their own pending restores.
- Keep quota warning and reset state when a refresh temporarily omits a usage
  window, avoiding duplicate warnings and missed reset notices when it returns.
- Preserve an unapplied history-window choice in General when the popup changes
  its calendar period; days and calendar mode now stay pending together.
- Keep the last provider list and show the command failure when the CLI returns
  JSON with a nonzero exit status.
- A provider's cost history rows, **Peak** line, latest-day summary, and
  **Details for** title use the system locale's short date, like its chart,
  instead of the CLI's `YYYY-MM-DD` keys.
- With CLI 0.67.0, cost ranges keep their translated title, such as
  "Ultimi 30 giorni", instead of the CLI's English "Last 30 days".
- Align provider detail row key labels with the primary value's top line when a
  secondary value (subtitle) is present, so the key label no longer floats between
  the primary and secondary lines.
- The provider **Cost history** peak line names the day its seven rows
  highlight, instead of an older day of the range that the rows do not show.
- **Test connection** in the AI Insights settings updates the API key status,
  so a key that the first wallet lookup missed, for example while the wallet
  was locked, shows as stored and can be replaced or removed.
- Exclude `o1-preview` and `o1-mini` snapshots from OpenAI model discovery:
  they lack `json_schema` structured outputs, so selecting them always failed.
- Give the Popup settings category its own sidebar icon instead of reusing the
  Providers icon, so the two pages are distinguishable at a glance.
- Bound the implicit width of the CLI release, managed CLI, and version status
  text in General and Diagnostics to the same 24-grid-unit measure as the other
  settings hints, so long status lines cannot force the form into narrow mode
  or push content past the viewport.
- The activity heatmap's weekday rows start on the locale's first day of the
  week and no longer rotate as days pass; empty cells close the newest week.
- Chart axis, readout, and heatmap dates use the locale's short date format
  instead of the CLI's `YYYY-MM-DD` keys.
- OMP sessions are labelled `OMP` instead of the generic Pi provider name.
- Restore the **Docs** menu entry for the `ClinePass` and `LongCat` providers
  in the popup and Providers settings. Both guides exist in the official docs
  tree, but the fallback table had no rows for them.

### Security

- Keep credential-redaction lookahead when filtering loader diagnostics, so a
  key crossing the inspection boundary cannot leave an unredacted prefix.
  Credential-like paths still allow nonfatal loader warnings to be filtered.

[Full diff](https://github.com/Lucenx9/codexbar-plasma/compare/v0.2.42...v0.2.43)

## 0.2.42 - 2026-09-25

### Added

- Bundle the fallback name, icon, documentation link, and dashboard link for
  the `Atlas Cloud`, `DevPass`, `Vercel AI Gateway`, and `llmman` providers
  that official CodexBar 0.66.0 adds to the registry, plus brand colors for
  all but Vercel AI Gateway, whose white mark would vanish on a light theme.
  All four offer the widget's API-key setup. DevPass rows are titled
  "Plan credits" and "Premium weekly", and llmman's daemon memory row is
  titled "Memory" instead of "Session".

### Fixed

- Center content vertically in popup tab buttons.

- Codex no longer treats a reset-credits record with a missing, zero, or
  invalid count as extra popup data, so an error-only Codex card is still
  recognized and no empty extra section is reserved.
- Harden the TODO gate helper: it refuses Decisions redirects instead of
  following them with the API key, rejects oversized responses, and bounds
  its git probes with a timeout.
- Report staged checksum and VERSION files that are not decodable text as
  unverified instead of a generic error, matching other refused downloads.
- Keep the stored AI Insights model when opening settings. Opening and saving
  the page no longer clears the model, so AI Insights stops asking for
  reconfiguration when nothing was changed. The stored model is also offered
  as the initial picker entry, so the menu is not empty on open before a
  connection test lists the service.
- Report OpenRouter failures that arrive inside a successful reply, such as a
  rate limit or exhausted credits, with their real reason instead of an
  unexpected-format error, so a rate limit also pauses further requests for
  the response's `Retry-After`.
- Leave OpenAI models that AI Insights cannot use out of the model list: the
  Responses-only `-pro` and deep-research models; GPT-4, GPT-4 Turbo, and
  GPT-3.5; `chatgpt-4o-latest`; and GPT-4o snapshots before `2024-08-06`,
  which lack structured outputs. **Test connection** no longer reports them
  as usable.

[Full diff](https://github.com/Lucenx9/codexbar-plasma/compare/v0.2.41...v0.2.42)

## 0.2.41 - 2026-09-24

### Added

- Move between popup tabs with Home and End, and wrap the Left and Right arrows
  around from the last tab to the first and back, following the common tab
  keyboard pattern.
- Describe popup quotas to screen readers. Overview rows now announce their
  quota and reset beside the detail line, and provider tabs announce the quota
  their underline draws, stale usage, and a refresh error that was previously
  shown only by dimming the tab.
- Show the full provider name when hovering a labelled popup tab whose name is
  cut short, and the full title and detail line when hovering an Overview row
  whose text is cut short.
- Add optional AI Insights (beta), off by default: a short Overview card that explains
  quota risk, forecast exhaustion, and week-over-week spending or token changes
  using a local Ollama model, OpenRouter, or OpenAI. It writes in the widget's
  interface language, sends only aggregated statistics, keeps API keys in the
  system wallet, and generates only on request unless an interval is chosen.
- Draw a progress meter under provider detail rows that report a used/total
  pair, such as Bifrost budgets. Rows without one keep their text unchanged.
- Add a square CodexBar icon for the KDE Store listing, with a 512-pixel PNG
  and an editable SVG source.
- Install or update the latest widget release from one terminal command without
  cloning or building the repository. Setup verifies the release package,
  offers a private official CLI when needed, and asks before restarting Plasma.
  Non-interactive setup is supported; private CLI selection remains in settings.

- Share the selected Usage & Spend history as a local PNG or plain-text summary,
  with a separate preview, native image clipboard and save picker, bounded
  provider/model rankings, separate currencies, partial-data notices, and a
  small repository attribution. Exports exclude account and project details.

- Show **Quota weeks** in a provider's expanded cost details: the local cost
  and tokens of the current weekly quota window and up to three earlier ones,
  with exact boundaries; a current week with no full day yet is omitted until it
  has one. Totals that count a whole day around a mid-day reset
  are marked as estimated, unknown days are never counted as zero, and weeks
  older than the scanned history are omitted. This mirrors the macOS 0.62.0
  recent-windows list and needs no new CLI contract.
- Bundle the fallback name, icon, brand color, and documentation link for the
  `Bifrost`, `Charm Hyper`, and `GitKraken AI` providers that official CodexBar
  0.65.0 adds to the registry, plus dashboard links for Charm Hyper and
  GitKraken AI and the `gk` alias. GitKraken AI also offers the widget's
  API-key setup. Charm Hyper's default source and Bifrost's gateway URL
  have no supported Linux setup path yet.
- Bundle the fallback name, icon, documentation link, and dashboard link for
  the `Helmcode`, `v0`, and `TypeSafe` providers that official CodexBar 0.64.0
  adds to the registry. Brand colors and status links are omitted because
  upstream defines none; the widget uses the theme highlight and hides missing
  links by design. `v0` also offers the widget's API-key setup, which the
  0.64.1 CLI accepts for it; Helmcode and TypeSafe are cookie-only and have no
  supported Linux setup path yet.
- Bundle the fallback name, icon, and documentation link for the `Pi`
  provider that official CodexBar 0.63.0 adds to the registry. Brand color and
  dashboard, login, and status links are omitted pending verifiable upstream
  sources; the widget uses the theme highlight and hides missing links by
  design.

### Changed

- Panel quota capsules no longer borrow a warning look. When a provider's brand
  hue sits within 20 degrees of the theme's warning or critical color, such as
  Z.ai's red or Claude's orange in Breeze, its capsules use a muted version of
  the brand color while the icon keeps the brand color. The muted color keeps
  the capsule's contrast and replaces the brand only when the result stays
  farther from the warning colors than the brand was. Any quota above zero
  now fills at least a round dot, as popup meters already did, so 4% remaining
  no longer looks like an empty capsule.
- Refine the popup's visual hierarchy. Content sits on the native Plasma dialog
  background without a nested inner frame or a separator under the tab strip.
  A selected tab now has a clearly visible surface, and a provider tab's
  underline is only its quota meter, so a partly filled bar no longer reads as
  a selection. Overview, session, and spend rows share borderless surfaces and
  identity tiles. The provider header separates account and plan.
- Keep a provider's quotas ahead of its cost history in the detail view. The
  cost section drops the day count the axis and summary already state, uses a
  flat metric selector and details toggle, and sets its estimate note in the
  same small type as the other cost footnotes. A current incident appears once,
  as the severity banner below the header, instead of also as a header badge.
- The Usage & Spend activity heatmap names each weekday row in the system
  locale and widens its cells up to a 2:1 tile, so long ranges use the width
  without stretching short ranges into bars. Rows stay unlabelled when the
  history is not calendar aligned.
- Bring the six settings pages to the popup's visual language. Explanatory
  text uses one quieter small style and sits under the text of the check box
  it explains; the CLI release notification option is indented under its
  parent like the widget update options. Panel and Providers use the popup's
  flat details toggle, and opening Panel's quota, order and visibility options
  no longer shifts the form sideways. The selected provider appears on one
  borderless surface with its identity tile, and long setting names wrap.
  Popup groups provider order and Overview providers under **Providers**,
  Diagnostics places redacted diagnostics in the same form under **Provider
  diagnostics**, and Notifications explains an unavailable incident option
  directly below it. Settings, defaults and saved values are unchanged.
- The popup smoke runner captures every settings page, including Providers
  with a long synthetic roster, narrow pages with larger text, and error
  states. `--theme light|dark` applies a Breeze color scheme and `--language`
  runs any scenario in a shipped translation.
- Keep the `Crof` fallback metadata after official CodexBar 0.64.1 retired the
  provider, so an older installed CLI that still reports it keeps showing a
  named provider instead of the unknown-provider fallback.
- `make check` runs its checks concurrently and exposes each one as its own
  target, such as `make check-shellcheck`, so contributors can iterate on a
  single check instead of the whole suite. `make check JOBS=2` bounds the
  concurrency on a constrained machine.
- The check suite also lints GitHub workflows with `actionlint` and the Python
  scripts and tests with `pyflakes`. Both are optional locally and report
  themselves as skipped when absent; CI installs them.

### Fixed

- Label a full-form IPv6 loopback Ollama endpoint such as
  `http://[0:0:0:0:0:0:0:1]:11434` as on this computer. The settings page only
  recognized `[::1]`, so equivalent spellings of the loopback address showed
  the remote-address warning even though the helper accepts them as local.
- Saving an aggregate usage snapshot as a PNG now reliably writes the chosen
  file instead of failing after the file picker closes.
- Keep a provider's healthy cost data when its cost record carries a falsy
  `error` flag such as `false`, `0`, or an empty message. Only a real error
  now marks the provider failed and drops its totals from the snapshot.
- Fall back to the provider title or roster display name when a provider record
  supplies a whitespace-only display name, instead of accepting an empty string
  and overriding configured provider names.
- Report a fresh setup as current when another setup run installed the
  release first. The post-lock recheck compared against the synthetic
  `0.0.0` version instead of the installed widget, so the second run
  reinstalled redundantly.
- Show the date of a reset a week or more away when reset times are shown as
  clock time. A weekly limit that just reset no longer reads as resetting later
  today, and a monthly limit no longer reads as this week's weekday.
- Report a clear setup error when neither `HOME` nor an absolute
  `XDG_DATA_HOME` locates the user data directory, instead of stopping on an
  `unbound variable` shell error.
- Keep the AI Insights settings privacy note local for loopback Ollama
  addresses with a path, such as `http://localhost:11434/v1`, instead of
  warning that statistics are sent to that address.
- Show a provider's **Today** cost as unavailable when the cost snapshot was
  scanned on an earlier day, such as before midnight or before a failed refresh,
  instead of presenting that day's spend as today's.
- Count down the popup's "Runs out in" pace forecast like the panel run-out
  text. It kept the duration received with the last usage refresh, so with no
  periodic refresh or a long interval it still promised hours of quota after
  the forecast time had passed, while the reset time beside it counted down.
- Escape markup in notification bodies. Plasma renders a notification body as
  rich text, so a provider status message or quota label containing HTML could
  show as a clickable link to any address, or as bold text or an image, and a
  literal `<` or `&` could disappear. Notification text is now shown as typed.
- Make the quick-install command's prompts reach the terminal. The documented
  one-liner piped the installer into Bash, so it never offered the private CLI
  or a Plasma restart. The updated command runs the downloaded installer with
  `bash -c`; unattended runs stay non-interactive.
- Serialize widget upgrades so two widget instances, setup, or `make update`
  can no longer run overlapping `kpackagetool6` upgrades, which could delete the
  installed widget. An instance that finds the release already installed by
  another one reports the widget as current instead of reinstalling it.
- Report a managed CLI download that timed out, lost its connection, or ended
  early as an unreachable release server instead of a generic or verification
  failure. A CLI release check interrupted mid-response keeps showing the
  installed version.
- Align top-right header action buttons to the top across Overview, Usage & Spend,
  and Sessions views, matching ProviderHeader alignment and avoiding vertical
  button jumps when switching popup tabs or when header subtitles expand.
- Align provider header identity icon tile to the top of the row, matching the
  refresh button and title heading alignment when account, plan, or update
  metadata expands the middle column.
- Keep a fully measured share export free of an incomplete-data warning when
  its model ranking has more rows than the six shown, while still flagging
  missing model costs and source scans that reached their safety bound.
- Mask unknown provider identifiers in shared images and statistics when
  personal information is hidden, and mark quota-week amounts as partial while
  the CLI is still establishing local history coverage.
- Keep absolute paths embedded in model labels out of shared images and text.
- Mark quota-week cost and token totals as partial when a measured day excludes
  incomplete requests, and show both boundaries of the current week.
- Mark Quota weeks totals as partial when the cost history is older than the
  current day and has not scanned the trailing dates of a quota week.
- Mark a quota week as partial when its last day comes from a cost scan taken
  before midnight. After a midnight reset, the week that just closed no longer
  shows an exact total that is missing the end of its last day.
- Bound **Diagnostics** commands shell-side with GNU `timeout --foreground
  --kill-after`, so a hung `codexbar diagnose` or provider list is killed
  instead of surviving as an orphan after the page times out or the dialog
  closes. The shell bound (50s plus a 5s kill grace) stays inside the
  existing 60s page timeout, and systems without GNU `timeout` run the raw
  command unchanged. A command reaped by the bound reports the same timeout
  message as the page timeout instead of an exit-code line or the shell's
  own signal notice.
- Omit the AI Insights spend or token comparison when its weekly totals
  overflow, instead of sending `null` amounts in the request snapshot. Finite
  daily values can still sum past the largest double, which serialized as
  `null` and broke the documented finite-amount contract.
- Report an AI Insights **Test connection** stopped by its time bound as a
  timeout instead of an unexpected-format error. A listing killed by the
  shell bound arrives with an empty reply and exit code 124 or 137, which the
  model-list path now reads like the insight-generation path does.
- Redact `password`, `secret`, `private_key`, and `client_secret` values in
  CLI messages and diagnostics. Previously only authorization, bearer,
  cookie, API-key, and token shapes were masked, so a CLI error such as
  `login failed: password=hunter2` reached the UI verbatim.
- Re-enable the AI Insights settings **Clear** button when a new insight is
  saved after a clear while the page stays open. The button stayed disabled
  until the settings dialog was reopened.
- Clear the AI Insights model list when the Ollama address is edited. A
  finished **Test connection** left the previous server's models selectable,
  so the untested address could present a model it never listed as working.
- Hide a quota reset label when its numeric reset date is unusable instead of
  printing the raw value. An out-of-range or infinite `resetsAt` reached the
  quota row as digits such as `8640000000000001` or `Infinity`; it now keeps
  the empty reset like other invalid reset metadata.

[Full diff](https://github.com/Lucenx9/codexbar-plasma/compare/v0.2.40...v0.2.41)

## 0.2.40 - 2026-09-20

### Added

- Bundle names, icons, brand colors, and dashboard, status, and documentation
  links for the five providers official CodexBar 0.61.0 added to the registry:
  Nous Portal, Muse Code, CodeRabbit, Replicate, and Hugging Face. They
  previously fell back to the CLI name, a generic icon, and the theme
  highlight color.
- Install an optional widget-managed CodexBar CLI, update it manually or with
  opt-in daily automatic updates, and restore the previous version. Official
  Linux downloads are checksum-verified and activated atomically. External and
  package-manager installations remain independent; Diagnostics identifies the
  managed copy. A failed attempt names its reason, so a refused download reads
  differently from an unreachable release server or an unsupported system.
- Confirm before installing a managed copy while a working external CLI is
  selected, so the resulting second copy is explicit. Diagnostics also reports
  the PATH-resolved system CLI version next to the selected command.
- Check official CodexBar CLI releases manually or with optional daily checks
  and notifications. Package-managed installations keep their original updater;
  Diagnostics reports installed versions and recognized package ownership offline.
- Publish a Ko-fi donation link through the repository **Sponsor** button and a
  README **Support** section.
- Tell an unreachable CodexBar CLI apart from a provider that is not set up.
  When the shell reports the configured command as not found or not executable,
  the empty popup now says so, names the configured value, and points at
  **Diagnostics** for an absolute path, instead of offering a retry that cannot
  start or claiming that no provider is enabled.
- Report the widget version in **Diagnostics**, plus the CLI version and the
  absolute command the shell resolved after **Check versions**. The configured
  value can be a bare name, so the resolved path is what identifies which
  executable Plasma actually runs.

- Open the update's GitHub release page when clicking the widget-update
  notification. The page address is derived from the release tag announced by
  the updater and stays non-clickable when the installed `notify-send` is too
  old to support notification actions.
- Mark cost totals as partial when the CLI excluded requests that lacked final
  usage, naming how many were left out of the displayed cost and tokens. The
  notice appears for a provider and for the aggregate **Usage & Spend** total,
  and closing it keeps the same warning closed even when the count changes.
- Draw a faint peak reference line across bar charts at the highest plotted
  value, grounding the vertical scale of the columns before any point is
  inspected.

### Changed

- Restyle the **Usage & Spend** provider breakdown rows as subtle cards with a
  bordered, tinted provider identity tile matching the overview and provider
  header tiles.

### Fixed

- Align provider header account label typography with secondary plan and timestamp
  metadata by using small font size.
- Keep **Automatically update the managed CLI daily** switchable while it is on.
  Selecting a command outside the managed copy previously disabled the checkbox
  with the setting still enabled, leaving no way to turn it off and letting the
  widget keep starting an update helper that could never act.
- Standardize helper text font sizing across **General**, **Notifications**,
  and **Diagnostics** settings pages to use `Kirigami.Theme.smallFont`, matching
  the secondary label typography used in **Panel** settings.
- Normalize carriage returns and Windows line endings when reading the resolved
  executable path from the environment probe, so a CLI reporting CRLF output does
  not fail path validation in **Diagnostics**.
- Mark the CLI version and resolved path as not found immediately when running
  **Check versions** with an empty command path in **Diagnostics**.
- Open descriptor action URLs only when the returned HTTPS address fits in
  2048 characters, matching the existing descriptor text bounds. Longer
  addresses now report an unsupported URL instead of opening externally.

[Full diff](https://github.com/Lucenx9/codexbar-plasma/compare/v0.2.39...v0.2.40)

## 0.2.39 - 2026-09-17

### Fixed

- Keep the **Average/day** line visible when every day in the cost history
  window was measured as zero, matching the zeros the history rows below it
  already print. A window with no measured day still shows no average.
- Align popup usage dashboard section heading typographic hierarchy with other
  popup card section titles by using a level-4 primary heading.
- Keep oversized popup tabs aligned at their start when focus or selection is
  reported again, instead of alternating between the tab's start and end.
- Preserve measured zero costs and token counts in recent history rows instead
  of omitting them when the other amount is positive.
- Select the genuinely highest-usage provider automatically even when usage
  differs by a fraction of a percentage point; service incidents only break ties.
- Choose empty-usage messages from validated account identities: malformed
  identity fields no longer imply available account limits, and supported legacy
  identity fields receive the same message as nested identities.
- Show a real countdown for providers whose CLI reports a numeric reset date:
  the stored reset now keeps a parsable date, so the popup no longer prints the
  raw timestamp digits and the panel "resets within" rule matches again.
- Open the displayed provider's detail tab when clicking or keyboard-activating
  its standalone panel icon, instead of reopening a previously selected tab.
  The widget icon still toggles the popup when no provider is selected.
- Keep the panel visibility rule editor's condition combo and threshold spinner
  in sync with external settings changes, such as the restore-defaults action,
  after an interactive pick or typed value in the widget settings.
- Show hover tooltips on the clear-override and reload buttons in provider
  account selection.
- Keep the panel quota-lane combo in sync with external settings changes, such
  as the restore-defaults action, after a manual pick in the widget settings.
- Match stored panel provider selections canonically when toggling, so raw CLI
  spellings and mixed-case IDs resolve to the same provider instead of leaving
  a stale entry that cannot be removed.

[Full diff](https://github.com/Lucenx9/codexbar-plasma/compare/v0.2.38...v0.2.39)

## 0.2.38 - 2026-09-13

### Added

- Offer **Configure providers** when the popup has no provider data, and
  **Retry** and **Settings** beside usage errors. The messages point to
  Providers or Diagnostics in widget settings. Retry keeps last-known quotas
  visible and cannot repeat while a usage refresh is running.
- Refresh stale **Usage & Spend** history when revisiting the tab and when a
  visible spend view stays open across midnight. The existing hourly cost
  lifecycle still guards in-flight scans and failed-attempt cooldowns, cached
  charts stay visible during refresh, and switching the cost/token metric or
  inspecting a day still starts no scan.
- Contribution guidelines, a security policy with private vulnerability
  reporting, and issue forms for bug reports and feature requests.

### Fixed

- Eliminate duplicate section separators in the popup detail view when plain
  credit balances are absent but other additional sections are displayed.
- Ignore malformed configuration checksum replies so they cannot clear cached
  quotas or trigger unnecessary usage refreshes.
- Reserve initial readout row height in interactive charts so that hovering
  a point for the first time does not cause a vertical layout shift.
- Guard session refresh activity calculations against missing, null, or
  non-string command sources, avoiding uncaught exceptions during refresh
  scheduling.
- Keep partial cost refreshes working when a provider error message is malformed,
  retaining its previous costs while healthy providers update.
- Respect the automatic refresh interval after a failed Sessions scan when
  reopening the popup or revisiting the tab, while allowing immediate manual
  retries and scans after changing the CLI command.
- Preserve valid Codex quotas and named accounts when optional login-method
  metadata is malformed, and use a valid fallback for the plan label.
- Keep disabled Overview providers from occupying the three selection slots,
  while preserving their saved selection when other providers are chosen.
- Provider setup no longer reports a successful save when a CLI error has no
  readable message. Structured error messages cannot interrupt result handling;
  the widget shows a generic failure instead.
- Keep unavailable days in their calendar positions in the Usage & Spend
  activity heatmap, so missing cost or token values do not shift weekday rows
  or shorten the displayed range.
- Show cost refresh errors beside retained provider costs, including when the
  details are collapsed, so older values do not hide a failed update.
- Coalesce cost-setting changes applied together into one scan using the final
  settings, avoiding duplicate scans that immediately replace each other.
- Keep panel run-out countdowns tied to each forecast's receipt time, so
  selecting a cached account cannot restart an old or expired prediction.
- Preserve the original measurement age when selecting a cached account whose
  usage timestamp is missing, invalid, or future-dated, so old quotas cannot
  become fresh again or extend their 24-hour retention limit.
- Keep last-known quotas when a provider error has an empty or malformed message,
  showing a generic error while healthy providers and current status still update.
- Preserve healthy usage records after a malformed sibling in provider-scoped
  CLI replies, including measured-zero quotas, while keeping all-invalid
  replies as provider errors.
- Keep settings checkboxes stable in right-to-left layouts under KDE/Breeze
  styles, avoiding repeated width binding loops while the pages settle.
- Keep the provider filter tabs usable with KDE styles whose tab buttons expose
  no content item, avoiding repeated QML errors when opening Providers settings.
- Use the pinned KDE CI image’s authenticated package indexes so an outage of
  the archive’s current metadata does not block checks and package builds.
- Preserve ampersands and angle brackets in provider selection and settings
  checkbox labels when KDE styles process keyboard mnemonics.
- Preserve quota, pace, and reset notification baselines when a successful CLI
  reply contains obsolete quotas alongside current service status, avoiding
  repeated warnings and missed reset notices when fresh usage returns.
- Clear completed Sessions snapshots and update metadata when the configured CLI
  command changes, so a failed or timed-out scan cannot display sessions from
  the previous executable.
- Hide pace and run-out forecasts when an otherwise successful quota snapshot
  is older than the 24-hour retention limit, while preserving its last-known
  measurement and current service status.
- Keep failed usage replies from borrowing another account's quota when distinct
  account keys share a display label or the account is identified only by its
  organization. Failures without identity still retain the last known quota,
  and the startup cache still restores its own for a provider whose explicit
  account selection its context already verified.
- Keep the healthy accounts listed in the account picker when another account
  record in the same `codexbar` reply cannot be read.
- Preserve newer retained usage and its last-known timestamp when startup cache
  restoration is delayed past a failed refresh.
- A tiny negative credit balance that rounds to zero now reads as `0` instead
  of the negative-zero string `-0`.
- Preserve valid provider usage when the CLI supplies a malformed optional
  status URL, falling back to the provider's bundled status page instead of
  discarding its usage snapshot.
- Keep the last known provider incident ID across active status replies that omit
  it, including notification priming, so a replacement incident at the same
  severity is still announced without repeating the original incident.
- Preserve valid provider quotas when the CLI supplies malformed optional
  reset metadata, ignoring the unusable reset value instead of discarding
  the provider snapshot.
- Preserve valid provider quotas when the CLI supplies a malformed optional
  provider display name, ignoring the unusable name instead of discarding
  the provider snapshot.
- Align reset countdown / timestamp text with pace metadata along the text
  baseline in provider usage rows.
- Aggregate per-model cost and token totals by the raw model identity instead
  of the bounded display label, so distinct models that share a truncated or
  whitespace-collapsed label no longer merge into one row.

[Full diff](https://github.com/Lucenx9/codexbar-plasma/compare/v0.2.37...v0.2.38)

## 0.2.37 - 2026-09-10

### Added

- Choose which providers appear in the panel through **Panel → Panel
  providers**. The selection lists the enabled providers, follows the saved
  provider order, and is limited to the four meters the panel can draw; the
  panel text, meters, and tooltip follow it, while the popup keeps showing every
  enabled provider. Leave the selection automatic to show all enabled
  providers, as before. Clearing every checkbox keeps the widget icon without
  provider text or meters. Disabled providers keep their saved selection without
  blocking new choices; only the first four enabled selections appear.
  Automatic checkboxes recognize provider aliases and mixed-case IDs.
  The preview uses enabled provider names after the selection list loads, with
  synthetic measurements for every provider.

### Changed

- Refresh quotas when the popup opens by default, so a widget that was idle,
  suspended, or running without periodic refresh no longer presents an old
  measurement as current. Only quotas older than the refresh interval are
  fetched, and failed attempts keep their cooldown, so reopening the popup does
  not repeat the command. Existing widgets keep their stored choice; new widgets
  and **General → Restore all defaults** get the new default, and the setting can
  be turned off again in **General**.

### Fixed

- Keep every enabled **Panel → Additional information** item readable when
  several providers fill the panel. The panel used to squeeze the provider
  name, usage text, and credit balance into whatever the meter row left over
  and cut the result short, so "Claude 82% used 125cr" arrived as
  "Claude 82% u..." and a complete value became a fragment reading as a
  different one. The panel now surrenders whole items instead, dropping the
  provider name first because the icon beside it already identifies the
  provider, then the credit balance, and keeping the usage text. The full text
  stays in accessible names, and only a single remaining item is ever elided.
  For a provider the widget has no icon for, the panel draws a generic icon that
  names no provider, so there the name outlives the credit balance instead. The
  panel also offers the text every pixel the row actually leaves, instead of a
  flat allowance that hid content while space was free.
- Report the credit balance in the panel tooltip while panel credits are
  enabled, so a crowded panel that had no room to draw it does not leave a
  pointer user without it. No meter carries the balance, and the tooltip
  previously reported only quotas and incidents.
- Keep Popup and Notifications settings text and controls in place while the
  page opens. The themed scrollbar gutter stays reserved instead of appearing
  and then disappearing as the content settles, and the Popup overview section
  carries the same width bound as its provider-order sibling while the provider
  list arrives.
- Keep the stored value in the editable settings fields for the custom refresh
  interval, the update check interval, and both quota thresholds when the typed
  text holds no number, instead of replacing a configured value with an
  unrelated default. Clearing the custom interval field, or committing its
  "No periodic refresh" text, no longer turns a disabled refresh into five
  minutes.
- Keep accounts that differ only by internal spacing separately selectable and
  pass the unmodified name to `--account`, instead of collapsing one label onto
  the other and requesting the wrong account.
- Never show the previous executable's cost data beside the new quotas after
  the command source changes, even when the cost refresh fails.
- Survive malformed provider status fields and keep the healthy providers of
  the same refresh, settling loading instead of leaving it active.
- Revalidate carried account keys before use, so a blank or overlong stored
  key falls back to the snapshot identity instead of reaching deduplication,
  selection, or the `--account` argument.
- Skip structured account identity fields when choosing the `--account`
  identity, so a malformed value cannot mask a valid fallback from another
  identity field.
- Screen the provider id inside the per-provider guard during usage parsing,
  so a failing identity read drops only its own provider instead of aborting
  the whole refresh.
- Retain failed providers after a partial cost reply only from the same
  command source, so a source change cannot re-tag the previous executable's
  costs with the new source.
- Show the panel incident badge on the affected provider's own meter icon, so
  reordering providers moves the outage marker with that provider instead of
  leaving a dot beside whichever provider comes first. The badge stays visible
  while a refresh runs. The standalone status dot remains only as a fallback
  for incidents no meter can badge (meters hidden, or the incident provider
  has no meters), and the vertical identity icon carries a badge only for its
  own provider's incident; an incident on another provider keeps the
  standalone fallback when meters are hidden.
- Place the subscription label directly beside the account email in the
  provider header, instead of letting it drift toward the middle of the popup,
  and let the account elide first on narrow popups.
- Stop presenting an "all systems operational" service status as the overview
  account line. Providers whose CLI payload carries no account identity (such
  as Claude on verified CLI 0.56.2) now show no substitute identity; an active
  incident still appears, and the detail line no longer repeats the provider's
  own name or source.
- Recover provider actions when a secret prompt stops responding: the dialog
  closes after a long escape-hatch deadline and the stuck pending state clears,
  instead of leaving the provider disabled until the settings page reopens.
  Late submissions retain the full bounded save window.
- Complete provider fallback slots when a malformed reply fails late, and
  report account normalization failures as errors for the affected provider.
- Keep provider configuration polling connected when another widget instance
  has already cached a response for the same command.
- Keep the provider cost metric picker in sync with the shared cost and token
  history selection after picking an entry.
- Keep the Panel settings preview visible while scrolling through content,
  quota, order, and visibility options.
- Avoid repeating the selected provider's icon with custom panel element
  orders when it is the only visible provider meter.
- Ignore malformed cost breakdown/model rows and keep chart dimensions finite.
- Clear chart selection and hover state when point data disappears, allowing
  keyboard navigation to recover when data returns.
- Normalize provider fallback requests before deduplication and preserve scalar
  zero/false CLI text values.
- Keep theme calculations finite when inputs are unavailable.
- Avoid tab overflow controls during initialization.
- Anchor tab tooltips to their hover areas and improve accessibility labels for
  heatmap cells and decorative controls.
- Animate the panel provider meter hover/press highlight and the Usage & Spend
  heatmap cell hover outline, matching the smooth transitions already used for
  every other interactive surface in the popup. The heatmap outline is a
  separate overlay, so the cell's painted fill never shifts on hover.
- Confirm hover on session cards, which reveal copy actions on hover but
  previously left the card surface unchanged.
- Fade the chart readout in and out with the hovered point instead of blinking
  the label and value on every pointer entry and exit.
- Fade the tab selection indicator with the tab background it sits under,
  instead of blinking the accent bar on every tab change.
- Hold tooltips back for the standard Plasma hover delay instead of flashing
  them the instant the pointer crosses a tab, a panel status dot, or a copy
  button. The heatmap cell readout and the copied confirmation stay immediate.
- Grow the panel capsule fill into a new reading, like every meter in the popup
  already does. The settings preview keeps rendering a static frame.
- Truncate popup section headings and labels that fill the available width, so
  a long translation or a provider-supplied cost title can no longer push the
  row wider than the popup.
- Narrow the panel tooltip to the hovered provider meter, so hovering one
  panel icon reports only that provider's quotas instead of the whole roster.
  The full list remains when hovering elsewhere.
- Lay the Usage & Spend activity heatmap out as a complete block instead of a
  small patch of squares stranded beside an empty half of the tab. Its cells
  now stretch into the width a short range leaves unused, the grid is padded so
  a partial final week no longer cuts a week-wide notch out of it, and ranges
  that fill a single week column hide the heatmap, which repeated the chart
  above it one day per row.
- Reject oversized diagnostics responses with a clear error instead of
  buffering them for display, matching the other CLI surfaces.
- Allow mouse selection in the diagnostics output and bound the diagnostic
  provider field, matching the provider settings inputs.
- Recognize provider aliases and mixed-case IDs in the Overview provider
  checkboxes, matching the runtime selection and the panel provider selection,
  so a stored choice stays checked when the roster spells it differently.

[Full diff](https://github.com/Lucenx9/codexbar-plasma/compare/v0.2.36...v0.2.37)

## 0.2.36 - 2026-09-09

### Added

- Last-known quota recovery after failed refreshes and Plasma restarts, with
  explicit freshness labels, a 24-hour retention limit, and a redacted persistent
  cache.
- A versioned changelog, included in the widget package and used as the source
  for future GitHub release notes.

### Changed

- Panel settings start with appearance and meters. Additional information holds
  provider name, usage text and format, credits, and the monochrome preset.
  Quota, order, conditions, and automatic selection have their own expandable
  section. Closed summaries reflect enabled information and custom choices.
  Standard and Minimal are side by side.
- Default panel order groups optional text with the selected provider's capsules,
  using one logo. Hidden or unavailable meters retain a separate text identity;
  custom element orders keep their independent positions.
- Panel meters place a small provider icon beside primary and secondary quota
  capsules, with matching geometry in colored Standard and monochrome Minimal.
  Meters now work in vertical panels. Explicit quota choices still show one
  capsule; visibility conditions accept either displayed quota. Tooltip and
  accessibility descriptions report both quotas and resets.
- Linux parity work is maintained in TODO.md, with agent review of each stable
  upstream release and updates in the PR that implements a feature.
- Reorganized installation and troubleshooting instructions, with dedicated
  guides for settings, cost history, and development.
- Contributor delivery uses pull requests with required check and smoke jobs.
  Agents follow CI through completion after pushes and authorized merges.
- Pull request titles follow Conventional Commits and are checked automatically.
- CI cancels superseded PR runs and omits graphical smoke tests for changes
  limited to editorial Markdown. Checks and packaging still run; releases keep
  full graphical coverage.

### Fixed

- Provider details and project costs no longer trigger recursive Qt layout
  warnings when opened or resized. Long values stay within the popup.
- Panel settings keep text and controls in place while the page opens, including
  when the scrollbar disappears or collapsed sections finish sizing.
- Restored cached provider quotas are retained across partial early refreshes
  during startup, preventing premature eviction of unrefreshed providers.
- Primary incident selection, tooltips, and status banners ignore providers with
  unknown or inactive status, preventing stale outages from masking active incidents.
- Successful responses without measured quotas keep valid credits and details
  even when their supplemental timestamp is older than the quota-cache limit.
  They no longer show a last-known banner or turn into cache-expired errors.
- Last-known quota handling: unknown service status no longer keeps showing
  the previous outage, extra-lane quotas survive restarts, expired quotas
  keep no measurement instead of undefined state, the restore banner only
  shows when data is actually stale, per-provider resets keep healthy
  providers' disk cache, empty usage results keep CLI error detail, stale
  supplement sections are hidden until revalidated, measurements older than
  24 hours no longer stamp as fresh, future live timestamps use receipt time,
  overview rows keep account/status
  context beside the last-known note, and long update timestamps ellipsize
  on one line.
- Panel settings no longer query a rebuilding element-order layout's attached
  size hints, avoiding a Qt layout crash when expanding and reordering controls.
- Panel text falls back to a separate label if meters exhaust the width available
  for grouped text.
- The settings preview now renders quota capsules from its synthetic data after
  QML converts provider records for delegates.
- Credit balances that round up to a whole number no longer keep a trailing
  ".0" (99.95 credits read as "100"), and huge magnitudes no longer gain a
  bogus group separator.
- Token, request, and point counts now use singular and plural forms in usage
  and cost summaries, while large counts keep their compact notation.
- Corrected quota and plan labels, login actions, and settings wording across
  the five translations. The Brazilian Portuguese panel style is now translated,
  and French and Spanish pace percentages use consistent spacing.
- Switching the account of the configured provider no longer starts a usage
  command twice in a row, discarding the first run immediately.
- Provider settings descriptors whose schema version is not exactly the
  supported number stay unsupported instead of being accepted through type
  coercion, and malformed quota-threshold inputs keep their documented
  fallbacks instead of collapsing to a 1% warning for every provider.

[Full diff](https://github.com/Lucenx9/codexbar-plasma/compare/v0.2.35...v0.2.36)

## 0.2.35 - 2026-09-08

### Added

- Dedicated General, Providers, Panel, Popup, Notifications, and Diagnostics
  settings pages, with a live panel preview.
- Optional privacy mode for widget views and new notifications, refresh-on-open
  for stale usage, and controls for popup pace, credits, and provider details.
- Compact Today and period cost summaries, expandable history, and model details
  for the selected day. Missing amounts and partial model coverage stay explicit.

### Changed

- Fresh installations use Standard provider icons and usage meters by default.
  Existing appearance options and saved preferences are preserved.

### Fixed

- The Accounts action could stay disabled after a reply arrived following a CLI
  settings change.
- Malformed cost, chart, and account data could interrupt display updates.
- Cost history could lose days with zero cache tokens.
- The panel loading fallback was missing in some states.

[Full diff](https://github.com/Lucenx9/codexbar-plasma/compare/v0.2.34...v0.2.35)
