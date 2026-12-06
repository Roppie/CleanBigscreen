// SPDX-FileCopyrightText: 2025 Devin Lin <devin@kde.org>
// SPDX-License-Identifier: LGPL-2.0-or-later

import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import QtQuick.Window
import QtQuick.Controls as QQC2

import org.kde.plasma.plasmoid
import org.kde.plasma.private.nanoshell as NanoShell

import org.kde.milou as Milou
import org.kde.kirigami as Kirigami
import org.kde.layershell as LayerShell
import org.kde.bigscreen as Bigscreen

Window {
    id: root

    LayerShell.Window.scope: "overlay"
    LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorRight | LayerShell.Window.AnchorBottom
    LayerShell.Window.layer: LayerShell.Window.LayerTop
    LayerShell.Window.exclusionZone: -1
    // Zonder dit krijgt een layer-shell-venster geen toetsenbord: dan gaan de
    // getypte letters naar KRunner in plaats van naar dit zoekveld.
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityExclusive
    LayerShell.Window.activateOnShow: true

    flags: Qt.FramelessWindowHint
    color: 'transparent'

    function showOverlay() {
        queryField.clear();
        root.showFullScreen();
        // Zorg dat dit venster echt toetsenbordfocus krijgt (anders pikt KRunner de
        // toetsaanslagen op en blijft dit venster leeg achter).
        root.requestActivate();
    }

    function hideOverlay() {
        root.close();
    }

    onActiveChanged: {
        if (!active) {
            hideOverlay();
        }
    }

    onVisibleChanged: {
        // Fade in when window is opening
        if (visible) {
            opacityAnim.to = 1;
            opacityAnim.restart();

            // Delay focus to ensure keyboard comes up
            queryFieldFocusTimer.restart();
        } else {
            // Unfocus to ensure refocus brings up keyboard
            queryField.focus = false;
        }
    }

    onClosing: (close) => {
        // Fade out before closing
        if (windowContents.opacity !== 0) {
            close.accepted = false;
            opacityAnim.to = 0;
            opacityAnim.restart();
        }
    }

    Timer {
        id: queryFieldFocusTimer
        interval: 100
        onTriggered: queryField.forceActiveFocus();
    }

    // Search window contents
    Rectangle {
        id: windowContents
        anchors.fill: parent

        // Background color
        // transparant: alleen een verduistering over de achtergrond, geen zwarte plaat
        color: Qt.rgba(0, 0, 0, 0.5)

        opacity: 0
        NumberAnimation on opacity {
            id: opacityAnim
            duration: 400
            easing.type: Easing.OutCubic
            onFinished: {
                if (windowContents.opacity === 0) {
                    root.close();
                }
            }
        }

        Bigscreen.BackHandler.onActivated: root.hideOverlay()

        // Forward key presses to text field, and focus
        Keys.onPressed: (event) => {
            // Terug / Escape sluit het zoekscherm (anders kom je er met een
            // afstandsbediening niet meer uit).
            if (event.key === Qt.Key_Escape || event.key === Qt.Key_Back
                    || event.key === Qt.Key_Cancel) {
                event.accepted = true;
                root.hideOverlay();
                return;
            }

            queryField.forceActiveFocus();

            if (event.key === Qt.Key_Backspace) {
                event.accepted = true;
                return; // wordt door het tekstveld zelf afgehandeld
            }

            // Alleen echte tekst doorgeven, geen modifiers/afstandsknoppen.
            if (event.text.length > 0 && event.text.charCodeAt(0) >= 0x20) {
                event.accepted = true;
                queryField.text += event.text;
            }
        }

        Kirigami.Theme.inherit: false
        Kirigami.Theme.colorSet: Kirigami.Theme.Window

        // Background panel
        Rectangle {
            id: backgroundPanel
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: column.height - queryField.height

            color: "transparent"
        }

        // Panel shadow
        Rectangle {
            height: Kirigami.Units.largeSpacing
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: backgroundPanel.top
            opacity: 0.1

            gradient: Gradient {
                orientation: Gradient.Vertical
                GradientStop { position: 0.0; color: 'transparent' }
                GradientStop { position: 1.0; color: 'black' }
            }
        }

        // Search page
        ColumnLayout {
            id: column
            anchors.fill: parent

            property real columnContentWidth: Math.max(Kirigami.Units.gridUnit * 30, width * 0.8)

            // Search field
            SearchTextField {
                id: queryField
                Layout.fillWidth: true
                Layout.maximumWidth: column.columnContentWidth
                Layout.alignment: Qt.AlignHCenter

                KeyNavigation.down: listView.count > 0 ? listView : null

                onAccepted: focusResultsTimer.restart();

                // Focus on search results after "enter" pressed
                Timer {
                    id: focusResultsTimer
                    interval: 1
                    repeat: false
                    running: false
                    onTriggered: {
                        if (listView.count > 0) {
                            listView.forceActiveFocus();
                        }
                    }
                }
            }

            // Search results
            QQC2.ScrollView {
                Layout.fillWidth: true
                Layout.fillHeight: listView.contentHeight > availableHeight
                Layout.maximumWidth: column.columnContentWidth
                Layout.alignment: Qt.AlignHCenter

                QQC2.ScrollBar.vertical: null
                QQC2.ScrollBar.horizontal: null

                SearchListView {
                    id: listView
                    anchors.fill: parent
                    queryTextField: queryField
                    onHideOverlayRequested: root.hideOverlay()
                }
            }

            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
            }
        }
    }
}
