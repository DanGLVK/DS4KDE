pragma ComponentBehavior: Bound

import QtQuick

import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.dan2.ds4control 1.0

PlasmoidItem {
    id: root

    Plasmoid.icon: "input-gaming"
    Plasmoid.status: Ds4Manager.count > 0 ? PlasmaCore.Types.ActiveStatus : PlasmaCore.Types.PassiveStatus

    compactRepresentation: CompactRepresentation {
        plasmoidItem: root
    }

    fullRepresentation: FullRepresentation {
    }
}
