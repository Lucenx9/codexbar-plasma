import QtQuick
import QtTest
import "../contents/ui/UsageResponse.js" as UsageResponse
import "../contents/ui/AccountResponse.js" as AccountResponse
import "../contents/ui/ProviderNormalizer.mjs" as Normalizer
import "../contents/ui/SafeText.mjs" as SafeText

TestCase {
    name: "UsageResponse"

    function healthy(provider, used) {
        return {provider: provider, account: "Synthetic account",
            usage: {primary: {usedPercent: used}},
            pace: {primary: {willLastToReset: false, etaSeconds: 1800}}};
    }

    function broken() {
        var item = {provider: "codex"};
        Object.defineProperty(item, "usage", {enumerable: true, get: function() { throw new Error("Synthetic invalid record"); }});
        return item;
    }

    function test_malformedSiblingOrder_data() {
        var cases = [];
        for (var scoped of [false, true])
            for (var index of [0, 1, 2])
                for (var used of [0, 72])
                    cases.push({tag: scoped + "-" + index + "-" + used,
                        scoped: scoped, index: index, used: used});
        return cases;
    }

    function test_malformedSiblingOrder(data) {
        var payload = [{provider: "codex", error: {message: {toString: null}}},
            healthy(data.scoped ? "CODEX" : "codex", data.used)];
        payload.splice(data.index, 0, broken());
        var result = UsageResponse.records(payload, data.scoped ? "codex" : "", 123456);
        compare(result.outcome, "success");
        compare(result.items.length, 1);
        var item = result.items[0];
        compare(item.provider, "codex");
        compare(item.commandFailed, false);
        compare(item.rows[0].usedPercent, data.used);
        compare(item.usageReceivedAtMs, 123456);
        compare(item.rows[0].paceObservedAtMs, 123456);
    }

    function test_throwingIdentityOnlyDropsItsOwnProvider() {
        var item = {};
        Object.defineProperty(item, "provider", {enumerable: true, get: function() { throw new Error("Synthetic identity"); }});
        var result = UsageResponse.records([item, healthy("claude", 0)], "", 1);
        compare(result.outcome, "success");
        compare(result.items.length, 1);
        compare(result.items[0].provider, "claude");
    }

    function test_malformedErrorCannotMaskHealthyDuplicate_data() {
        return [{tag: "string", error: "Synthetic failure"},
            {tag: "array", error: [{toString: null}]},
            {tag: "boolean", error: false},
            {tag: "number", error: 0}];
    }

    function test_malformedErrorCannotMaskHealthyDuplicate(data) {
        var requests = [{provider: "", account: ""}, {provider: "codex", account: ""},
            {provider: "codex", account: "Synthetic account"}];
        for (var request of requests) {
            for (var used of [0, 72]) {
                var payload = [{provider: "codex", account: "Synthetic account", error: data.error}, healthy("codex", used)];
                for (var reversed of [false, true]) {
                    var result = UsageResponse.response(JSON.stringify(reversed ? payload.slice().reverse() : payload),
                        "", request.provider, 123456, 0, request.account);
                    compare(result.outcome, "success");
                    compare(result.items.length, 1);
                    verify(!result.items[0].commandFailed);
                    compare(result.items[0].rows.length, 1);
                    compare(result.items[0].rows[0].usedPercent, used);
                }
            }
        }
    }

    function test_allMalformedRecordsFail() {
        compare(UsageResponse.records([broken(), broken()], "", 1).outcome, "noProviders");
        compare(UsageResponse.records([broken(), broken()], "codex", 1).outcome, "invalidJson");
    }

    function test_scopedReplyNeedsProviderData() {
        for (var empty of [{}, {unrelated: true}]) {
            compare(UsageResponse.records([empty], "codex", 1).outcome, "noProviders");
            var mixed = UsageResponse.records([empty, healthy("codex", 72)], "codex", 1);
            compare(mixed.items[0].rows[0].usedPercent, 72);
        }
        var legacy = UsageResponse.records([{usage: {primary: {usedPercent: 0}}}], "codex", 1);
        compare(legacy.items[0].rows[0].usedPercent, 0);
        var cleared = UsageResponse.records([{usage: {}}, healthy("codex", 72)], "codex", 1);
        compare(cleared.items[0].rows, []);
        verify(!cleared.items[0].commandFailed);
        var credits = UsageResponse.records([{credits: {remaining: 0}}], "codex", 1);
        compare(credits.items[0].credits, 0);
    }

    function test_malformedUsageCannotMaskHealthyDuplicate() {
        for (var usage of ["invalid", [], false, 0, {primary: []}, {secondary: false}, {tertiary: "invalid"},
                {extraRateWindows: {}}, {extraRateWindows: [{window: []}]}]) {
            var invalid = {provider: "codex", account: "Synthetic account", usage: usage};
            for (var scope of ["", "codex"]) {
                var failed = UsageResponse.records([invalid], scope, 1);
                verify(failed.items[0].commandFailed);
                var text = JSON.stringify([invalid, healthy("codex", 0)]);
                for (var account of ["", "Synthetic account"]) {
                    var result = UsageResponse.response(text, "", scope, 1, 0, account);
                    compare(result.items.length, 1);
                    compare(result.items[0].rows[0].usedPercent, 0);
                }
            }
        }
    }

    function test_malformedWindowDoesNotInvalidateUsableOrEmptyUsage() {
        for (var usage of [{primary: [], secondary: {usedPercent: 0}},
                {primary: {usedPercent: 0}, extraRateWindows: false},
                {primary: false, extraRateWindows: [null, {window: {usedPercent: 0}}]}]) {
            var item = UsageResponse.records([{usage: usage}], "codex", 1).items[0];
            verify(!item.commandFailed);
            compare(item.rows.length, 1);
            compare(item.rows[0].usedPercent, 0);
        }
        for (var empty of [{}, {primary: null, extraRateWindows: []}]) {
            var cleared = UsageResponse.records([{usage: empty}], "codex", 1).items[0];
            verify(!cleared.commandFailed);
            compare(cleared.rows, []);
        }
    }

    function test_cliErrorCannotReplaceTheAggregateRoster() {
        var error = {provider: "cli", error: {kind: "args", code: 1, message: "Invalid source"}};
        var text = JSON.stringify([error]);
        var result = UsageResponse.response(text, "", "", 1, 1);
        compare(result.outcome, "commandFailed");
        compare(result.message, "Invalid source");
        verify(!result.items);

        var scoped = UsageResponse.response(text, "", "codex", 1, 1);
        compare(scoped.items[0].provider, "codex");
        verify(scoped.items[0].commandFailed);
        compare(scoped.items[0].error, "Invalid source");
    }

    function test_cliDiagnosticDoesNotMaskRealProviders() {
        var error = {provider: "cli", error: {kind: "args", code: 1, message: "Invalid source"}};
        for (var payload of [[error, healthy("codex", 0)], [healthy("codex", 0), error]]) {
            var result = UsageResponse.response(JSON.stringify(payload), "", "", 1, 1);
            compare(result.outcome, "success");
            compare(result.items.length, 1);
            compare(result.items[0].provider, "codex");
            compare(result.items[0].rows[0].usedPercent, 0);
        }
    }

    function test_scopedReplyCannotRelabelAnotherProvider() {
        for (var provider of ["audit-fixture", "claude"]) {
            for (var foreign of [healthy("codex", 72),
                    {provider: "codex", error: {kind: "provider", code: 1,
                        message: "No available fetch strategy for codex"}}]) {
                var result = UsageResponse.response(JSON.stringify([foreign]), "", provider, 123456, foreign.error ? 1 : 0);
                compare(result.outcome, "noProviders");
                verify(!result.items);
            }
            var mixed = UsageResponse.records([healthy("codex", 72), healthy(provider, 0)], provider, 123456);
            compare(mixed.outcome, "success");
            compare(mixed.items.length, 1);
            compare(mixed.items[0].rows[0].usedPercent, 0);
        }
    }

    function test_scopedReplyAcceptsCanonicalAliases() {
        var result = UsageResponse.records([healthy("azure-openai", 42)], "azureopenai", 123456);
        compare(result.outcome, "success");
        compare(result.items[0].provider, "azureopenai");
        compare(result.items[0].rows[0].usedPercent, 42);
    }

    function test_scopedReplyRejectsInvalidExplicitIdentities() {
        for (var provider of [null, {}, ["codex"], "", "__proto__", "cli"]) {
            compare(UsageResponse.records([healthy(provider, 72)], "codex", 1).outcome, "noProviders");
        }
    }

    function test_boundedEnvelopes_data() {
        return [{tag: "empty", value: "", outcome: "empty"},
            {tag: "malformed", value: "{", outcome: "invalidJson"},
            {tag: "null", value: "null", outcome: "noProviders"},
            {tag: "empty-list", value: "[]", outcome: "emptyRoster"},
            {tag: "scalar", value: "42", outcome: "noProviders"},
            {tag: "object", value: "{}", outcome: "noProviders"},
            {tag: "unsafe-id", value: '{"provider":"__proto__"}', outcome: "noProviders"},
            {tag: "oversized", value: "x".repeat(SafeText.maximumCliJsonLength + 1), outcome: "tooLarge"}];
    }

    function test_boundedEnvelopes(data) {
        compare(UsageResponse.response(data.value, "", "", 1, 0).outcome, data.outcome);
    }

    function test_emptyRosterRequiresSuccessfulUnscopedArray() {
        var empty = UsageResponse.response("[]", "", "", 1, 0);
        compare(empty.outcome, "emptyRoster");
        compare(empty.items, []);
        compare(empty.message, "");
        for (var exitCode of [1, 2, 3, 4, 124, null])
            verify(UsageResponse.response("[]", "", "", 1, exitCode).outcome !== "emptyRoster");
        compare(UsageResponse.response("[]", "", "codex", 1, 0).outcome, "noProviders");
        verify(UsageResponse.response("[]", "", "codex", 1, 0, "Work").outcome !== "emptyRoster");
        for (var invalid of ["null", "{}", "[null]", '[{"provider":"__proto__"}]'])
            compare(UsageResponse.response(invalid, "", "", 1, 0).outcome, "noProviders");
    }

    function test_limitsApplyBeforeReadingRecords() {
        var aggregate = [];
        for (var i = 0; i < Normalizer.maximumProviderSnapshots; i++)
            aggregate.push(healthy("synthetic" + i, 0));
        aggregate.push(broken());
        compare(UsageResponse.records(aggregate, "", 1).items.length, Normalizer.maximumProviderSnapshots);
        var accounts = Array(Normalizer.maximumAccountSnapshots).fill(null);
        accounts.push(healthy("codex", 72));
        compare(UsageResponse.records(accounts, "codex", 1).outcome, "noProviders");
    }

    function test_rosterDistinguishesEmptyFromInvalid() {
        compare(UsageResponse.roster("[]", "", 0).outcome, "success");
        compare(UsageResponse.roster("null", "", 0).outcome, "noProviders");
        var result = UsageResponse.roster(JSON.stringify([
            {provider: "codex", displayName: "Synthetic Codex", enabled: true},
            {provider: "claude", enabled: false}]), "", 0);
        compare(result.providerIDs, ["codex"]);
        compare(result.displayNames.codex, "Synthetic Codex");
    }

    function test_allRosterIncludesDisabledProvidersWithoutRelaxingValidation() {
        var text = JSON.stringify([
            {provider: "codex", enabled: false},
            {provider: "claude", enabled: true},
            {provider: "codex", enabled: true},
            {provider: "__proto__", enabled: false},
            {provider: "gemini", enabled: "false"}]);
        compare(UsageResponse.roster(text, "", 0, true).providerIDs, ["codex", "claude"]);
        for (var value of [undefined, false, "true", 1, {}])
            compare(UsageResponse.roster(text, "", 0, value).providerIDs, ["claude", "codex"]);
    }

    function test_errorsAreRedactedAndBounded() {
        var result = UsageResponse.response("", "Authorization: Bearer synthetic-secret-abcdef " + "x".repeat(5000), "", 1, 0);
        verify(result.message.indexOf("synthetic-secret-abcdef") < 0);
        verify(result.message.length <= SafeText.maximumCliMessageLength);
    }

    function test_selectedAccountIsMatchedBeforeProviderDeduplication() {
        var other = healthy("codex", 15);
        var target = healthy("codex", 72);
        target.account = "Work  Team";
        other.account = "Work Team";
        var result = UsageResponse.response(JSON.stringify([other, target]), "", "codex", 123, 0, target.account);
        compare(result.outcome, "success");
        compare(result.items.length, 1);
        compare(result.items[0].accountKey, "Work  Team");
        compare(result.items[0].rows[0].usedPercent, 72);
        compare(result.items[0].usageReceivedAtMs, 123);
    }

    function test_missingSelectedAccountCannotUseAnotherAccountsQuotas() {
        var result = UsageResponse.response(JSON.stringify([healthy("codex", 15)]), "", "codex", 123, 0, "Missing");
        compare(result.outcome, "noProviders");
        verify(!result.items);
    }

    function test_selectedAccountUsesValidatedIdentity_data() {
        var overlong = "x".repeat(Normalizer.maximumAccountIdentityLength + 1);
        var longLogin = "L".repeat(Normalizer.maximumAccountIdentityLength);
        return [
            {tag: "nested-email", key: "Work  Team", account: {}, usage: {
                identity: {accountEmail: "  Work  Team "}, accountEmail: "Other"}},
            {tag: "legacy-email", key: "Work  Team", account: overlong, usage: {
                identity: {accountEmail: []}, accountEmail: "Work  Team"}},
            {tag: "organization", key: "Work  Team", account: " ", usage: {
                identity: {accountOrganization: "Work  Team", loginMethod: "Other"}}},
            {tag: "legacy-organization", key: "Work  Team", account: null, usage: {
                identity: {accountOrganization: overlong}, accountOrganization: "Work  Team"}},
            {tag: "login", key: longLogin, account: false, usage: {
                identity: {loginMethod: longLogin}, loginMethod: "Other"}},
            {tag: "legacy-login", key: "Work  Team", account: [], usage: {
                identity: {loginMethod: 1}, loginMethod: "Work  Team"}}
        ];
    }

    function test_selectedAccountUsesValidatedIdentity(data) {
        var spoof = healthy("codex", 10);
        spoof.accountKey = data.key;
        var target = {account: data.account, accountKey: "Other", usage: data.usage};
        target.usage.primary = {usedPercent: 72};
        var payload = [spoof, {provider: "claude", account: data.key},
            {account: data.key, error: {message: "Retry"}}, target, {account: data.key}];
        var result = UsageResponse.response(JSON.stringify(payload), "", "codex", 123, 0, data.key);
        compare(result.outcome, "success");
        compare(result.items.length, 1);
        compare(result.items[0].accountKey, data.key);
        compare(result.items[0].rows[0].usedPercent, 72);
    }

    function test_selectedAccountAgreesWithFullDiscovery() {
        var failure = {provider: "cli", error: {kind: "args", code: 1, message: "Synthetic failure"}};
        var foreign = {provider: "claude", account: "Target"};
        var sibling = healthy("codex", 15);
        var failed = {provider: "codex", account: "Target", usage: {primary: []}};
        var target = {usage: {accountEmail: " Target ", primary: {usedPercent: 0}}};
        var bounded = Array(Normalizer.maximumAccountSnapshots).fill(null);
        bounded[0] = failure;
        bounded[bounded.length - 1] = failed;
        bounded.push(target);
        for (var payload of [[failure, foreign], [failure, foreign, sibling], [failure, failed, sibling],
                [failure, failed, target], [target, failed, failure], bounded]) {
            var text = JSON.stringify(payload);
            var discovery = AccountResponse.response(text, "", "codex", 123, 1);
            var expected = discovery;
            if (discovery.outcome === "success") {
                var options = discovery.options.filter(item => Normalizer.accountKey(item) === "Target");
                expected = options.length ? {outcome: "success", items: options, message: ""}
                    : {outcome: "noProviders", message: ""};
            }
            compare(UsageResponse.response(text, "", "codex", 123, 1, "Target"), expected);
        }
    }

    function test_selectedAccountFailureCannotUseHealthySibling() {
        var failed = {provider: "codex", account: "Target", error: {kind: "provider", code: 1, message: "Synthetic failure"}};
        var result = UsageResponse.response(JSON.stringify([healthy("codex", 15), failed]), "", "codex", 123, 1, "Target");
        compare(result.outcome, "success");
        compare(result.items[0].accountKey, "Target");
        verify(result.items[0].commandFailed);
        compare(result.items[0].rows, []);
        // The same account can recover later in a repeated record.
        var recovered = healthy("codex", 72);
        recovered.account = "Target";
        result = UsageResponse.response(JSON.stringify([failed, recovered]), "", "codex", 123, 1, "Target");
        compare(result.items[0].rows[0].usedPercent, 72);
    }

    function test_selectedAccountKeepsGlobalFailureAndBounds() {
        var failed = {provider: "cli", error: {kind: "args", code: 1, message: "Synthetic CLI error"}};
        var result = UsageResponse.response(JSON.stringify([failed]), "", "codex", 123, 1, "Target");
        compare(result.outcome, "commandFailed");
        compare(result.message, "Synthetic CLI error");
        var payload = Array(Normalizer.maximumAccountSnapshots).fill(null);
        payload.push(healthy("codex", 72));
        result = UsageResponse.response(JSON.stringify(payload), "", "codex", 123, 0, "Synthetic account");
        verify(result.outcome !== "success");
    }
}
