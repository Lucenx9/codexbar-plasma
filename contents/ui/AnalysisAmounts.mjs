import * as Amounts from "./CostAmounts.mjs";
import * as Guards from "./Guards.mjs";

function subcentText(format, value, currency, lowerBound) {
    if (lowerBound !== true)
        return "< " + Amounts.amountString(format, 0.01, currency)
    // Partial sums are lower bounds; an upper-bound label cannot describe them.
    var cleaned = Number(value.toPrecision(15))
    var text = String(cleaned < 0.01 ? cleaned : value).replace(".", Amounts.resolvedFormat(format).decimal)
    return Amounts.currencyPrefix(currency) + text
}

function decimalCent(whole, cents) {
    var adjustedWhole = whole + Math.floor(cents / 100)
    var adjustedCents = (100 + cents) % 100
    return Number(adjustedWhole.toFixed(0) + "." + ("0" + adjustedCents).slice(-2))
}

function matchesDecimalCents(value) {
    // Preserve decimal cents decoded from JSON while adjacent cents are
    // distinguishable as Numbers.
    var rounded = value.toFixed(2)
    if (Number(rounded) !== value) return false
    var parts = rounded.split(".").map(Number)
    return decimalCent(parts[0], parts[1] - 1) < value
        && decimalCent(parts[0], parts[1] + 1) > value
}

function scientificLowerBound(format, value, currency) {
    var parts = value.toExponential(20).split("e")
    // Keep 17 significant digits. If the rounded tail is zero, verify that
    // the value lies on that decimal step before displaying it as exact.
    var step = Math.pow(10, Number(parts[1]) - 16)
    if (!/[1-9]/.test(parts[0].slice(18)) && (!Number.isSafeInteger(step) || value % step !== 0))
        parts = (value * (1 - Number.EPSILON)).toExponential(20).split("e")
    var mantissa = parts[0].slice(0, 18).replace(/\.?0+$/, "")
        .replace(".", Amounts.resolvedFormat(format).decimal)
    return Amounts.currencyPrefix(currency) + mantissa + "e" + parts[1]
}

function centLowerBound(format, value, currency) {
    // At 1e21 toFixed switches to scientific notation.
    if (value >= 1e21) return scientificLowerBound(format, value, currency)
    if (matchesDecimalCents(value)) return Amounts.amountString(format, value, currency)
    // Truncate the decimal representation before formatting. Parsing a
    // rounded decimal back to a Number can lose the rounding at large values.
    var fraction = value.toFixed(20).split(".")[1]
    var whole = Amounts.amountString(format, Math.floor(value), currency)
    return whole.slice(0, -2) + fraction.slice(0, 2)
}

// Keep positive sub-cent measurements distinct from zero without changing
// the precision of provider-detail balances or aggregate arithmetic.
export function amountText(format, value, currency, lowerBound) {
    var code = typeof currency === "string" ? currency.trim() : ""
    if (code === "Quota" || !Guards.isFiniteNumber(value) || value <= 0)
        return Amounts.amountString(format, value, code)
    if (value < 0.01) return subcentText(format, value, code, lowerBound)
    return lowerBound === true ? centLowerBound(format, value, code) : Amounts.amountString(format, value, code)
}

export function metricText(format, value, currency, showsTokens) {
    return showsTokens ? Amounts.tokenCountString(value, format)
        : amountText(format, value, currency || "USD")
}

// Missing amounts stay absent; measured zeroes remain visible.
export function amountSummary(fmt, amounts, tokensTextFor) {
    var values = []
    if (Amounts.hasMetricValue(amounts, false)) {
        values.push(amountText(fmt, amounts.cost, amounts.currency))
    }
    if (Amounts.hasMetricValue(amounts, true)) {
        values.push(tokensTextFor ? tokensTextFor(amounts.tokens) : Amounts.tokenCountString(amounts.tokens, fmt))
    }
    return values.length > 0 ? values.join(" · ") : "-"
}

function axisDigits(step) {
    if (step >= 1000) return 0
    if (step > 0 && step < 1) return Math.max(2, Math.ceil(-Math.log(step) / Math.LN10) + 1)
    return 2
}

function axisNumber(format, value, digits) {
    if (digits > 12 && value !== 0)
        return value.toExponential(2).replace(".", Amounts.resolvedFormat(format).decimal)
    return Amounts.groupedDecimalString(format, value, Math.min(digits, 12))
}

function tokenAxisText(format, value) {
    var units = ["", "K", "M", "B"]
    var unit = 0
    while (value >= 1000 && unit < units.length - 1) {
        value /= 1000
        unit++
    }
    // The nice scale and its midpoint use at most three significant digits.
    var tick = Number(value.toPrecision(3))
    return String(tick).replace(".", Amounts.resolvedFormat(format).decimal) + units[unit]
}

// Axis ticks describe exact scale positions, so small scales need more digits
// than an amount readout. Extremely small values use bounded scientific text.
export function axisText(format, value, options) {
    if (options.showsTokens && Guards.isFiniteNumber(value))
        return tokenAxisText(format, value)
    if (options.currency === "Quota" || !Guards.isFiniteNumber(value))
        return Amounts.metricText(format, value, options.currency, options.showsTokens)
    return Amounts.currencyPrefix(options.currency || "USD")
        + axisNumber(format, value, axisDigits(options.step))
}
