import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents

// Popup scroll content. It lines up with the tab strip on both sides, and
// keeps a small gap from the scroll bar only while one takes up width.
ColumnLayout {
    required property PlasmaComponents.ScrollView scrollView
    readonly property real gutter: scrollView.availableWidth < scrollView.width
        ? Kirigami.Units.smallSpacing : 0

    // Flickable content is not mirrored, but the scroll bar changes sides.
    x: scrollView.mirrored ? gutter : 0
    width: Math.max(0, scrollView.availableWidth - gutter)
}
