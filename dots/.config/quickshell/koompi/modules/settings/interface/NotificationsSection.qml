import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.common
import qs.modules.common.widgets

ContentSection {
    icon: "notifications"
    title: Translation.tr("Notifications")

    ConfigSpinBox {
        icon: "av_timer"
        text: Translation.tr("Timeout duration (if not defined by notification) (ms)")
        value: Config.options.notifications.timeout
        from: 1000
        to: 60000
        stepSize: 1000
        onValueChanged: {
            Config.options.notifications.timeout = value;
        }
    }
}
