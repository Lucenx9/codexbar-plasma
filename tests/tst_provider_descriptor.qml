import QtQuick
import QtTest
import "../contents/ui/config/ProviderDescriptor.js" as ProviderDescriptor

TestCase {
    name: "ProviderDescriptor"

    function field(overrides) {
        var result = {
            id: "workspace",
            kind: "text",
            title: "Workspace",
            value: "alpha",
            writeCommand: ["codexbar", "config", "set", "--value", "{value}"]
        }
        return Object.assign(result, overrides)
    }

    function action(overrides) {
        var result = {
            id: "refresh",
            title: "Refresh",
            command: ["codexbar", "config", "action", "refresh"]
        }
        return Object.assign(result, overrides)
    }

    function descriptor(fields, actions) {
        return { schemaVersion: 1, fields: fields || [], actions: actions || [] }
    }

    function test_publishesDescriptorBounds() {
        compare(ProviderDescriptor.maximumFields, 32)
        compare(ProviderDescriptor.maximumActions, 32)
        compare(ProviderDescriptor.maximumOptions, 64)
        compare(ProviderDescriptor.maximumCommandTokens, 64)
        compare(ProviderDescriptor.maximumTokenLength, 2048)
    }

    function test_unknownOrMissingSchemaIsInert() {
        var inputs = [
            null,
            undefined,
            {},
            { schemaVersion: 2 },
            { schemaVersion: "invalid" },
            { schemaVersion: true },
            { schemaVersion: "1" },
            { schemaVersion: [1] },
            { schemaVersion: 1.5 }
        ]
        for (var i = 0; i < inputs.length; i++) {
            var normalized = ProviderDescriptor.normalize(inputs[i])
            compare(normalized.schemaVersion, 0)
            compare(normalized.fields.length, 0)
            compare(normalized.actions.length, 0)
        }
    }

    function test_normalizesSupportedFieldsAndActions() {
        var normalized = ProviderDescriptor.normalize(descriptor([
            field({ kind: "text" }),
            field({
                id: "apiKey",
                kind: "secret",
                writeCommand: ["codexbar", "config", "set-api-key", "--stdin"]
            }),
            field({ id: "region", kind: "enum", options: [{ id: "eu", title: "Europe" }] }),
            field({ id: "enabled", kind: "boolean", value: false }),
            field({ id: "limit", kind: "number", value: 0 })
        ], [action()]), function(identifier) { return "Fallback " + identifier })

        compare(normalized.schemaVersion, 1)
        compare(normalized.fields.length, 5)
        compare(normalized.actions.length, 1)
        compare(normalized.fields[3].value, false)
        compare(normalized.fields[3].valueText, "false")
        compare(normalized.fields[4].value, 0)
        compare(normalized.fields[4].valueText, "0")
    }

    function test_malformedKindsPreserveHealthySiblings_data() {
        return [
            { tag: "array", kind: ["text"] },
            { tag: "non-coercible", kind: { toString: null } }
        ]
    }

    function test_malformedKindsPreserveHealthySiblings(data) {
        var normalized = ProviderDescriptor.normalize(descriptor([
            field({ id: "invalidField", kind: data.kind }), field()
        ], [
            action({ id: "invalidAction", kind: data.kind }), action()
        ]))
        compare(normalized.fields.map(item => item.id), ["workspace"])
        compare(normalized.actions.map(item => item.id), ["refresh"])
        compare(normalized.actions[0].kind, "command")
    }

    function test_missingTitleUsesValidatedFieldIdentifier() {
        var seen = ""
        var normalized = ProviderDescriptor.normalize(descriptor([
            field({ id: "workspace.id", title: "" })
        ]), function(identifier) {
            seen = identifier
            return "Known title"
        })

        compare(seen, "workspace.id")
        compare(normalized.fields[0].title, "Known title")
    }

    function test_structuredDisplayTextUsesFallbacksInsteadOfObjectStrings() {
        var called = false
        var normalized = ProviderDescriptor.normalize(descriptor([
            field({ title: { malformed: true }, description: ["bad"] }),
            field({ id: "region", kind: "enum", options: [
                { id: "eu", title: { malformed: true } }
            ] })
        ], [
            action({ title: { malformed: true }, description: ["bad"] })
        ]), function() {
            called = true
            return "Fallback"
        })

        verify(called)
        compare(normalized.fields[0].title, "Fallback")
        compare(normalized.fields[0].description, "")
        compare(normalized.fields[1].options[0].title, "eu")
        compare(normalized.actions.length, 0)
    }

    // Titles and descriptions are CLI-supplied display text: they must stay
    // inside their render budget and must never carry a credential from a
    // provider payload into the settings page.
    function test_boundsAndRedactsDescriptorDisplayText() {
        var overlongTitle = "t".repeat(400)
        var overlongDescription = "d".repeat(900)
        var normalized = ProviderDescriptor.normalize(descriptor([
            field({
                id: "region",
                kind: "enum",
                title: overlongTitle,
                description: overlongDescription,
                options: [{ id: "eu", title: "o".repeat(400) }]
            }),
            field({ id: "token", title: "api-key: sk-live1234567890abcdef" })
        ], [
            action({ title: overlongTitle, description: overlongDescription })
        ]))

        compare(normalized.fields[0].title.length, 120)
        compare(normalized.fields[0].description.length, 500)
        compare(normalized.fields[0].options[0].title.length, 120)
        compare(normalized.actions[0].title.length, 120)
        compare(normalized.actions[0].description.length, 500)
        verify(normalized.fields[1].title.indexOf("sk-live") === -1)
        verify(normalized.fields[1].title.indexOf("[redacted]") !== -1)
    }

    function test_numericZeroSelectsMatchingOption() {
        var normalized = ProviderDescriptor.normalize(descriptor([
            field({
                id: "region",
                kind: "enum",
                value: 0,
                options: [{ id: "other" }, { id: "0", title: "Zero" }]
            })
        ]))

        compare(normalized.fields[0].value, 0)
        compare(normalized.fields[0].valueText, "0")
        compare(normalized.fields[0].selectedOptionIndex, 1)
    }

    function test_boundsFieldsActionsAndOptionsBeforeRendering() {
        var fields = []
        var actions = []
        var options = []
        for (var i = 0; i < 80; i++) {
            fields.push(field({ id: "field" + i, kind: "enum", options: options }))
            actions.push(action({ id: "action" + i }))
            options.push({ id: "option" + i })
        }
        var normalized = ProviderDescriptor.normalize(descriptor(fields, actions))

        compare(normalized.fields.length, 32)
        compare(normalized.actions.length, 32)
        compare(normalized.fields[0].options.length, 64)
    }

    function test_rejectsInvalidIdentifiersKindsAndOversizedStringValues() {
        var oversized = "x".repeat(ProviderDescriptor.maximumTokenLength + 1)
        var normalized = ProviderDescriptor.normalize(descriptor([
            field({ id: " leading" }),
            field({ id: "../escape" }),
            field({ id: "prototype pollution" }),
            field({ id: "x".repeat(129) }),
            field({ id: "unsupported", kind: "command" }),
            field({ id: "oversized", value: oversized }),
            field({ id: "healthy" })
        ]))

        compare(normalized.fields.length, 1)
        compare(normalized.fields[0].id, "healthy")
    }

    function test_dropsInvalidOptionsAndStructuredValues() {
        var normalized = ProviderDescriptor.normalize(descriptor([
            field({
                id: "region",
                kind: "enum",
                value: { nested: true },
                options: [null, { id: "../bad" }, { id: "good", title: ["bad"] }]
            })
        ]))

        compare(normalized.fields[0].value, "")
        compare(normalized.fields[0].options.length, 1)
        compare(normalized.fields[0].options[0].id, "good")
    }

    function test_rejectsOversizedOrMalformedCommandTokens() {
        var command = field().writeCommand
        var atLimit = command.concat(new Array(ProviderDescriptor.maximumCommandTokens - command.length).fill("token"))
        var token = "x".repeat(ProviderDescriptor.maximumTokenLength)
        var normalized = ProviderDescriptor.normalize(descriptor([
            field({ id: "tooMany", writeCommand: atLimit.concat("token") }),
            field({ id: "tooLong", writeCommand: command.concat(token + "x") }),
            field({ id: "nonString", writeCommand: command.concat(42) }),
            field({ id: "empty", writeCommand: command.concat("") }),
            field({ id: "healthy", writeCommand: atLimit }),
            field({ id: "longToken", writeCommand: command.concat(token) })
        ]))

        compare(normalized.fields.map(item => item.id), ["healthy", "longToken"])
    }

    function test_rejectsFieldsWithoutTheWriteChannelForTheirKind() {
        var normalized = ProviderDescriptor.normalize(descriptor([
            field({ id: "textWithoutValue", writeCommand: [
                "codexbar", "config", "set", "--flag"
            ] }),
            field({ id: "secretWithValue", kind: "secret", writeCommand: [
                "codexbar", "config", "set-api-key", "{value}"
            ] }),
            field({ id: "secretWithoutStdin", kind: "secret", writeCommand: [
                "codexbar", "config", "set-api-key", "--json-only"
            ] }),
            field({ id: "healthyText" }),
            field({ id: "healthySecret", kind: "secret", writeCommand: [
                "codexbar", "config", "set-api-key", "--stdin"
            ] })
        ]))

        compare(normalized.fields.length, 2)
        compare(normalized.fields[0].id, "healthyText")
        compare(normalized.fields[1].id, "healthySecret")
    }

    // set-api-key stores a credential, so only the secret kind, which writes
    // through stdin, may use it. Any other kind would put the typed key in the
    // command line, which /proc/<pid>/cmdline exposes.
    function test_apiKeyWritesAreSecretOnly() {
        var mislabeled = [
            field({ id: "textKey", writeCommand: [
                "codexbar", "config", "set-api-key", "--provider", "openrouter", "--value", "{value}"
            ] }),
            field({ id: "numberKey", kind: "number", writeCommand: [
                "codexbar", "config", "set-api-key", "{value}"
            ] }),
            field({ id: "enumKey", kind: "enum", options: [{ id: "a" }], writeCommand: [
                "codexbar", "config", "set-api-key", "--key={value}"
            ] }),
            field({ id: "booleanKey", kind: "boolean", writeCommand: [
                "codexbar", "config", "set-api-key", "{value}", "--stdin"
            ] })
        ]
        var normalized = ProviderDescriptor.normalize(descriptor(mislabeled.concat([field({ id: "healthyText" })])))
        compare(normalized.fields.length, 1)
        compare(normalized.fields[0].id, "healthyText")

        // The write plan is the second gate: a field mutated after
        // normalization must not reach the command line either.
        var key = "sk-synthetic-must-not-appear"
        for (var i = 0; i < mislabeled.length; i++) {
            var mutated = ProviderDescriptor.normalize(descriptor([field()])).fields[0]
            mutated.kind = mislabeled[i].kind
            mutated.writeCommand = mislabeled[i].writeCommand
            var plan = ProviderDescriptor.planFieldWrite(mutated, key, "codexbar")
            verify(!plan.ok, mislabeled[i].id)
            compare(plan.reason, "unsupportedCommand")
            compare(plan.commandLine.indexOf(key), -1)
        }
    }

    function test_firstAllowlistGateRejectsWrongCommands() {
        var normalized = ProviderDescriptor.normalize(descriptor([
            field({ id: "binary", writeCommand: ["other", "config", "set", "--value", "{value}"] }),
            field({ id: "group", writeCommand: ["codexbar", "usage", "set", "--value", "{value}"] }),
            field({ id: "subcommand", writeCommand: ["codexbar", "config", "action", "--value", "{value}"] }),
            field({ id: "healthy" })
        ], [
            action({ id: "fieldCommand", command: ["codexbar", "config", "set"] }),
            action({ id: "healthyAction" })
        ]))

        compare(normalized.fields.map(item => item.id), ["healthy"])
        compare(normalized.actions.map(item => item.id), ["healthyAction"])
    }

    function test_secondAllowlistGateRejectsMutatedCapabilities() {
        var secret = field({ id: "key", kind: "secret", writeCommand: ["codexbar", "config", "set-api-key", "--stdin"] })
        var normalized = ProviderDescriptor.normalize(descriptor([field(), secret], [action()]))
        var textField = normalized.fields[0]
        var secretField = normalized.fields[1]
        verify(ProviderDescriptor.planFieldWrite(textField, "value", "codexbar").ok)
        verify(ProviderDescriptor.planSecretPrompt(secretField, "codexbar").ok)
        textField.writeCommand[0] = "other"
        secretField.writeCommand[0] = "other"
        normalized.actions[0].command = ["codexbar", "config", "set"]

        verify(!ProviderDescriptor.planFieldWrite(textField, "value", "codexbar").ok)
        verify(!ProviderDescriptor.planSecretPrompt(secretField, "codexbar").ok)
        verify(!ProviderDescriptor.planAction(normalized.actions[0], "codexbar").ok)
    }

    function test_fieldPlanQuotesCommandPathAndReplacementAsSingleTokens() {
        var normalized = ProviderDescriptor.normalize(descriptor([field()]))
        var plan = ProviderDescriptor.planFieldWrite(
            normalized.fields[0], "x'; touch /tmp/pwned; '", "/opt/codex bar's/codexbar")

        verify(plan.ok)
        compare(plan.commandLine,
            "'/opt/codex bar'\\''s/codexbar' 'config' 'set' '--value' 'x'\\''; touch /tmp/pwned; '\\'''" )
    }

    function test_onlyLiteralFirstCodexbarTokenUsesConfiguredPath() {
        var normalized = ProviderDescriptor.normalize(descriptor([
            field({ writeCommand: ["codexbar", "config", "set", "{value}", "codexbar"] })
        ]))
        var plan = ProviderDescriptor.planFieldWrite(normalized.fields[0], "unused", "/custom/codexbar")

        verify(plan.ok)
        compare(plan.commandLine, "'/custom/codexbar' 'config' 'set' 'unused' 'codexbar'")
    }

    function test_genericFieldPlanRejectsSecretBeforeInterpolation() {
        var normalized = ProviderDescriptor.normalize(descriptor([
            field({ kind: "secret", writeCommand: ["codexbar", "config", "set-api-key", "--stdin"] })
        ]))
        var marker = "must-not-appear"
        var plan = ProviderDescriptor.planFieldWrite(normalized.fields[0], marker, "codexbar")

        verify(!plan.ok)
        compare(plan.reason, "secretRequiresPrompt")
        compare(plan.commandLine.indexOf(marker), -1)
    }

    function test_genericFieldPlanRequiresValuePlaceholder() {
        var normalized = ProviderDescriptor.normalize(descriptor([
            field(),
            field({ id: "healthy", writeCommand: ["codexbar", "config", "set", "--value", "{value}"] })
        ]))
        normalized.fields[0].writeCommand = ["codexbar", "config", "set", "--flag"]
        var plan = ProviderDescriptor.planFieldWrite(normalized.fields[0], "dropped", "codexbar")

        verify(!plan.ok)
        compare(plan.reason, "missingValuePlaceholder")
        compare(plan.commandLine.indexOf("dropped"), -1)
        verify(ProviderDescriptor.planFieldWrite(normalized.fields[1], "kept", "codexbar").ok)
    }

    function test_secretPromptPlanRejectsNonSecretAndValueChannelCommands() {
        var normalized = ProviderDescriptor.normalize(descriptor([
            field({ writeCommand: ["codexbar", "config", "set", "--value", "{value}"] }),
            field({ id: "secretWithValue", kind: "secret", writeCommand: ["codexbar", "config", "set-api-key", "--stdin"] })
        ]))
        normalized.fields[1].writeCommand = [
            "codexbar", "config", "set-api-key", "{value}"
        ]

        verify(!ProviderDescriptor.planSecretPrompt(normalized.fields[0], "codexbar").ok)
        var valueChannelPlan = ProviderDescriptor.planSecretPrompt(normalized.fields[1], "codexbar")
        verify(!valueChannelPlan.ok)
        compare(valueChannelPlan.reason, "unsupportedCommand")
    }

    function test_secretPromptPlanHasNoValueChannel() {
        var normalized = ProviderDescriptor.normalize(descriptor([
            field({ kind: "secret", writeCommand: ["codexbar", "config", "set-api-key", "--stdin"] })
        ]))
        var plan = ProviderDescriptor.planSecretPrompt(normalized.fields[0], "/custom/codexbar")

        verify(plan.ok)
        compare(plan.commandLine, "'/custom/codexbar' 'config' 'set-api-key' '--stdin'")
    }

    function test_secretPromptPlanRequiresStdinAfterMutation() {
        var normalized = ProviderDescriptor.normalize(descriptor([
            field({ kind: "secret", writeCommand: [
                "codexbar", "config", "set-api-key", "--stdin"
            ] })
        ]))
        normalized.fields[0].writeCommand = [
            "codexbar", "config", "set-api-key", "--json-only"
        ]

        verify(!ProviderDescriptor.planSecretPrompt(
            normalized.fields[0], "codexbar").ok)
    }

    function test_actionPlanAppliesSecondAllowlistAndQuotesTokens() {
        var normalized = ProviderDescriptor.normalize(descriptor([], [
            action({ command: ["codexbar", "config", "action", "open dashboard"] })
        ]))
        var plan = ProviderDescriptor.planAction(normalized.actions[0], "codexbar")

        verify(plan.ok)
        compare(plan.commandLine, "'codexbar' 'config' 'action' 'open dashboard'")
    }

    function test_safeHttpsUrlPreservesCurrentPrefixPolicy() {
        compare(ProviderDescriptor.safeHttpsUrl("  HTTPS://example.com/path  "), "HTTPS://example.com/path")
        compare(ProviderDescriptor.safeHttpsUrl("http://example.com"), "")
        compare(ProviderDescriptor.safeHttpsUrl("javascript:alert(1)"), "")
        compare(ProviderDescriptor.safeHttpsUrl(null), "")
    }

    function test_safeHttpsUrlRejectsOverlongUrls() {
        var base = "https://example.com/"
        var boundary = base + "a".repeat(2048 - base.length)
        compare(ProviderDescriptor.safeHttpsUrl(boundary), boundary)
        compare(ProviderDescriptor.safeHttpsUrl(boundary + "a"), "")
    }
}
