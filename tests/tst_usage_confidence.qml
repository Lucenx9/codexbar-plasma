import QtQuick
import QtTest
import "../contents/ui/ProviderSnapshot.js" as Snapshot
import "../contents/ui/ProviderAutoSelect.js" as AutoSelect
import "../contents/ui/PrivacyPresentation.js" as Privacy
import "../contents/ui/UsageCache.js" as Cache
import "../contents/ui/PanelDisplay.js" as PanelDisplay
import "../contents/ui/PanelRules.js" as PanelRules
import "../contents/ui/NotificationPlanner.js" as Notifications
import "../contents/ui/AiInsightsSnapshot.js" as Insights
import "../contents/ui/components" as Components

TestCase {
    name: "UsageConfidence"
    readonly property double nowMs: Date.parse("2026-10-14T12:00:00Z")
    readonly property string context: "0123456789abcdef0123456789abcdef"

    Components.UsageWindowText {
        id: text
    }
    Components.PanelText {
        id: panelText
    }

    function i18n(source) {
        for (var i = 1; i < arguments.length; i++)
            source = source.replace("%" + i, String(arguments[i]));
        return source;
    }

    function i18np(one, many, count) {
        return i18n(count === 1 ? one : many, count);
    }

    function provider(confidence, percent) {
        var input = {
            provider: "opencodego",
            source: "local",
            usage: {
                dataConfidence: confidence,
                updatedAt: new Date(nowMs).toISOString(),
                primary: {
                    usedPercent: percent,
                    windowMinutes: 300,
                    resetsAt: "2026-10-14T14:00:00Z"
                }
            },
            pace: {
                primary: {
                    expectedUsedPercent: 30,
                    willLastToReset: false,
                    etaSeconds: 60
                }
            }
        };
        if (confidence === "" || confidence === undefined) {
            delete input.usage.dataConfidence;
        }
        var result = Snapshot.normalize(input, nowMs);
        result.error = "";
        result.primaryRow = result.rows[0];
        return result;
    }

    function test_textQualifiesEstimatesAndUnknownConfidence() {
        var row = provider("estimated", 95).rows[0];
        compare(text.percentText(row, true), "95% used (estimated)");
        compare(text.percentText(row, false), "5% left (estimated)");
        compare(panelText.displayText(row, "percent", "", ""), "95% used (estimated)");
        compare(panelText.displayText(row, "both", "", ""), "95% used (estimated)");
        compare(text.confidenceText(row), "This value is a usage estimate. It does not show a measured account quota.");
        row.dataConfidence = "unknown";
        compare(text.percentText(row, true), "95% used (confidence unknown)");
        verify(text.confidenceText(row).length > 0);
        for (var confidence of ["", "exact", undefined]) {
            row.dataConfidence = confidence;
            compare(text.percentText(row, true), "95% used");
            compare(text.confidenceText(row), "");
        }
        row.hasPercent = false;
        compare(text.percentText(row, true), "");
        compare(text.percentText(null, true), "");
    }

    function test_claudePercentOnlyKeepsPercentagesPlain() {
        var input = {provider: "claude", source: "claude", usage: {
            dataConfidence: "percentOnly",
            primary: {usedPercent: 0, windowMinutes: 300, resetsAt: null},
            secondary: {usedPercent: 100, windowMinutes: 10080, resetsAt: "2026-10-15T22:00:00Z"}
        }};
        var item = Snapshot.normalize(input, nowMs);
        compare(item.dataConfidence, "percentOnly");
        compare(text.percentText(item.rows[0], false), "100% left");
        compare(text.percentText(item.rows[1], false), "0% left");
        compare(text.confidenceText(item.rows[0]), "");
        compare(text.confidenceText(item.rows[1]), "");
        item.title = "Claude";
        var note = "The source provides usage percentages; some details may be unavailable.";
        compare(panelText.providerToolTipText(item, "Session: 100% left. Weekly: 0% left"),
            "Claude: Session: 100% left. Weekly: 0% left. " + note);
        panelText.showCredits = true;
        item.credits = 10;
        compare(panelText.providerToolTipText(item, "Quota"), "Claude: Quota. 10cr. " + note);
        panelText.showCredits = false;
        for (var confidence of ["exact", "estimated", "unknown", ""]) {
            item.dataConfidence = confidence;
            verify(panelText.providerToolTipText(item, "Quota").indexOf(note) < 0);
        }
        compare(panelText.displayText(item.rows[1], "percent", "", ""), "100% used");
        for (var row of item.rows) {
            compare(row.dataConfidence, "percentOnly");
            verify(!row.paceKnown);
        }
        compare(item.rows[0].resetsAt, "");
        compare(item.rows[1].resetsAt, input.usage.secondary.resetsAt);
        compare(text.resetText(item.rows[1], nowMs, false), "1d 10h");
        compare(PanelDisplay.rowForMode(item.rows, "resetTime"), item.rows[1]);
    }

    function degradedConfidence_data() {
        return [
            {tag: "estimated", confidence: "estimated"},
            {tag: "percent-only", confidence: "percentOnly"},
            {tag: "unknown", confidence: "unknown"}
        ];
    }

    function test_claudeReportedPaceSurvivesLimitedDetail() {
        var item = Snapshot.normalize({provider: "claude", source: "claude", usage: {
            dataConfidence: "percentOnly",
            secondary: {usedPercent: 80, windowMinutes: 10080, resetsAt: "2026-10-18T12:00:00Z"}
        }, pace: {secondary: {stage: "farAhead", deltaPercent: 37, expectedUsedPercent: 43,
            willLastToReset: false, etaSeconds: 64800}}}, nowMs);
        var row = item.rows[0];
        verify(row.paceKnown);
        compare(row.pacePercent, 43);
        compare(row.paceEtaSeconds, 64800);
        compare(text.paceSummaryPartsText(row.paceParts), "37 percentage points above expected · Expected usage so far: 43% · Usage may reach the limit in 18 hours");
        compare(panelText.paceText(row), "43% used, behind pace");
        for (var mode of ["pace", "resetTime", "runOut"])
            compare(PanelDisplay.rowForMode(item.rows, mode), row);
        compare(AutoSelect.usedPercent(item), -1);
        for (var condition of ["usageAtLeast", "resetWithin", "runOut"])
            verify(!PanelRules.matches({condition: condition, resetMinutes: 10080}, row, nowMs));
    }

    function test_estimatesCannotWinAutomaticQuotaSelection_data() { return degradedConfidence_data(); }
    function test_estimatesCannotWinAutomaticQuotaSelection(data) {
        var estimated = provider(data.confidence, 95);
        var measured = provider("exact", 50);
        measured.provider = "codex";
        var before = JSON.stringify(estimated);
        compare(AutoSelect.usedPercent(estimated), -1);
        compare(AutoSelect.bestIndex([estimated, measured]), 1);
        compare(AutoSelect.bestIndex([measured, estimated]), 0);
        estimated.providerCost = {
            percentUsed: 100
        };
        compare(AutoSelect.usedPercent(estimated), -1);
        estimated.providerCost = null;
        estimated.rows[0].dataConfidence = "unknown";
        compare(AutoSelect.usedPercent(estimated), -1);
        estimated.rows[0].dataConfidence = data.confidence;
        // Provider status remains independent of usage confidence.
        estimated.statusSeverity = "critical";
        measured.rows[0].usedPercent = 0;
        compare(AutoSelect.bestIndex([measured, estimated]), 1);
        estimated.statusSeverity = "";
        compare(JSON.stringify(estimated), before);
        for (var confidence of ["exact", undefined]) {
            estimated.rows[0].dataConfidence = confidence;
            compare(AutoSelect.usedPercent(estimated), 95);
        }
    }

    function test_panelDetailsRespectConfidence_data() { return degradedConfidence_data(); }
    function test_panelDetailsRespectConfidence(data) {
        var row = provider(data.confidence, 95).rows[0];
        // Guards also protect adapters fed older in-memory rows.
        row.pacePercent = 30;
        row.paceOnTop = false;
        row.paceEtaSeconds = 60;
        row.resetsAt = "2026-10-14T14:00:00Z";
        row.resetDescription = "Synthetic reset";
        compare(PanelDisplay.rowForMode([row], "percent"), row);
        compare(PanelDisplay.meterRows([row], "auto"), [row]);
        compare(PanelDisplay.rowForMode([row], "resetTime"), data.confidence === "percentOnly" ? row : null);
        for (var mode of ["pace", "runOut"])
            compare(PanelDisplay.rowForMode([row], mode), data.confidence === "percentOnly" ? row : null);
        verify(PanelRules.matches({
            condition: "always"
        }, row, nowMs));
        for (var condition of ["usageAtLeast", "resetWithin", "runOut"])
            verify(!PanelRules.matches({
                condition: condition,
                resetMinutes: 180
            }, row, nowMs));
        row.dataConfidence = "exact";
        verify(PanelRules.matches({
            condition: "usageAtLeast"
        }, row, nowMs));
        verify(PanelRules.matches({
            condition: "resetWithin",
            resetMinutes: 180
        }, row, nowMs));
        verify(PanelRules.matches({
            condition: "runOut"
        }, row, nowMs));
    }

    function test_privacyRetentionAndRestartKeepConfidence_data() {
        return [
            {
                tag: "estimated",
                confidence: "estimated"
            },
            {
                tag: "percent-only",
                confidence: "percentOnly"
            },
            {
                tag: "unknown",
                confidence: "unknown"
            },
            {
                tag: "exact",
                confidence: "exact"
            },
            {
                tag: "legacy",
                confidence: ""
            }
        ];
    }
    function test_privacyRetentionAndRestartKeepConfidence(data) {
        var item = provider(data.confidence, 95);
        var before = JSON.stringify(item);
        var privateItem = Privacy.provider(item, true, {
            title: "Provider",
            usage: "Usage",
            rowLabels: []
        });
        compare(privateItem.dataConfidence, data.confidence);
        compare(privateItem.rows[0].dataConfidence, data.confidence);
        var reset = item.rows[0].resetsAt ? new Date(item.rows[0].resetsAt).toISOString() : "";
        compare(privateItem.rows[0].resetsAt, reset);
        var fresh = Cache.reconcile([], [item], nowMs);
        var retained = Cache.reconcile(fresh, [
            {
                provider: item.provider,
                error: "Synthetic failure",
                rows: []
            }
        ], nowMs + 1);
        compare(retained[0].rows[0].dataConfidence, data.confidence);
        var encoded = Cache.encode(fresh, context, nowMs);
        verify(encoded.length > 0);
        var decoded = Cache.decode(encoded, context, nowMs);
        compare(decoded[0].usage.dataConfidence, data.confidence || undefined);
        compare(Snapshot.normalize(decoded[0], nowMs).rows[0].dataConfidence, data.confidence);
        compare(Snapshot.normalize(decoded[0], nowMs).rows[0].resetsAt, reset);
        var hostile = JSON.parse(encoded);
        hostile.snapshots[0].dataConfidence = {
            secret: "private-token"
        };
        var sanitized = Cache.decode(JSON.stringify(hostile), context, nowMs);
        compare(sanitized[0].usage.dataConfidence, "unknown");
        verify(JSON.stringify(sanitized).indexOf("private-token") < 0);
        hostile.snapshots[0].dataConfidence = "";
        var empty = Cache.decode(JSON.stringify(hostile), context, nowMs);
        compare(empty[0].usage.dataConfidence, "unknown");
        compare(Snapshot.normalize(empty[0], nowMs).rows[0].dataConfidence, "unknown");
        var saved = JSON.parse(encoded).snapshots[0];
        compare(Object.prototype.hasOwnProperty.call(saved, "dataConfidence"), data.confidence.length > 0);
        delete hostile.snapshots[0].dataConfidence;
        compare(Cache.decode(JSON.stringify(hostile), context, nowMs)[0].usage.dataConfidence, undefined);
        compare(JSON.stringify(item), before);
    }

    function observation(confidence, used, level, pace, severity) {
        return {
            providerID: "opencodego",
            scopeID: "account",
            statusActive: !!severity,
            statusSeverity: severity || "",
            statusIncidentKey: severity ? "incident" : "",
            rows: [
                {
                    lane: "primary",
                    dataConfidence: confidence,
                    hasPercent: true,
                    usedPercent: used,
                    quotaLevel: level,
                    paceKnown: true,
                    paceActive: pace
                }
            ]
        };
    }

    function test_firstExactQuotaAfterDegradedReadingsPrimesSilently_data() {
        var cases = [];
        for (var confidence of ["percentOnly", "estimated", "unknown"])
            for (var mode of ["prime", "observe"])
                cases.push({tag: confidence + "-" + mode, confidence: confidence, mode: mode});
        return cases;
    }
    function test_firstExactQuotaAfterDegradedReadingsPrimesSilently(data) {
        var options = {mode: data.mode, quotaEnabled: true, paceEnabled: true,
            resetEnabled: true, statusEnabled: true};
        var first = Notifications.transition([observation(data.confidence, 95, "", false)], {}, options);
        compare(first.intents.length, 0);
        options.mode = "observe";
        var exact = Notifications.transition([observation("exact", 95, "major", true)], first.nextMemo, options);
        compare(exact.intents.length, 0);
        var recovered = Notifications.transition([observation("exact", 10, "", false)], exact.nextMemo, options);
        var risen = Notifications.transition([observation("exact", 95, "major", true)], recovered.nextMemo, options);
        compare(risen.intents.map(function(intent) { return intent.kind; }), ["quota", "pace"]);
    }

    function test_estimatesNeitherNotifyNorArmOrConsumeQuotaTransitions_data() {
        return degradedConfidence_data();
    }
    function test_estimatesNeitherNotifyNorArmOrConsumeQuotaTransitions(data) {
        var options = {
            mode: "prime",
            quotaEnabled: true,
            paceEnabled: true,
            resetEnabled: true,
            statusEnabled: true
        };
        var primed = Notifications.transition([observation(data.confidence, 95, "major", true)], {}, options);
        options.mode = "observe";
        var next = Notifications.transition([observation(data.confidence, 0, "", false)], primed.nextMemo, options);
        compare(next.intents.length, 0);
        next = Notifications.transition([observation(data.confidence, 95, "major", true)], next.nextMemo, options);
        compare(next.intents.length, 0);
        // Switching from a measured near-limit observation to an estimated zero
        // must not announce a reset or leave its measured reset armed.
        options.mode = "prime";
        primed = Notifications.transition([observation("exact", 95, "major", true)], {}, options);
        options.mode = "observe";
        next = Notifications.transition([observation(data.confidence, 0, "", false)], primed.nextMemo, options);
        compare(next.intents.length, 0);
        next = Notifications.transition([observation("exact", 0, "", false)], next.nextMemo, options);
        compare(next.intents.length, 0);
        next = Notifications.transition([observation(data.confidence, 95, "major", true, "minor")], next.nextMemo, options);
        compare(next.intents.length, 1);
        compare(next.intents[0].kind, "status");
        options.mode = "prime";
        primed = Notifications.transition([observation("exact", 95, "major", true)], {}, options);
        primed = Notifications.transition([observation(data.confidence, 0, "", false)], primed.nextMemo, options);
        options.mode = "observe";
        next = Notifications.transition([observation("exact", 0, "", false)], primed.nextMemo, options);
        compare(next.intents.length, 0);
        for (var confidence of ["exact", undefined]) {
            options.mode = "prime";
            primed = Notifications.transition([observation(confidence, 0, "", false)], {}, options);
            options.mode = "observe";
            next = Notifications.transition([observation(confidence, 95, "major", true)], primed.nextMemo, options);
            compare(next.intents.length, 2);
            compare(next.intents[0].kind, "quota");
            compare(next.intents[1].kind, "pace");
            next = Notifications.transition([observation(confidence, 0, "", false)], next.nextMemo, options);
            compare(next.intents.length, 1);
            compare(next.intents[0].kind, "reset");
        }
    }

    function test_degradedConfidenceKeepsNotifiedQuotaLevel_data() {
        return [
            {tag: "estimated-low", confidence: "estimated", used: 0},
            {tag: "estimated-high", confidence: "estimated", used: 100},
            {tag: "percent-only-low", confidence: "percentOnly", used: 0},
            {tag: "percent-only-high", confidence: "percentOnly", used: 100},
            {tag: "unknown-low", confidence: "unknown", used: 0},
            {tag: "unknown-high", confidence: "unknown", used: 100}
        ];
    }

    function test_degradedConfidenceKeepsNotifiedPace_data() {
        return [
            {tag: "percent-only-active", confidence: "percentOnly", active: true},
            {tag: "percent-only-quiet", confidence: "percentOnly", active: false},
            {tag: "estimated-active", confidence: "estimated", active: true},
            {tag: "estimated-quiet", confidence: "estimated", active: false},
            {tag: "unknown-active", confidence: "unknown", active: true},
            {tag: "unknown-quiet", confidence: "unknown", active: false}
        ];
    }
    function test_degradedConfidenceKeepsNotifiedPace(data) {
        var options = {mode: "prime", quotaEnabled: false, paceEnabled: true,
            resetEnabled: false, statusEnabled: false};
        var measured = observation("exact", 85, "", true);
        measured.rows[0].resetsAt = "2026-10-18T12:00:00Z";
        var degraded = observation(data.confidence, 85, "", data.active);
        degraded.rows[0].resetsAt = measured.rows[0].resetsAt;
        var result = Notifications.transition([measured], {}, options);
        options.mode = "observe";
        var before = JSON.stringify(result.nextMemo);
        var partial = Notifications.transition([degraded], result.nextMemo, options);
        compare(partial.intents.length, 0);
        compare(JSON.stringify(result.nextMemo), before);
        result = Notifications.transition([measured], partial.nextMemo, options);
        compare(result.intents.length, 0);
        measured.rows[0].paceActive = false;
        result = Notifications.transition([measured], result.nextMemo, options);
        compare(result.intents.length, 0);
        measured.rows[0].paceActive = true;
        result = Notifications.transition([measured], result.nextMemo, options);
        compare(result.intents.length, 1);
        compare(result.intents[0].kind, "pace");
        result = Notifications.transition([measured], result.nextMemo, options);
        compare(result.intents.length, 0);
        measured.rows[0].resetsAt = "2026-10-25T12:00:00Z";
        result = Notifications.transition([measured], result.nextMemo, options);
        compare(result.intents.length, 1);
        compare(result.intents[0].kind, "pace");
    }
    function test_degradedConfidenceKeepsNotifiedQuotaLevel(data) {
        var options = {mode: "prime", quotaEnabled: true, paceEnabled: false,
            resetEnabled: false, statusEnabled: false};
        var result = Notifications.transition([observation("exact", 85, "minor", false)], {}, options);
        options.mode = "observe";
        for (var i = 0; i < 3; i++) {
            var before = JSON.stringify(result.nextMemo);
            var degraded = Notifications.transition(
                [observation(data.confidence, data.used, "", false)], result.nextMemo, options);
            compare(degraded.intents.length, 0);
            compare(JSON.stringify(result.nextMemo), before);
            result = Notifications.transition(
                [observation("exact", 85, "minor", false)], degraded.nextMemo, options);
            compare(result.intents.length, 0);
        }
        // Real measured escalation still notifies once.
        result = Notifications.transition([observation("exact", 95, "major", false)], result.nextMemo, options);
        compare(result.intents.length, 1);
        compare(result.intents[0].kind, "quota");
        compare(result.intents[0].severity, "major");
        result = Notifications.transition([observation("exact", 95, "major", false)], result.nextMemo, options);
        compare(result.intents.length, 0);
        // A measured recovery clears the baseline so a later crossing notifies.
        result = Notifications.transition([observation("exact", 20, "", false)], result.nextMemo, options);
        compare(result.intents.length, 0);
        result = Notifications.transition([observation("exact", 95, "major", false)], result.nextMemo, options);
        compare(result.intents.length, 1);
        compare(result.intents[0].kind, "quota");
        compare(result.intents[0].severity, "major");
    }

    function test_insightsDoNotClaimEstimatedAccountHeadroom_data() { return degradedConfidence_data(); }
    function test_insightsDoNotClaimEstimatedAccountHeadroom(data) {
        var estimated = provider(data.confidence, 95);
        var measured = provider("exact", 50);
        measured.provider = "codex";
        var snapshot = JSON.parse(Insights.build([estimated, measured], nowMs, 80).text);
        compare(snapshot.providers.filter(function (item) {
            return item.id === "opencodego";
        }).length, 0);
        compare(snapshot.providers[0].quotas[0].usedPercent, 50);
    }
}
