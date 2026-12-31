import QtQuick
import QtTest
import "../contents/ui/Guards.js" as Guards

TestCase {
    name: "Guards"

    function test_recordAndNumberGuardsRejectCoercion() {
        verify(Guards.isRecord({ value: 1 }))
        verify(Guards.isFiniteNumber(0))
        verify(Guards.isFiniteNumber(-2.5))
        for (var value of [undefined, null, [], [1], "1", 1, false])
            verify(!Guards.isRecord(value))
        for (var number of [undefined, null, "1", true, [], {}, NaN, Infinity, -Infinity])
            verify(!Guards.isFiniteNumber(number))
    }

    function test_arrayIndicesRequireAnIntegerInsideARealArray() {
        var items = ["first", "last"]
        verify(Guards.isArrayIndex(items, 0))
        verify(Guards.isArrayIndex(items, 1))
        for (var index of [-1, 2, 0.5, "0", null, false, NaN, Infinity])
            verify(!Guards.isArrayIndex(items, index))
        verify(!Guards.isArrayIndex([], 0))
        verify(!Guards.isArrayIndex({ length: 2, 0: "fake" }, 0))
    }

    function test_integerCountsRejectCoercionAndNonFiniteValues() {
        verify(Guards.isNonNegativeInteger(0))
        verify(Guards.isNonNegativeInteger(1000000000))
        for (var value of [-1, 0.5, "1", false, null, [], {}, NaN, Infinity])
            verify(!Guards.isNonNegativeInteger(value))
    }

    function test_exitCodeFailsClosedWithoutANumericStatus() {
        compare(Guards.exitCode(0), 0)
        compare(Guards.exitCode("0"), 0)
        compare(Guards.exitCode(" 127 "), 127)
        for (var value of [undefined, null, "", "x", "1.5", [0], {}, true])
            verify(isNaN(Guards.exitCode(value)), String(value))
    }

    function test_hasOwnKeyFindsOwnPropertiesOnly() {
        var item = { present: 1, falsy: 0, empty: "" }
        verify(Guards.hasOwnKey(item, "present"))
        verify(Guards.hasOwnKey(item, "falsy"))
        verify(Guards.hasOwnKey(item, "empty"))
        verify(!Guards.hasOwnKey(item, "absent"))
    }

    function test_hasOwnKeyIgnoresInheritedProperties() {
        verify(!Guards.hasOwnKey({}, "toString"))
        verify(!Guards.hasOwnKey({}, "constructor"))
        verify(!Guards.hasOwnKey({}, "hasOwnProperty"))
    }

    // The reason the check goes through Object.prototype: a CLI payload can
    // carry its own `hasOwnProperty` and would otherwise answer for itself.
    function test_hasOwnKeySurvivesAPayloadThatShadowsHasOwnProperty() {
        var hostile = JSON.parse('{"hasOwnProperty": "not a function", "real": 1}')
        verify(Guards.hasOwnKey(hostile, "real"))
        verify(!Guards.hasOwnKey(hostile, "absent"))
    }

    function test_hasOwnKeyRefusesAbsentContainers() {
        verify(!Guards.hasOwnKey(null, "a"))
        verify(!Guards.hasOwnKey(undefined, "a"))
        verify(!Guards.hasOwnKey("", "a"))
    }

    function test_isUnsafeObjectKeyRejectsThePrototypeSlots() {
        verify(Guards.isUnsafeObjectKey("__proto__"))
        verify(Guards.isUnsafeObjectKey("constructor"))
        verify(Guards.isUnsafeObjectKey("prototype"))
    }

    function test_isUnsafeObjectKeyAcceptsOrdinaryKeys() {
        verify(!Guards.isUnsafeObjectKey("codex"))
        verify(!Guards.isUnsafeObjectKey("2026-08-19"))
        verify(!Guards.isUnsafeObjectKey(""))
        verify(!Guards.isUnsafeObjectKey(null))
        verify(!Guards.isUnsafeObjectKey(undefined))
    }

    // A non-string key reaches the same slot once JavaScript coerces it, so the
    // check has to coerce first rather than compare the raw value.
    function test_isUnsafeObjectKeyCoercesBeforeComparing() {
        var stringifies = { toString: function() { return "__proto__" } }
        verify(Guards.isUnsafeObjectKey(stringifies))
        verify(Guards.isUnsafeObjectKey(["__proto__"]))
    }

    function test_copyObjectKeepsOwnEntries() {
        var copy = Guards.copyObject({ a: 1, b: "two" })
        compare(copy.a, 1)
        compare(copy.b, "two")
    }

    function test_copyObjectReturnsANewObject() {
        var original = { a: 1 }
        var copy = Guards.copyObject(original)
        copy.a = 2
        compare(original.a, 1)
    }

    function test_copyObjectDropsPrototypePollutingKeys() {
        var hostile = JSON.parse('{"__proto__": {"polluted": true}, "constructor": 1, "prototype": 2, "keep": 3}')
        var copy = Guards.copyObject(hostile)
        compare(copy.keep, 3)
        verify(!Guards.hasOwnKey(copy, "__proto__"))
        verify(!Guards.hasOwnKey(copy, "constructor"))
        verify(!Guards.hasOwnKey(copy, "prototype"))
        verify(Object.getPrototypeOf(copy) === Object.prototype)
        compare(copy.polluted, undefined)
        compare(({}).polluted, undefined)
    }

    function test_copyObjectSurvivesAbsentInput() {
        compare(JSON.stringify(Guards.copyObject(null)), "{}")
        compare(JSON.stringify(Guards.copyObject(undefined)), "{}")
    }

    function test_shellQuoteWrapsTheWholeValue() {
        compare(Guards.shellQuote("codex"), "'codex'")
        compare(Guards.shellQuote(""), "''")
    }

    function test_shellQuoteEscapesEmbeddedSingleQuotes() {
        compare(Guards.shellQuote("it's"), "'it'\\''s'")
    }

    // Everything below is inert inside single quotes; this is why a
    // CLI-controlled label cannot grow into a second command.
    function test_shellQuoteNeutralisesCommandInjection() {
        compare(Guards.shellQuote("; rm -rf /"), "'; rm -rf /'")
        compare(Guards.shellQuote("$(whoami)"), "'$(whoami)'")
        compare(Guards.shellQuote("`id`"), "'`id`'")
        compare(Guards.shellQuote("a && b"), "'a && b'")
        compare(Guards.shellQuote("$HOME"), "'$HOME'")
    }

    // The break-out attempt: close the quote, run a command, reopen. Each quote
    // has to come back escaped or the payload becomes a command.
    function test_shellQuoteResistsAQuoteBreakout() {
        compare(Guards.shellQuote("'; id; '"), "''\\''; id; '\\'''")
    }

    function test_shellQuoteCoercesNonStrings() {
        compare(Guards.shellQuote(7), "'7'")
        compare(Guards.shellQuote(null), "'null'")
    }

    function test_commandPathFailureAcceptsOnlyTheShellNotFoundCodes() {
        verify(Guards.isCommandPathFailure(127))
        verify(Guards.isCommandPathFailure(126))
        verify(Guards.isCommandPathFailure("127"))
        verify(!Guards.isCommandPathFailure(0))
        verify(!Guards.isCommandPathFailure(1))
        verify(!Guards.isCommandPathFailure(125))
        verify(!Guards.isCommandPathFailure(128))
        // A missing, unparseable or hostile value must never claim the path is
        // wrong: a retryable provider failure would be reported as a setup bug.
        verify(!Guards.isCommandPathFailure(null))
        verify(!Guards.isCommandPathFailure(undefined))
        verify(!Guards.isCommandPathFailure("not a number"))
        verify(!Guards.isCommandPathFailure(NaN))
        verify(!Guards.isCommandPathFailure(Infinity))
        verify(!Guards.isCommandPathFailure({}))
        verify(!Guards.isCommandPathFailure([127]))
    }
}
