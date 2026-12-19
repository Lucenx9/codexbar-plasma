# Linux parity TODO

This is the current list of useful Linux/Plasma work relative to the official
CodexBar macOS app. The agent updates it with every new stable upstream release
and every change that implements or invalidates an entry. Follow
[release maintenance](docs/development.md#upstream-release-maintenance).
Issues linked below preserve discussion; this file owns parity status.

## Review baseline

- Last release reviewed: [CodexBar 0.87.0](https://github.com/steipete/CodexBar/releases/tag/v0.87.0),
  commit `edd7b8be10ddb4deb3138c8dd4c443d1b0d88626`, checked 2026-12-19.
- Coverage: [tagged comparison](https://github.com/steipete/CodexBar/compare/v0.86.0...v0.87.0)
  and [Linux evidence](docs/research/2026-12-19-macos-parity-0.87.0.md)
  against Plasma `55541bd8` cover source selection, named Antigravity quotas,
  Mistral setup, Grok Build identity and Codex cost output.
- Earlier reviews: each dated note in the
  [research index](docs/research/README.md) records its own
  release coverage, probes, and unverified cases. Shared payload structs retain
  optional credit-availability and detail-row fields awaiting authenticated
  output evidence.
- Full CLI baseline remains the [0.56.2 audit](docs/research/2026-09-01-macos-parity-0.56.2.md).
  Later probes verify only their named cases. Older blockers below retain their
  last verified version; source inspection is not authenticated output evidence.

## Plasma-native and implementable now

- [ ] Offer API key setup for Morse, TrustedRouter and MiMo Token Plan, and
  manual cookies for Perplexity, Google Developer Program and SiliconFlow.
  Gate these actions on CLI 0.86.0 and inventory support. SiliconFlow's China
  console requires Web. Explain that choice without silently changing sources.
  Done when stdin-only setup, clearing, legacy fallback and source restrictions
  have regression coverage. Include tested fallback names, icons and links for
  the three new registry IDs since 0.84.0.
  [Dispatch evidence](docs/research/2026-12-12-macos-parity-0.86.0.md#provider-setup-and-dispatch).

- [ ] Offer optional ordering of provider tabs and selected Overview cards by
  next weekly reset. Use the earliest future reset from a measured 10,080-minute
  window. Keep missing resets last. Test ties, expired and unknown windows,
  focus, selection and unchanged membership without rewriting saved order.
  [Sort and Linux fields](docs/research/2026-12-12-macos-parity-0.86.0.md#scope-and-limits).

- [ ] Offer Mistral stdin key setup when CLI 0.87.0 advertises the writer
  and API mode. Test setup, clearing, source choice and older cookie support.
  Explain that API retrieves allowances and Web supplies detailed billing.

- [ ] Offer Antigravity's advertised `statusline` source on CLI 0.87.0.
  Explain the user-configured callback and waiting state. Test selecting it
  and returning to Auto through the CLI writer.

- [ ] Show both Antigravity weekly pools in Overview and allow panel
  selection of named five-hour and weekly windows. Test CLI 0.87.0 IDs,
  equal-valued families, legacy lanes and missing or unknown windows.

- [ ] Use the 0.87.0 Grok Build inventory name across widget surfaces.
  Test tabs, Overview, privacy mode and legacy fallback with the existing
  `cursor` ID and saved settings.

### Cost availability

- [ ] Preserve verified Antigravity zero estimates in summaries. Linux 0.86.0
  distinguishes an estimated period zero from an established empty history
  through provenance and coverage. Require a matching daily amount for today.
  Keep missing, unpriced and ambiguous legacy amounts unavailable. Test each
  case with token charts and partial coverage intact. Qualify the public-price
  hint because 0.86.0 also supports CLI pricing overrides.
  [Zero estimates](docs/research/2026-12-12-macos-parity-0.86.0.md#antigravity-zero-estimates)
  and [prior discussion #173](https://github.com/Lucenx9/codexbar-plasma/issues/173).

- [ ] Use `historyCoverageIsEstablished` to continue a Codex scan after an
  explicit refresh with bounded retries and visible partial results.
  Test stopping on failure, completion or a query change.

## Blocked on official Linux CLI contracts

These are useful Linux features once the named contract exists. Do not fill
these gaps with provider scraping, auth flows, or config parsing in QML.

### Private account selection

- [ ] Avoid passing account labels, which may be email addresses, in usage
  process arguments. Official Linux CLI 0.87.0 advertises `--account` and
  `--account-index`, but rejects `usage --account-stdin --format json --json-only`
  with `Unknown option --account-stdin` (isolated probe,
  2026-12-19, exit 1). A private-input selector would close this exposure.
  Before choosing an index workaround, verify a supported mapping from the
  discovered account identities to CLI indexes across refreshes and config
  changes; the frontend currently deduplicates account options by identity.
  Do not infer that mapping from the rendered list order or edit CLI config.

### Provider settings

- [ ] Support FLORA workspace ID and Future AGI secret key setup once official
  writers exist. Linux 0.86.0 accepts either provider's API key, then asks
  for `FLORA_WORKSPACE_ID` or `FI_SECRET_KEY` respectively. The workspace ID
  flag is z.ai-only and no second secret writer exists. Done when official
  writers cover all required inputs without QML config editing.
  [Evidence](docs/research/2026-10-15-macos-parity-0.75.0.md#linux-cli-contract-changes);
  [Future AGI](docs/research/2026-10-17-macos-parity-0.77.0.md#linux-cli-contract-changes).

- [ ] Enable generic settings and token-account editing through official
  descriptors and writes. Linux 0.87.0 still rejects `config providers
  --descriptors`; its read-only `authentication` record (see the
  [provider settings guide](docs/usage.md#providers-and-accounts)) names source
  modes, key/cookie support, and environment variables,
  not field writers. Fields without a writer, settable only through the
  environment the inventory lists: the Bifrost, Aixy, and llmman base URLs
  (`BIFROST_BASE_URL`, `AIXY_BASE_URL`, `LLMMAN_HOST`), the GitKraken
  organization ID, LiteLLM model activity, Claude Admin workspace spend, Exa's
  key ID, Cosmic AI's project ID, Vercel's access token and Team ID, and
  Azure OpenAI's API version. Exa, Cosmic AI, and Vercel personal budgets
  refuse to fetch without theirs. `--label` and `--workspace-id` remain
  z.ai-only (ClinePass, Kimi, Doubao, OpenCode Go, and Vercel are refused).
  Charm Hyper works only with `--source api`, which Plasma's source choice
  covers; Helmcode's web source stays macOS-only even with a cookie. Vercel's
  gateway-key setup is separate.
  The Gemini web source needs verified window-based labels instead of Plasma's
  static Pro/Flash/Flash Lite lanes before its cookie button is exposed.
  It stays excluded from the manual-cookie allowlist even though Linux CLI
  0.83.0 reaches the Web fetch with a synthetic cookie. Token accounts gain a
  `claudeConfigDirectory` with no writer. Manual cookies and source mode have
  writers and Plasma setup for the verified Linux allowlist. Keep existing
  enable/disable, single-key setup,
  and link fallbacks working; never edit the config file from the frontend.
  The [proposal](docs/cli-provider-settings-descriptor.md) covers source mode,
  keys/cookies, URLs, workspace/project, region, AWS profile/auth mode, and
  booleans. Remaining editors include token accounts, auth nuances,
  organization/team, metric, per-provider thresholds, and Fireworks multi-account
  slug editing. Done when the named controls have released generic contracts
  and tested Plasma support. Earlier evidence is in each indexed review;
  [0.83.0 inventory](docs/research/2026-11-01-macos-parity-0.83.0.md#linux-cli-contract-changes);
  [prior discussion #167](https://github.com/Lucenx9/codexbar-plasma/issues/167).

- [ ] Support MiMo's Token Plan region, WorkBuddy's manual User-Agent and
  SiliconFlow's regional API origin through official writers. Linux 0.87.0
  rejects `set-api-key --provider mimo --region` (external
  `MIMO_TOKEN_PLAN_REGION`), `set-cookie --provider workbuddy --user-agent`
  and `set-api-key --provider siliconflow --base-url`. The CLI reads
  `workBuddyUserAgent` from config. SiliconFlow accepts the environment
  variable `SILICONFLOW_BASE_URL` and
  defaults to the China API. Done when released descriptors/writers cover
  these fields and Plasma can save them without editing config or passing
  secrets in arguments. WorkBuddy's stored synthetic cookie reaches the Linux
  Web fetch, but authenticated behavior with a matching User-Agent is unverified.
  [Evidence](docs/research/2026-11-10-macos-parity-0.84.0.md#linux-cli-contract-changes).

### Provider onboarding

- [ ] Add CLI-described browser-cookie import, local-file setup, OAuth/device
  flow, CLI-auth setup, and token-account actions. Linux 0.87.0 still has no
  generic `config action` command (`set-api-key`, `set-source`, `set-cookie`,
  and `clear-credential` are field writers; the 0.87.0 inventory names only
  Copilot's `loginCommand`; the `usage_updated` hook event
  is CLI automation surface, not a setup action). Copilot device login
  has a version-gated Plasma action; 0.84.0 adds the separate Claude Platform
  stdin session import supported by Plasma. Generic provider login actions remain
  blocked. Trae CN browser import remains macOS-only; its manual-cookie setup
  is available through the supported writer. Done when supported actions expose
  validated
  prompts/results and handle cancellation, failure, and stale responses in
  Plasma. Preserve current key/link setup. [Prior discussion #168](https://github.com/Lucenx9/codexbar-plasma/issues/168).

### Rich usage and credit allowances

- [ ] Consume generic billing/pricing details, richer model/request/token usage,
  credit allowances, and unknown-usage windows with reset metadata. These gaps
  were verified at 0.56.2; authenticated cases remain unverified through 0.60.4.
  Source-observed but unverified at 0.60.4: `creditsAvailable`/`balanceIsWorkspace`
  on `credits` and `openaiDashboard`, Copilot seat-entitlement rows with stable
  IDs, and `details` rows carrying `progress`/`usageValue` (Copilot, Antigravity).
  0.65.0 verifies the detail-row numbers and `usageKnown: false` named windows
  with reset metadata in official Linux output through Bifrost. Plasma keeps
  those windows unknown instead of 0% and draws detail-row `progress` meters.
  Existing generic details/charts work. Done when each additional section has
  bounded official fields and tests, with unknown amounts distinct from zero.
  Plain credit balances need their own allowance before gaining a meter; the
  Codex monthly-cap denominator is not generic. [Prior discussion #169](https://github.com/Lucenx9/codexbar-plasma/issues/169).

### History and forecasts

- [ ] Show Claude and Pi session spend when official Linux JSON exposes
  bounded amounts and a private, stable session ID. In 0.85.0 the text
  `cost --group-by session` output includes session costs. JSON still emits
  project totals, which Plasma already displays. Done when emitted JSON can
  attach spend to the correct session and respects privacy without reading
  transcripts or parsing text output in Plasma.
  [0.85.0 evidence](docs/research/2026-11-22-macos-parity-0.85.0.md#linux-cli-contract-changes).

- [ ] Display credit history, plan-utilization history, hourly activity, and
  session-equivalent forecasts when official history/forecast fields supply units
  and missing-data semantics. Last verified at 0.56.2. Done when supported histories have bounded
  normalization and views; retain any remaining types here. Never reconstruct
  history or session conversion rates from a current snapshot. The macOS
  0.77.0 five- and six-day work weeks change weekly pace in the app; Linux
  usage JSON has no work-day pace option, and the CLI text dashboard reads a
  macOS preference, so Plasma's CLI-sourced pace cannot follow them yet.
  [Prior discussion #170](https://github.com/Lucenx9/codexbar-plasma/issues/170).

### Custom provider routing

- [ ] Restore custom catalog IDs in the official Linux usage path. Linux
  0.79.0 through 0.81.0 discover and fetch a synthetic `audit-fixture` plugin through
  `plugins list` and `plugins fetch`, but `usage --provider audit-fixture`
  returns a Codex error even after approval. Done when the released usage
  command preserves the requested custom identity and Plasma's existing
  discovery/normalization is verified against that output. Do not relabel the
  wrong provider or read plugin files in QML. Plasma rejects scoped usage and
  account records that explicitly name a different provider; this prevents
  mislabelling but does not repair the CLI routing blocker.
  [Evidence](docs/research/2026-10-21-macos-parity-0.79.0.md#linux-cli-contract-changes);
  [0.81.0 recheck](docs/research/2026-10-25-macos-parity-0.81.0.md#carried-forward-blockers-rechecked).
  Linux 0.86.0 still rejects the approved ID in scoped `usage`, `cost` and
  `config enable`. Dashboard sharing uses a separate interface.
  [Recheck](docs/research/2026-12-12-macos-parity-0.86.0.md#routing-and-discovery).

### Grok Build cost

- [ ] Show Grok Build cost history and Grok Bot charged spend and request
  counts through the generic Linux `cost` path. Linux 0.87.0 rejects all three
  provider spellings in JSON cost and lists Antigravity, Claude, Codex, Muse
  Code, OpenCode Go, and Pi as supported. The 0.74.0 `cursor-agent` login
  (#4397) changes usage authentication only;
  the descriptor gate keeps the new cookie-source availability errors unreachable.
  The 0.68.0 all-history date-range fix (#4028) targets macOS Usage & Spend
  refreshes, not the Linux cost allowlist.
  Done when a released Linux command emits supported cost data and Plasma tests
  cover its amounts, currencies, zero-cost requests, and trust metadata.
  [Prior discussion #171](https://github.com/Lucenx9/codexbar-plasma/issues/171).

### Account-scoped local costs

- [ ] Filter local cost history by the account selected in the widget only
  through a released official Linux CLI contract. Linux 0.87.0 rejects
  `cost --account` for Codex and Claude. At 0.86.0 Claude combines native and claude-swap
  projects without identifying owners or shared and unassigned amounts.
  Done when a supported selector and emitted identity
  establish attribution, with regressions for account changes and late cost
  replies. Do not infer identity from usage labels or scan provider logs in QML.
  [Claude evidence](docs/research/2026-12-12-macos-parity-0.86.0.md#claude-usage-and-local-cost).

### Prompt-cache savings

- [ ] Show estimated savings separately from spend once Linux `cost` JSON
  supplies amounts, currency, partial coverage and unknown write durations.
  Linux 0.86.0 reports cache tokens without savings for synthetic Claude and
  Codex histories. Done when tests cover signed estimates and unavailable
  amounts without reconstructing prices or changing spend totals.
  [Evidence](docs/research/2026-12-12-macos-parity-0.86.0.md#claude-usage-and-local-cost).

### Identified history discovery

- [ ] Restore identified-token collection through symlinked Codex session
  roots in the official CLI. Isolated Linux probes from 0.83.0 through 0.87.0
  report the identified request in a normal `sessions` directory and an
  empty schema 2 ledger with `partial: false` when that root is a symlink.
  Ordinary cost discovery gained symlink support in 0.84.0. Done when a
  released CLI produces the same identified records through both roots and
  the widget's existing decoder is verified against them.
  [Recheck](docs/research/2026-12-12-macos-parity-0.86.0.md#routing-and-discovery).

### Service-tier totals

- [ ] Show Standard/Fast totals from explicit official tier fields. The scoped
  0.56.8 daily-model check established no service-tier contract. The 0.57.0 and
  0.60.4 empty cost probes do not establish one either, and 0.62.0 computes
  quota windows in-process without emitting tier fields. Linux 0.86.0 prices
  synthetic Standard, Priority and Ultrafast requests differently but emits
  no tier fields in ordinary cost JSON. Done when official Linux output
  identifies tiers and bounded amounts with tested legacy fallback. Never infer
  tier from models, prices, or tokens. [Cost evidence](docs/cost-history.md#pinned-cli-evidence);
  [prior discussion #172](https://github.com/Lucenx9/codexbar-plasma/issues/172).

### Antigravity snapshot age

- [ ] Use a structured Antigravity statusLine capture timestamp. CLI 0.87.0
  advances `usage.updatedAt` on each read and emits a formatted Source detail.
  Done when official JSON supports stable quota age across repeated reads.

### Structured localization

- [ ] Localize opaque provider/incident/error/reset text and pace headroom through
  official identifiers or typed fields. The remaining contract gap is carried
  from 0.56.2; authenticated output has not been exhaustively rechecked through
  0.60.4.
  Known states and structured pace forecasts already translate. At 0.60.4 the
  only newly structured row data is numeric (`progress`/`usageValue` with
  optional stable `id`); labels stay opaque. Done when
  supported fields use catalogs with placeholder/plural checks and bounded
  unknown-value fallbacks. [Translation guide](docs/translations.md);
  [prior discussion #174](https://github.com/Lucenx9/codexbar-plasma/issues/174).

### Display currency

- [ ] Offer display-currency selection and conversion through an official Linux
  contract. The 0.56.2 audit records no display-currency setter or descriptor;
  the scoped 0.57.0, 0.58.0, 0.60.4, 0.67.0, 0.69.0, 0.72.0, 0.73.0,
  0.74.0, 0.74.1, 0.75.0, 0.76.0, 0.77.0, 0.80.0, 0.81.0, 0.82.0,
  0.83.0, 0.84.0, 0.85.0, 0.86.0, and 0.87.0 config probes expose neither,
  although macOS 0.67.0 adds twelve spend-estimate currencies. Plasma currently
  displays the CLI-emitted currency. Done when released settings and converted
  amounts define currency, rate provenance, and unavailable-conversion behavior,
  with tested Plasma selection/display. Keep conversion and exchange-rate
  acquisition in the CLI and preserve separate currencies until then.
  [Pinned blocker](docs/research/2026-09-01-macos-parity-0.56.2.md#blocked-on-an-official-linux-cli-contract).

### Automatic balance text

- [ ] Show a typed money/points balance when automatic panel text has no quota.
  macOS 0.57.0 uses provider-specific prose parsing for several cases. Some
  Linux providers expose balances only as formatted text.
  At 0.60.4 the source-observed `balanceIsWorkspace`/`creditsAvailable` fields
  describe Codex credit availability and workspace scope. The [0.84.0 loopback
  probe](docs/runtime-verification.md#cli-probes-and-packaging) verifies them in
  Codex `credits`. They carry no unit/currency contract for other providers.
  Copilot stable seat-credit detail IDs still await authenticated Linux output.
  The 0.65.0 Charm Hyper guide describes a balance-only `details` row with a
  bare `usageValue` and an HC display string, which is not a typed unit. The
  0.66.0 Atlas Cloud and Vercel AI Gateway plugins likewise report USD balances
  only as `details` row text, as do the 0.74.0 Linkup, Sail Research, Sofya,
  Exa, and Ollama API-key credit rows (source-observed).
  The 0.76.0 Claude Platform source adds a typed `providerCost` prepaid balance,
  but its authenticated Linux output is unverified. Provider details now consume
  explicit monetary balances verified with Neuralwatt and Grok. Automatic panel
  text still requires a fallback when no quota is available. SiliconFlow and
  Tripo expose balance/credit detail text in the 0.84.0 source.
  [Verified provider cost contracts](docs/cost-history.md#pinned-cli-evidence).
  Done when automatic panel text can show an explicitly typed balance in the
  absence of a quota.
  [Source comparison](docs/research/2026-09-09-macos-parity-0.57.0.md#automatic-balance-text-needs-a-generic-contract);
  [0.60.4 evidence](docs/research/2026-09-16-macos-parity-0.60.4.md#linux-cli-contract-changes-since-0580).

### Status components

- [ ] Read service components from an official CLI field. The 0.79.0 Linux
  `usage --status` record and the v0.83.0 `ProviderStatusPayload` source emit
  only `indicator`, `description`, `updatedAt`, and `url`, although the macOS
  app's `ProviderStatusComponent` model carries grouped components for Claude,
  Codex, and Augment. Plasma reads Claude, OpenAI, and xAI components through
  `scripts/status-components.py` meanwhile. Done when a released CLI emits the
  component tree and the widget consumes it, removing the helper and covering
  every provider the CLI describes.
  [Payload source](https://github.com/steipete/CodexBar/blob/v0.83.0/Sources/CodexBarCLI/CLIPayloads.swift).

### Network error classification

- [ ] Classify transport failures in the usage error record. With the network
  disabled, the installed 0.79.0 Linux CLI reports Codex as
  `{"code":1,"kind":"provider","message":"Network error: Could not resolve host: chatgpt.com"}`;
  a stalled request reports `NSURLErrorDomain error -1001` in the same free
  text. Plasma meanwhile recognizes only Foundation URL error codes and the
  unresolved-host failure in `NetworkState.js` to add a localized headline.
  Done when a released CLI emits a typed network kind (for example offline,
  timeout, DNS or TLS) and the widget reads it instead of the message.

## Verify before accepting implementation work

These are unresolved Linux candidates, not confirmed missing features. Probe
related release cases together when the required provider account is available.
Prioritize the account identity and balance cases first.

- [ ] Verify authenticated output for the six 0.86.0 setup candidates above,
  including Morse debt and limited keys, Google Developer Program unclaimed
  credits and Perplexity pools. Compare OpenAI API and Claude Platform prepaid
  balances, Venice inference keys, xAI, Notion AI, Helmcode, Amp and Grok
  against generic spend and credit views. For Grok, verify quota and spend
  beyond the purchased balance seen through synthetic ACP.
  Check DeepSeek and DeepInfra for balance-only 0/100 readings before
  suppressing any genuine quota meter.
  [Dispatch and limits](docs/research/2026-12-12-macos-parity-0.86.0.md).

- [ ] Verify 0.86.0 Claude product shares and uncapped Enterprise spend, Kiro
  bonus grants with expiry and pace, Kimi missing monthly totals, and Copilot
  unknown usage. Check independent versus
  shared pools, equal percentages, unavailable readings, matching resets,
  pace and notification identity. Only accept changes for observed mismatches
  with Plasma's generic details, quota and spend handling.
  [Limits](docs/research/2026-12-12-macos-parity-0.86.0.md#scope-and-limits).

- [ ] Compare the [0.87.0 authenticated cases](docs/research/2026-12-19-macos-parity-0.87.0.md#unverified-cases)
  with Plasma's generic quota, detail and cost paths. Confirm Antigravity
  family quotas with signed-in agy and Nous allowances with legacy credits.

- [ ] Verify account identity and stale-data behavior against the 0.56.3–0.57.0
  changes: same-email workspaces, measurement timestamps, and transient
  multi-account failures. Compare official Linux records with Plasma account
  selection/cache tests before classifying a gap; credential matching and
  recovery stay CLI-owned. Failed-refresh retention and redacted quota
  restoration are implemented. At 0.60.4 Claude `usage.identity` held only
  `providerID`; 0.76.0 says Claude OAuth accounts include email, which Plasma
  reads from `usage.identity.accountEmail`, but no authenticated Linux record
  was observed. Codex usage labels come from
  `CodexVisibleAccount.menuDisplayName` (workspace labels, collision
  discriminators), and since 0.83.0 a saved custom account name replaces that
  label (#4782); whether Linux applies it, and so changes Plasma's selection
  keys, is unobserved. The 0.84.0 loopback probe returned an email label and
  no `usage.identity.accountID` with one synthetic native home per run.
  Verify two authenticated same-email workspaces in one invocation, including
  a saved custom name and a failed refresh, before changing selection keys.
  [Linux probe](docs/runtime-verification.md#cli-probes-and-packaging).
  [Projection source](https://github.com/steipete/CodexBar/blob/348e2fa8d36ae8e452739ca07a79e83ab9d25e98/Sources/CodexBarCore/Providers/Codex/CodexVisibleAccountProjection.swift);
  [usage source](https://github.com/steipete/CodexBar/blob/2d8b1409a1649dce60f3610ebe4eab52b92545de/Sources/CodexBarCLI/CLIUsageCommand.swift).
  [Release coverage](docs/research/2026-09-09-macos-parity-0.57.0.md#release-coverage).
- [ ] Evaluate the 0.78.0 all-account Overview after verifying Linux account
  identity above. Include the 0.86.0 option to remember expanded accounts.
  Test whether expanding a provider with multiple accounts
  makes its workspaces easier to compare with keyboard navigation and privacy
  mode intact. Done when the decision is recorded and any accepted design
  identifies each account's quota without changing the selected account.
  [Comparison](docs/research/2026-10-21-macos-parity-0.79.0.md#plasma-comparison).
- [ ] Verify Codex `openaiDashboard` balance availability and workspace scope
  (`accountID`, `creditsAvailable`, `balanceIsWorkspace`), including a hidden
  workspace pool. Linux 0.84.0 rejects the live Web fetch. Its usage command
  can attach an eligible dashboard cache, according to the tagged CLI source.
  Verify emitted dashboard records once an eligible cache is available through
  supported tooling or the CLI gains a Linux fetch. The top-level `credits`
  read-result contract is already handled.
  [Linux probe](docs/runtime-verification.md#cli-probes-and-packaging).
- [ ] Verify authenticated Claude Platform output from an official Linux CLI
  with a 0.82.0 `set-cookie` manual cookie. Confirm primary API credits,
  purchased-credit and grant-expiry lanes, reset descriptions, billing details,
  organization identity, and `providerCost` balance/current-spend semantics.
  Plasma already consumes most generic fields, but it must not parse period
  prose or treat a prepaid balance as an allowance. Done when emitted output
  establishes whether the existing generic presentation is sufficient and any
  remaining balance contract is explicit.
  [Review](docs/research/2026-10-15-macos-parity-0.76.0.md).
- [ ] Verify 0.78.0/0.79.0 authenticated changes for Claude Auto/adapter
  selection, Vercel personal budgets, Cursor unified-account additional spend,
  Grok billing, TypeSafe requests, and Antigravity ordinary/model quota buckets.
  Done when emitted Linux output establishes whether existing generic fields
  suffice; retain setup blockers until official writers exist.
  [Limits](docs/research/2026-10-21-macos-parity-0.79.0.md#unverified-in-this-review).
- [ ] Verify 0.80.0 authenticated changes: Soniox balance and budget meter,
  Kimi gift balances and lapsed Code pools, Grok zero-usage weekly Credits,
  Cursor X Subscription weekly pool, Tavily null pay-as-you-go limits, and
  Claude's limits-unavailable state. Done when emitted Linux output shows
  whether Plasma's generic window, details, and spend paths suffice.
  [Limits](docs/research/2026-10-23-macos-parity-0.80.0.md#unverified-in-this-review).
- [ ] Verify 0.81.0 authenticated output: abliteration.ai balance and credits,
  Chatbox AI plan, reward, top-up, and image pools, the DeepSeek API balance
  under Auto, and a signed-in Gemini Auto fetch. Done when emitted Linux output
  shows whether Plasma's generic window, details, and spend paths suffice.
  [Limits](docs/research/2026-10-25-macos-parity-0.81.0.md#unverified-in-this-review).
- [ ] Verify 0.82.0 authenticated output: manual-cookie fetches, Command Code
  saved sessions, OpenCode Go `cli` sources, the Kimi Total breakdown, Codex
  30-day pace, and WorkBuddy resets. Done when emitted Linux output shows
  whether Plasma's generic paths suffice.
  [Limits](docs/research/2026-10-27-macos-parity-0.82.0.md#unverified-in-this-review).
- [ ] Verify 0.83.0 authenticated output: OpenDesign quotas, MiniMax China,
  Perplexity organization and WorkBuddy reward credits, LiteLLM team budgets,
  z.ai CNY balances, Copilot monthly pace and ended subscriptions, AWS Bedrock
  unavailable spend, and the Claude unavailable model breakdown. Done when
  emitted Linux output shows whether Plasma's generic paths suffice.
  [Limits](docs/research/2026-11-01-macos-parity-0.83.0.md#unverified-in-this-review).
- [ ] Verify 0.84.0 authenticated output: SiliconFlow regional balances, Tripo
  available/reserved credits, successful Claude Platform session authorization,
  Synthetic weekly credits and regeneration, TypeSafe billing, Kiro token
  recovery/Pro+, Bedrock measured zero days, and Claude weekly-only/model-breakdown
  states.
  Compare current window names, including Cursor's monthly Auto allowance,
  with Plasma's static lane-label table before changing labels. Done when
  emitted Linux records establish whether generic details, quota and cost
  paths suffice and any label change has a bounded contract.
  [Limits](docs/research/2026-11-10-macos-parity-0.84.0.md#unverified-in-this-review).

- [ ] Verify 0.75.0 OpenAI `usage.throughput` output, minute/model buckets,
  delayed and pending minutes, and per-credential manual rate-limit contracts.
  Include nonzero audio breakdowns in daily/model and live totals: 0.75.0 fixes
  CLI double-counting because input/output totals already include audio.
  Plasma prefers explicit totals; verify their end-to-end preservation without
  adding audio breakdowns again.
  Source has an encoded throughput field, but no authenticated Linux output
  was observed. Verify Claude spend-only monthly caps/resets too; its macOS
  UTC rollover helper is not an emitted authoritative reset.
  Done when official output supports a bounded Plasma design or establishes
  the exact missing CLI contract.
  [Review](docs/research/2026-10-15-macos-parity-0.75.0.md).
- [ ] Verify imported incomplete model rows (#4299) against Plasma's cost trust
  and sharing rules. Linux 0.75.0 synthetic native history verifies mixed
  priced/unknown-model subtotals, fully unpriced amounts, token preservation,
  coverage and privacy-safe sharing; seeded historical scanner state also
  verifies known-model partial subtotals (#4273, #4278, #4279). Those shapes
  need no fix. Imported incomplete rows remain unverified: import depends on
  an application preference with no established supported Linux writer.
  Do not treat its source as emitted output or add config/cache manipulation to QML. Accept a
  frontend change only for a demonstrated mismatch; keep pricing in the CLI.
  [Verified scope and limits](docs/research/2026-10-15-codex-contracts-0.75.0.md#partial-priced-native-history).
- [ ] Adopt `qmlformat` once it can format this tree readably. Measured at
  6.11.2 on 2026-09-23: without wrapping it joins wrapped expressions into
  lines up to 2570 characters; any `MaxColumnWidth` splits inside comparisons
  and aligns continuations under the open parenthesis, and at 120 it still
  leaves 359 lines over the limit. Four test files still crash at 80 (unbounded
  recursion on wide regular-expression literals; others format at 100 or more).
  [QTBUG-131686](https://qt-project.atlassian.net/browse/QTBUG-131686) closed
  for 6.11 with `// qmlformat off` only. Rewrapping also breaks
  `test_feature_parity.sh` and `test_process_lifecycle.sh`, whose icon-mapping
  and wiring checks still match source text literally. CI then ran 6.11.1, unmeasured. Done when a release keeps or
  improves manual expression line breaks, formats every file readably, and
  produces the same output on the CI image.
- [ ] Verify the 0.64.x Linux quota-window changes in official Linux output:
  only measured provider-specific windows (#3785) and one Antigravity pool per
  family label (#3799). Plasma renders whatever windows arrive; no probe
  account returned quota. Include later window changes in the same signed-in
  Antigravity reproduction: Kimi reconciliation and Monthly Total (#4306),
  Ollama Free monthly and `/api/balance` windows (#4308, #4399), JetBrains
  top-up/log fallback (#4287, #4288), grouped OAuth and weekly-only Starter
  quotas (#4084), Qwen Cloud Team windows (#3711), the consumer OAuth client
  (#4293), per-account private-session quotas (#4103), client-credentials
  recovery (#4229), and extra profile homes (#4177). Done when each shape is
  classified as needing a normalization change or not.
  [Unverified at 0.64.1](docs/research/2026-09-22-macos-parity-0.64.1.md#unverified-in-this-review);
  [0.69.0 addition](docs/research/2026-09-29-macos-parity-0.69.0.md#unverified-in-this-review);
  [0.72.0 shapes](docs/research/2026-10-05-macos-parity-0.72.0.md#unverified-in-this-review).
- [ ] Verify Mistral's Included API and Vibe Monthly Plan windows in official
  Linux `usage` output, using 0.87.0 API mode with an authorized key and Web
  mode with a supported manual cookie. Both dispatch paths reached their fetch
  stage in isolation. Classify the emitted windows and optional Web billing
  fields against Plasma's generic rendering.
  [Dispatch evidence](docs/research/2026-12-19-macos-parity-0.87.0.md#mistral-api-allowances).
- [ ] Verify Claude web-source allowance windows in official Linux `usage`
  output. 0.72.0 attempts the claude.ai fetch with an explicitly configured
  manual `sessionKey` cookie (#4241), so a web subscription should now return
  session/weekly/quota windows on Linux. Reproduce with a Claude subscription
  and a synthetic manual cookie safely, then classify the window shape against
  Plasma's generic quota rendering.
  [Unverified at 0.72.0](docs/research/2026-10-05-macos-parity-0.72.0.md#unverified-in-this-review).
- [ ] Verify the new 0.72.0 credit balance fields in official Linux `usage`
  output for the Claude promotional cloud-session credit separation from
  prepaid credits and the Claude saved limit-reset credits in OAuth usage
  (#4194, #4214, #3895, #4232), plus the 0.74.0 JetBrains top-up credits
  (#4372) and Ollama purchased-credit and wallet rows (#4399, #4370). Empty-history output
  carries none of them. Reproduce each with a
  funded account safely, then classify whether the generic balance/details
  path renders them or a normalization change is needed.
  [Unverified at 0.72.0](docs/research/2026-10-05-macos-parity-0.72.0.md#unverified-in-this-review).
- [ ] Verify whether Cursor's 0.64.1 Grok Bot allowance reaches Linux `usage`
  output, and under which key. The release adds a `Grok Bot %` menu-bar layout
  token; a corresponding rate window would be a normal extra window for Plasma,
  while a macOS-only token is a non-goal. Unmeasured without a Cursor account.
  [Unverified at 0.64.1](docs/research/2026-09-22-macos-parity-0.64.1.md#unverified-in-this-review).
- [ ] Verify Cursor usage through a Linux `cursor-agent` login (#4397). With a
  synthetic JWT in `$XDG_CONFIG_HOME/cursor/auth.json`, 0.74.0 attempts
  cursor.com where 0.73.0 reports no session. Without network, about half of
  fresh 0.74.0 runs stalled idle past 20–30 seconds, even with
  `--web-timeout 5`; Plasma's 120-second command bound still applies. Reproduce
  with a real login, offline and online, then classify the windows and
  whether the stall needs an upstream report or a Plasma message.
  [Evidence](docs/research/2026-10-11-macos-parity-0.74.0.md#linux-cli-contract-changes-since-0730).
- [ ] Verify stable `details` row `id` values in official Linux output
  (source-observed for Copilot seat-credit rows at 0.60.4). The numeric
  `progress`/`usageValue` fields are verified at 0.65.0, but the Bifrost rows
  used there carry no `id`. Reproduce Copilot rows safely, then decide whether
  stable IDs can back per-row popup visibility. macOS
  0.60.5 reads the `copilot-seat-credits` row's `progress` as a switcher
  used-percent fallback, which does not establish a quota cadence.
  [Source evidence](docs/research/2026-09-16-macos-parity-0.60.4.md#linux-cli-contract-changes-since-0580).
- [ ] Verify the Grok reset-credit detail row in official Linux output. 0.61.0
  source emits an untitled `details` section holding one `Limit Reset Credits`
  row valued `N available` from shared Core fetch strategies, gated on the
  pre-existing `requiresOptionalUsageCompleteness` fetch-context flag. Plasma's
  generic details path already keeps an untitled section that carries rows, so
  confirm with authenticated output whether the row reaches CLI JSON before
  deciding that no work is required. The companion `grokResetCredits` property
  is live-only and never encoded.
  [Source evidence](docs/research/2026-09-18-macos-parity-0.61.0.md#linux-cli-contract-changes-since-0605).
- [ ] Evaluate pace-aware automatic provider selection against macOS 0.77.0
  (#4491). Automatic text and tab gauges now prioritize trusted exhausted
  windows and explicit CLI run-out forecasts; manual lanes, paired capsules and
  provider-specific alternate-pool choices are preserved. Provider selection
  still ranks highest used percentage, skipping error-only entries and breaking
  ties by incident severity. Accept a provider-ranking change only after a
  useful Linux reproduction using emitted CLI pace, with no local projection.
  [Display decisions and Linux 0.84.0 evidence](docs/panel-budget-and-monthly-allowance.md).
- [ ] Verify the 0.77.0 claude-swap and tcr account pools and
  Munito/Future AGI windows and spend rows in official Linux output.
  None was observable without accounts. Done when
  emitted output shows whether Plasma's generic account, details, and cost
  paths suffice. [Review](docs/research/2026-10-17-macos-parity-0.77.0.md#unverified-in-this-review).

## Scope and completed behavior

Keep the used/left qualifier on panel percentages. The Automatic quota name
is already optional. Weekly reserve needs a distinct Linux CLI field. Advance
reset reminders are out of scope until a recurring use case warrants another
opt-in notification.
[Panel behavior](docs/usage.md#select-quotas-and-visibility),
[reserve discussion](https://github.com/Lucenx9/codexbar-plasma/issues/175),
and [reminder discussion](https://github.com/Lucenx9/codexbar-plasma/issues/176).

The [usage guide](docs/usage.md) describes implemented Plasma behavior, including
panel composition with automatic dual-quota capsules and vertical provider meters,
settings preview/privacy, grouped panel text and expandable Panel options, local
sessions, notifications, and
interactive cost/token charts and local aggregate usage sharing as PNG/text,
with separate currencies and no subscription-fee inference. Claude 0.57.0
`--breakdown` is text-only; existing JSON daily/model views already consume its
underlying data.

Claude percentage-only reset and pace fields are supported through the generic
usage presentation, verified with official Linux CLI 0.76.0 in the
[focused contract probe](docs/research/2026-10-15-claude-details-0.76.0.md).
An absent forecast or reset is not reconstructed from a quota percentage.

macOS-only features do not enter this backlog. The [release review](docs/research/2026-09-09-macos-parity-0.57.0.md#excluded-from-the-linux-backlog)
records exclusions. Provider parsing, pricing, authentication, and scanning
fixes are CLI-owned; a new upstream implementation is not a missing QML port.
