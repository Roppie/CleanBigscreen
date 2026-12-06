// RadioOverlay.qml — zenderkiezer voor Vlaamse radio.
//
// De zenders worden NIET via de websites van de omroepen afgespeeld (die staan
// vol advertenties), maar via de rechtstreekse audiostreams. Die gaan naar een
// eigen, lokale spelerpagina (radio-player.html) die in een kiosk-Chromium-
// venster opent met een eigen profiel, zodat we het venster later netjes kunnen
// sluiten als je een andere zender kiest.
//
// SPDX-License-Identifier: MIT

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import QtCore

import org.kde.kirigami as Kirigami
import org.kde.bigscreen as Bigscreen
import org.kde.plasma.plasma5support as Plasma5Support

Item {
    id: root

    anchors.fill: parent
    z: 1000
    visible: opacity > 0
    opacity: 0

    property bool active: false
    property Item previousFocus: null
    property Item fallbackFocus: null

    signal hideOverlayRequested()

    readonly property real gu: Kirigami.Units.gridUnit

    // De zenders staan in config/radio.json; "id" is de sleutel in
    // radio-player.html (#hash). Fallback voor als het JSON-bestand ontbreekt.
    property var channels: [
        { name: "Radio 1", sub: "VRT · nieuws & sport", color: "#c8102e", id: "radio1" },
        { name: "Klara",   sub: "VRT · klassiek",       color: "#5b3f9e", id: "klara" },
        { name: "MNM",     sub: "VRT · hits",           color: "#d6007b", id: "mnm" }
    ]

    readonly property string homePath: String(StandardPaths.writableLocation(StandardPaths.HomeLocation)).replace(/^file:\/\//, "")
    readonly property string binDir: homePath + "/.local/bin"

    Plasma5Support.DataSource {
        id: radioConfig
        engine: "executable"
        connectedSources: [root.binDir + "/tvbox-json radio"]
        onNewData: function (source, data) {
            radioConfig.disconnectSource(source)
            try {
                const rows = JSON.parse(data["stdout"] || "[]")
                if (rows.length > 0) {
                    root.channels = rows
                }
            } catch (e) {
                console.warn("RadioOverlay: radio.json onleesbaar:", e)
            }
        }
    }

    function showOverlay() {
        active = true
        const win = root.Window.window
        previousFocus = win ? win.activeFocusItem : null
        grid.currentIndex = 0
        opacityAnim.to = 1
        opacityAnim.restart()
        focusRetries = 0
        gridFocusTimer.restart()
    }

    function hideOverlay() {
        opacityAnim.to = 0
        opacityAnim.restart()
        restoreFocus()
        restoreFocusTimer.restart()
    }

    function restoreFocus() {
        if (previousFocus && previousFocus.visible) {
            previousFocus.forceActiveFocus()
            previousFocus = null
        } else if (fallbackFocus) {
            if (typeof fallbackFocus.focusStrip === "function") {
                fallbackFocus.focusStrip()
            } else {
                fallbackFocus.forceActiveFocus()
            }
        }
    }

    readonly property string radioOpener: root.binDir + "/radio-open"

    function openChannel(index) {
        if (index < 0 || index >= channels.length) {
            return
        }
        // Het echte werk (vorig venster sluiten + Chromium starten) zit in een
        // klein shellscript: zo hoeven we hier geen quoting-trucs te doen.
        launcher.exec(radioOpener + " " + channels[index].id)
        hideOverlay()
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

    // Het zijmenu is een apart venster; als dat sluit geeft de compositor de
    // focus terug aan het hoofdvenster en zet Qt de actieve focus terug op het
    // item dat daarvoor focus had (de achtergrond). Eén forceActiveFocus is dus
    // een race: we blijven het een paar seconden herhalen en grijpen ook in
    // zodra het venster opnieuw actief wordt.
    property int focusRetries: 0

    function grabGridFocus() {
        if (!root.visible || !root.active) {
            return
        }
        grid.forceActiveFocus()
        const win = root.Window.window
        if (win && !win.active) {
            win.requestActivate()
        }
    }

    Timer {
        id: gridFocusTimer
        interval: 110
        repeat: true
        onTriggered: {
            root.grabGridFocus()
            if (++root.focusRetries > 30) {
                repeat = false
            }
        }
    }

    Connections {
        target: root.Window.window
        ignoreUnknownSignals: true

        function onActiveChanged() {
            if (root.Window.window.active) {
                root.grabGridFocus()
            }
        }

        function onActiveFocusItemChanged() {
            if (root.active && root.visible && !grid.activeFocus) {
                root.grabGridFocus()
            }
        }
    }

    Timer {
        id: restoreFocusTimer
        interval: 400
        onTriggered: if (!root.active && !root.visible) root.restoreFocus()
    }

    NumberAnimation on opacity {
        id: opacityAnim
        duration: 220
        easing.type: Easing.OutCubic
        onStopped: if (to === 0) root.active = false
    }

    Bigscreen.BackHandler.onActivated: root.hideOverlay()

    Shortcut {
        sequences: ["Escape", "Back"]
        enabled: root.visible
        context: Qt.WindowShortcut
        onActivated: root.hideOverlay()
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.78)
    }

    ColumnLayout {
        z: 2
        anchors.fill: parent
        anchors.margins: root.gu * 2
        spacing: root.gu

        Kirigami.Heading {
            Layout.alignment: Qt.AlignLeft
            Layout.leftMargin: root.gu * 0.5
            level: 1
            color: "white"
            text: i18n("Radio")
        }

        GridView {
            id: grid
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true

            cellWidth: Math.floor(width / 4)
            cellHeight: Math.round(cellWidth * 0.34)

            keyNavigationEnabled: true
            currentIndex: 0
            focus: true

            Keys.onLeftPressed: (event) => {
                if (currentIndex > 0) {
                    currentIndex--
                    Bigscreen.NavigationSoundEffects.playMovingSound()
                } else {
                    event.accepted = false
                }
            }
            Keys.onRightPressed: (event) => {
                if (currentIndex < count - 1) {
                    currentIndex++
                    Bigscreen.NavigationSoundEffects.playMovingSound()
                } else {
                    event.accepted = false
                }
            }
            Keys.onUpPressed: (event) => {
                if (currentIndex - 4 >= 0) {
                    currentIndex -= 4
                    Bigscreen.NavigationSoundEffects.playMovingSound()
                }
            }
            Keys.onDownPressed: (event) => {
                if (currentIndex + 4 < count) {
                    currentIndex += 4
                    Bigscreen.NavigationSoundEffects.playMovingSound()
                }
            }
            Keys.onReturnPressed: root.openChannel(currentIndex)
            Keys.onEnterPressed: root.openChannel(currentIndex)
            Keys.onSpacePressed: root.openChannel(currentIndex)

            model: root.channels

            delegate: Item {
                id: cell
                width: grid.cellWidth
                height: grid.cellHeight

                readonly property bool current: GridView.isCurrentItem && grid.activeFocus

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: Math.round(root.gu * 0.35)
                    radius: Math.round(root.gu * 0.5)
                    color: modelData.color
                    opacity: 1.0
                    border.width: cell.current ? 5 : 1
                    border.color: cell.current ? "white" : Qt.rgba(1, 1, 1, 0.25)
                    scale: cell.current ? 1.06 : 1
                    Behavior on scale { NumberAnimation { duration: 120 } }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: Math.round(root.gu * 0.8)
                        spacing: 0

                        Item { Layout.fillHeight: true }

                        QQC2.Label {
                            Layout.fillWidth: true
                            text: modelData.name
                            color: "white"
                            font.pixelSize: 30
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                        }

                        QQC2.Label {
                            Layout.fillWidth: true
                            text: modelData.sub
                            color: Qt.rgba(1, 1, 1, 0.8)
                            font.pixelSize: 16
                            elide: Text.ElideRight
                        }

                        Item { Layout.fillHeight: true }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        grid.currentIndex = index
                        root.openChannel(index)
                    }
                }
            }
        }
    }
}
