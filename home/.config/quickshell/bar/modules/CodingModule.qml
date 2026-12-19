// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   C O D I N G   M O D U L E                                              │
// │   activity · github, leetcode and codeforces, or all at once             │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

import QtQuick
import QtQuick.Layouts

import "../../theme"
import "../../services"
import "../../components"

// Yearly count, streak and the activity grid. The toggle picks the platform,
// or All, which adds their days together. Desktop only (`bar: false` in the
// catalogue). Shows the reading's age, since it comes from the network.
Item {
    id: root

    implicitWidth: holder.implicitWidth
    implicitHeight: holder.implicitHeight

    // Only a choice to make when more than one platform is set.
    readonly property bool offersChoice: CodingService.platforms.length > 1

    Component.onCompleted: CodingService.subscribe()
    Component.onDestruction: CodingService.release()

    Loader {
        id: holder
        anchors.fill: parent
        sourceComponent: detail
    }

    Component {
        id: detail

        ModuleCard {
            title: CodingService.platform === "all"
                ? Tr.t("Activity") : CodingService.platformName
            subtitle: {
                const parts = [Tr.t("contributions this year")]
                if (CodingService.streak > 0)
                    parts.push(Tr.t("%1-day streak").arg(CodingService.streak))
                if (CodingService.age !== "")
                    parts.push(CodingService.age)
                return parts.join(" · ")
            }
            figure: CodingService.totalLabel

            mark: RingIndicator {
                anchors.fill: parent
                thickness: 3
                progress: 0
                trackColor: Theme.indicatorDim

                Text {
                    anchors.centerIn: parent
                    text: "󰊤"
                    font.family: Theme.fontMono
                    font.pixelSize: 20
                    color: Theme.indicator
                }
            }

            SegmentedControl {
                visible: root.offersChoice
                Layout.fillWidth: true
                stretch: true
                labelled: true
                options: CodingService.platforms.map(
                    entry => ({ id: entry.id, label: Tr.t(entry.label) }))
                current: CodingService.platform
                onSelected: id => CodingService.setPlatform(id)
            }

            ContributionGrid {
                Layout.fillWidth: true
                Layout.preferredHeight: CodingService.cardGrid
                weeks: CodingService.weeks
                levels: CodingService.levels
                // As many recent weeks as fit the island; the full year is the
                // widget's.
                maxWeeks: 30
                spacing: 3
            }
        }
    }
}
