// SPDX-License-Identifier: MIT
// Indicator in de rechterbovenhoek die de live-zenderkiezer opent.

import QtQuick
import org.kde.kirigami as Kirigami

AbstractIndicator {
    id: liveIcon

    signal activated()

    icon.name: "video-television-symbolic"
    text: i18n("Live tv")

    onClicked: liveIcon.activated()
}
