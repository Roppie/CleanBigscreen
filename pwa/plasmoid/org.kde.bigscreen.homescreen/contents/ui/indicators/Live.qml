// SPDX-License-Identifier: MIT
// Indicator in de rechterbovenhoek die de live-zenderkiezer opent.

import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.ki18n

AbstractIndicator {
    id: liveIcon

    signal activated()

    icon.name: "video-television-symbolic"
    text: i18nd("cleanbigscreen", "Live TV")

    onClicked: liveIcon.activated()
}
