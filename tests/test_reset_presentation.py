"""Verify localized reset adapters, local dates, and live QML clock bindings."""

from datetime import datetime
import gettext
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from zoneinfo import ZoneInfo

ROOT = Path(__file__).resolve().parents[1]
WEEKDAY_CONTEXT = "Abbreviated weekday %1 and clock time %2, such as Wed 14:30"
DATE_CONTEXT = "Abbreviated month %1, day of the month %2 and clock time %3, such as Oct 7, 14:30"
sys.path.insert(0, str(ROOT / "scripts"))
sys.path.insert(0, str(ROOT / "scripts/lib"))
from compile_translations import compile_catalogs
from qml_surfaces import Surface


class ResetPresentationTests(unittest.TestCase):
    def test_translated_resets_follow_local_time_and_live_clock(self):
        applet = Surface("applet", ROOT)
        main = ROOT / "contents/ui/main.qml"
        applet.texts = {main: main.read_text()}
        applet.files = [main]
        signatures = {"resetText": "window, absolute", "resetLabel": "value", "resetTextForRow": "row"}
        adapters = "\n".join(f"function {name}({args}) {{ {applet.function_body(name)} }}"
                             for name, args in signatures.items())
        with tempfile.TemporaryDirectory(prefix="codexbar-reset-labels-") as temporary:
            directory = Path(temporary)
            compile_catalogs(directory / "locale")
            cases = []
            absolute_formats = {}
            for language in ("en", "it", "fr", "de", "es", "pt_BR"):
                catalog = gettext.translation("plasma_applet_app.codexbar.plasma", directory / "locale",
                                              languages=[language], fallback=language == "en")
                messages = {key: value for key, value in getattr(catalog, "_catalog", {}).items()
                            if isinstance(key, str)}

                def text(source, *values):
                    result = catalog.gettext(source)
                    for index, value in enumerate(values, 1):
                        result = result.replace("%" + str(index), str(value))
                    return result

                plurals = {source: {count: catalog.ngettext(source, source, count) for count in (1, 2, 59)}
                           for source in ("%1 min", "%1h", "%1d")}
                # The catalog orders the parts of an absolute reset; the C
                # locale supplies the names and the 24-hour clock.
                absolute_formats[language] = {
                    "weekday": catalog.pgettext(WEEKDAY_CONTEXT, "%1 %2"),
                    "date": catalog.pgettext(DATE_CONTEXT, "%1 %2, %3")}

                def plural(source, count):
                    return plurals[source][count].replace("%1", str(count))

                cases.append({"tag": language, "messages": messages, "plurals": plurals,
                              "rows": [
                                  {"offset": -1, "expected": text("now")},
                                  {"offset": 1, "expected": plural("%1 min", 1)},
                                  {"offset": 90000, "expected": plural("%1 min", 2)},
                                  {"offset": 3570000, "expected": plural("%1h", 1)},
                                  {"offset": 7200000, "expected": plural("%1h", 2)},
                                  {"offset": 9000000, "expected": text("%1h %2m", 2, 30)},
                                  {"offset": 86400000, "expected": plural("%1d", 1)},
                                  {"offset": 172800000, "expected": plural("%1d", 2)},
                                  {"offset": 90000000, "expected": text("%1d %2h", 1, 1)}],
                              "hour": plural("%1h", 1), "minutes": plural("%1 min", 59),
                              "unavailable": text("Reset time unavailable"),
                              "resetTemplate": catalog.gettext("Resets %1")})
            qml = '''import QtQuick
import QtTest
import "SOURCE_URL/ResetPresentation.js" as ResetPresentation
import "SOURCE_URL/PrivacyPresentation.js" as PrivacyPresentation
import "SOURCE_URL/ProviderNormalizer.mjs" as Normalizer
import "SOURCE_URL/components" as Components
TestCase {
    id: testCase
    name: "ResetAdapters"
    property var messages: ({})
    property var plurals: ({})
    property double panelClockMs: Date.UTC(2026, 8, 13, 12)
    property bool resetTimesShowAbsolute: false
    property bool privacyMode: false
    property var row: null
    readonly property string observedReset: resetTextForRow(row)
    function i18n(source) {
        var result = messages[source] || source;
        for (var i = 1; i < arguments.length; i++)
            result = result.replace("%" + i, String(arguments[i]));
        return result;
    }
    function i18np(one, many, count) {
        return plurals[one][count].replace("%1", String(count));
    }
    function i18nc(context, source) {
        var result = messages[context + "\u0004" + source] || source;
        for (var i = 2; i < arguments.length; i++)
            result = result.replace("%" + (i - 1), String(arguments[i]));
        return result;
    }
    Components.TimeLabels {
        id: timeLabels
    }
    Components.UsageWindowText {
        id: usageWindowText
        dateLabels: timeLabels
        function i18n() { return testCase.i18n.apply(testCase, arguments); }
        function i18np(one, many, count) { return testCase.i18np(one, many, count); }
    }
    ADAPTERS
    function test_resets_data() { return RESET_CASES; }
    function test_resets(data) {
        row = null;
        messages = data.messages;
        plurals = data.plurals;
        resetTimesShowAbsolute = false;
        privacyMode = false;
        panelClockMs = Date.UTC(2026, 8, 13, 12);
        for (var reset of data.rows)
            compare(resetText({resetsAt: panelClockMs + reset.offset}, false), reset.expected);
        for (var absolute of ABSOLUTE_CASES[data.tag])
            compare(resetText({resetsAt: absolute.timestamp}, true), absolute.expected, absolute.timestamp);
        compare(resetLabel("Resets2h30m"), data.resetTemplate.replace("%1", "2h 30m"));
        compare(resetLabel("Resets unknown future text"), "unknown future text");

        row = {resetsAt: "2026-09-13T13:00:00Z", resetDescription: "stale description"};
        compare(observedReset, data.resetTemplate.replace("%1", data.hour));
        panelClockMs += 60000;
        compare(observedReset, data.resetTemplate.replace("%1", data.minutes));
        privacyMode = true;
        compare(observedReset, data.resetTemplate.replace("%1", data.minutes));
        resetTimesShowAbsolute = true;
        compare(observedReset, data.resetTemplate.replace("%1", ABSOLUTE_CASES[data.tag][0].expected));
        compare(row.resetDescription, "stale description");
        row = {resetsAt: ABSOLUTE_CASES[data.tag][3].timestamp};
        compare(observedReset, data.resetTemplate.replace("%1", ABSOLUTE_CASES[data.tag][3].expected));
        row = {resetDescription: "Synthetic fallback"};
        compare(observedReset, "");
        privacyMode = false;
        compare(observedReset, "Synthetic fallback");
        panelClockMs = Date.UTC(2026, 8, 13, 12);
        resetTimesShowAbsolute = false;
        row = {dataConfidence: "percentOnly", resetsAt: "2026-09-13T13:00:00Z"};
        compare(observedReset, data.resetTemplate.replace("%1", data.hour));
        panelClockMs += 60000;
        compare(observedReset, data.resetTemplate.replace("%1", data.minutes));
        privacyMode = true;
        compare(observedReset, data.resetTemplate.replace("%1", data.minutes));
        row = {dataConfidence: "percentOnly", hasPercent: true, usedPercent: 0, leftPercent: 100};
        compare(observedReset, data.unavailable);
        privacyMode = false;
        compare(observedReset, data.unavailable);
        row = {dataConfidence: "percentOnly", hasPercent: true, usedPercent: 0, leftPercent: 100, resetDescription: "Synthetic fallback"};
        compare(observedReset, "Synthetic fallback");
        row = {dataConfidence: "percentOnly", hasPercent: true, usedPercent: 0, leftPercent: 100, reset: "Legacy reset"};
        compare(observedReset, "Legacy reset");
        for (var confidence of ["exact", "estimated", "unknown", "", undefined]) {
            row = {dataConfidence: confidence, hasPercent: true, usedPercent: 0, leftPercent: 100};
            compare(observedReset, "");
        }
        row = {dataConfidence: "percentOnly", hasPercent: false};
        compare(observedReset, "");
        for (var confidence of ["estimated", "unknown", "future-value"]) {
            row = {dataConfidence: confidence, resetsAt: "2026-09-13T13:00:00Z"};
            compare(observedReset, "");
        }
        privacyMode = false;
        row = {reset: "Legacy reset"};
        compare(observedReset, "Legacy reset");
        row = null;
    }
}
'''.replace("SOURCE_URL", (ROOT / "contents/ui").as_uri()).replace("ADAPTERS", adapters)
            qml = qml.replace("RESET_CASES", json.dumps(cases))
            for timezone in ("UTC", "Europe/Rome", "America/Los_Angeles"):
                with self.subTest(timezone=timezone):
                    # A weekday names one date only within the next six days
                    # of the 2026-09-13T12:00Z clock. A monthly reset, or a
                    # weekly one on today's weekday, also needs its date.
                    zone = ZoneInfo(timezone)
                    today = datetime(2026, 9, 13, 12, tzinfo=ZoneInfo("UTC")).astimezone(zone).date()
                    dates = ["2026-09-13T13:00:00Z", "2026-09-19T20:00:00Z", "2026-09-20T13:00:00Z",
                             "2026-10-03T13:00:00Z", "2026-03-08T10:30:00Z", "2026-11-01T09:30:00Z"]
                    absolute = {}
                    for language, formats in absolute_formats.items():
                        absolute[language] = []
                        for value in dates:
                            local = datetime.fromisoformat(value.replace("Z", "+00:00")).astimezone(zone)
                            weekday = 0 <= (local.date() - today).days <= 6
                            if weekday:
                                parts = (local.strftime("%a"), local.strftime("%H:%M"))
                            else:
                                parts = (local.strftime("%b"), str(local.day), local.strftime("%H:%M"))
                            expected = formats["weekday" if weekday else "date"]
                            for index, part in enumerate(parts, 1):
                                expected = expected.replace("%" + str(index), part)
                            absolute[language].append({"timestamp": value, "expected": expected})
                    fixture = directory / "tst_reset_adapters.qml"
                    fixture.write_text(qml.replace("ABSOLUTE_CASES", json.dumps(absolute)))
                    result = subprocess.run(
                        [os.environ.get("QMLTESTRUNNER", "/usr/lib/qt6/bin/qmltestrunner"), "-input", str(fixture)],
                        env={**os.environ, "TZ": timezone, "LANG": "C.UTF-8", "LC_ALL": "C.UTF-8",
                             "QT_QPA_PLATFORM": "offscreen", "QT_QUICK_BACKEND": "software"},
                        capture_output=True, text=True, timeout=30)
                    output = result.stdout + result.stderr
                    self.assertEqual(result.returncode, 0, output)
                    self.assertNotIn("SKIP", output)
                    self.assertNotIn("QWARN", output)


if __name__ == "__main__":
    unittest.main()
