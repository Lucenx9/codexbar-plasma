import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// Rule that opens a provider page section. It sits closer to the heading it
// introduces than to the section it closes, so a meter above never reads as
// part of the rule.
Kirigami.Separator {
    Layout.fillWidth: true
    Layout.topMargin: Kirigami.Units.largeSpacing
    Layout.bottomMargin: Kirigami.Units.smallSpacing
}
