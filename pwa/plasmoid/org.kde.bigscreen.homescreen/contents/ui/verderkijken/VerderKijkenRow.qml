// VerderKijkenRow.qml — "Verder kijken" / "Nieuw" rij voor Plasma Bigscreen
// Leest data via een helper-script (JSON) en toont één horizontale strip.
//
// Navigatie volgt exact het gedrag van de standaard Bigscreen-rijen
// (DelegateListView in org.kde.bigscreen.homescreen): pijltjes Links/Rechts
// verplaatsen de selectie, Omhoog/Omlaag geven de focus door aan de buurrij,
// de selectierand verschijnt alleen in de rij die echt focus heeft en de
// strip scrolt met dezelfde animatie als de app-tegels.
//
// Vormgeving: volledig transparant (geen zwarte platen achter de posters of
// logo's); alleen een witte selectierand en tekst met een dunne omlijning.
//
// SPDX-License-Identifier: MIT

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC
import QtCore
import org.kde.kirigami as Kirigami
import org.kde.ki18n
import org.kde.bigscreen as Bigscreen
import org.kde.plasma.plasma5support as Plasma5Support

FocusScope {
    id: root

    // -- instelbaar ---------------------------------------------------------
    property string heading: i18nd("cleanbigscreen", "Continue watching")
    // Pad naar het helper-script dat de JSON maakt. Leeg = standaardpad
    // (~/.local/bin/verderkijken-json), zodat er nergens een gebruikersnaam
    // hardcoded staat.
    readonly property string binDir: String(StandardPaths.writableLocation(StandardPaths.HomeLocation)).replace(/^file:\/\//, "") + "/.local/bin"
    property string helperScript: Qt.binding(function () { return binDir + "/verderkijken-json" })
    property int refreshMinutes: 5
    property bool showApps: false
    property string emptyText: i18nd("cleanbigscreen", "Nothing to continue yet")
    // 0 = automatisch (past zich aan de beschikbare hoogte aan)
    property real cardWidth: 0
    // 0 = geen beperking; anders: max. hoogte die deze rij mag gebruiken
    property real maxHeight: 0

    readonly property real gu: Kirigami.Units.gridUnit
    // zelfde afronding als de standaard app-tegels (AbstractDelegate.baseRadius)
    readonly property real cardRadius: Math.round(gu * 0.9)
    // randdikte van de selectierand, net als de standaard Bigscreen-tegels
    readonly property real ringWidth: Math.max(6, Math.round(gu * 0.5))


    // ruimte onder de poster: 2 regels titel
    readonly property real textBlockHeight: Math.round(gu * 2.8)
    // de kaart groeit lichtjes wanneer hij geselecteerd is
    readonly property real cardScale: 1.0

    // Alles wat een rij boven en onder de posters gebruikt: de kop (Heading
    // 32px), de ruimte tussen kop en strip (largeSpacing*2, net als de
    // standaardrijen) en het titelblok eronder. Nodig om de poster precies zo
    // groot te maken dat de hele rij binnen de beschikbare hoogte past.
    readonly property real chromeHeight: Math.round(gu * 1.7)
        + Kirigami.Units.largeSpacing * 2
        + Math.round(gu * 2.6) + Kirigami.Units.smallSpacing
    readonly property real heightCapWidth: maxHeight > 0
        ? Math.max(gu * 4.5, (maxHeight - chromeHeight) / (1.5 * cardScale))
        : Number.MAX_VALUE
    // standaardkaart = 2:3 poster, groot genoeg voor een 1080p-tv op afstand
    readonly property real widthCapWidth: gu * 9.5
    readonly property real effectiveCardWidth: Math.round(Math.min(
        cardWidth > 0 ? cardWidth : widthCapWidth,
        heightCapWidth))
    readonly property real cardHeight: Math.round(effectiveCardWidth * 1.5)
    // hoogte van het vak waarin de kaart past, ook wanneer hij 4% groter is
    readonly property real cardSlotHeight: Math.round(cardHeight * cardScale)

    // Focus-buren (ingevuld door de gastheer, bv. de Bigscreen-homescreen)
    property Item keyUpTarget: null
    property Item keyDownTarget: null

    // -- data ---------------------------------------------------------------
    property var items: []
    property var apps: []
    property bool loaded: false
    // voorkomt een navigatiegeluid wanneer een datarefresh de selectie herstelt
    property bool restoringIndex: false

    readonly property var model: {
        const out = []
        for (let i = 0; i < items.length; ++i) {
            out.push({ kind: "item", entry: items[i] })
        }
        if (showApps) {
            for (let i = 0; i < apps.length; ++i) {
                out.push({ kind: "app", entry: apps[i] })
            }
        }
        return out
    }
    readonly property bool hasContent: model.length > 0

    function currentId() {
        if (strip.currentIndex < 0 || strip.currentIndex >= model.length) {
            return ""
        }
        const entry = model[strip.currentIndex].entry
        return entry && entry.id ? String(entry.id) : ""
    }

    implicitHeight: content.implicitHeight
    implicitWidth: content.implicitWidth

    // laatst opgehaalde tijd (ms); voorkomt dat elke focuswissel een run start
    property double lastRefresh: 0

    function refresh() {
        root.lastRefresh = Date.now()
        fetcher.exec("'" + helperScript + "'")
    }

    function launch(cmd) {
        if (!cmd || cmd.length === 0) {
            return
        }
        Bigscreen.NavigationSoundEffects.playClickedSound()
        launcher.exec(cmd.map(function (part) {
            return "'" + String(part).replace(/'/g, "'\\''") + "'"
        }).join(" "))
    }

    function activateCurrent() {
        if (strip.currentIndex < 0 || strip.currentIndex >= model.length) {
            return
        }
        root.launch(root.model[strip.currentIndex].entry.cmd)
    }

    // Zelfde beweging als de standaard Bigscreen-rijen: de selectie schuift
    // naar het midden van de strip.
    function scrollToCurrent() {
        if (strip.count === 0 || strip.currentIndex < 0) {
            return
        }
        const item = strip.itemAtIndex(strip.currentIndex)
        if (!item) {
            return
        }

        const maxContentX = Math.max(0, strip.contentWidth - strip.width)
        const margin = Math.round(root.gu * 0.8)

        // Huidige (geanimeerde) positie, niet contentX: anders springt de strip
        // tijdens een lopende animatie.
        let target = isNaN(xAnim.to) ? strip.contentX : xAnim.to

        const left = item.x - margin
        const right = item.x + root.effectiveCardWidth + margin

        if (left < target) {
            target = left
        } else if (right > target + strip.width) {
            target = right - strip.width
        }

        xAnim.to = Math.max(0, Math.min(Math.round(target), maxContentX))
        xAnim.restart()
    }

    Component.onCompleted: refresh()

    Timer {
        interval: Math.max(1, root.refreshMinutes) * 60 * 1000
        running: true
        repeat: true
        onTriggered: root.refresh()
    }

    Plasma5Support.DataSource {
        id: fetcher
        engine: "executable"
        connectedSources: []

        onNewData: function (source, data) {
            fetcher.disconnectSource(source)
            if (String(source).indexOf(root.helperScript) === -1) {
                return
            }
            try {
                const parsed = JSON.parse(data["stdout"] || "{}")
                const previousId = root.currentId()
                root.items = parsed.items || []
                root.apps = parsed.apps || []
                // Herstel de selectie na het verversen: het model is opnieuw
                // opgebouwd en ListView zet currentIndex soms op -1.
                Qt.callLater(function () {
                    if (strip.count === 0) {
                        return
                    }
                    let index = -1
                    if (previousId.length > 0) {
                        for (let i = 0; i < root.model.length; ++i) {
                            const entry = root.model[i].entry
                            if (entry && String(entry.id) === previousId) {
                                index = i
                                break
                            }
                        }
                    }
                    if (index < 0) {
                        index = Math.min(Math.max(strip.currentIndex, 0), strip.count - 1)
                    }
                    root.restoringIndex = true
                    strip.currentIndex = index
                    root.restoringIndex = false
                    root.scrollToCurrent()
                })
            } catch (e) {
                console.warn("Verder kijken: kon data niet lezen:", e)
            }
            root.loaded = true
        }

        function exec(cmd) {
            connectSource(cmd)
        }
    }

    Plasma5Support.DataSource {
        id: launcher
        engine: "executable"
        connectedSources: []

        onNewData: function (source, data) {
            launcher.disconnectSource(source)
        }

        function exec(cmd) {
            connectSource(cmd)
        }
    }

    // Van buitenaf aanroepbaar (bv. de zoekoverlay die de focus teruggeeft).
    function focusStrip() {
        if (strip.count > 0 && strip.currentIndex < 0) {
            strip.currentIndex = 0
        }
        strip.forceActiveFocus()
    }

    // Focus komt binnen op de strip
    onActiveFocusChanged: {
        // terug van een video? dan meteen verversen (max. 1x per minuut), zodat
        // "Verder kijken" klopt zonder op de timer te wachten
        if (activeFocus && Date.now() - root.lastRefresh > 60000) {
            root.refresh()
        }
        if (activeFocus && strip.count > 0) {
            if (strip.currentIndex < 0) {
                strip.currentIndex = 0
            }
            strip.forceActiveFocus()
        }
    }

    ColumnLayout {
        id: content
        anchors.left: parent.left
        anchors.right: parent.right
        // net als bij de standaardrijen: ruime afstand tussen kop en tegels
        spacing: Kirigami.Units.largeSpacing * 2

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.largeSpacing
            visible: root.hasContent

            // Zelfde kop als de standaard Bigscreen-rijen
            // (DelegateListView.qml: Kirigami.Heading, 32px, Font.Light).
            Kirigami.Heading {
                text: root.heading
                font.pixelSize: 32
                font.weight: Font.Light
                color: "white"
            }

            Item { Layout.fillWidth: true }
        }

        ListView {
            id: strip
            Layout.fillWidth: true
            Layout.preferredHeight: root.hasContent
                ? root.cardSlotHeight + root.textBlockHeight + Kirigami.Units.smallSpacing : 0
            visible: root.hasContent
            orientation: ListView.Horizontal
            spacing: Kirigami.Units.largeSpacing
            clip: true
            model: root.model
            currentIndex: 0
            focus: false
            activeFocusOnTab: true
            // eigen toetsafhandeling (keyNavigationEnabled slikt Up/Down in)
            keyNavigationEnabled: false
            keyNavigationWraps: false
            boundsBehavior: Flickable.StopAtBounds
            highlightRangeMode: ListView.NoHighlightRange
            interactive: false
            onCountChanged: if (count > 0 && currentIndex < 0) currentIndex = 0
            onCurrentIndexChanged: root.scrollToCurrent()

            NumberAnimation on contentX {
                id: xAnim
                easing.type: Easing.OutCubic
                duration: Kirigami.Units.longDuration
            }

            // Links/Rechts: precies als de standaard Bigscreen-rijen. Aan het
            // uiteinde wordt de toets niet opgeslokt.
            Keys.onLeftPressed: (event) => {
                if (currentIndex > 0) {
                    Bigscreen.NavigationSoundEffects.playMovingSound()
                    currentIndex = Math.max(0, currentIndex - 1)
                    event.accepted = true
                } else {
                    event.accepted = false
                }
            }
            Keys.onRightPressed: (event) => {
                if (currentIndex < count - 1) {
                    Bigscreen.NavigationSoundEffects.playMovingSound()
                    currentIndex = Math.min(count - 1, currentIndex + 1)
                    event.accepted = true
                } else {
                    event.accepted = false
                }
            }
            Keys.onReturnPressed: root.activateCurrent()
            Keys.onEnterPressed: root.activateCurrent()
            Keys.onSpacePressed: root.activateCurrent()
            Keys.onUpPressed: (event) => {
                if (root.keyUpTarget) {
                    Bigscreen.NavigationSoundEffects.playMovingSound()
                    root.keyUpTarget.forceActiveFocus()
                    event.accepted = true
                }
            }
            Keys.onDownPressed: (event) => {
                if (root.keyDownTarget) {
                    Bigscreen.NavigationSoundEffects.playMovingSound()
                    root.keyDownTarget.forceActiveFocus()
                    event.accepted = true
                }
            }
            Keys.onEscapePressed: (event) => {
                if (root.keyUpTarget) {
                    root.keyUpTarget.forceActiveFocus()
                    event.accepted = true
                }
            }

            delegate: Item {
                id: cell
                readonly property bool isApp: modelData.kind === "app"
                readonly property var entry: modelData.entry
                // Alleen de rij die echt focus heeft toont een selectierand
                // (anders zag je in beide rijen tegelijk een kader).
                readonly property bool current: index === strip.currentIndex
                    && strip.activeFocus && !strip.moving

                width: root.effectiveCardWidth
                height: strip.height
                z: current ? 2 : 0

                // ---- kaart (poster of app-tegel) ----
                Item {
                    id: cardSlot
                    width: parent.width
                    height: root.cardSlotHeight

                    Item {
                        id: card
                        anchors.centerIn: parent
                        width: root.effectiveCardWidth
                        height: root.cardHeight
                        scale: cell.current ? root.cardScale : 1.0
                        // Niet dimmen (net als de standaard Bigscreen-rijen): de
                        // selectie valt op door de witte ring + lichte vergroting,
                        // de rest blijft goed leesbaar op een tv.
                        opacity: 1.0
                        Behavior on scale {
                            NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
                        }
                        Behavior on opacity {
                            NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
                        }

                        // transparante tegel: geen zwarte plaat meer, alleen
                        // een dunne lichte rand zodat de vorm zichtbaar blijft
                        Rectangle {
                            id: cardBg
                            anchors.fill: parent
                            radius: root.cardRadius
                            color: cell.isApp
                                ? (cell.current ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(1, 1, 1, 0.08))
                                : "transparent"
                            border.width: 1
                            border.color: cell.current ? "transparent" : Qt.rgba(1, 1, 1, cell.isApp ? 0.28 : 0.14)
                            clip: true
                            Behavior on color { ColorAnimation { duration: 120 } }
                        }

                        // poster
                        Image {
                            id: poster
                            anchors.fill: parent
                            anchors.margins: cell.entry.logo ? Math.round(root.gu * 0.9) : 0
                            visible: !cell.isApp && status === Image.Ready
                            asynchronous: true
                            cache: true
                            source: cell.isApp ? "" : (cell.entry.poster || "")
                            sourceSize.width: Math.round(width * 1.5)
                            fillMode: cell.entry.logo ? Image.PreserveAspectFit : Image.PreserveAspectCrop
                        }

                        // app-icoon
                        Kirigami.Icon {
                            anchors.centerIn: parent
                            visible: cell.isApp
                            width: Math.round(card.width * 0.52)
                            height: width
                            source: cell.isApp ? cell.entry.icon : ""
                        }

                        // plaatsvervanger als er geen beeld is
                        QQC.Label {
                            anchors.centerIn: parent
                            visible: !cell.isApp && poster.status !== Image.Ready && !cell.entry.logo
                            text: cell.entry.name
                            wrapMode: Text.Wrap
                            horizontalAlignment: Text.AlignHCenter
                            width: parent.width - Kirigami.Units.largeSpacing
                            opacity: 0.9
                            color: "white"
                            style: Text.Outline
                            styleColor: Qt.rgba(0, 0, 0, 0.6)
                            font.pixelSize: Math.round(root.gu * 1.0)
                        }

                        // voortgang: afgerond balkje onderaan de poster
                        Rectangle {
                            visible: (cell.entry.pct || 0) > 0 && !cell.isApp
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            anchors.leftMargin: Math.round(root.gu * 0.6)
                            anchors.rightMargin: Math.round(root.gu * 0.6)
                            anchors.bottomMargin: Math.round(root.gu * 0.55)
                            height: Math.max(5, Math.round(root.gu * 0.28))
                            radius: height / 2
                            color: Qt.rgba(0, 0, 0, 0.45)

                            Rectangle {
                                anchors.left: parent.left
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                width: Math.max(height,
                                    parent.width * Math.min(1, Math.max(0, (cell.entry.pct || 0) / 100)))
                                radius: height / 2
                                color: Kirigami.Theme.highlightColor
                            }
                        }

                        // aflevering (S01E14) als klein pilletje op de poster
                        Rectangle {
                            visible: !cell.isApp && !!cell.entry.episode
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.leftMargin: Math.round(root.gu * 0.55)
                            anchors.topMargin: Math.round(root.gu * 0.55)
                            height: episodeLabel.implicitHeight + Math.round(root.gu * 0.3)
                            width: episodeLabel.implicitWidth + Math.round(root.gu * 0.8)
                            radius: height / 2
                            color: Qt.rgba(0, 0, 0, 0.55)

                            Text {
                                id: episodeLabel
                                anchors.centerIn: parent
                                text: cell.entry.episode || ""
                                color: "white"
                                font.pixelSize: Math.round(root.gu * 0.72)
                                font.weight: Font.DemiBold
                            }
                        }

                        // focusring: bewust bovenop de poster, anders valt de
                        // witte rand achter de afbeelding weg. Eerst een donkere
                        // buitenrand, zodat de witte ring ook op lichte posters
                        // (bv. PLAYY) duidelijk te zien blijft.
                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: -root.ringWidth
                            radius: root.cardRadius + root.ringWidth
                            color: "transparent"
                            visible: cell.current
                            border.width: root.ringWidth
                            border.color: Qt.rgba(0, 0, 0, 0.7)
                        }
                        Rectangle {
                            anchors.fill: parent
                            radius: root.cardRadius
                            color: "transparent"
                            visible: cell.current
                            border.width: root.ringWidth
                            border.color: "white"
                        }
                    }
                }

                // ---- titel (max. 2 regels) ----
                Item {
                    id: titleSlot
                    anchors.top: cardSlot.bottom
                    anchors.topMargin: Kirigami.Units.smallSpacing
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: Math.round(root.gu * 2.6)
                    clip: true

                    Text {
                        id: title
                        width: parent.width
                        text: cell.entry.name
                        color: "white"
                        style: Text.Outline
                        styleColor: Qt.rgba(0, 0, 0, 0.75)
                        wrapMode: Text.WordWrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                        horizontalAlignment: Text.AlignHCenter
                        font.weight: Font.DemiBold
                        font.pixelSize: Math.round(root.gu * 1.05)
                        lineHeight: 0.92
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    // Alleen klikken: met de muis over de strip bewegen mag de
                    // selectie (die van de controller komt) niet veranderen.
                    onClicked: {
                        strip.forceActiveFocus()
                        strip.currentIndex = index
                        root.launch(cell.entry.cmd)
                    }
                }
            }
        }

        QQC.Label {
            visible: root.loaded && root.model.length === 0 && root.emptyText.length > 0
            text: root.emptyText
            color: "white"
            opacity: 0.75
            style: Text.Outline
            styleColor: Qt.rgba(0, 0, 0, 0.7)
        }
    }
}
