// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   C   O   D   I   N   G       F   A   C   E                              │
// │   the activity wall on a sheet of vinyl · sticker                        │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

import QtQuick

import "../../../theme"
import "../../../services"
import "../../../components"

// The activity wall on a black sticker, in the platform's own fixed ramp.
// The cell is one size and the width decides how many weeks fit, as in the
// other themes. Hover the wall for the platform picker.
Item {
    id: root

    property string family: "2x2"
    property var ink: DesktopService.inkFor(null)
    property string seed: ""

    readonly property real side: Math.min(root.width, root.height)

    Cut {
        id: sheet

        anchors.fill: parent
        anchors.margins: root.side * 0.03
        shape: "soft"
        lean: Theme.stickerLean * 0.3
        seed: root.seed
        fill: root.ink.ground

        ContributionGrid {
            anchors.fill: parent
            anchors.margins: sheet.edge + sheet.side * 0.07
            visible: CodingService.available
            weeks: CodingService.weeks
            levels: CodingService.levels
            spacing: 3
            radius: 3
            maxCell: 18
        }

        Text {
            anchors.centerIn: parent
            width: parent.width - 24
            visible: !CodingService.available
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: CodingService.configured.length === 0
                ? Tr.t("No GitHub, LeetCode or Codeforces user set")
                : `${CodingService.platformName} is out of reach`
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSizeSmall
            font.weight: Font.DemiBold
            color: sheet.paper
        }
    }

    HoverHandler {
        id: hover
    }

    SourcePicker {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 6
        shown: hover.hovered && CodingService.platforms.length > 1
        onSelected: id => CodingService.setPlatform(id)
    }
}
