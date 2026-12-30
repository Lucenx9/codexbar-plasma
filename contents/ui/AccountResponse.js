.pragma library
.import "Guards.js" as Guards
.import "ProviderNormalizer.mjs" as Normalizer
.import "ProviderSnapshot.js" as ProviderSnapshot
.import "CliResponse.mjs" as CliResponse

// An empty named-account list is a successful result. Failed refreshes carry
// no options so the controller can retain the last successful list. Successes
// report availability: "named", "none" (default sign-in only) or "unsupported".
function response(stdoutValue, stderrValue, providerID, receivedAtMs, exitCode) {
    var parsed = CliResponse.decode(stdoutValue, stderrValue, exitCode, Normalizer.maximumAccountSnapshots);
    if (parsed.outcome !== "success") return parsed;
    var payload = parsed.payload;
    return records(payload, providerID, receivedAtMs);
}

// Skip sibling quota windows, but keep all candidates for the normal scope
// check and healthy-duplicate preference. If none survives, the full reply
// distinguishes a missing selection from a command-wide failure.
function selectedCodexAccounts(payload, receivedAtMs, selectedAccount) {
    if (Array.isArray(payload) && payload.length > 1) {
        var candidates = payload.slice(0, Normalizer.maximumAccountSnapshots).filter(function(item) {
            return Normalizer.isCliRecord(item)
                && Normalizer.accountKey(ProviderSnapshot.accountIdentity(item)) === selectedAccount;
        });
        var matches = records(candidates, "codex", receivedAtMs);
        if (matches.outcome === "success" && matches.options.length > 0) return matches;
    }
    return records(payload, "codex", receivedAtMs);
}

function records(payload, providerID, receivedAtMs) {
    var key = Normalizer.normalizedProviderID(providerID);
    if (key.length === 0) return {outcome: "empty", message: ""};
    var items = Array.isArray(payload) ? payload : [payload];
    var options = [];
    var failure = null;
    var sawMissingTokenAccounts = false;
    var sawUnsupportedTokenAccounts = false;
    for (var i = 0; i < Math.min(items.length, Normalizer.maximumAccountSnapshots); i++) {
        if (!Normalizer.isCliRecord(items[i])) continue;
        var snapshot;
        try {
            if (!Normalizer.providerMatchesScope(items[i], key)) continue;
            var record = Guards.copyObject(items[i]);
            record.provider = key;
            snapshot = ProviderSnapshot.normalize(record, receivedAtMs);
        } catch (error) {
            failure = {outcome: "recordError", message: ProviderSnapshot.message(error.message)};
            continue;
        }
        if (snapshot.commandFailed && Normalizer.accountLabel(snapshot).length === 0) {
            if (Normalizer.isMissingTokenAccountsError(snapshot.error)) {
                sawMissingTokenAccounts = true;
            } else if (Normalizer.isUnsupportedTokenAccountsError(snapshot.error)) {
                sawUnsupportedTokenAccounts = true;
            } else {
                failure = {outcome: "commandFailed", message: snapshot.error};
            }
            continue;
        }
        options.push(snapshot);
    }
    options = Normalizer.dedupeAccountOptions(options);
    if (options.length === 0) {
        if (failure) return failure;
        if (sawUnsupportedTokenAccounts) return {outcome: "success", options: [], availability: "unsupported", message: ""};
        if (items.length > 0 && !sawMissingTokenAccounts) return {outcome: "empty", message: ""};
    }
    return {outcome: "success", options: options, availability: options.length > 0 ? "named" : "none", message: ""};
}
