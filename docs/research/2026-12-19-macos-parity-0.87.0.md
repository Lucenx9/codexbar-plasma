# Linux parity review at CodexBar 0.87.0

Checked 2026-12-19 against Plasma
[`55541bd8`](https://github.com/Lucenx9/codexbar-plasma/commit/55541bd80c1e68103f82cb4d9dfd834db8fce329).
[0.87.0](https://github.com/steipete/CodexBar/releases/tag/v0.87.0), commit
`edd7b8be10ddb4deb3138c8dd4c443d1b0d88626`, was published 2026-12-13 at
04:02:11 UTC. It is the only stable release since the
[0.86.0 review](2026-12-12-macos-parity-0.86.0.md). The
[tagged comparison](https://github.com/steipete/CodexBar/compare/v0.86.0...v0.87.0)
covers 134 commits. [TODO](../../TODO.md) owns follow-up work.

## Antigravity usage

The 0.87.0 Linux inventory advertises Auto, CLI and `statusline`. Compared
with 0.86.0, it removes OAuth and the OAuth token-account setup record. Both
the usage override and the source writer rejected OAuth in 0.87.0.
The persistence command
`config set-source --provider antigravity --source statusline` succeeded and
the next usage command used that mode without an override. Returning to Auto
selected the synthetic `agy usage --json` fixture.

Before any event, explicit StatusLine usage returned a provider error asking
for the callback. A synthetic quota event on
`codexbar antigravity-statusline` stdin produced no output and saved a
mode-0600 snapshot with only `quota` and `capturedAt` at its root.
The scoped `usage` JSON from this snapshot and from a synthetic agy executable
both emitted the four family windows below. Percent values and resets can
match across families while their IDs remain distinct.

| Family | Duration | Observed extra ID suffix |
| --- | ---: | --- |
| Gemini | 300 minutes | `gemini-session` from statusLine, `gemini-5h` from the agy fixture |
| Gemini | 10,080 minutes | `gemini-weekly` |
| Claude/GPT | 300 minutes | `3p-session` from statusLine, `3p-5h` from the agy fixture |
| Claude/GPT | 10,080 minutes | `3p-weekly` |

These are source-supplied bucket IDs under the
`antigravity-quota-summary-` prefix. The primary and secondary lanes in
both fixtures repeat the five-hour windows. Plasma consumes the extra windows
in provider details, while Overview and automatic panel meters use the two
conventional lanes. Treat weekly pools independently and preserve IDs for
selection and alerts. The widget's source allowlist currently excludes
`statusline`.

Two reads of one captured event preserved all quota windows, resets, and the
formatted **Source → Updated** value. `usage.updatedAt` advanced between
reads and the emitted record had no structured capture timestamp or account
identity beyond `providerID`. The app's capture-time history is separate from
this CLI projection. Keep the capture action and file reads in CodexBar.
[Upstream Antigravity guide](https://github.com/steipete/CodexBar/blob/v0.87.0/docs/antigravity.md)
and [Linux Overview change](https://github.com/steipete/CodexBar/pull/5448).

## Mistral API allowances

The inventory adds API mode, `MISTRAL_API_KEY` and the API-key writer while
retaining Auto, Web and the cookie writer. With a synthetic stdin key,
explicit API and persisted API reached the billing API fetch and returned
an offline error. Explicit Auto still picked the Web path. With a synthetic
manual cookie, both Web and Auto reached the existing web fetch and returned
an offline DNS error. The clear command reported each expected credential
field. Plasma's generic source selector accepts API from the inventory.
Its tested key-writer allowlist still excludes Mistral.

The [upstream guide](https://github.com/steipete/CodexBar/blob/v0.87.0/docs/mistral.md#allowances-with-an-api-key)
limits API mode to allowances and keeps detailed billing in Web. This probe
establishes dispatch and credential setup. The emitted allowance values still
need an authorized account or supported service fixture.

## Grok Build identity and cost

`config providers --format json --json-only` changes the display name to
Grok Build and keeps `provider: "cursor"`. The scoped CLI-source usage
command accepted `cursor`, `grok-build` and `grokbuild`; the unconfigured
records all named `cursor`. JSON `cost` rejected all three spellings with
exit 1 and the same supported-provider list as 0.86.0. Keep existing Plasma
identity and historical settings tied to `cursor` while preferring the
inventory name where available.

The [upstream guide](https://github.com/steipete/CodexBar/blob/v0.87.0/docs/cursor.md)
and [Grok Bot change](https://github.com/steipete/CodexBar/pull/5423)
describe charged amounts and request counts, including no-charge requests.
The tagged cost payload source includes optional `cursorGrokBot`. The
released Linux command rejection leaves that payload unverified for Plasma.

## Local costs and scope

A synthetic native GPT-6.3 Astra session with 1,000 input tokens, including
900 cached, and 100 output tokens emitted 1,100 tokens and USD 0.00516 in
the existing Codex model breakdown. Plasma already reads model amounts,
tokens and provenance. This run verified the emitted Standard-price shape.
Fast and long-context pricing were not independently reproduced.

A synthetic strong Codex request produced one schema 2 record through the
normal sessions directory. With the same root symlinked, identified output
returned no records with `partial: false`; ordinary costs still reported
1,100 tokens and USD 0.00516. This reproduces the older identified discovery
blocker. The ordinary cost record exposes cache-token counters without
a savings amount or a service-tier breakdown.

The upstream Linux desktop's
[manual scan continuation](https://github.com/steipete/CodexBar/pull/5449)
retries partial Codex history at most three times at one-minute intervals.
It uses the existing successful Codex `historyCoverageIsEstablished: false`
record. Plasma already reads the flag for trust and has no corresponding
automatic continuation after a manual refresh. The scanner optimizations,
pricing and accounting fixes, Antigravity local reset-day splitting, Claude
reset text parsing and organization fallback, process exit observation,
executable lookup and plugin garbage collection are upstream behavior. The
widget has its own process ownership, deadlines and stale-result guards.
The macOS merged icon, Keychain, signing, host-specific menu layout and
quota-history presentation are product references. Plasma can consume named
quota windows without rebuilding upstream quota history.

## Unverified cases

The probes did not use live provider accounts. Nous Portal returned no
available strategy without a Hermes credential. Authenticated Nous allowances,
Grok Bot usage and charges, Mistral allowance values, Antigravity live-agy
behavior, Claude Team fallback and newer reset text, Kiro bonus grants, Google
renewal grants, Qoder Teams, Perplexity organization balances, Grok ACP
fallback, DeepSeek server-side tool counts and Droid's alternate-pool
presentation remain unverified. Review these against emitted Linux data
before adding provider-specific behavior. Prior findings on Claude cost
attribution and savings, Antigravity zero estimates, and custom provider
routing retain their [0.86.0 evidence](2026-12-12-macos-parity-0.86.0.md).

## Probe method

The official Linux x86_64 glibc archives passed their published SHA-256 checks
(`5475cdc4fdc024d54d5bf530f6cb9b080d7e3a06ad9adc78614c2383fefd1558`
for 0.87.0 and
`8ede9ebf93272760603436a6d117495ea76dc495b7d2af6f5ca5fac07616c233`
for 0.86.0). Both inventories contained the same 116 IDs. Antigravity,
Mistral and Grok Build supplied the only changes to provider metadata after
excluding enablement and the persisted source. The 0.87.0 inventory still
names only the Copilot login command and the same five setup routes, and the
CLI rejects `config providers --descriptors`, `config action`,
`usage --account-stdin` and `cost --account` (Codex and Claude).
The region, User-Agent and base URL options remain unavailable in the tested
MiMo, WorkBuddy and SiliconFlow writers. Config help and the default redacted
dump expose no display-currency setting.

All probes ran under `bwrap --unshare-all` with host homes, runtime and
temporary files hidden, a cleared environment, private home/config/cache,
synthetic inputs and no external network or host IPC. The installed CLI
reported 0.84.0 and was used only for its version. The
[full CLI baseline](2026-09-01-macos-parity-0.56.2.md) remains at 0.56.2.
