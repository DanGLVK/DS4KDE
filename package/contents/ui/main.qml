// SPDX-FileCopyrightText: 2026 dan2
// SPDX-License-Identifier: GPL-2.0-or-later

pragma ComponentBehavior: Bound

import QtQuick

import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
// Load the plugin bundled under contents/plugin.
import "../plugin"

// Applet entry point. Ds4Manager drives the tray icon, tooltip and both
// representations; ActiveStatus keeps the applet visible while a controller
// is connected and lets it go passive otherwise.
PlasmoidItem {
    id: root

    Plasmoid.icon: "input-gaming"
    Plasmoid.status: Ds4Manager.count > 0 ? PlasmaCore.Types.ActiveStatus : PlasmaCore.Types.PassiveStatus
    toolTipMainText: i18n("DS4 Battery & Lightbar")
    toolTipSubText: Ds4Manager.summaryText

    compactRepresentation: CompactRepresentation {
        plasmoidItem: root
    }

    fullRepresentation: FullRepresentation {
    }
}
