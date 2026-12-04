import qs.modules.common
import qs.modules.common.widgets
import QtQuick

// An empty pane's one line: what the pane is for, or why its list is empty.
StyledText {
    anchors.centerIn: parent
    width: parent.width - Appearance.spacing.large * 2
    horizontalAlignment: Text.AlignHCenter
    wrapMode: Text.Wrap
    color: Appearance.colors.colOnSurfaceVariant
}
