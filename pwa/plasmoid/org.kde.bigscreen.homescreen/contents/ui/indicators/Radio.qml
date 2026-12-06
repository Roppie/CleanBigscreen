// SPDX-License-Identifier: MIT
// Indicator in de rechterbovenhoek die de radiozenderkiezer opent.

import QtQuick
import org.kde.kirigami as Kirigami

AbstractIndicator {
    id: radioIcon

    signal activated()

    icon.name: "radio-symbolic"
    text: i18n("Radio")

    onClicked: radioIcon.activated()
}
