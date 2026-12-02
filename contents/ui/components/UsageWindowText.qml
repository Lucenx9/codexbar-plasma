import QtQuick
import "../ResetPresentation.js" as ResetPresentation
import "../PacePresentation.js" as PacePresentation
import "../ProviderNormalizer.mjs" as Normalizer
import "../MonthlyAllowance.js" as MonthlyAllowance

QtObject {
    id: root

    property TimeLabels dateLabels

    function dailyAllowanceText(row, nowMs) {
        var value = MonthlyAllowance.dailyPercent(row, nowMs);
        if (value === null) return "";
        var amount = value.percent.toLocaleString(Qt.locale(), "f", 2);
        return value.percent > 0 && value.percent < 0.01
            ? i18n("Less than %1% per day until reset", (0.01).toLocaleString(Qt.locale(), "f", 2))
            : i18n("%1% per day until reset", amount);
    }

    function percentText(row, showUsed) {
        if (!row || !row.hasPercent) return "";
        var text = i18n("%1% %2", Math.round(showUsed ? row.usedPercent : row.leftPercent),
            showUsed ? i18n("used") : i18n("left"));
        switch (Normalizer.usageConfidence(row.dataConfidence)) {
        case "estimated":
            return i18n("%1 (estimated)", text);
        case "unknown":
            return i18n("%1 (confidence unknown)", text);
        default:
            return text;
        }
    }

    function confidenceText(row) {
        if (!row || !row.hasPercent) return "";
        switch (Normalizer.usageConfidence(row.dataConfidence)) {
        case "estimated":
            return i18n("This value is a usage estimate. It does not show a measured account quota.");
        case "unknown":
            return i18n("The widget cannot verify this usage or the account quota.");
        default:
            return "";
        }
    }

    function resetText(window, nowMs, absolute) {
        return root.resetPartsText(ResetPresentation.parts(window, nowMs, absolute), nowMs);
    }

    // Use the reset kind before translating the label. The legacy text
    // formatter still handles descriptions and cached text.
    function resetTextLabel(window, nowMs, absolute) {
        var parts = ResetPresentation.parts(window, nowMs, absolute);
        var text = root.resetPartsText(parts, nowMs);
        return parts.kind === "text" ? root.resetLabel(text) : i18n("Resets %1", text);
    }

    function resetPartsText(parts, nowMs) {
        switch (parts.kind) {
        case "absolute":
            return ResetPresentation.absoluteShowsDate(parts.timestampMs, nowMs) ? root.dateLabels.monthDayTime(parts.timestampMs) : root.dateLabels.weekdayTime(parts.timestampMs);
        case "now":
            return i18n("now");
        case "minutes":
            return i18np("%1 min", "%1 min", parts.minutes);
        case "hours":
            return parts.minutes > 0 ? i18n("%1h %2m", parts.hours, parts.minutes) : i18np("%1h", "%1h", parts.hours);
        case "days":
            return parts.hours > 0 ? i18n("%1d %2h", parts.days, parts.hours) : i18np("%1d", "%1d", parts.days);
        default:
            return parts.text;
        }
    }

    function paceSummaryPartsText(parts) {
        var labels = [];
        for (var i = 0; i < parts.length; i++) {
            var part = parts[i];
            switch (part.kind) {
            case "onTrack":
                labels.push(i18n("Usage is close to expected"));
                break;
            case "deficit":
                labels.push(i18np("%1 percentage point above expected", "%1 percentage points above expected", part.percent));
                break;
            case "reserve":
                labels.push(i18np("%1 percentage point below expected", "%1 percentage points below expected", part.percent));
                break;
            case "expected":
                labels.push(i18n("Expected usage so far: %1%", part.percent));
                break;
            case "lasts":
                labels.push(i18n("The quota should last until reset"));
                break;
            case "runsOut":
                labels.push(part.seconds === 0 ? i18n("Usage may reach the limit now") : i18n("Usage may reach the limit in %1", root.paceEtaText(part.seconds)));
                break;
            case "fallback":
                labels.push(part.text);
                break;
            }
        }
        return labels.join(" \u00b7 ");
    }

    function paceEtaText(seconds) {
        var parts = PacePresentation.etaParts(seconds);
        switch (parts.kind) {
        case "minutes":
            return i18np("%1 minute", "%1 minutes", parts.count);
        case "hours":
            return i18np("%1 hour", "%1 hours", parts.count);
        case "days":
            return i18np("%1 day", "%1 days", parts.count);
        default:
            return i18n("now");
        }
    }

    function resetLabel(value) {
        var parts = ResetPresentation.labelParts(value);
        return parts.isTime ? i18n("Resets %1", parts.text) : parts.text;
    }
}
