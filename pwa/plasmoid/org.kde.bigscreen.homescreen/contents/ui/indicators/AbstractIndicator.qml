/*
    SPDX-FileCopyrightText: 2019 Marco Martin <mart@kde.org>
    SPDX-FileCopyrightText: 2013-2017 Jan Grulich <jgrulich@redhat.com>
    SPDX-FileCopyrightText: 2025 Devin Lin <devin@kde.org>

    SPDX-License-Identifier: LGPL-2.1-only OR LGPL-3.0-only OR LicenseRef-KDE-Accepted-LGPL
*/

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2

import org.kde.plasma.components as PlasmaComponents
import org.kde.bigscreen as Bigscreen
import org.kde.kirigami as Kirigami
import org.kde.ksvg as KSvg

PlasmaComponents.ToolButton {
    id: button

    Kirigami.Theme.inherit: false
    Kirigami.Theme.colorSet: Kirigami.Theme.Complementary
    // witte selectierand i.p.v. de blauwe accentkleur: beter zichtbaar vanaf
    // de bank en in dezelfde stijl als de rijen eronder
    Kirigami.Theme.highlightColor: "white"

    // Waar gaan we heen met 'omlaag'? (ingevuld door de homescreen-header)
    property Item downTarget: null

    Layout.preferredWidth: height

    leftPadding: Kirigami.Units.smallSpacing
    topPadding: Kirigami.Units.smallSpacing
    rightPadding: Kirigami.Units.smallSpacing
    bottomPadding: Kirigami.Units.smallSpacing

    background: Bigscreen.DelegateBackground {
        control: button
        raisedBackground: false
        translucentHighlight: true
    }

    // Naam van het icoon: gewoon witte tekst met een dunne omlijning in
    // plaats van de zwarte tooltip-plaat van Plasma.
    Text {
        visible: button.text.length > 0 && (button.focus || button.hovered)
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.bottom
        anchors.topMargin: Math.round(Kirigami.Units.gridUnit * 0.2)
        text: button.text
        color: "white"
        style: Text.Outline
        styleColor: Qt.rgba(0, 0, 0, 0.8)
        font.pixelSize: Math.round(Kirigami.Units.gridUnit * 0.85)
        font.weight: Font.DemiBold
    }

    contentItem: Kirigami.Icon {
        id: icon
        source: button.icon.name
    }

    Keys.onReturnPressed: (event)=> {
        clicked();
    }

    onClicked: (event)=> {
        Bigscreen.NavigationSoundEffects.playClickedSound()
    }

    Keys.onPressed: (event)=> {
        switch (event.key) {
            case Qt.Key_Down:
                if (button.downTarget) {
                    event.accepted = true
                    button.downTarget.forceActiveFocus()
                }
            case Qt.Key_Right:
            case Qt.Key_Left:
            case Qt.Key_Tab:
            case Qt.Key_Backtab:
                Bigscreen.NavigationSoundEffects.playMovingSound();
                break;
            default:
                break;
        }
    }
}
