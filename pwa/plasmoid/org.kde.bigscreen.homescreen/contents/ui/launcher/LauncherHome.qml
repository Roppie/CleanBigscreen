 
/*
    SPDX-FileCopyrightText: 2019 Aditya Mehra <aix.m@outlook.com>
    SPDX-FileCopyrightText: 2015 Marco Martin <mart@kde.org>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import QtQuick.Window
import QtCore

import org.kde.plasma.plasmoid
import org.kde.kquickcontrolsaddons
import org.kde.kirigami as Kirigami
import org.kde.ki18n
import org.kde.kitemmodels as KItemModels

import "delegates" as Delegates
import org.kde.bigscreen as Bigscreen
import org.kde.private.biglauncher 1.0
import org.kde.plasma.plasma5support as Plasma5Support
import "../verderkijken" as VerderKijken
import org.kde.plasma.private.kicker 0.1 as Kicker

FocusScope {
    id: root

    property Item navigationUp

    property real startY

    // De hulpscripts staan in ~/.local/bin (symlinks naar de repo), zodat er
    // nergens een gebruikersnaam of distro-pad hardcoded in de QML staat.
    readonly property string homePath: String(StandardPaths.writableLocation(StandardPaths.HomeLocation)).replace(/^file:\/\//, "")
    readonly property string binDir: homePath + "/.local/bin"

    // Whether the view has scrolled down at least one row
    readonly property bool scrolledDown: launcherHomeColumn.currentSection && launcherHomeColumn.currentSection !== launcherHomeColumn.firstSection

    // eenmalig: zodra "Verder kijken" data heeft, begint de focus daar
    property bool initialRowFocus: false

    function activateAppView() {
        if (verderKijkenRow.hasContent) {
            verderKijkenRow.forceActiveFocus();
        } else if (favAppsView.visible) {
            favAppsView.forceActiveFocus();
        } else if (recentView.visible) {
            recentView.forceActiveFocus();
        } else {
            appsView.forceActiveFocus();
        }
    }

    Component.onCompleted: activateAppView()

    property var hiddenIds: []

    function hiddenApps(storageId) {
        return hiddenIds.indexOf(storageId) !== -1
    }

    // Lokale streaming: de Vlaamse en Belgische apps. appId is de storageId
    // van het .desktop-bestand (zo lanceert de tegel via dezelfde app-lijst als
    // de Favorieten). VRT MAX, VTM GO en Play zijn PWA's, WTV en Auvio webapps
    // via webapp-open.
    // De tegels komen uit config/tiles.json (zie bin/cbs-json). De
    // ListElements hieronder zijn een fallback voor als dat bestand ontbreekt.
    function fillTileModel(target, rows) {
        if (!rows || rows.length === 0) {
            return
        }
        target.clear()
        for (let i = 0; i < rows.length; ++i) {
            target.append({
                name: rows[i].name || "",
                iconName: rows[i].icon || "",
                appId: rows[i].desktop || ""
            })
        }
    }

    Plasma5Support.DataSource {
        id: tileConfig
        engine: "executable"
        connectedSources: [root.binDir + "/cbs-json tiles"]
        onNewData: function (source, data) {
            tileConfig.disconnectSource(source)
            try {
                const cfg = JSON.parse(data["stdout"] || "{}")
                root.fillTileModel(localModel, cfg.local)
                root.fillTileModel(streamingModel, cfg.streaming)
                root.fillTileModel(gamesModel, cfg.games)
                root.fillTileModel(systemModel, cfg.system)
                if (cfg.hidden) root.hiddenIds = cfg.hidden.map(String)
            } catch (e) {
                console.warn("LauncherHome: tiles.json onleesbaar:", e)
            }
        }
    }

    ListModel {
        id: localModel
        ListElement { name: "VRT MAX"; iconName: "webapp-vrt-max"; appId: "WebApp-VRTMAX.desktop" }
        ListElement { name: "VTM GO"; iconName: "webapp-vtm-go"; appId: "WebApp-VTMGO.desktop" }
        ListElement { name: "Play"; iconName: "webapp-play-go"; appId: "WebApp-PlayGO.desktop" }
        ListElement { name: "WTV"; iconName: "webapp-wtv"; appId: "WebApp-WTV.desktop" }
        ListElement { name: "RTBF Auvio"; iconName: "webapp-rtbf-auvio"; appId: "WebApp-RTBFAuvio.desktop" }
    }

    // Gratis streamingdiensten die in België werken. Rakuten TV Free is er
    // bewust uit: dat vereist Widevine én een apparaat dat hun DRM-server
    // accepteert, en op deze machine wordt de licentie-aanvraag geweigerd
    // (zie STATUS.md). Rakuten Viki werkt wel.
    ListModel {
        id: streamingModel
        ListElement { name: "Plex"; iconName: "webapp-plex"; appId: "WebApp-Plex.desktop" }
        ListElement { name: "ARTE"; iconName: "webapp-arte"; appId: "WebApp-ARTE.desktop" }
        ListElement { name: "wedotv"; iconName: "webapp-wedotv"; appId: "WebApp-wedotv.desktop" }
        ListElement { name: "NASA+"; iconName: "webapp-nasa-plus"; appId: "WebApp-NASAPlus.desktop" }
        ListElement { name: "Internet Archive"; iconName: "webapp-internet-archive"; appId: "WebApp-InternetArchive.desktop" }
        ListElement { name: "Filmzie"; iconName: "webapp-filmzie"; appId: "WebApp-Filmzie.desktop" }
        ListElement { name: "Rakuten Viki"; iconName: "webapp-viki"; appId: "WebApp-RakutenViki.desktop" }
        // Kinderlivestreams (zie ook de zenderkiezer "Live tv"): de echte
        // Nickelodeon/Cartoon Network-apps zijn hier geo-blokkeerd, de
        // YouTube-livestreams van de zenders zelf werken wel.
        ListElement { name: "Nick Jr."; iconName: "webapp-nick-jr"; appId: "WebApp-NickJr.desktop" }
        ListElement { name: "Cartoon Network"; iconName: "webapp-cartoon-network"; appId: "WebApp-CartoonNetwork.desktop" }
    }

    // De drie meegeleverde spellen (pwa/games, kiosk-Chromium via game-open).
    // Ze zijn bewust klein en toetsenbord/airmouse-vriendelijk: flippers met
    // twee pijltjes, snake met de pijltjes, minigolf met de airmouse.
    // Instellingen: één tegel die de grafische instellingen-app opent. Zo is
    // de home screen ook zonder toetsenbord aan te passen.
    ListModel {
        id: systemModel
        ListElement { name: "Settings"; iconName: "preferences-system"; appId: "CleanBigscreen-Settings.desktop" }
    }

    ListModel {
        id: gamesModel
        ListElement { name: "Pinball"; iconName: "game-pinball"; appId: "Game-Pinball.desktop" }
        ListElement { name: "Snake"; iconName: "game-snake"; appId: "Game-Snake.desktop" }
        ListElement { name: "Mini golf"; iconName: "game-minigolf"; appId: "Game-Minigolf.desktop" }
    }

    ColumnLayout {
        id: launcherHomeColumn
        anchors {
            left: parent.left
            right: parent.right
        }
        property Item currentSection
        readonly property Item firstSection: verderKijkenRow.hasContent ? verderKijkenRow : favAppsView.currentViewDownwards

        y: root.startY
        function intendedY() {
            if (!currentSection) {
                return startY;
            } else if (firstSection == currentSection) {
                // De bovenste sectie staat op startY, maar mag niet onderaan
                // het scherm wegvallen (de rij is hoger dan een app-tegelrij).
                return Math.round(startY - Math.max(0, currentSection.height - (root.height - startY)));
            }
            return Math.round(-currentSection.y + startY - currentSection.height / 2);
        }

        onCurrentSectionChanged: {
            // Use manual Animation instead of Behavior to prevent animations every time the screen is resized
            y = y; // Break binding before starting animation to prevent glitches
            yAnim.to = intendedY();
            yAnim.restart();
        }

        NumberAnimation on y {
            id: yAnim
            duration: Kirigami.Units.veryLongDuration
            easing.type: Easing.OutCubic

            // Set binding so that screen resizes affect Y
            onFinished: {
                launcherHomeColumn.y = Qt.binding(() => launcherHomeColumn.intendedY());
            }
        }

        spacing: Kirigami.Units.largeSpacing * 3

        // ---- extra rijen (toegevoegd): echte secties in dezelfde kolom, dus
        // dezelfde marge, tussenruimte, koptypografie en scroll-animatie als
        // "Favorieten" en "Recent".
        VerderKijken.VerderKijkenRow {
            id: verderKijkenRow
            helperScript: root.binDir + "/verderkijken-json"
            refreshMinutes: 10
            Layout.fillWidth: true
            visible: hasContent
            cardWidth: Kirigami.Units.gridUnit * 10
            // De rij past zich aan het scherm: nooit onder de onderrand door.
            maxHeight: Math.max(Kirigami.Units.gridUnit * 12,
                                root.height - root.startY - Kirigami.Units.gridUnit * 2.4)
            keyUpTarget: root.navigationUp
            keyDownTarget: nieuwRow.hasContent ? nieuwRow : favAppsView
            KeyNavigation.up: keyUpTarget
            KeyNavigation.down: keyDownTarget
            onActiveFocusChanged: if (activeFocus) launcherHomeColumn.currentSection = verderKijkenRow
            onHasContentChanged: {
                if (hasContent && !root.initialRowFocus && favAppsView.activeFocus) {
                    root.initialRowFocus = true;
                    forceActiveFocus();
                }
            }
        }

        VerderKijken.VerderKijkenRow {
            id: nieuwRow
            helperScript: root.binDir + "/nieuw-json"
            heading: i18nd("cleanbigscreen", "New")
            refreshMinutes: 30
            Layout.fillWidth: true
            visible: hasContent
            cardWidth: Kirigami.Units.gridUnit * 10
            maxHeight: Math.max(Kirigami.Units.gridUnit * 12,
                                root.height - root.startY - Kirigami.Units.gridUnit * 2.4)
            keyUpTarget: verderKijkenRow.hasContent ? verderKijkenRow : root.navigationUp
            keyDownTarget: favAppsView
            KeyNavigation.up: keyUpTarget
            KeyNavigation.down: keyDownTarget
            onActiveFocusChanged: if (activeFocus) launcherHomeColumn.currentSection = nieuwRow
        }

        DelegateListView {
            id: favAppsView
            // Recursively get the next visible view
            property var currentViewUpwards: visible ? favAppsView : nieuwRow.currentViewUpwards
            property var currentViewDownwards: visible ? favAppsView : recentView.currentViewDownwards

            title: i18n("Favorites")
            model: Plasmoid.favsListModel
            visible: count > 0
            currentIndex: 0
            focus: visible
            onActiveFocusChanged: if (activeFocus)
                launcherHomeColumn.currentSection = favAppsView
            delegate: Delegates.FavDelegate {
                property var modelData: typeof model !== "undefined" ? model : null
            }

            navigationUp: nieuwRow.hasContent ? nieuwRow : (verderKijkenRow.hasContent ? verderKijkenRow : root.navigationUp)
            navigationDown: localView
        }

        // ---- sectie "Lokale streaming": dezelfde rij-component en hetzelfde
        // lanceerpad als de Favorieten, maar met de Vlaamse/Belgische apps.
        DelegateListView {
            id: localView
            property var currentViewUpwards: visible ? localView : favAppsView.currentViewUpwards
            property var currentViewDownwards: visible ? localView : streamingView.currentViewDownwards

            title: i18nd("cleanbigscreen", "Local streaming")
            visible: count > 0
            currentIndex: 0
            onActiveFocusChanged: if (activeFocus)
                launcherHomeColumn.currentSection = localView

            model: localModel

            delegate: Delegates.StreamingDelegate {
                text: model.name || ""
                icon.name: model.iconName || ""
                storageId: model.appId || ""
            }

            navigationUp: favAppsView
            navigationDown: streamingView
        }

        // ---- sectie "Gratis streaming" (toegevoegd): dezelfde rij-component,
        // tegelstijl, focusafhandeling en lanceerpad als "Favorites", maar met
        // de gratis streamingdiensten die in België werken. Plex draait als
        // native app (Plex HTPC, flatpak); de rest zijn webapps via
        // webapp-open (Chromium-appvenster, zelfde profiel als de rest).
        DelegateListView {
            id: streamingView
            property var currentViewUpwards: visible ? streamingView : localView.currentViewUpwards
            property var currentViewDownwards: visible ? streamingView : recentView.currentViewDownwards

            title: i18nd("cleanbigscreen", "Free streaming")
            visible: count > 0
            currentIndex: 0
            onActiveFocusChanged: if (activeFocus)
                launcherHomeColumn.currentSection = streamingView

            model: streamingModel

            delegate: Delegates.StreamingDelegate {
                text: model.name || ""
                icon.name: model.iconName || ""
                storageId: model.appId || ""
            }

            navigationUp: localView
            navigationDown: systemView
        }

        // ---- sectie "CleanBigscreen": onze eigen instellingen-app.
        DelegateListView {
            id: systemView
            property var currentViewUpwards: visible ? systemView : streamingView.currentViewUpwards
            property var currentViewDownwards: visible ? systemView : cbsGamesView.currentViewDownwards

            title: i18nd("cleanbigscreen", "CleanBigscreen")
            visible: count > 0
            currentIndex: 0
            onActiveFocusChanged: if (activeFocus)
                launcherHomeColumn.currentSection = systemView

            model: systemModel

            delegate: Delegates.StreamingDelegate {
                text: model.name || ""
                icon.name: model.iconName || ""
                storageId: model.appId || ""
            }

            navigationUp: streamingView
            navigationDown: cbsGamesView
        }

        // ---- sectie "Games": alles wat zichzelf als spel aandient. Dat zijn
        // onze eigen drie (pwa/games, via game-open) én spellen die de
        // gebruiker zelf installeert, zoals Steam met zijn bibliotheek. Vroeger
        // kwam deze rij uit tiles.json, waardoor Steam-games verdwenen.
        DelegateListView {
            id: cbsGamesView
            property var currentViewUpwards: visible ? cbsGamesView : systemView.currentViewUpwards
            property var currentViewDownwards: visible ? cbsGamesView : recentView.currentViewDownwards

            title: i18nd("cleanbigscreen", "Games")
            visible: count > 0
            currentIndex: 0
            onActiveFocusChanged: if (activeFocus)
                launcherHomeColumn.currentSection = cbsGamesView

            model: KItemModels.KSortFilterProxyModel {
                sourceModel: Plasmoid.applicationListModel
                filterRowCallback: function (sourceRow, sourceParent) {
                    const sourceIndex = sourceModel.index(sourceRow, 0, sourceParent);
                    const storageId = String(sourceModel.data(sourceIndex,
                        ApplicationListModel.ApplicationStorageIdRole) || "");
                    if (Plasmoid.applicationListModel.isApplicationBlocklisted(storageId)) return false;
                    const cats = String(sourceModel.data(sourceIndex,
                        ApplicationListModel.ApplicationCategoriesRole) || "");
                    if (cats.indexOf("Game") === -1) return false;
                    // verborgen via de instellingen-app (cbs-settings)
                    return !root.hiddenApps(storageId);
                }
            }

            delegate: Delegates.AppDelegate {
                property var modelData: typeof model !== "undefined" ? model : null
            }

            navigationUp: systemView
            navigationDown: recentView.currentViewDownwards
        }

        DelegateListView {
            id: recentView
            property var currentViewUpwards: visible ? recentView : favAppsView.currentViewUpwards
            property var currentViewDownwards: visible ? recentView : appsView.currentViewDownwards
            readonly property int favoriteIdRole: Qt.UserRole + 3

            function sourceIndex(row) {
                return recentView.model.mapToSource(recentView.model.index(row, 0));
            }

            function storageId(row) {
                return sourceIndex(row).data(favoriteIdRole);
            }

            title: i18n("Recent")
            model: KItemModels.KSortFilterProxyModel {
                sourceModel: Kicker.RecentUsageModel {
                    shownItems: Kicker.RecentUsageModel.OnlyApps
                }
                filterRowCallback: function(sourceRow, sourceParent) {
                    const sourceIndex = sourceModel.index(sourceRow, 0, sourceParent);
                    const storageId = String(sourceIndex.data(recentView.favoriteIdRole) || "");
                    // Onze eigen spellen hebben hun eigen rij: niet nog eens in
                    // "Recent" zetten, anders staan er twee rijen spellen onder
                    // elkaar (Games + Recent met dezelfde tegels).
                    if (storageId === "Game-Pinball.desktop"
                        || storageId === "Game-Snake.desktop"
                        || storageId === "Game-Minigolf.desktop") return false;
                    return !Plasmoid.applicationListModel.isApplicationBlocklisted(storageId);
                }
            }

            visible: count > 0
            currentIndex: 0
            focus: visible && (favAppsView.currentViewUpwards === root.navigationUp)
            onActiveFocusChanged: if (activeFocus)
                launcherHomeColumn.currentSection = recentView

            delegate: Delegates.AppDelegate {
                property real sectionOpacity: 1.0
                property var modelData: typeof model !== "undefined" ? model : null
                applicationStorageId: recentView.storageId(index)
                launchApplication: function() {
                    recentView.model.sourceModel.trigger(recentView.sourceIndex(index).row, "", null);
                }
                iconImage: model.decoration
                text: model.display
            }

            navigationUp: cbsGamesView
            navigationDown: appsView.currentViewDownwards
        }

        DelegateListView {
            id: appsView
            property var currentViewUpwards: visible ? appsView : recentView.currentViewUpwards
            property var currentViewDownwards: visible ? appsView : null

            // Alles behalve spellen: die staan in de rij "Games" hierboven.
            title: i18n("Applications")
            visible: count > 0
            enabled: count > 0
            model: KItemModels.KSortFilterProxyModel {
                sourceModel: Plasmoid.applicationListModel
                filterRowCallback: function (source_row, source_parent) {
                    const sourceIndex = sourceModel.index(source_row, 0, source_parent);
                    const storageId = String(sourceModel.data(sourceIndex,
                        ApplicationListModel.ApplicationStorageIdRole) || "");
                    if (Plasmoid.applicationListModel.isApplicationBlocklisted(storageId)) return false;
                    const cats = String(sourceModel.data(sourceIndex,
                        ApplicationListModel.ApplicationCategoriesRole) || "");
                    return cats.indexOf("Game") === -1;
                }
            }

            currentIndex: 0
            focus: visible && (recentView.currentViewUpwards === root.navigationUp)
            onActiveFocusChanged: if (activeFocus)
                launcherHomeColumn.currentSection = appsView
            delegate: Delegates.AppDelegate {
                property var modelData: typeof model !== "undefined" ? model : null
            }

            navigationUp: recentView.currentViewUpwards
            navigationDown: null
        }

        // De oude rij van de voorraad-homescreen (alle apps met Categories=Game)
        // is verwijderd: die heette ook "Spellen" en toonde onze drie tegels een
        // tweede keer. Games van derden staan nu in "Applications".
    }
}
