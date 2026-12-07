// SPDX-FileCopyrightText: 2026 Devin Lin <devin@kde.org>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import QtCore

import org.kde.kirigami as Kirigami
import org.kde.ki18n
import org.kde.plasma.plasma5support as P5Support
import org.kde.private.biglauncher
import org.kde.bigscreen as Bigscreen
import org.kde.bigscreen.controllerhandler as ControllerHandler
import org.kde.plasma.workspace.keyboardlayout as Keyboards

ColumnLayout {
    id: root

    property bool showTasksButton
    property bool closeControllerSuppressState

    signal minimizeAllTasksRequested()
    signal searchRequested()
    signal liveTvRequested()
    signal radioRequested()
    signal tasksRequested()
    signal settingsRequested()

    signal closeRequested()
    signal screenshotRequested()

    readonly property string homePath: String(StandardPaths.writableLocation(StandardPaths.HomeLocation)).replace(/^file:\/\//, "")

    // Start de CleanBigscreen-instellingen zonder eigen proces-API: dezelfde
    // executable-engine die de rest van de plasmoid voor scripts gebruikt.
    P5Support.DataSource {
        id: cbsRunner
        engine: "executable"
        connectedSources: []
        onNewData: function (source, data) {
            cbsRunner.disconnectSource(source)
        }
        function run(command) {
            cbsRunner.connectSource(command)
        }
    }

    function focusTasks() {
        if (tasksButton.visible) {
            tasksButton.forceActiveFocus();
        } else {
            searchButton.forceActiveFocus();
        }
    }

    onVisibleChanged: {
        if (visible) {
            homeButton.forceActiveFocus();

            // Don't have controller input suppressed while the home overlay is open, so user can interact
            // Save the state to a variable
            closeControllerSuppressState = ControllerHandler.ControllerHandlerStatus.inputSuppressed;
            ControllerHandler.ControllerHandlerStatus.inputSuppressed = false;
        } else {
            // Restore controller input suppressed state (which may have been toggled here)
            ControllerHandler.ControllerHandlerStatus.inputSuppressed = closeControllerSuppressState;
        }
    }

    spacing: 0

    Kirigami.Theme.inherit: false
    Kirigami.Theme.colorSet: Kirigami.Theme.Button

    QQC2.Control {
        id: headerControl
        topPadding: Kirigami.Units.gridUnit
        bottomPadding: Kirigami.Units.smallSpacing
        leftPadding: Kirigami.Units.gridUnit
        rightPadding: Kirigami.Units.gridUnit

        Layout.fillWidth: true

        background: Rectangle {
            // transparant: geen zwarte balk boven de zijbalk
            color: "transparent"
        }

        P5Support.DataSource {
            id: timeSource
            engine: "time"
            connectedSources: ["Local"]
            interval: 60000
            intervalAlignment: P5Support.Types.AlignToMinute
        }

        contentItem: ColumnLayout {
            QQC2.Label {
                id: timeLabel
                text: Qt.formatTime(timeSource.data["Local"]["DateTime"], "HH:mm")

                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                font.pixelSize: 32
                font.weight: Font.Light
            }

            QQC2.Label {
                id: dateLabel
                text: Qt.formatDate(timeSource.data["Local"]["DateTime"], "d MMMM yyyy")

                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                font.pixelSize: Bigscreen.Units.defaultFontPixelSize
                font.weight: Font.Light
            }

            ColumnActionsRow {
                id: actionsRow
                onCloseRequested: root.closeRequested()
                onScreenshotRequested: root.screenshotRequested()

                Layout.fillWidth: true
                Layout.topMargin: Kirigami.Units.largeSpacing

                KeyNavigation.down: homeButton
            }
        }
    }

    QQC2.Control {
        id: contentControl
        Layout.fillWidth: true
        Layout.fillHeight: true

        topPadding: Kirigami.Units.gridUnit
        bottomPadding: Kirigami.Units.gridUnit
        leftPadding: Kirigami.Units.gridUnit
        rightPadding: Kirigami.Units.gridUnit

        contentItem: ColumnLayout {
            spacing: 0

            Bigscreen.ButtonDelegate {
                id: homeButton
                raisedBackground: false
                Layout.fillWidth: true

                KeyNavigation.up: actionsRow
                KeyNavigation.down: searchButton

                text: i18n("Home")
                icon.name: "go-home-symbolic"
                onClicked: {
                    root.minimizeAllTasksRequested();
                }
            }

            Bigscreen.ButtonDelegate {
                id: searchButton
                raisedBackground: false
                Layout.fillWidth: true

                KeyNavigation.down: liveButton

                text: i18n("Search")
                icon.name: "system-search-symbolic"
                onClicked: {
                    root.searchRequested();
                }
            }

            Bigscreen.ButtonDelegate {
                id: liveButton
                raisedBackground: false
                Layout.fillWidth: true

                KeyNavigation.up: searchButton
                KeyNavigation.down: radioButton

                text: i18nd("cleanbigscreen", "Live TV")
                icon.name: "video-television-symbolic"
                onClicked: {
                    root.liveTvRequested();
                }
            }

            // Radio staat direct onder Live tv, zodat de zenderkiezer ook via
            // het zijmenu (en dus met de afstandsbediening) bereikbaar is.
            Bigscreen.ButtonDelegate {
                id: radioButton
                raisedBackground: false
                Layout.fillWidth: true

                KeyNavigation.up: liveButton
                KeyNavigation.down: tasksButton.downItem

                text: i18n("Radio")
                icon.name: "radio-symbolic"
                onClicked: {
                    root.radioRequested();
                }
            }

            Bigscreen.ButtonDelegate {
                id: tasksButton
                raisedBackground: false
                Layout.fillWidth: true

                property Item downItem: visible ? tasksButton : controllerButton.downItem
                property Item upItem: visible ? tasksButton : radioButton
                KeyNavigation.down: controllerButton.downItem
                KeyNavigation.up: radioButton

                visible: showTasksButton
                text: i18nc("@action:button Opens an overview of all currently running apps", "Tasks")
                icon.name: "transform-shear-up"

                onClicked: {
                    root.tasksRequested();
                }
            }

            Item { Layout.fillHeight: true }

            Bigscreen.SwitchDelegate {
                id: controllerButton
                raisedBackground: false
                Layout.fillWidth: true

                property Item downItem: visible ? controllerButton : keyboardButton
                property Item upItem: visible ? controllerButton : tasksButton.upItem
                KeyNavigation.up: tasksButton.upItem
                KeyNavigation.down: keyboardButton.downItem

                visible: ControllerHandler.ControllerHandlerStatus.sdlControllerConnected
                    && ControllerHandler.ControllerHandlerStatus.enabled
                    && ControllerHandler.ControllerHandlerStatus.gameControllerEnabled
                icon.name: "input-gamepad-symbolic"
                text: i18n("Controller")
                description: checked ? i18n("Currently capturing keys…") : i18n("Key capture off")

                checked: !root.closeControllerSuppressState
                onCheckedChanged: {
                    root.closeControllerSuppressState = !checked;
                    checked = Qt.binding(() => !root.closeControllerSuppressState)
                }
            }

            Bigscreen.SwitchDelegate {
                id: keyboardButton
                raisedBackground: false
                Layout.fillWidth: true

                property Item downItem: visible ? keyboardButton : cbsButton
                property Item upItem: visible ? keyboardButton : controllerButton.upItem
                KeyNavigation.up: controllerButton.upItem
                KeyNavigation.down: cbsButton

                visible: Keyboards.KWinVirtualKeyboard.available
                icon.name: "input-keyboard-virtual-symbolic"
                text: i18n("On-screen Keyboard")

                checked: Keyboards.KWinVirtualKeyboard.mode === Keyboards.KWinVirtualKeyboard.AnyInput
                onToggled: {
                    if (Keyboards.KWinVirtualKeyboard.mode === Keyboards.KWinVirtualKeyboard.AnyInput) {
                        Keyboards.KWinVirtualKeyboard.mode = Keyboards.KWinVirtualKeyboard.Never;
                    } else {
                        Keyboards.KWinVirtualKeyboard.mode = Keyboards.KWinVirtualKeyboard.AnyInput;
                    }

                    checked = Qt.binding(() => (Keyboards.KWinVirtualKeyboard.mode === Keyboards.KWinVirtualKeyboard.AnyInput));
                }
            }

            // CleanBigscreen-instellingen: de rijen van de home screen beheren.
            // Bewust vlak boven de Plasma-instellingen, dat is waar je hem zoekt.
            Bigscreen.ButtonDelegate {
                id: cbsButton
                raisedBackground: false
                Layout.fillWidth: true

                KeyNavigation.up: keyboardButton.upItem
                KeyNavigation.down: settingsButton

                text: i18nd("cleanbigscreen", "CleanBigscreen settings")
                icon.name: "preferences-system-symbolic"
                onClicked: {
                    cbsRunner.run(root.homePath + "/.local/bin/cbs-settings");
                }
            }

            Bigscreen.ButtonDelegate {
                id: settingsButton
                raisedBackground: false
                Layout.fillWidth: true
                KeyNavigation.up: cbsButton

                text: i18n("Settings")
                icon.name: "settings-configure-symbolic"
                onClicked: {
                    root.settingsRequested();
                }
            }
        }
    }
}
