"""Run the owning QML label adapters against compiled catalogs without Plasma."""

import gettext
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))
sys.path.insert(0, str(ROOT / "scripts/lib"))
from compile_translations import compile_catalogs
from qml_surfaces import Surface


def _plural_examples(catalog):
    plural_examples = (
        ("%1 token", "%1 tokens", (0, 1, 2, 50, 999)),
        ("%1 request", "%1 requests", (0, 1, 2, 50, 999)),
        ("%1 point", "%1 points", (0, 1, 2, 50, 999)),
        ("Last %1 day", "Last %1 days", (1, 7, 30)),
        ("%1 percentage point above expected", "%1 percentage points above expected", (1, 13)),
        ("%1 percentage point below expected", "%1 percentage points below expected", (1, 3)),
    )
    return {
        one: {count: catalog.ngettext(one, many, count) for count in counts}
        for one, many, counts in plural_examples
    }


class LocalizedCliLabelTests(unittest.TestCase):
    def test_session_pace_and_count_adapters_use_each_catalog(self):
        applet = Surface("applet", ROOT)
        main = ROOT / "contents/ui/main.qml"
        applet.texts = {main: main.read_text()}
        applet.files = [main]
        signatures = {"capitalize": "value",
                      "paceSummaryPartsText": "parts",
                      "paceEtaText": "seconds",
                      "usageCountText": "value, unit",
                      "dashboardPartText": "part"}
        adapters = "\n".join(f"function {name}({args}) {{ {applet.function_body(name)} }}"
                             for name, args in signatures.items())
        expected = {
            "en": ["Active", "Idle", "Running", "Working", "Desktop app", "Command line",
                   "13 percentage points above expected · Expected usage so far: 30% · Usage may reach the limit in 1 hour"],
            "it": ["Attiva", "Inattiva", "In esecuzione", "Al lavoro", "Applicazione desktop",
                   "Riga di comando", "13 punti percentuali sopra il previsto · Utilizzo previsto finora: 30% · L’utilizzo potrebbe raggiungere il limite tra 1 ora"],
            "fr": ["Active", "Inactive", "En cours", "Au travail", "Application de bureau",
                   "Ligne de commande", "13 points de pourcentage au-dessus de la prévision · Utilisation prévue à ce stade : 30 % · L’utilisation peut atteindre la limite dans 1 heure"],
            "de": ["Aktiv", "Inaktiv", "Wird ausgeführt", "In Bearbeitung", "Desktop-Anwendung",
                   "Befehlszeile", "13 Prozentpunkte über dem Soll · Derzeit erwartete Nutzung: 30 % · Die Nutzung könnte das Limit in 1 Stunde erreichen"],
            "es": ["Activa", "Inactiva", "En ejecución", "Trabajando", "Aplicación de escritorio",
                   "Línea de comandos", "13 puntos porcentuales por encima de lo previsto · Uso previsto hasta ahora: 30 % · El uso podría alcanzar el límite en 1 hora"],
            "pt_BR": ["Ativa", "Inativa", "Em execução", "Trabalhando", "Aplicativo de desktop",
                      "Linha de comando", "13 pontos percentuais acima do previsto · Uso previsto até agora: 30% · O uso pode atingir o limite em 1 hora"],
        }
        count_labels = {
            "en": [["token", "tokens"], ["request", "requests"], ["point", "points"]],
            "it": [["token", "token"], ["richiesta", "richieste"], ["punto", "punti"]],
            "fr": [["jeton", "jetons"], ["requête", "requêtes"], ["point", "points"]],
            "de": [["Token", "Tokens"], ["Anfrage", "Anfragen"], ["Punkt", "Punkte"]],
            "es": [["token", "tokens"], ["solicitud", "solicitudes"], ["punto", "puntos"]],
            "pt_BR": [["token", "tokens"], ["requisição", "requisições"], ["ponto", "pontos"]],
        }
        with tempfile.TemporaryDirectory(prefix="codexbar-localized-labels-") as temporary:
            directory = Path(temporary)
            compile_catalogs(directory / "locale")
            cases = []
            for language, labels in expected.items():
                catalog = gettext.translation("plasma_applet_app.codexbar.plasma", directory / "locale",
                                              languages=[language], fallback=language == "en")
                messages = {key: value for key, value in getattr(catalog, "_catalog", {}).items() if isinstance(key, str)}
                messages["%1 hour"] = catalog.ngettext("%1 hour", "%1 hours", 1)

                def translated(source, *values):
                    result = catalog.gettext(source)
                    for index, value in enumerate(values, 1):
                        result = result.replace("%" + str(index), str(value))
                    return result

                def plural(one, many, count):
                    return catalog.ngettext(one, many, count).replace("%1", str(count))

                plural_messages = _plural_examples(catalog)
                duration_rows = []
                for seconds, unit, count in (
                    (0.1, "minute", 1), (29, "minute", 1), (89, "minute", 1),
                    (90, "minute", 2), (3569, "minute", 59), (3570, "hour", 1),
                    (5369, "hour", 1), (5370, "hour", 2),
                    (170969, "hour", 47), (170970, "day", 2),
                    (172800, "day", 2), (604800, "day", 7), ("3600", "hour", 1),
                ):
                    source = "%1 " + unit
                    plural_messages.setdefault(source, {})[count] = catalog.ngettext(
                        source, source + "s", count)
                    duration_rows.append({"seconds": seconds, "expected":
                        plural_messages[source][count].replace("%1", str(count))})
                cases.append({"tag": language, "messages": messages, "labels": labels,
                              "plurals": plural_messages, "counts": count_labels[language],
                              "durations": duration_rows, "singularZero": language in ("fr", "pt_BR"),
                              "confidence": {
                                  "estimated": translated("%1 (estimated)", translated("%1% %2", 95, translated("used"))),
                                  "unknown": translated("%1 (confidence unknown)", translated("%1% %2", 95, translated("used"))),
                                  "percentOnly": translated("%1% %2", 95, translated("used")),
                                  "note": translated("This value is a usage estimate. It does not show a measured account quota."),
                                  "unknownNote": translated("The widget cannot verify this usage or the account quota."),
                                  "limitedNote": "",
                              },
                              "periods": {
                                  "month": translated("Month to date"),
                                  "all": translated("All history"),
                                  "rolled": plural("Last %1 day", "Last %1 days", 30),
                                  "staticFallback": translated("Last 30 days"),
                                  "today": translated("Today"),
                                  "week": plural("Last %1 day", "Last %1 days", 7),
                                  "estimated": translated("%1 (estimated)", "$1.00"),
                                  "partial": translated("%1 (partial)", "$1.00"),
                                  "approximate": translated("%1 (approximate)", "$1.00"),
                              }})
            # The real Plasma/KI18n domain lookup is covered by the graphical
            # smoke scenario. Here only that lookup is replaced with GNU gettext.
            qml = '''import QtQuick
import QtTest
import PACE_PATH as PacePresentation
import PRIVACY_PATH as PrivacyPresentation
import COST_PATH as CostAmounts
import COMPONENTS_PATH as Components
TestCase {
    id: testCase
    name: "LocalizedCliLabels"
    property var messages: ({})
    property var pluralMessages: ({})
    property bool privacyMode: false
    function i18n(source) {
        var text = messages[source] || source;
        for (var i = 1; i < arguments.length; i++)
            text = text.replace("%" + i, String(arguments[i]));
        return text;
    }
    function i18np(one, many, count) {
        if (pluralMessages[one])
            return pluralMessages[one][count].replace("%1", String(count));
        return i18n(count === 1 ? one : many, count);
    }
    Components.UsageWindowText {
        id: usageWindowText
        function i18n() { return testCase.i18n.apply(testCase, arguments); }
        function i18np(one, many, count) { return testCase.i18np(one, many, count); }
    }
    Components.CostText {
        id: costText
        numberFormat: CostAmounts.numberFormat(",", ".")
        function i18n() { return testCase.i18n.apply(testCase, arguments); }
        function i18np(one, many, count) { return testCase.i18np(one, many, count); }
    }
    ADAPTERS
    Components.SessionLabels {
        id: sessionLabels
        applet: testCase
        function i18n() { return testCase.i18n.apply(testCase, arguments) }
    }
    function test_labels_data() { return CASES; }
    function test_labels(row) {
        privacyMode = false;
        messages = row.messages;
        pluralMessages = row.plurals;
        for (var duration of row.durations)
            compare(paceEtaText(duration.seconds), duration.expected, String(duration.seconds));
        for (var invalid of [null, false, 0, -1, "invalid", NaN, Infinity, -Infinity])
            compare(paceEtaText(invalid), i18n("now"));
        var estimate = {hasPercent: true, usedPercent: 95, leftPercent: 5, dataConfidence: "estimated"};
        compare(usageWindowText.percentText(estimate, true), row.confidence.estimated);
        compare(usageWindowText.confidenceText(estimate), row.confidence.note);
        estimate.dataConfidence = "unknown";
        compare(usageWindowText.percentText(estimate, true), row.confidence.unknown);
        compare(usageWindowText.confidenceText(estimate), row.confidence.unknownNote);
        estimate.dataConfidence = "percentOnly";
        compare(usageWindowText.percentText(estimate, true), row.confidence.percentOnly);
        compare(usageWindowText.confidenceText(estimate), row.confidence.limitedNote);
        var units = ["tokens", "requests", "points"];
        for (var u = 0; u < units.length; u++) {
            var singular = row.counts[u][0];
            var plural = row.counts[u][1];
            compare(usageCountText(0, units[u]), "0 " + (row.singularZero ? singular : plural));
            compare(usageCountText(1, units[u]), "1 " + singular);
            compare(usageCountText(2, units[u]), "2 " + plural);
            compare(usageCountText(50, units[u]), "50 " + plural);
            compare(usageCountText(999, units[u]), "999 " + plural);
            compare(usageCountText(1.4, units[u]), "1 " + singular);
            compare(usageCountText(1.6, units[u]), "2 " + plural);
            compare(usageCountText(999.6, units[u]), "1K " + plural);
            compare(usageCountText(1000000000, units[u]), "1B " + plural);
            compare(usageCountText(4294967297, units[u]), "4.3B " + plural);
            compare(usageCountText(NaN, units[u]), "- " + plural);
            compare(dashboardPartText({kind: units[u], value: 1}), "1 " + singular);
        }
        compare(dashboardPartText({kind: "text", value: "Future label"}), "Future label");
        compare(costText.costHistoryWindowLabel({period: "month-to-date", historyDays: 7}, 26), row.periods.month);
        compare(costText.costHistoryWindowLabel({period: "all"}, 365), row.periods.all);
        compare(costText.costHistoryWindowLabel({period: "quarter"}, 30), row.periods.rolled);
        compare(costText.costHistoryWindowLabel(null, 0), row.periods.staticFallback);
        compare(costText.costHistoryWindowLabel(null, 1), row.periods.today);
        compare(costText.costHistoryWindowLabel({historyDays: 7}, 30), row.periods.week);
        compare(costText.qualifiedCostValue("$1.00", "estimated"), row.periods.estimated);
        compare(costText.qualifiedCostValue("$1.00", "partial"), row.periods.partial);
        compare(costText.qualifiedCostValue("$1.00", "approximate"), row.periods.approximate);
        compare(costText.qualifiedCostValue("$1.00", "plain"), "$1.00");
        compare(costText.qualifiedCostValue("$1.00", "future-mode"), "$1.00");
        var states = ["active", "idle", "running", "working"];
        for (var i = 0; i < states.length; i++)
            compare(sessionLabels.sessionStateText(states[i]), row.labels[i]);
        compare(sessionLabels.sessionStateText(""), i18n("Unknown"));
        compare(sessionLabels.sessionStateText("unknown"), i18n("Unknown"));
        compare(sessionLabels.sessionStateText("futureState"), "FutureState");
        compare(sessionLabels.sessionSourceText("desktopApp"), row.labels[4]);
        compare(sessionLabels.sessionSourceText("cli"), row.labels[5]);
        compare(sessionLabels.sessionSourceText("ide"), "IDE");
        compare(sessionLabels.sessionSourceText("unknown"), i18n("Unknown"));
        compare(sessionLabels.sessionSourceText("futureSource"), "futureSource");
        compare(sessionLabels.sessionSubtitle({provider: "", dialect: "", host: "workstation", source: "desktopApp"}, true),
            "workstation \u00b7 " + row.labels[4]);
        compare(sessionLabels.sessionSubtitle({provider: "", dialect: "", host: "workstation", source: "desktopApp"}, false),
            row.labels[4]);
        compare(sessionLabels.sessionSubtitle({provider: "pi", dialect: "omp", host: "", source: "cli"}, false),
            "OMP \u00b7 " + row.labels[5]);
        compare(sessionLabels.sessionSubtitle({provider: "", dialect: "future", host: "", source: "ide"}, false),
            "future \u00b7 IDE");
        compare(paceSummaryPartsText(PacePresentation.summaryParts({stage: "ahead", deltaPercent: 13, expectedUsedPercent: 30,
            willLastToReset: false, etaSeconds: 3600, summary: "English summary"})), row.labels[6]);
        compare(paceSummaryPartsText(PacePresentation.summaryParts({stage: "onTrack", willLastToReset: true})),
            i18n("Usage is close to expected") + " \u00b7 " + i18n("The quota should last until reset"));
        compare(paceSummaryPartsText(PacePresentation.summaryParts({stage: "behind", deltaPercent: -3})),
            i18np("%1 percentage point below expected", "%1 percentage points below expected", 3));
        compare(paceSummaryPartsText(PacePresentation.summaryParts({stage: "ahead", deltaPercent: 1})),
            i18np("%1 percentage point above expected", "%1 percentage points above expected", 1));
        compare(paceSummaryPartsText(PacePresentation.summaryParts({stage: "behind", deltaPercent: -1})),
            i18np("%1 percentage point below expected", "%1 percentage points below expected", 1));
        compare(paceSummaryPartsText(PacePresentation.summaryParts({willLastToReset: false, etaSeconds: 0})), i18n("Usage may reach the limit now"));
        compare(paceSummaryPartsText(PacePresentation.summaryParts({summary: "Legacy forecast"})), "Legacy forecast");
        compare(paceSummaryPartsText(PacePresentation.summaryParts(null)), "");
        privacyMode = true;
        compare(sessionLabels.sessionStateText("futureState"), i18n("Unknown"));
        compare(sessionLabels.sessionSourceText("futureSource"), i18n("Unknown"));
        compare(sessionLabels.sessionSubtitle({provider: "", dialect: "", host: "workstation", source: "desktopApp"}, true),
            row.labels[4]);
        compare(sessionLabels.sessionSubtitle({provider: "", dialect: "future", host: "", source: "desktopApp"}, false),
            row.labels[4]);
    }
}
'''
            fixture = directory / "tst_labels.qml"
            fixture.write_text(qml.replace("PACE_PATH", json.dumps((ROOT / "contents/ui/PacePresentation.js").as_uri()))
                               .replace("PRIVACY_PATH", json.dumps((ROOT / "contents/ui/PrivacyPresentation.js").as_uri()))
                               .replace("COST_PATH", json.dumps((ROOT / "contents/ui/CostAmounts.mjs").as_uri()))
                               .replace("COMPONENTS_PATH", json.dumps((ROOT / "contents/ui/components").as_uri()))
                               .replace("ADAPTERS", adapters).replace("CASES", json.dumps(cases)), encoding="utf-8")
            result = subprocess.run(
                [os.environ.get("QMLTESTRUNNER", "/usr/lib/qt6/bin/qmltestrunner"), "-input", str(fixture)],
                env={**os.environ, "QT_QPA_PLATFORM": "offscreen", "QT_QUICK_BACKEND": "software"},
                capture_output=True, text=True, timeout=30)
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)


if __name__ == "__main__":
    unittest.main()
