import QtQuick
import QtQuick.Layouts
import qs.modules.common
import qs.modules.common.widgets

// what the tool said when the last change from one of these rows failed
StyledText {
    id: error

    required property var page
    required property var rows

    visible: text !== ""
    Layout.fillWidth: true
    wrapMode: Text.Wrap
    textFormat: Text.PlainText
    font.pixelSize: Appearance.font.pixelSize.smaller
    color: Appearance.colors.colError
    text: error.page.failure && error.rows.includes(error.page.failure.row) ? error.page.failure.message : ""
}
