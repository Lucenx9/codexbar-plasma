# Linux parity review at CodexBar 0.86.0

Checked 2026-12-12 against Plasma
[`239204eb`](https://github.com/Lucenx9/codexbar-plasma/commit/239204ebef6df93d9d15e9aa5f080a892ea94238).
[0.86.0](https://github.com/steipete/CodexBar/releases/tag/v0.86.0), commit
`c440f9992fc9076beaba66c5347c120678d5f111`, was published 2026-12-09 at
11:50:20 UTC. It is the only stable release since the
[0.85.0 review](2026-11-22-macos-parity-0.85.0.md). The
[tagged comparison](https://github.com/steipete/CodexBar/compare/v0.85.0...v0.86.0)
covers 70 commits. [TODO](../../TODO.md) owns follow-up work.

## Provider setup and dispatch

The only change in the two Linux `config providers --format json --json-only`
inventories is Morse, bringing the count to 116. Its ID is `morse`, with Auto
and API sources, a key writer and `MORSE_API_KEY`. The same five providers
declare setup routes, which Plasma now displays as read-only guidance.

For each row, save a synthetic value with `config set-api-key` or
`config set-cookie` using `--provider <id> --stdin`, then run scoped
`usage --format json --json-only`. Clear it with `config clear-credential`.
All six writes enabled their provider. Clearing reported the matching field.

| Input | Linux 0.85.0 | Linux 0.86.0 |
| --- | --- | --- |
| Morse key | Absent from inventory | Auto and API attempt a request |
| TrustedRouter and MiMo keys | Auto terminates with SIGSEGV | Auto and API attempt a request |
| Google Developer Program cookie | Auto and Web terminate with SIGSEGV | Auto and Web attempt a request |
| SiliconFlow cookie alone | Auto finds no strategy, Web terminates with SIGSEGV | Auto still finds no strategy, Web attempts a request |
| Perplexity session cookie | Auto and Web reject Linux | Auto and Web attempt a request |

Network attempts in these rows returned exit 1 with a provider error
(`NSURLErrorDomain` error `-1003`) offline. An unrelated cookie instead produced a
Perplexity session validation error. Use a
[recognized cookie name](https://github.com/steipete/CodexBar/blob/v0.86.0/docs/perplexity.md#setup).
Saving Web through `config set-source` also worked for SiliconFlow without a
per-request override. Its [China console](https://github.com/steipete/CodexBar/blob/v0.86.0/docs/siliconflow.md)
is separate from API-key setup. [MiMo](https://github.com/steipete/CodexBar/blob/v0.86.0/docs/mimo.md)
needs a Token Plan key. The region has no CLI writer.

This resolves the earlier dispatch uncertainty. It does not establish a
successful login, a usable balance, or a new Plasma action. The existing
[credential policy](../provider-credentials.md) still gates each writer.

## Claude usage and local cost

A synthetic interactive Claude CLI returned only a Usage credits block with
25% used and USD 5 of 20 spent. Linux `usage --provider claude --source cli`
emitted `percentOnly`, three null quota lanes and `usage.providerCost` with
`used: 5`, `limit: 20`, `currencyCode: USD`, and `period: Monthly cap`.
The existing allowance path accepts this shape. No reset or weekly quota
can be inferred from it.

Two synthetic assistant records in separate projects, one under
`~/.claude/projects` and one under
`~/.local/share/claude-swap/sessions/1-audit/projects`,
each carried 100 input, 10 output,
1,000 cache read and 200 cache creation tokens. Both ordinary seven-day
`cost` JSON and `--group-by session` returned two projects, 2,620 tokens
and $0.003 combined. Neither included session rows, account allocations or
prompt-cache savings. The [CLI projection](https://github.com/steipete/CodexBar/blob/v0.86.0/Sources/CodexBarCLI/CLICostCommand.swift)
does not expose the app's account declarations or savings breakdown.
Directory discovery alone cannot assign ownership.

## Antigravity zero estimates

With synthetic SQLite histories under `~/.gemini/antigravity-acp/conversations`,
run `cost --provider antigravity --days 7 --refresh --format json --json-only`.
The following cases distinguish the period from today.

| Input | Period evidence | Daily evidence |
| --- | --- | --- |
| Empty `gen_metadata` table | Established history, zero total, unknown provenance, all coverage counts zero | No rows |
| One model-less zero-token request today | Zero total, `listPriceEstimate`, `coverage.estimated: 1` | Today's row has `totalCost: 0` |
| Same request yesterday | Same period result, still `sessionCostUSD: 0` | Only yesterday has a row |
| Named zero-token request without a price | One unpriced request, no amount | Tokens retained, no amount |

With no history root, the CLI omitted amounts and returned
`historyCoverageIsEstablished: false`. An unpriced model retained all
110,000 tokens (100,000 input and 10,000 output). Adding a malformed record changed
`historyCoverageIsEstablished` from true to false while preserving the good
row. Establishment alone cannot validate a price. The period's coverage alone
cannot validate today's zero either. Plasma currently masks every Antigravity
summary zero, including the verified estimate.

## Routing and discovery

- An approved local fixture with a 25% weekly window and a warning row still
  returns both through `plugins fetch`. It accepted cache reads and writes
  within inclusive input, but the result omitted `costUsage`. Scoped `usage`,
  `cost` and `config enable` rejected the ID. Dashboard sharing does not
  provide the widget's scoped command contract.
- A dated Codex request with 110 input and one output token produced one
  schema 2 record. With the same `sessions` root symlinked, identified output
  had no records and `partial: false`. Ordinary cost still reported 111 tokens,
  including ten cached input tokens, without a savings amount.
- Separate 210,000-token GPT-6.1 Sol histories set `service_tier` through
  `thread_settings_applied` before `task_started`. Standard, Priority and
  Ultrafast returned USD 0.50, 1 and 3 respectively. Ordinary cost JSON
  exposed no tier breakdown.

## Scope and limits

The [weekly sort](https://github.com/steipete/CodexBar/blob/v0.86.0/Sources/CodexBar/UsageStore/WeeklyResetOrder.swift)
uses the earliest future reset on a measured seven-day window. Linux already
[emits that duration and timestamp](2026-10-15-claude-details-0.76.0.md#runtime-evidence).
The merged menu icon shortcut, app lifecycle, desktop Quick View and dashboard
server controls have no corresponding surface in this widget.

Kiro failed its connectivity check before the synthetic CLI could run.
Authenticated balances, product shares, account selection and family quotas
remain unverified. The [Antigravity pricing override](https://github.com/steipete/CodexBar/blob/v0.86.0/docs/antigravity.md#local-token-history)
is documented upstream. We did not change the pricing overlay or edit CLI
configuration by hand.

## Probe method

The official Linux x86_64 glibc archives passed their published SHA-256 checks
(`adaa5c7b4e09e26b135e5b958705a746189b289ade7fc3c26b1d0538259572a5`
for 0.85.0 and
`8ede9ebf93272760603436a6d117495ea76dc495b7d2af6f5ca5fac07616c233`
for 0.86.0). The 0.86.0 musl archive also passed
(`dffdca77ede419e787eaad54dd867da28f99d2a08ce22a4dc672a3bd5bfea21c`).
It reproduced the six Auto checks, MiMo API and all three Web checks.
Other probes used glibc. All ran under `bwrap --unshare-all` with host homes, runtime
and temporary files hidden, a cleared environment, private home/config/cache,
synthetic inputs and no external network or host IPC. The installed CLI
reported 0.84.0 and was used only for its version. The
[full audit](2026-09-01-macos-parity-0.56.2.md) remains at 0.56.2.
