.pragma library
.import "Guards.js" as Guards
.import "ProviderNormalizer.mjs" as Normalizer
.import "ProviderSnapshot.js" as ProviderSnapshot
.import "CliResponse.mjs" as CliResponse
.import "AccountResponse.js" as AccountResponse

// Legacy scoped replies can omit the ID. Only supply it for recognizable
// records, so an unrelated object cannot clear a quota.
function hasProviderData(item) {
    return Guards.hasOwnKey(item, "provider") || item.error != null
        || Normalizer.validAccountIdentity(item.account)
        || [item.usage, item.credits, item.resetCredits, item.status, item.openaiDashboard].some(Normalizer.isCliRecord);
}

function providerRecord(item, key) {
    if (!Normalizer.isCliRecord(item)) return null;
    if (!key) return Normalizer.normalizedProviderID(item.provider) ? item : null;
    if (!Normalizer.providerMatchesScope(item, key) || !hasProviderData(item)) return null;
    var record = Guards.copyObject(item);
    record.provider = key;
    return record;
}

// Provider-scoped commands may only replace their requested provider. An
// aggregate response instead needs a valid identity on every accepted record.
// A broken record cannot discard a healthy sibling or strand a queue slot.
function records(payload, providerID, receivedAtMs) {
    var key = Normalizer.normalizedProviderID(providerID);
    var items = Array.isArray(payload) ? payload : [payload];
    var limit = key.length > 0 ? Normalizer.maximumAccountSnapshots : Normalizer.maximumProviderSnapshots;
    var snapshots = [];
    var failure = {outcome: "noProviders", message: ""};
    for (var i = 0; i < Math.min(items.length, limit); i++) {
        try {
            var record = providerRecord(items[i], key);
            if (!record) continue;
            var snapshot = ProviderSnapshot.normalize(record, receivedAtMs);
            // A scoped command has already attributed its error to the requested
            // provider. An aggregate CLI diagnostic cannot create a provider tab.
            if (snapshot.provider === "cli" && snapshot.commandFailed)
                failure = {outcome: "commandFailed", message: snapshot.error};
            else
                snapshots.push(snapshot);
        } catch (error) {
            if (key) failure = {outcome: "invalidJson", message: ProviderSnapshot.message(error.message)};
        }
    }
    snapshots = Normalizer.dedupeProviderSnapshots(snapshots);
    if (snapshots.length === 0) return failure;
    return {outcome: "success", items: snapshots, message: ""};
}

function isEmptyRoster(payload, providerID) {
    return !providerID && Array.isArray(payload) && payload.length === 0;
}

function response(stdoutValue, stderrValue, providerID, receivedAtMs, exitCode, selectedAccount) {
    var parsed = CliResponse.decode(stdoutValue, stderrValue, exitCode,
        providerID ? Normalizer.maximumAccountSnapshots : Normalizer.maximumProviderSnapshots);
    if (parsed.outcome !== "success") return parsed;
    // An aggregate [] confirms no providers; a scoped empty reply or rejected
    // records cannot clear the roster. decode already requires exit 0 for [].
    if (isEmptyRoster(parsed.payload, providerID))
        return {outcome: "emptyRoster", items: [], message: ""};
    // Codex exposes visible accounts through --all-accounts, not --account.
    // Match before provider deduplication can discard the selected record.
    if (providerID === "codex" && typeof selectedAccount === "string" && selectedAccount.length > 0) {
        var accounts = AccountResponse.selectedCodexAccounts(parsed.payload, receivedAtMs, selectedAccount);
        if (accounts.outcome !== "success") return accounts;
        var selected = accounts.options.filter(function(item) {
            return Normalizer.accountKey(item) === selectedAccount;
        });
        return selected.length > 0 ? {outcome: "success", items: selected, message: ""}
            : {outcome: "noProviders", message: ""};
    }
    var result = records(parsed.payload, providerID, receivedAtMs);
    if (result.outcome === "noProviders" && !providerID)
        result.message = ProviderSnapshot.message(stderrValue);
    return result;
}

function roster(stdoutValue, stderrValue, exitCode, includeDisabled) {
    var parsed = CliResponse.decode(stdoutValue, stderrValue, exitCode, 0);
    if (parsed.outcome !== "success") return parsed;
    var entries = Normalizer.normalizeProviderConfigEntries(parsed.payload, includeDisabled);
    return entries === null ? {outcome: "noProviders", message: ""}
        : {outcome: "success", providerIDs: entries.providerIDs, displayNames: entries.displayNames, message: ""};
}
