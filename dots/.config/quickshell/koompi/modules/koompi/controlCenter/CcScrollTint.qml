import QtQuick
import QtQuick.Controls

// StyledScrollBar draws its handle in a theme colour with no property to pass another, so the panel binds it here
Binding {
    id: tint

    required property Flickable view

    target: tint.view.ScrollBar.vertical?.contentItem ?? null
    property: "color"
}
