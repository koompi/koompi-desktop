import qs.modules.common
import QtQuick
import QtQuick.Controls.Material
import QtQuick.Controls

ProgressBar {
    id: root
    property color barColor: Appearance.colors.colPrimary
    indeterminate: true
    Material.accent: root.barColor
}
