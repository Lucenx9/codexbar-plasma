import QtQuick
import QtTest
import "../contents/ui/ProviderOrder.js" as ProviderOrder

TestCase {
    name: "ProviderOrder"

    function providerIDs(items) {
        return items.map(item => item.provider).join(",");
    }

    function test_configuredProvidersComeFirstAndNewProvidersAppend() {
        var providers = [
            {
                provider: "codex"
            },
            {
                provider: "claude"
            },
            {
                provider: "gemini"
            }
        ];

        var ordered = ProviderOrder.orderedItems(providers, "claude,codex");

        compare(providerIDs(ordered), "claude,codex,gemini");
    }

    function test_onlyFirstAliasMatchMovesAndRemainderStaysInOrder() {
        var first = {provider: " GroqCloud "};
        var duplicate = {provider: "groq"};
        var providers = [null, first, "constructor", duplicate, "Codex", "other"];
        var order = "missing,constructor,CODEX,groq,GroqCloud,__proto__";

        var ordered = ProviderOrder.orderedItems(providers, order);
        compare(ordered, ["Codex", first, null, "constructor", duplicate, "other"]);
        verify(ordered[1] === first && ordered[4] === duplicate);
        compare(ProviderOrder.configuredProviderIDs(order), ["missing", "codex", "groq"]);
    }

    function test_orderingReadsProviderIDsLinearly() {
        var reads = 0;
        var providers = [];
        var ids = [];
        for (var i = 0; i < ProviderOrder.maximumProviderItems; i++) {
            var item = {id: "provider-" + i};
            Object.defineProperty(item, "provider", {get: function () {
                reads++;
                return this.id;
            }});
            providers.push(item);
            ids.push(item.id);
        }

        var original = ProviderOrder.orderedItems(providers, "");
        compare(reads, 0);
        verify(original !== providers);
        var reversed = ProviderOrder.orderedItems(providers, ids.reverse().join(","));
        verify(reads <= 2 * providers.length, "Provider reads: " + reads);
        for (var j = 0; j < providers.length; j++) {
            verify(reversed[j] === original[providers.length - 1 - j]);
        }
    }

    function test_tabOrderPrecedesSavedOrderForCostOnlyProviders() {
        var costs = [{provider: "claude"}, {provider: "codex"}, {provider: "zai"}];
        var before = JSON.stringify(costs);
        // The owner supplies tab IDs first, then the saved order. A repeated
        // ID must keep its first position, including when it has no usage tab.
        var ordered = ProviderOrder.orderedItems(costs, "codex,claude,zai,claude,codex");
        compare(ordered.map(function(item) { return item.provider; }), ["codex", "claude", "zai"]);
        ordered = ProviderOrder.orderedItems(costs, "codex,zai,claude");
        compare(ordered.map(function(item) { return item.provider; }), ["codex", "zai", "claude"]);
        compare(JSON.stringify(costs), before);
        verify(ordered[0] === costs[1]);
    }

    function test_settingsGroupsPutEnabledProvidersFirstInPopupOrder() {
        var providers = [
            {
                provider: "openrouter",
                displayName: "OpenRouter",
                enabled: false
            },
            {
                provider: "codex",
                displayName: "Codex",
                enabled: true
            },
            {
                provider: "anthropic",
                displayName: "Anthropic",
                enabled: false
            },
            {
                provider: "antigravity",
                displayName: "Antigravity",
                enabled: true
            }
        ];

        var groups = ProviderOrder.settingsGroups(providers, "antigravity,codex");

        compare(providerIDs(groups.enabled), "antigravity,codex");
        compare(providerIDs(groups.disabled), "anthropic,openrouter");
    }

    function test_settingsGroupsRejectMalformedItemsAndResolveAliases() {
        var providers = [
            null,
            [],
            "codex",
            {
                provider: "constructor",
                enabled: false
            },
            {
                provider: "gemini",
                enabled: false
            },
            {
                provider: "groqcloud",
                enabled: true
            },
            {
                provider: "codex",
                enabled: true
            }
        ];

        var groups = ProviderOrder.settingsGroups(providers, "groq,codex");

        compare(providerIDs(groups.enabled), "groqcloud,codex");
        compare(providerIDs(groups.disabled), "gemini");
    }

    function test_settingsGroupsBoundsTheCombinedRoster() {
        var providers = [];
        for (var i = 0; i < 300; i++) {
            providers.push({
                provider: "provider-" + i,
                enabled: i % 2 === 0
            });
        }

        var groups = ProviderOrder.settingsGroups(providers, "provider-12");

        compare(groups.enabled.length + groups.disabled.length,
            ProviderOrder.maximumProviderItems);
        compare(groups.enabled[0].provider, "provider-12");
    }

    function test_moveReturnsTheCompleteCanonicalOrder() {
        var providers = [
            {
                provider: "codex"
            },
            {
                provider: "claude"
            },
            {
                provider: "alibaba-coding-plan"
            }
        ];

        compare(ProviderOrder.movedOrder(providers, "claude,codex", 1, -1), "codex,claude,alibaba");
        compare(ProviderOrder.movedOrder(providers, "claude,codex", 0, -1), "claude,codex,alibaba");
    }

    function test_moveKeepsAbsentProvidersInThePersistedOrder() {
        // The Display page moves providers within the enabled roster only, but
        // the persisted preference must remember disabled providers so they
        // return to their configured position once re-enabled.
        var providers = [
            {
                provider: "codex"
            },
            {
                provider: "gemini"
            }
        ];

        compare(ProviderOrder.movedOrder(providers, "claude,codex,gemini", 1, -1),
            "claude,gemini,codex");
        compare(ProviderOrder.movedOrder(providers, "claude,codex,gemini", 0, 1),
            "claude,gemini,codex");
        compare(ProviderOrder.movedOrder(providers, "claude,codex,gemini", 0, -1),
            "claude,codex,gemini");
        compare(ProviderOrder.movedOrder(providers, "codex,claude,gemini", 1, -1),
            "gemini,claude,codex");
        compare(ProviderOrder.movedOrder(providers, "codex,claude,gemini", 0, 1),
            "gemini,claude,codex");
    }

    function test_moveCannotIntroduceExtraOrderTokens() {
        var roster = ["codex", "gemini", "claude,cursor", " __NONE__ "];
        compare(ProviderOrder.movedOrder(roster, "absent", 1, -1), "absent,gemini,codex");
        compare(ProviderOrder.movedOrder(roster, "", 2, -1), "codex,gemini");
        compare(ProviderOrder.movedOrder(roster, "", 0, -1), "codex,gemini");
        compare(ProviderOrder.orderedItems(roster, ""), roster);
    }

    function test_moveBetweenDuplicateRosterEntriesKeepsEveryProvider() {
        // Duplicate roster entries share one persisted token, so a move whose
        // anchor is the same provider has no unambiguous target slot: it must
        // degrade to a no-op, never drop or teleport the provider.
        var providers = [
            {
                provider: "codex"
            },
            {
                provider: "codex"
            },
            {
                provider: "claude"
            }
        ];

        compare(ProviderOrder.movedOrder(providers, "", 0, 1), "codex,claude");
        compare(ProviderOrder.movedOrder(["codex", "claude", "codex"], "", 1, 1),
            "codex,claude");
        compare(ProviderOrder.movedOrder(["codex", "claude", "codex"], "", 1, -1),
            "codex,claude");
        compare(ProviderOrder.movedOrder(["groq", "claude", "groqcloud"], "", 1, 1),
            "groq,claude");
    }

    function test_moveAcrossMultipleVisibleSlotsPreservesDisabledSlots() {
        var providers = ["codex", "gemini", "openrouter"];
        var order = "codex,claude,gemini,kiro,openrouter";
        compare(ProviderOrder.movedOrder(providers, order, 0, 2),
            "gemini,claude,openrouter,kiro,codex");
        compare(ProviderOrder.movedOrder(providers, order, 2, -2),
            "openrouter,claude,codex,kiro,gemini");
        compare(ProviderOrder.movedOrder(providers, order, 1, 0), order);
    }

    function test_ordersProviderIDListsUsedByTheFallbackQueue() {
        compare(ProviderOrder.orderedItems(["codex", "claude", "gemini"], "claude,codex").join(","), "claude,codex,gemini");
    }

    function test_fullPersistedOrderReservesSpaceForLiveProviders() {
        var stale = [];
        for (var i = 0; i < ProviderOrder.maximumProviderItems; i++) {
            stale.push("stale-" + i);
        }
        var moved = ProviderOrder.movedOrder(["codex", "gemini"], stale.join(","), 1, -1).split(",");
        compare(moved.length, ProviderOrder.maximumProviderItems);
        compare(moved.slice(-2).join(","), "gemini,codex");
        compare(moved.slice(0, -2).join(","), stale.slice(0, -2).join(","));

        var configured = ["codex"].concat(stale.slice(0, -1));
        moved = ProviderOrder.movedOrder(["codex", "gemini"], configured.join(","), 1, -1).split(",");
        compare(moved.length, ProviderOrder.maximumProviderItems);
        compare(moved[0], "gemini");
        compare(moved[moved.length - 1], "codex");
        compare(moved.slice(1, -1).join(","), stale.slice(0, -2).join(","));
    }

    function test_rejectsUnsafeOrderTokensAndBoundsTheProviderList() {
        var providers = [];
        for (var i = 0; i < 300; i++) {
            providers.push({
                provider: "provider-" + i
            });
        }

        var ordered = ProviderOrder.orderedItems(providers, "constructor,__proto__,provider-12");

        compare(ordered.length, ProviderOrder.maximumProviderItems);
        compare(ordered[0].provider, "provider-12");
    }

    function test_toggleFollowsRosterOrderAndKeepsAbsentSelection() {
        var roster = ["codex", "claude", "gemini"];

        var next = ProviderOrder.toggledSelection(roster, ["claude"], "gemini", true);
        compare(next.join(","), "claude,gemini");

        next = ProviderOrder.toggledSelection(roster, ["claude", "gemini"], "claude", false);
        compare(next.join(","), "gemini");

        // Roster order wins even when the stored selection lists another order.
        next = ProviderOrder.toggledSelection(roster, ["gemini", "codex"], "claude", true);
        compare(next.join(","), "codex,claude,gemini");

        // A selected provider missing from the roster survives a later toggle.
        next = ProviderOrder.toggledSelection(["codex"], ["codex", "opencode"], "codex", false);
        compare(next.join(","), "opencode");
    }

    function test_toggleRejectsMalformedInput() {
        // A provider can only be toggled into the selection through a roster
        // entry, so an empty roster yields an empty selection.
        var next = ProviderOrder.toggledSelection(null, null, "codex", true);
        compare(next.join(","), "");
        next = ProviderOrder.toggledSelection(["codex"], "claude", "claude", false);
        compare(next.join(","), "");
        next = ProviderOrder.toggledSelection(["codex"], ["codex"], "", true);
        compare(next.join(","), "codex");
        next = ProviderOrder.toggledSelection(["codex"], ["codex"], new Array(600).join("x"), true);
        compare(next.join(","), "codex");
        next = ProviderOrder.toggledSelection(["codex"], ["codex"], "constructor", true);
        compare(next.join(","), "codex");
    }

    function test_toggleNormalizesProviderIDs() {
        var next = ProviderOrder.toggledSelection(["groqcloud"], [], "groqcloud", true);
        compare(next.join(","), "groq");
        next = ProviderOrder.toggledSelection(["groq"], ["groq"], "GROQCLOUD", false);
        compare(next.join(","), "");
        // A stored raw spelling still toggles through its canonical ID.
        next = ProviderOrder.toggledSelection(["groqcloud"], ["groqcloud"], "groqcloud", false);
        compare(next.join(","), "");
        next = ProviderOrder.toggledSelection(["groqcloud", "codex"], ["groqcloud"], "codex", true);
        compare(next.join(","), "groq,codex");
    }

    function test_toggleDeduplicatesWithoutMutatingInputs() {
        var roster = ["groqcloud", "GROQ", "codex", "constructor"];
        var selected = ["CODEX", "groqcloud", "groq", "missing", "constructor"];
        var next = ProviderOrder.toggledSelection(roster, selected, "codex", false);
        compare(next, ["groq", "missing"]);
        compare(roster, ["groqcloud", "GROQ", "codex", "constructor"]);
        compare(selected, ["CODEX", "groqcloud", "groq", "missing", "constructor"]);
    }
}
