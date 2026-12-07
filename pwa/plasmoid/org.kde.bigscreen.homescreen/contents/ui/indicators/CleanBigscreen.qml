// SPDX-License-Identifier: MIT
// Indicator in de rechterbovenhoek die de CleanBigscreen-instellingen opent
// (de app waarin je de rijen van de home screen beheert). Start hetzelfde
// commando als de tegel: ~/.local/bin/cbs-settings.

import QtQuick
import QtCore
import org.kde.ki18n
import org.kde.plasma.plasma5support as P5Support

AbstractIndicator {
    id: cbsIcon

    readonly property string homePath: String(StandardPaths.writableLocation(StandardPaths.HomeLocation)).replace(/^file:\/\//, "")

    icon.name: "preferences-system-symbolic"
    text: i18nd("cleanbigscreen", "CleanBigscreen settings")

    // Zelfde trucje als de zenderkiezer: via de executable-engine, zodat we
    // geen eigen proces-API nodig hebben en Plasma het kindproces opruimt.
    P5Support.DataSource {
        id: runner
        engine: "executable"
        connectedSources: []
        onNewData: function (source, data) {
            runner.disconnectSource(source)
        }
        function run(command) {
            runner.connectSource(command)
        }
    }

    onClicked: runner.run(homePath + "/.local/bin/cbs-settings")
}
