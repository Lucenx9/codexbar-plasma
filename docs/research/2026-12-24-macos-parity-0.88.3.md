# Linux parity review at CodexBar 0.88.3

Checked 2026-12-24 against Plasma
[`abd71d6e`](https://github.com/Lucenx9/codexbar-plasma/commit/abd71d6ed8a7cf40b65a016d685953cbe939d29a).
The [tagged comparison](https://github.com/steipete/CodexBar/compare/v0.87.0...v0.88.3)
covers every stable release after the [0.87.0 review](2026-12-19-macos-parity-0.87.0.md).
[TODO](../../TODO.md) owns remaining work.

## Release coverage

| Release | Published (UTC) | Tag commit | Relevant delta |
| --- | --- | --- | --- |
| [0.88.0](https://github.com/steipete/CodexBar/releases/tag/v0.88.0) | 2026-12-22 15:21:37 | `4fc06c9f9832e282f4c8868f66ad6816ee5e16dd` | Multi-account dashboard, three providers, allowances, Grok and Muse local costs, stdin plugin secrets, broader Linux credential dispatch |
| [0.88.1](https://github.com/steipete/CodexBar/releases/tag/v0.88.1) | 2026-12-23 02:22:19 | `3320fb53470de6536691c42612e14e74c1181d38` | MiMo source selection, Kimi and SiliconFlow Linux fixes, fresher partial Codex costs, provider session and diagnostic fixes |
| [0.88.2](https://github.com/steipete/CodexBar/releases/tag/v0.88.2) | 2026-12-23 19:42:56 | `e2604c5d9eb741f8655f73e89c423dc85e4cb0d7` | Proton Lumo, linked Codex history completion, Claude login and history recovery, leaner server polling |
| [0.88.3](https://github.com/steipete/CodexBar/releases/tag/v0.88.3) | 2026-12-24 09:54:48 | `d96dcb15f2c1e7cd74e508ab29ea0f316af3bf68` | WorkBuddy accounts, OMP fallback, browser-source preference, archive recovery, Token Pass monthly usage, Kiro organization pools |

## Provider discovery and settings

The tagged catalog adds `meshy` for account or team API credits, `higgsfield`
for the workspace selected in its CLI, and `googleaiultra` for monthly
coding-agent usage from Hermes, with OMP fallback in 0.88.3. Proton Lumo
(`lumo`) adds an API credit balance from a Lumo Code file login or a manual
cookie in 0.88.2. The opt-in
balance-only providers cannot establish a quota percentage or a reset. Google
AI Ultra may expose a monthly window independent of the existing Gemini
provider. Plasma's inventory accepts unknown IDs and its quota, detail and
spend sections validate fields independently. Its tested fallback metadata
and credential-writer allowlists have no entries for these four providers.
Check classification before adding setup, a panel meter, or fallback metadata.
[Meshy](https://github.com/steipete/CodexBar/blob/v0.88.3/docs/meshy.md),
[Higgsfield](https://github.com/steipete/CodexBar/blob/v0.88.3/docs/higgsfield.md),
[Google AI Ultra](https://github.com/steipete/CodexBar/blob/v0.88.3/docs/googleaiultra.md),
[Lumo](https://github.com/steipete/CodexBar/blob/v0.88.3/docs/lumo.md).

StepFun reports Linux usage with a region-specific login or token. MiMo,
DeepSeek, LongCat, and Alibaba Coding Plan gain direct Linux credential paths.
The patches extend this work with MiMo source choice and regional value parsing,
Kimi credential handling, SiliconFlow Auto dispatch, Manus direct credentials,
and clearer diagnoses for unavailable or expired sessions. Sakana Code combines
API-key authentication with the existing Web option. Mistral Auto can now use
a configured key when browser billing is unavailable, including with cookies
off. This extends the selectable API mode verified in 0.87.0. With Plasma's
existing CLI source selector and credential allowlists, the next check is
whether the released inventory and stdin writers advertise the right setup
for each path. Provider authentication, redirects, host scoping and session
renewal remain in CodexBar. The MiMo console move may require a new manual
cookie from `mimo.mi.com` when updating the CLI.
[StepFun](https://github.com/steipete/CodexBar/blob/v0.88.3/docs/stepfun.md),
[Sakana Code](https://github.com/steipete/CodexBar/blob/v0.88.3/docs/sakana.md),
[Mistral](https://github.com/steipete/CodexBar/blob/v0.88.3/docs/mistral.md).

The `plugin secret set` and `unset` commands supply plugin-scoped mutation, with
stdin for the value. They do not expose a generic provider settings descriptor
or resolve the custom provider routing blocker by themselves. The automatic
browser preference is a host setting in the release notes. Supported Linux
selection and a writer still need evidence. The opt-in macOS proxy and
standard CLI proxy environment support need no provider-specific network code
in the widget. Recheck a request for a widget control only with a supported CLI
persistence contract.
[Plugin secret change](https://github.com/steipete/CodexBar/pull/5464),
[browser selection change](https://github.com/steipete/CodexBar/pull/5844),
[proxy change](https://github.com/steipete/CodexBar/pull/5472).

## Account discovery

The tagged dashboard-v1 contract documents `dashboard --all-accounts --no-cost`.
The published schema describes per-provider account collections, stable IDs for
managed Codex and configured token accounts, numbered labels with identity hidden
by default, and independent errors. A failed selection can coexist with a
successful sibling. The option requests live usage. It supplies neither a
private input selector for `usage --account` nor account attribution for local
costs. Plasma's [accounts controller](../../contents/ui/controllers/AccountsController.qml)
and [usage controller](../../contents/ui/controllers/UsageController.qml) use
scoped `usage`, with existing selection and stale-result handling. An account
comparison would need released-output tests before changing either path. The
macOS side-by-side Codex menu-bar item can inform that comparison.
[Dashboard contract](https://github.com/steipete/CodexBar/blob/v0.88.3/docs/dashboard-api.md#optional-live-multi-account-snapshots).

WorkBuddy's tagged docs advertise saved Manual cookie accounts and CLI
`usage --provider workbuddy --all-accounts` or `--account <label>`. Plasma's
verified cookie writer manages one provider header. Adding account management
requires released writers and validation of emitted account identity, empty
lists, selection and failures. The old WorkBuddy User-Agent writer blocker
remains at its last verified version.
[WorkBuddy](https://github.com/steipete/CodexBar/blob/v0.88.3/docs/workbuddy.md#multiple-accounts).

## Allowances and details

- The Claude Duet change describes an organization-scoped allowance in
  `usage.details` when optional credits are enabled. Verify the emitted
  expiry and distinguish Duet from prepaid and cloud-session credits.
  The upstream Linux desktop adds monthly Enterprise figures for Claude and
  Codex using `usage.providerCost`. The Linux desktop projection can infer
  a month-end date for Claude. Verify the cap and reset in emitted data
  before using them in Plasma. Plasma already handles generic `providerCost`,
  `credits.codexCreditLimit`, and independent detail rows. The tagged CLI guide
  documents uncapped use as `credits.codexMonthlyCreditsUsed` or
  `openaiDashboard.codexMonthlyCreditsUsed`, which Plasma does not yet read.
  [Claude Duet](https://github.com/steipete/CodexBar/pull/5470),
  [Linux Enterprise cards](https://github.com/steipete/CodexBar/pull/5609),
  [uncapped JSON fields](https://github.com/steipete/CodexBar/blob/v0.88.3/docs/cli.md#command).
- Vercel Token Pass documents a distinct monthly and five-hour allowance,
  with the five-hour percentage constrained by remaining monthly credit.
  Ollama API mode documents 24-hour and 30-day model activity and a daily
  request chart. Verify which data arrives as quota windows, generic
  `details`, or richer series, and how absent values are represented.
  [Vercel](https://github.com/steipete/CodexBar/blob/v0.88.3/docs/vercel.md#team-credits),
  [Ollama](https://github.com/steipete/CodexBar/blob/v0.88.3/docs/ollama.md#features).
- Kiro organization credits and reset, Antigravity Claude-only family labels
  and weekly blocking, Qoder Teams balances, and Doubao Agent Plan usage
  require account or fixture output. Antigravity extra window IDs and reset
  timestamps from 0.87.0 remain the evidence for named windows. Its 0.88.x
  cost fixes and expanded Orca inputs belong in the CLI scanner.
  [Kiro organization pools](https://github.com/steipete/CodexBar/pull/5865),
  [Antigravity family label](https://github.com/steipete/CodexBar/pull/5647),
  [Antigravity evidence](2026-12-19-macos-parity-0.87.0.md#antigravity-usage).

## Local costs and scan recovery

The tagged cost dispatcher includes local cost support for xAI `grok`. Grok
CLI transcripts back its API-rate estimate. Muse Code already had a local
token history and now estimates spend. Grok Build retains `cursor` and its
aliases. The Tokscale provenance change for that identity does not remove
the tagged macOS guard on `cursor` cost or establish a Linux `cursorGrokBot`
payload. Plasma's [cost response](../../contents/ui/CostResponse.mjs) already
accepts generic totals, daily and model amounts, provenance and coverage.
Probe both scoped and aggregate output for amounts, partial histories,
pricing overrides and independence of provider IDs.
[Grok local session change](https://github.com/steipete/CodexBar/pull/5605),
[Grok Build descriptor](https://github.com/steipete/CodexBar/blob/v0.88.3/Sources/CodexBarCore/Providers/Cursor/CursorProviderDescriptor.swift),
[Muse pricing change](https://github.com/steipete/CodexBar/pull/5477).

The successive Codex changes preserve measured amounts in partial scans,
refresh today's data during history catch-up, finish linked ordinary sessions,
recover compressed sessions and preserve restored entries with older dates.
`cost --refresh` requests archive recovery in the tagged CLI. The widget's
[cost controller](../../contents/ui/controllers/CostController.qml) starts
the existing cost command on manual refresh without the CLI's `--refresh`
option. Probe the normal and forced paths before choosing a UI action or
automatic continuation. Ordinary linked history recovery supplies no evidence
that `--identified-only` follows symlinked roots. The 0.87.0 identified result
therefore remains the last verified observation.
[Today's partial totals](https://github.com/steipete/CodexBar/pull/5732),
[linked cost sessions](https://github.com/steipete/CodexBar/pull/5802),
[archive recovery](https://github.com/steipete/CodexBar/pull/5851).

## Plasma presentation

Relative and absolute resets are already supported by
[Plasma's popup setting](../usage.md#navigate-the-popup). Absolute mode already
shows the localized weekday within six days. A combined countdown and clock
time can use the same validated reset timestamp.
The automatic primary/secondary meter, named extra quota windows, and stale
usage all exist in Plasma. Antigravity family-pinned display needs its existing
named-window follow-up. Persisted chart selection presupposes a plan-history
contract. Native macOS menu/widgets, Keychain and notification routing,
confetti, and the Linux server dashboard are separate surfaces. Performance
and session fixes in CLI scanners and provider plugins benefit their consumers
through upstream upgrades. Upstream Czech translation has no bearing on the
widget's installed Plasma catalogs.

## Probe limits and carried blockers

The official Linux x86_64 glibc archives passed their published SHA-256 checks.

| CLI | SHA-256 |
| --- | --- |
| 0.88.0 | `143b52909a182ad56a97f216b5a33fbf5b8510993bd3a1e94f4ba1485a0d9c8c` |
| 0.88.1 | `f6827bac8846e7a4559deefe583177135c5eeb64ef76ffacde92be92a2e8295e` |
| 0.88.2 | `9b63af0dd3510bfa025cae594c45a6e11e24bf60747bedc737ee1ba5b75c94d0` |
| 0.88.3 | `205e70ab77d5709ab88fe9ed120bc2f2948dbb0651cc18cde113704ff752856c` |

`codexbar` and `bwrap` were absent from PATH. The extracted Ubuntu bubblewrap
package failed the `--unshare-all` preflight with
`loopback: Failed RTM_NEWADDR: Operation not permitted`. The CLI was not run
outside the required isolation. The new contracts above are based on tagged
source, tests and release documentation. Runtime inventory, setup writers,
account and provider output, and synthetic cost cases remain unverified in
0.88.x. No live accounts or credentials were used.

The last verified versions for private account selection, generic settings and
actions, custom provider routing, scoped costs, regional settings, display
currency, prompt-cache savings, identified history and structured Antigravity
capture age remain those recorded in TODO and its linked evidence. The full
[0.56.2 baseline](2026-09-01-macos-parity-0.56.2.md) still applies.
