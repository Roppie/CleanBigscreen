// SPDX-License-Identifier: MIT
// Losse plasmoid-versie: "Verder kijken" + "Nieuw".
// De rij zelf staat in de homescreen-plasmoid (contents/ui/verderkijken) zodat
// beide widgets exact dezelfde component gebruiken. We verwijzen er met een
// relatieve URL naar: ~/.local/share/plasma/plasmoids/ bevat altijd beide
// plasmoids naast elkaar, dus er staat nergens een gebruikerspad in.

import QtQuick
import QtQuick.Layouts
import QtCore
import org.kde.kirigami as Kirigami
import org.kde.ki18n
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore

PlasmoidItem {
    id: root

    readonly property string binDir: String(StandardPaths.writableLocation(StandardPaths.HomeLocation)).replace(/^file:\/\//, "") + "/.local/bin"

    Layout.minimumWidth: Kirigami.Units.gridUnit * 20
    Layout.minimumHeight: Kirigami.Units.gridUnit * 10

    fullRepresentation: Item {
        Layout.preferredWidth: Kirigami.Units.gridUnit * 46
        Layout.preferredHeight: Kirigami.Units.gridUnit * 30

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Kirigami.Units.largeSpacing
            spacing: Kirigami.Units.largeSpacing

            Loader {
                id: rowLoader
                Layout.fillWidth: true
                source: Qt.resolvedUrl("../../../org.kde.bigscreen.homescreen/contents/ui/verderkijken/VerderKijkenRow.qml")
                onLoaded: {
                    item.keyDownTarget = nieuwLoader.item
                    item.keyUpTarget = null
                }
            }

            Loader {
                id: nieuwLoader
                Layout.fillWidth: true
                source: Qt.resolvedUrl("../../../org.kde.bigscreen.homescreen/contents/ui/verderkijken/VerderKijkenRow.qml")
                onLoaded: {
                    item.heading = i18nd("cleanbigscreen", "New")
                    item.emptyText = ""
                    item.helperScript = root.binDir + "/nieuw-json"
                    item.refreshMinutes = 30
                    item.showApps = false
                    item.cardWidth = Kirigami.Units.gridUnit * 10
                    item.keyUpTarget = rowLoader.item
                    item.keyDownTarget = null
                }
            }

            Item { Layout.fillHeight: true }
        }
    }
}
