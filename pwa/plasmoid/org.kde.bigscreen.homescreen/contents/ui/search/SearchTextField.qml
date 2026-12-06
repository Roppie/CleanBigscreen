// SPDX-FileCopyrightText: 2025 Devin Lin <devin@kde.org>
// SPDX-License-Identifier: LGPL-2.0-or-later

import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import QtQuick.Controls as QQC2

import org.kde.plasma.components 3.0 as PlasmaComponents
import org.kde.plasma.extras 2.0 as PlasmaExtras
import org.kde.plasma.private.nanoshell as NanoShell

import org.kde.kirigami as Kirigami
import org.kde.ki18n

PlasmaComponents.TextField {
    id: root
    // transparant zoekveld: alleen een lichte waas + witte lijn bij focus
    background: Rectangle {
        radius: Kirigami.Units.gridUnit * 0.4
        color: Qt.rgba(0, 0, 0, 0.55)
        border.width: Math.max(2, Math.round(Kirigami.Units.gridUnit * 0.12))
        border.color: root.activeFocus ? "white" : Qt.rgba(1, 1, 1, 0.25)
    }

    leftPadding: Kirigami.Units.gridUnit + searchIcon.anchors.leftMargin + searchIcon.width
    rightPadding: Kirigami.Units.gridUnit
    topPadding: Kirigami.Units.gridUnit * 2
    bottomPadding: Kirigami.Units.gridUnit

    color: "white"
    placeholderTextColor: Qt.rgba(1, 1, 1, 0.7)
    placeholderText: i18nd("cleanbigscreen", "Search…")
    inputMethodHints: Qt.ImhNoPredictiveText // don't need to press "enter" to update text

    font.weight: Font.Light
    font.pixelSize: 32

    Kirigami.Icon {
        id: searchIcon
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: Math.round((parent.topPadding - parent.bottomPadding) / 2)

        implicitHeight: Kirigami.Units.iconSizes.medium
        implicitWidth: Kirigami.Units.iconSizes.medium
        color: Kirigami.Theme.textColor

        source: "search"
    }
}