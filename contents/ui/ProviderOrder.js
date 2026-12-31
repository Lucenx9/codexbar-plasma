.pragma library
.import "ProviderIdentity.mjs" as ProviderIdentity
.import "Guards.js" as Guards

var maximumProviderItems = 256;
var maximumProviderOrderLength = maximumProviderItems * (ProviderIdentity.maximumProviderIDLength + 1);

function normalizedProviderID(value) {
    return ProviderIdentity.normalizedProviderID(value);
}

// Empty text selects automatically. A manual selection with no providers
// needs its own token. Neither that token nor commas can name a saved ID.
var noneValue = "__none__";

function storableProviderID(value) {
    var id = normalizedProviderID(value);
    return id === noneValue || id.includes(",") ? "" : id;
}

function selectionActive(value) {
    return String(value || "").trim().length > 0;
}

function configuredSelection(value) {
    return configuredProviderIDs(String(value || "").trim()).filter(id => id !== noneValue);
}

function selectionIDs(values) {
    return Array.isArray(values) ? values.map(storableProviderID).filter(Boolean) : [];
}

function selectionText(providerIDs) {
    return selectionIDs(providerIDs).join(",") || noneValue;
}

function configuredProviderIDs(value) {
    if (!value) {
        return [];
    }
    var tokens = String(value).slice(0, maximumProviderOrderLength).split(",");
    var seen = Object.create(null);
    var result = [];
    for (var i = 0; i < tokens.length && result.length < maximumProviderItems; i++) {
        var providerID = normalizedProviderID(tokens[i]);
        if (providerID.length > 0 && !seen[providerID]) {
            seen[providerID] = true;
            result.push(providerID);
        }
    }
    return result;
}

function itemProviderID(item) {
    if (typeof item === "string") {
        return normalizedProviderID(item);
    }
    return item && typeof item === "object" ? normalizedProviderID(item.provider) : "";
}

function firstProviderIndexes(source) {
    // Only the first match moves. Later aliases and duplicates stay in roster order.
    var firstIndex = Object.create(null);
    for (var i = 0; i < source.length; i++) {
        var providerID = itemProviderID(source[i]);
        if (providerID.length > 0 && firstIndex[providerID] === undefined) {
            firstIndex[providerID] = i;
        }
    }

    return firstIndex;
}

function orderedItems(items, configuredValue) {
    var source = Array.isArray(items) ? items.slice(0, maximumProviderItems) : [];
    var configured = configuredProviderIDs(configuredValue);
    if (configured.length === 0) {
        return source;
    }

    var firstIndex = firstProviderIndexes(source);
    var result = [];
    var usedIndexes = [];
    for (var j = 0; j < configured.length; j++) {
        var index = firstIndex[configured[j]];
        if (index !== undefined) {
            usedIndexes[index] = true;
            result.push(source[index]);
        }
    }

    for (var k = 0; k < source.length; k++) {
        if (!usedIndexes[k]) {
            result.push(source[k]);
        }
    }
    return result;
}

function providerDisplaySortKey(item) {
    var displayName = item && typeof item === "object"
        ? String(item.displayName || "").trim().toLowerCase()
        : "";
    return displayName.length > 0 ? displayName : itemProviderID(item);
}

function compareProviderDisplayNames(left, right) {
    var leftKey = providerDisplaySortKey(left);
    var rightKey = providerDisplaySortKey(right);
    if (leftKey !== rightKey) {
        return leftKey < rightKey ? -1 : 1;
    }

    var leftProviderID = itemProviderID(left);
    var rightProviderID = itemProviderID(right);
    return leftProviderID === rightProviderID ? 0 : (leftProviderID < rightProviderID ? -1 : 1);
}

function settingsGroups(items, configuredValue) {
    var source = Array.isArray(items) ? items.slice(0, maximumProviderItems) : [];
    var enabled = [];
    var disabled = [];

    for (var i = 0; i < source.length; i++) {
        var item = source[i];
        if (!item || typeof item !== "object" || Array.isArray(item)
                || itemProviderID(item).length === 0) {
            continue;
        }
        if (item.enabled === true) {
            enabled.push(item);
        } else {
            disabled.push(item);
        }
    }

    disabled.sort(compareProviderDisplayNames);
    return {
        enabled: orderedItems(enabled, configuredValue),
        disabled: disabled
    };
}

// The persisted order is a preference over every provider the user has ever
// ordered, not just the current roster: moves happen on the visible (enabled)
// subset, but configured tokens without a matching item must survive so a
// re-enabled provider returns to its configured position.
function providerOrderTokens(items, configuredValue) {
    var configured = configuredSelection(configuredValue);
    var ordered = orderedItems(items, configuredValue);
    var liveProviderIDs = [];
    for (var i = 0; i < ordered.length; i++) {
        var providerID = storableProviderID(itemProviderID(ordered[i]));
        if (providerID.length > 0 && liveProviderIDs.indexOf(providerID) === -1) {
            liveProviderIDs.push(providerID);
        }
    }
    // On overflow, discard trailing absent tokens to keep every live provider movable.
    var absentCapacity = maximumProviderItems - liveProviderIDs.length;
    var tokens = [];
    for (var j = 0; j < configured.length; j++) {
        if (liveProviderIDs.indexOf(configured[j]) !== -1) {
            tokens.push(configured[j]);
        } else if (absentCapacity > 0) {
            tokens.push(configured[j]);
            absentCapacity--;
        }
    }
    for (var k = 0; k < liveProviderIDs.length; k++) {
        if (tokens.indexOf(liveProviderIDs[k]) === -1) {
            tokens.push(liveProviderIDs[k]);
        }
    }
    return tokens;
}

function movedOrder(items, configuredValue, index, delta) {
    var ordered = orderedItems(items, configuredValue);
    var tokens = providerOrderTokens(items, configuredValue);
    var from = Math.floor(Number(index));
    var target = from + Math.floor(Number(delta));
    if (!isFinite(from) || !isFinite(target) || from < 0 || from >= ordered.length || target < 0 || target >= ordered.length) {
        return tokens.join(",");
    }

    // Any duplicate makes the visible order ambiguous, even outside the move path.
    var orderedProviderIDs = [];
    for (var rosterIndex = 0; rosterIndex < ordered.length; rosterIndex++) {
        var providerID = itemProviderID(ordered[rosterIndex]);
        if (orderedProviderIDs.indexOf(providerID) !== -1) {
            return tokens.join(",");
        }
        orderedProviderIDs.push(providerID);
    }

    // Rotate only visible slots; intervening disabled providers stay put.
    // Resolve every slot first so missing tokens leave no partial move.
    var step = target < from ? -1 : 1;
    var slots = [];
    for (var i = from; ; i += step) {
        var slot = tokens.indexOf(orderedProviderIDs[i]);
        if (slot < 0) {
            return tokens.join(",");
        }
        slots.push(slot);
        if (i === target) {
            break;
        }
    }
    var movedProviderID = tokens[slots[0]];
    for (var j = 0; j < slots.length - 1; j++) {
        tokens[slots[j]] = tokens[slots[j + 1]];
    }
    tokens[slots[slots.length - 1]] = movedProviderID;
    return tokens.join(",");
}

// Returns the next selection after one toggle. Roster order wins so the stored
// value follows the saved provider order; selected providers missing from the
// current roster survive, so disabling a provider elsewhere does not silently
// drop it from the selection on the next toggle.
function toggledSelection(orderedProviderIDs, selectedProviderIDs, providerID, checked) {
    var selected = selectionIDs(selectedProviderIDs);
    var key = storableProviderID(providerID);
    if (!key) {
        return selected;
    }
    var selectedSet = Object.create(null);
    for (var i = 0; i < selected.length; i++) {
        selectedSet[selected[i]] = true;
    }
    if (checked) {
        selectedSet[key] = true;
    } else {
        delete selectedSet[key];
    }

    var result = [];
    var roster = Array.isArray(orderedProviderIDs) ? orderedProviderIDs : [];
    for (var j = 0; j < roster.length; j++) {
        var candidate = normalizedProviderID(roster[j]);
        if (candidate.length > 0 && Guards.hasOwnKey(selectedSet, candidate)
                && result.indexOf(candidate) === -1) {
            result.push(candidate);
        }
    }
    for (var k = 0; k < selected.length; k++) {
        var prior = selected[k];
        if (Guards.hasOwnKey(selectedSet, prior) && result.indexOf(prior) === -1) {
            result.push(prior);
        }
    }
    // Refuse additions that would push saved, absent IDs past the parser limit.
    return result.length <= maximumProviderItems ? result : selected;
}
