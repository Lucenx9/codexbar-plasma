# Translate the widget

The applet ships Italian (`it`), French (`fr`), German (`de`), Spanish (`es`),
and Brazilian Portuguese (`pt_BR`).
It follows Plasma's language preferences and uses English when no matching
catalog exists. Known session states and sources, and structured pace forecasts,
use the applet's translation catalog. Provider names remain unchanged.

## CLI text and localization

The CLI 0.56.2 JSON contracts provide the inputs for these translations:

- [`AgentSession`](https://github.com/steipete/CodexBar/blob/v0.56.2/Sources/CodexBarCore/AgentSession.swift)
  defines `active`/`idle` states and `cli`, `desktopApp`, `ide`, and `unknown`
  sources. The widget also translates its existing `running` and `working`
  compatibility values. Unknown future values retain their display text.
- [`CLIRenderer.pacePayload`](https://github.com/steipete/CodexBar/blob/v0.56.2/Sources/CodexBarCLI/CLIRenderer.swift)
  emits `stage`, `deltaPercent`, `expectedUsedPercent`, `willLastToReset`, and
  `etaSeconds`. `PacePresentation.js` validates these fields and returns semantic
  parts; `components/UsageWindowText.qml` translates them. The widget does not
  parse the English `summary` or recalculate the CLI forecast. A summary-only payload retains its
  bounded, redacted text as a compatibility fallback.

The optional CLI detail-row severity uses typed `normal`, `warning`, and
`critical` values. The widget localizes warning and critical descriptions;
this does not translate provider row labels or values.

Free-form Linux setup hints, incident descriptions, provider detail titles/rows/chart labels,
extra-window titles, CLI lane titles for providers without a translated lane
label, reset-description fallbacks, and CLI error messages can
still appear in English. Translating them reliably needs official CLI message
identifiers with typed arguments, or a documented locale-aware output contract.
Do not translate arbitrary provider text by matching English phrases.
One bounded exception classifies network failures without translating them:
`NetworkState.js` recognizes Foundation URL error codes and the
unresolved-host failure that CLI 0.79.0 reports offline, adds a localized
headline, and keeps the CLI text unchanged below it. Unrecognized or reworded
messages fall back to the plain CLI text. It ends when the CLI provides a typed
network kind ([TODO](../TODO.md#network-error-classification)). The CLI's
prose-only pace headroom hint also needs a structured presentation field before
the widget can localize it; it is not appended to the structured pace summary.

Track the remaining [structured CLI localization work](../TODO.md#structured-localization)
in TODO.

In Italian, settings use "Diagnostica" and "Finestra a comparsa". Technical
terms such as "provider", "account", and "token" remain unchanged.
Spanish instructions use the formal address consistently. Panel style labels
describe the color choice: "Provider colors" and "Monochrome". Meter shape is a separate choice:
"Capsules" or "Rings". The separate
"Show only icons and meters" preset also changes which panel contents are visible.

Panel budget previews and the live panel use the same regional decimal and
group separators. The minimal preset description lists spend budgets among
the text it hides.

Use each catalog's translated AI Insights name in connection results as well as
settings. French uses "jetons" for usage tokens and "fournisseur" for providers;
German uses "Anbieter" for providers. French, Spanish, and Brazilian Portuguese
use the feminine form for CLI, including update labels and instructions.
References to settings pages and source choices must match their translated
labels exactly. The provider-list suffix "enabled by default in CodexBar"
describes the initial setting. The switch shows whether the provider is
currently enabled.

Quota notifications insert a translated quota label such as "Session" or
"Requests". Choose wording that works with any gender or number. In the panel
settings, the quota selector applies to both capsules and rings.

Translate labels against their displayed values. "Code review remaining" labels
a remaining quota percentage, and "Included plan" labels usage included in a
plan. Neither describes a count of reviews or a separate included subscription.
The panel's "behind pace" message means the CLI predicts quota exhaustion before
reset (`willLastToReset === false`). Translate it as excessive consumption, not
as consumption below the expected pace.

## Terminology and references

Use this glossary for the named UI concepts. Dictionaries establish meaning
and spelling; the displayed control and its context determine the translation.
Keep the catalog's existing register and reuse translated labels in instructions.

| Concept | Italian | French | German | Spanish | Brazilian Portuguese |
| --- | --- | --- | --- | --- | --- |
| Quota | quota | quota | Kontingent | cuota | cota |
| Usage history | cronologia | historique | Verlauf | historial | histórico |
| Provider source | sorgente | source | Quelle | fuente | origem |
| Usage token | token | jeton | Token | token | token |

Italian loanwords such as account, provider and token retain their existing
invariant plurals. French AI privacy text uses "instruction" for a model prompt;
terminal and SSH prompts remain "invite". German uses Plasma's "Miniprogramm"
for the applet. Brazilian Portuguese provider-source controls use "origem"
throughout their labels, saved-state messages and instructions.

The following references were checked on 2026-11-14:

- Italian: [Treccani, quota](https://www.treccani.it/vocabolario/quota/)
  and [cronologia](https://www.treccani.it/vocabolario/cronologia/), plus
  [Accademia della Crusca on foreign plurals](https://accademiadellacrusca.it/it/consulenza/plurale-dei-forestierismi-non-adattati/8).
- French: OQLF/FranceTerme entries for
  [jeton](https://vitrinelinguistique.oqlf.gouv.qc.ca/fiche-gdt/fiche/26584108/jeton)
  and [instruction générative](https://vitrinelinguistique.oqlf.gouv.qc.ca/fiche-gdt/fiche/26577046/instruction-generative).
- German: [Duden, Kontingent](https://www.duden.de/rechtschreibung/Kontingent)
  and the [German Plasma handbook](https://docs.kde.org/stable_kf6/de/plasma-desktop/plasma-desktop/shortcuts.html)
  for the platform's Miniprogramm terminology.
- Spanish: [RAE, cuota](https://dle.rae.es/cuota).
- Brazilian Portuguese: [Michaelis, cota](https://michaelis.uol.com.br/moderno-portugues/busca/portugues-brasileiro/cota/).

Apply [KDE's text and label guidance](https://develop.kde.org/hig/text_and_labels/)
to context, action wording, full accessible names for shortened controls, and
space for longer translations. Use the
[Microsoft language guides](https://learn.microsoft.com/en-us/globalization/reference/microsoft-style-guides)
as supplementary grammar and usage references for these five locales. Keep
this applet's glossary and established register when applying those guides. The
[Lokalize handbook](https://docs.kde.org/stable_kf6/en/lokalize/lokalize/introduction.html)
describes glossary, translation-memory and QA support for catalog maintenance.

For popup messages, use short sentences, name the actor when it matters, and
give each recovery step its own sentence. Follow the writing rules in
[ASD-STE100 Issue 9](https://www.asd-ste100.org/about_STE.html) as guidance for
English. Apply the same clarity principles in each translation. Preserve the
distinctions between measured usage, estimates, and forecasts. A pace difference
uses percentage points, with singular and plural forms as required by the locale.

Install GNU gettext and Python 3 before running the commands below. Run them
from the repository root.

## Update a catalog

Regenerate the template after changing user-facing QML strings:

```sh
make translations
```

Merge the template into the language you are updating:

```sh
msgmerge --update --backup=none --no-fuzzy-matching po/it.po po/codexbar-plasma.pot
```

Edit the `msgstr` entries in `po/it.po` with a PO editor or text editor. Keep
`msgid` and `msgid_plural` unchanged. Source references above each entry point
to the QML that gives the message its context.

- Keep every `%1`, `%2`, and other numbered argument. You may reorder them.
- Translate every plural form, including short duration labels. Keep the
  language's `Plural-Forms` header accurate.
- Integer token, request, and point counts use plural messages. The separate
  `%1 tokens`, `%1 requests`, and `%1 points` entries format compact counts such
  as `1K` and `4.3B` (`4,3B` with a comma decimal mark). Keep those
  abbreviations in the numbered argument; do not
  treat the leading `1` as a singular count.
  `components/CostText.qml` owns these counts, cost-period and qualification
  labels, spend totals, and semantic legacy-dashboard text. Number formatting
  comes from the applet; free-form CLI labels keep their existing text.
- Keep CodexBar, provider brands, command names, paths, and URLs unchanged.
- Translate the `msgid "en"` entry whose context starts with "BCP 47 language
  tag of this translation" to the catalog's own tag, such as `it` or `pt-BR`.
  AI Insights writes in the language named there, so it must match the
  catalog's language exactly and never be left empty.
- Use short labels for the panel and tabs, and sentence case for actions.
  Check longer text in the popup.
- Resolve fuzzy entries and translate empty entries before submitting.

Run the catalog checks and build the distributable:

```sh
make check
make package
```

The build uses the plugin ID in `metadata.json` to name the catalog. For this
applet the path inside the archive is
`contents/locale/it/LC_MESSAGES/plasma_applet_app.codexbar.plasma.mo`.
Only the PO sources are committed. The generated catalogs are bundled with the
widget and need no separate system-wide installation. This follows the
[Plasma translation domain convention](https://develop.kde.org/docs/plasma/widget/translations-i18n/).

## Preview a translation

From a Plasma 6 graphical session, run a preview with synthetic data:

```sh
make smoke SMOKE_ARGS='--scenario localization-it'
```

Use `localization-fr`, `localization-de`, `localization-es`, or `localization-pt_BR`
for the other catalogs. Install or generate the corresponding UTF-8 locale first:
`it_IT.UTF-8`, `fr_FR.UTF-8`, `de_DE.UTF-8`, `es_ES.UTF-8`, or `pt_BR.UTF-8`.
The CI container generates all five locales.

The preview uses isolated settings and a private D-Bus session. It checks
translated overview and settings text, singular and plural forms, a provider's
pace summary, and session state/source labels. Count checks cover zero, one,
multiple items, compact values above the integer range, and cost summaries.
It saves a screenshot of the Sessions tab. It does not change your desktop
language or installed widget.
Review the screenshots for clipped labels and awkward wrapping.

## Add a language

Create a catalog from the current template. For example, for Dutch:

```sh
msginit --no-translator --locale=nl --input=po/codexbar-plasma.pot --output-file=po/nl.po
```

Set the `Language`, `Language-Team`, `Last-Translator`, `PO-Revision-Date`, and
`Plural-Forms` headers. Complete all translations and follow the checks above.
Packaging discovers `po/*.po` automatically.

Add a translated `Description[language]` to `metadata.json` for the widget
picker. Add the language to the catalog assertions in
`tests/test_translations.py`, the preview locale map in `scripts/smoke_popup.py`,
and the scenarios in `scripts/smoke/fixture_cli.py`. Supply expected popup and
plural labels in `scripts/smoke/Capture.qml` and generate the locale in
`scripts/install-ci-dependencies.sh`.

Include the PO file, metadata, checks, and updated language lists in one pull
request. Do not commit `.mo` files or change the CLI to translate its output.
