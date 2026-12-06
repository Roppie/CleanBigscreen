// Zoekoverlay binnen het widget-venster zelf (geen apart layer-shell venster).
//
// Reden: een los LayerShell-venster kreeg op deze machine geen toetsenbordfocus,
// waardoor getypte letters naar KRunner gingen (zwarte plaat) in plaats van naar
// dit zoekveld. Als gewoon Item in het hoofdvenster werkt de focus wel.
//
// SPDX-License-Identifier: MIT

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2

import org.kde.kirigami as Kirigami
import org.kde.bigscreen as Bigscreen


Item {
    id: root

    anchors.fill: parent
    z: 1000
    visible: opacity > 0
    opacity: 0

    signal hideOverlayRequested()

    property Item previousFocus: null
    // Blijft true zolang de overlay (ook tijdens het uitfaden) in beeld is, zodat
    // de Back-afhandeling van het homescreen niet óók de zijbalk opent.
    property bool active: false
    property Item fallbackFocus: null

    function showOverlay() {
        active = true
        const win = root.Window.window
        previousFocus = win ? win.activeFocusItem : null
        queryField.clear()
        opacityAnim.to = 1
        opacityAnim.restart()
        queryFieldFocusTimer.restart()
    }

    // Voor typen-op-het-homescreen: de eerste letter meteen meenemen.
    function showOverlayWithText(txt) {
        showOverlay()
        if (txt && txt.length > 0) {
            queryField.text = txt
            queryField.cursorPosition = queryField.text.length
        }
    }

    function hideOverlay() {
        opacityAnim.to = 0
        opacityAnim.restart()
        // Het homescreen pakt de focus op zodra er even geen focusitem is
        // (state "focused" -> launcher.forceActiveFocus()), dus we zetten de
        // focus twee keer terug: direct en nog eens kort daarna.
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

    Timer {
        id: restoreFocusTimer
        // pas na het uitfaden (220 ms) en na de focus-truc van het homescreen
        interval: 400
        onTriggered: if (!root.active && !root.visible) root.restoreFocus()
    }

    Timer {
        id: queryFieldFocusTimer
        interval: 120
        onTriggered: queryField.forceActiveFocus()
    }

    NumberAnimation on opacity {
        id: opacityAnim
        duration: 220
        easing.type: Easing.OutCubic
        onStopped: if (to === 0) root.active = false
    }

    Bigscreen.BackHandler.onActivated: root.hideOverlay()

    // Milou's ResultsView slikt Escape zelf in, dus een venster-sneltoets
    // onafhankelijk van wie de focus heeft.
    Shortcut {
        sequences: ["Escape", "Back"]
        enabled: root.visible
        context: Qt.WindowShortcut
        onActivated: root.hideOverlay()
    }

    // Verduistering over het homescreen (geen zwarte plaat: je blijft de
    // achtergrond zien, maar wel genoeg contrast voor witte tekst).
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.6)
    }

    Keys.onPressed: (event) => {
        if (event.key === Qt.Key_Escape || event.key === Qt.Key_Back
                || event.key === Qt.Key_Cancel) {
            event.accepted = true
            root.hideOverlay()
        }
    }

    ColumnLayout {
        id: column
        z: 2
        anchors.fill: parent
        anchors.margins: Kirigami.Units.gridUnit

        property real columnContentWidth: Math.max(Kirigami.Units.gridUnit * 30, width * 0.8)

        SearchTextField {
            id: queryField
            Layout.fillWidth: true
            Layout.maximumWidth: column.columnContentWidth
            Layout.alignment: Qt.AlignHCenter

            KeyNavigation.down: listView.count > 0 ? listView : null
            onAccepted: focusResultsTimer.restart()

            Timer {
                id: focusResultsTimer
                interval: 1
                repeat: false
                running: false
                onTriggered: {
                    if (listView.count > 0) {
                        listView.forceActiveFocus()
                    }
                }
            }
        }

        // Resultaten met een eigen doorschijnende plaat erachter, zodat de
        // titels niet over de thumbnails van het homescreen zweven.
        Item {
            id: resultsBox
            Layout.fillWidth: true
            Layout.preferredWidth: column.columnContentWidth
            Layout.minimumWidth: column.columnContentWidth
            Layout.maximumWidth: column.columnContentWidth
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: Kirigami.Units.gridUnit
            Layout.fillHeight: false
            Layout.preferredHeight: Math.min(
                listView.contentHeight + Kirigami.Units.gridUnit,
                Math.max(Kirigami.Units.gridUnit * 6,
                         column.height - queryField.height - Kirigami.Units.gridUnit * 2))
            visible: listView.count > 0

            Rectangle {
                id: plate
                anchors.fill: parent
                radius: Kirigami.Units.gridUnit * 0.6
                color: Qt.rgba(0, 0, 0, 0.68)
            }

            QQC2.ScrollView {
                id: scrollView
                anchors.fill: parent
                z: 1
                background: null
                QQC2.ScrollBar.vertical: null
                QQC2.ScrollBar.horizontal: null

                SearchListView {
                    id: listView
                    anchors.fill: parent
                    queryTextField: queryField
                    onHideOverlayRequested: root.hideOverlay()
                }
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
        }
    }
}
