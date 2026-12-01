import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../PanelRules.js" as PanelRules

RowLayout {
    id: editor

    required property var configPage
    required property string elementID
    readonly property var rule: configPage.panelVisibilityRules[elementID]
    readonly property bool usesPercent: rule.condition === "usageAtLeast"
    readonly property bool usesMinutes: rule.condition === "resetWithin"

    spacing: Kirigami.Units.smallSpacing

    Controls.ComboBox {
        objectName: editor.elementID + "VisibilityCondition"
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        Accessible.name: i18n("%1: %2",
            editor.elementID === "text" ? i18n("Show panel text") : i18n("Show each provider meter"),
            displayText)
        textRole: "text"
        valueRole: "value"
        model: [
            {
                text: i18n("Always"),
                value: "always"
            },
            {
                text: i18n("Usage at least"),
                value: "usageAtLeast"
            },
            {
                text: i18n("Reset within"),
                value: "resetWithin"
            },
            {
                text: i18n("Forecast to run out"),
                value: "runOut"
            }
        ]
        currentIndex: PanelRules.conditions.indexOf(editor.rule.condition)
        onActivated: function (index) {
            editor.configPage.setPanelVisibilityRule(editor.elementID, {
                condition: valueAt(index)
            });
            // The interactive pick wrote currentIndex imperatively and severed
            // the declarative binding; restore it so external rule changes,
            // such as restore-defaults on another settings page, keep
            // rendering here.
            currentIndex = Qt.binding(function() {
                return PanelRules.conditions.indexOf(editor.rule.condition)
            })
        }
    }

    Controls.SpinBox {
        objectName: editor.elementID + "VisibilityThreshold"
        visible: editor.usesPercent || editor.usesMinutes
        Accessible.name: editor.usesPercent ? i18n("Minimum usage percent") : i18n("Minutes before reset")
        from: editor.usesPercent ? 0 : 1
        to: editor.usesPercent ? 100 : PanelRules.maximumResetMinutes
        value: editor.usesPercent ? editor.rule.usedPercent : editor.rule.resetMinutes
        editable: true
        // Like the Settings number editors: unreadable or cleared text keeps
        // the current threshold instead of saving the minimum.
        valueFromText: function(text, locale) {
            try {
                const localized = Number.fromLocaleString(locale, text)
                if (isFinite(localized)) {
                    return localized
                }
            } catch (error) {
                // Invalid locale text still needs the compatibility fallback.
            }
            // Five-digit minutes above the maximum keep a grouping the style
            // cannot regroup ("1,2000"); read the whole run so it clamps.
            var match = text.match(/\d(?:[\s.,'\u00a0\u202f]?\d)*/)
            return match ? parseInt(match[0].replace(/\D/g, ""), 10) : value
        }
        onValueModified: {
            editor.configPage.setPanelVisibilityRule(editor.elementID, editor.usesPercent ? {
                usedPercent: value
            } : {
                resetMinutes: value
            })
            // valueModified fires on user edits only; the edit severed the
            // value binding, so re-install it to keep following external rule
            // changes, as other settings pages do after interactive writes.
            value = Qt.binding(function() {
                return editor.usesPercent ? editor.rule.usedPercent : editor.rule.resetMinutes
            })
        }
    }

    PlainControlsLabel {
        visible: editor.usesPercent || editor.usesMinutes
        text: editor.usesPercent ? i18n("%") : i18n("min")
    }
}
