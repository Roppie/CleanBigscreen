// SPDX-License-Identifier: MIT
//
// StreamingDelegate — tegel voor de secties "Lokale streaming" en
// "Gratis streaming".
//
// Zelfde tegel (IconDelegate) en hetzelfde lanceerpad als de Favorieten:
// Plasmoid.applicationListModel.runApplication() met de storageId van het
// .desktop-bestand, inclusief opstartscherm en "maximaliseer als hij al
// draait". Geen extra badge: het LIVE-label is eruit (het maakte de tegels
// drukker zonder iets toe te voegen — de live-zenders staan in de
// Live-tv-kiezer).

import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.bigscreen as Bigscreen
import org.kde.plasma.plasmoid

IconDelegate {
    id: delegate

    // storageId van het .desktop-bestand (bv. "WebApp-ARTE.desktop")
    property string storageId: ""

    useIconColors: Plasmoid.configuration.coloredTiles

    onClicked: {
        Bigscreen.NavigationSoundEffects.playClickedSound();
        if (Plasmoid.applicationListModel.isApplicationRunning(delegate.storageId)) {
            Plasmoid.applicationListModel.maximizeApplication(delegate.storageId);
        } else {
            Plasmoid.showAppLaunchScreen(delegate.text, delegate.icon.name);
            Plasmoid.applicationListModel.runApplication(delegate.storageId);
        }
    }
}
