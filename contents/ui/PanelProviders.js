.pragma library
.import "Guards.js" as Guards
.import "ProviderOrder.js" as ProviderOrder

var automaticMeterLimit = 4;
var noneValue = ProviderOrder.noneValue;

// Named functions keep the shared selection API visible to qmllint.
function selectionActive(value) {
    return ProviderOrder.selectionActive(value);
}

function configuredProviderIDs(value) {
    return ProviderOrder.configuredSelection(value);
}

function toggledSelection(orderedProviderIDs, selectedProviderIDs, providerID, checked) {
    return ProviderOrder.toggledSelection(orderedProviderIDs, selectedProviderIDs, providerID, checked);
}

function selectionText(providerIDs) {
    return ProviderOrder.selectionText(providerIDs);
}

function meterCandidateLimit(value) {
    return selectionActive(value) ? ProviderOrder.maximumProviderItems : automaticMeterLimit;
}

function usesExtendedSelection(value) {
    return configuredProviderIDs(value).length > automaticMeterLimit;
}

// Filters roster items to the configured panel selection. The popup and every
// other surface keep the unfiltered roster; only panel surfaces call this.
function filteredItems(items, value) {
    var source = Array.isArray(items) ? items.slice(0, ProviderOrder.maximumProviderItems) : [];
    if (!selectionActive(value)) {
        return source;
    }
    var selected = configuredProviderIDs(value);
    if (selected.length === 0) {
        return [];
    }
    var wanted = ({});
    for (var i = 0; i < selected.length; i++) {
        wanted[selected[i]] = true;
    }
    var result = [];
    for (var j = 0; j < source.length; j++) {
        var providerID = ProviderOrder.itemProviderID(source[j]);
        if (providerID.length > 0 && Guards.hasOwnKey(wanted, providerID)) {
            result.push(source[j]);
        }
    }
    return result;
}
