// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   Y T M   M O D U L E                                                    │
// │   music · the terminal player's transport, search and quality            │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

import QtQuick
import QtQuick.Layouts
import Quickshell

import "../../theme"
import "../../services"
import "../../components"

// `ytm` has no window: it streams audio through mpv and, with `-b`, leaves that
// player detached behind a control socket. The chip is the track's progress,
// the detail is the remote — transport, a seek strip, a search field that can
// look for songs or public playlists, and the quality its next pick will ask
// for.
//
// It does not duplicate the media module: that one shows whatever MPRIS player
// is running (a browser, a local app, the phone). This one owns the player it
// starts, and keeps working with no MPRIS plugin installed.
Item {
    id: root

    property bool compact: false

    implicitWidth: holder.implicitWidth
    implicitHeight: holder.implicitHeight

    Component.onCompleted: YtmService.subscribe()
    Component.onDestruction: YtmService.release()

    function clock(seconds: real): string {
        const total = Math.max(0, Math.floor(seconds))
        const minutes = Math.floor(total / 60)
        const rest = total % 60
        return `${minutes}:${rest < 10 ? "0" : ""}${rest}`
    }

    readonly property string subtitle: {
        if (!YtmService.installed)
            return YtmService.note
        if (!YtmService.online)
            return Tr.t("Search a song or a public playlist")
        if (YtmService.artist !== "")
            return YtmService.artist
        return YtmService.paused ? Tr.t("Paused") : Tr.t("Playing")
    }

    Loader {
        id: holder
        anchors.fill: parent
        sourceComponent: root.compact ? chip : detail
    }

    // ── CHIP ────────────────────────────────────────────────────────────────

    // Ring face: how far into the track, with a play/pause mark inside. Idle
    // the ring is empty and the mark is a play button, since starting
    // something is what the module is for.
    Component {
        id: chip

        Item {
            width: Theme.capsuleHeight
            height: Theme.capsuleHeight

            RingIndicator {
                anchors.fill: parent
                thickness: 2.5
                progress: YtmService.progress
                trackColor: Theme.indicatorDim
                fillColor: Theme.indicator

                Text {
                    anchors.centerIn: parent
                    text: YtmService.playing ? "󰏤" : "󰐊"
                    font.family: Theme.fontMono
                    font.pixelSize: Math.round(Theme.capsuleHeight * 0.36)
                    color: Theme.indicator
                }
            }
        }
    }

    // ── DETAIL ──────────────────────────────────────────────────────────────

    Component {
        id: detail

        ModuleCard {
            Component.onCompleted: field.forceActiveFocus()

            title: YtmService.title !== "" ? YtmService.title : Tr.t("Music")
            subtitle: root.subtitle
            figure: YtmService.online && YtmService.count > 1
                ? `${YtmService.index + 1}/${YtmService.count}` : ""

            mark: RingIndicator {
                anchors.fill: parent
                thickness: 3
                progress: YtmService.progress
                trackColor: Theme.indicatorDim
                fillColor: Theme.indicator

                Text {
                    anchors.centerIn: parent
                    text: "󰝚"
                    font.family: Theme.fontMono
                    font.pixelSize: 20
                    color: Theme.accent
                }
            }

            // ── SEEK ────────────────────────────────────────────────────────

            Item {
                id: seek

                Layout.fillWidth: true
                Layout.preferredHeight: Theme.cardRow
                visible: YtmService.seekable

                readonly property real trackLeft: elapsedLabel.width + 10
                readonly property real trackRight: seek.width - lengthLabel.width - 10
                readonly property real trackWidth: Math.max(1, seek.trackRight - seek.trackLeft)

                Text {
                    id: elapsedLabel
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.clock(YtmService.position)
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.fontSizeLabel
                    color: Theme.textMuted
                }

                UsageBar {
                    id: track
                    x: seek.trackLeft
                    width: seek.trackWidth
                    anchors.verticalCenter: parent.verticalCenter
                    implicitHeight: seekMouse.containsMouse ? 6 : 4
                    progress: YtmService.progress
                    fillColor: Theme.indicator

                    Behavior on implicitHeight {
                        NumberAnimation { duration: Theme.durationFast; easing.type: Theme.easing }
                    }
                }

                Rectangle {
                    width: 10
                    height: 10
                    radius: 5
                    color: Theme.indicator
                    visible: seekMouse.containsMouse
                    x: track.x + track.width * Math.max(0, Math.min(1, YtmService.progress)) - width / 2
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    id: lengthLabel
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.clock(YtmService.length)
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.fontSizeLabel
                    color: Theme.textMuted
                }

                MouseArea {
                    id: seekMouse

                    x: seek.trackLeft
                    width: seek.trackWidth
                    height: parent.height
                    hoverEnabled: true
                    enabled: YtmService.seekable
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onPressed: event => YtmService.seekTo(event.x / seek.trackWidth)
                    onPositionChanged: event => {
                        if (pressed)
                            YtmService.seekTo(event.x / seek.trackWidth)
                    }
                }
            }

            // ── TRANSPORT ───────────────────────────────────────────────────

            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 34

                Row {
                    anchors.centerIn: parent
                    spacing: 10

                    IconButton {
                        icon: "󰒮"
                        iconSize: 17
                        implicitWidth: 34
                        implicitHeight: 34
                        radius: 17
                        enabled: YtmService.online && YtmService.index > 0
                        opacity: enabled ? 1 : 0.3
                        onClicked: YtmService.previous()
                    }

                    IconButton {
                        icon: YtmService.playing ? "󰏤" : "󰐊"
                        iconSize: 22
                        implicitWidth: 34
                        implicitHeight: 34
                        radius: 17
                        enabled: YtmService.online
                        opacity: enabled ? 1 : 0.3
                        onClicked: YtmService.toggle()
                    }

                    IconButton {
                        icon: "󰒭"
                        iconSize: 17
                        implicitWidth: 34
                        implicitHeight: 34
                        radius: 17
                        enabled: YtmService.online
                            && YtmService.count > 0 && YtmService.index < YtmService.count - 1
                        opacity: enabled ? 1 : 0.3
                        onClicked: YtmService.next()
                    }

                    IconButton {
                        icon: "󰓛"
                        iconSize: 17
                        implicitWidth: 34
                        implicitHeight: 34
                        radius: 17
                        enabled: YtmService.online
                        opacity: enabled ? 1 : 0.3
                        onClicked: YtmService.stop()
                    }

                    IconButton {
                        icon: YtmService.favourite ? "󰓎" : "󰓒"
                        iconSize: 17
                        implicitWidth: 34
                        implicitHeight: 34
                        radius: 17
                        active: YtmService.favourite
                        enabled: YtmService.online && YtmService.title !== ""
                        opacity: enabled ? 1 : 0.3
                        onClicked: YtmService.toggleFavourite()
                    }
                }
            }

            // ── QUALITY ─────────────────────────────────────────────────────

            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: Theme.segmentHeight
                spacing: 10

                Text {
                    text: Tr.t("Quality")
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.textMuted
                }

                SegmentedControl {
                    options: [
                        { id: "low", label: Tr.t("Low") },
                        { id: "medium", label: Tr.t("Med") },
                        { id: "high", label: Tr.t("High") },
                        { id: "best", label: Tr.t("Best") }
                    ]
                    current: YtmService.quality
                    onSelected: id => YtmService.setQuality(id)
                }

                Item { Layout.fillWidth: true }
            }

            // ── SEARCH ──────────────────────────────────────────────────────

            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 30
                spacing: 10

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 30
                    radius: Theme.radiusSmall
                    color: Theme.surfaceHoverIn(QsWindow.window)
                    border.width: 1
                    border.color: field.activeFocus ? Theme.accent : Theme.borderIn(QsWindow.window)

                    Behavior on border.color { ColorAnimation { duration: Theme.durationFast } }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 9
                        anchors.rightMargin: 9
                        spacing: 8

                        Text {
                            text: "󰍉"
                            font.family: Theme.fontMono
                            font.pixelSize: 13
                            color: Theme.accent
                        }

                        TextInput {
                            id: field

                            Layout.fillWidth: true
                            text: YtmService.query
                            clip: true
                            selectByMouse: true
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.text
                            selectionColor: Theme.accent
                            selectedTextColor: Theme.accentText

                            onTextEdited: YtmService.query = text
                            Keys.onReturnPressed: YtmService.search()
                            Keys.onEnterPressed: YtmService.search()

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: field.text === ""
                                text: YtmService.mode === "playlist"
                                    ? Tr.t("Search public playlists…") : Tr.t("Search a song…")
                                font: field.font
                                color: Theme.textMuted
                            }
                        }
                    }
                }

                // What a search looks for. The glyphs say it, and the two
                // must fit beside the field; the labels show on hover.
                SegmentedControl {
                    options: [
                        { id: "song", icon: "󰎇", label: Tr.t("Song") },
                        { id: "playlist", icon: "󰲸", label: Tr.t("Public playlists") }
                    ]
                    current: YtmService.mode
                    onSelected: id => YtmService.setMode(id)
                }
            }

            // ── RESULTS ─────────────────────────────────────────────────────

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 2

                Text {
                    visible: YtmService.results.length === 0
                    Layout.fillWidth: true
                    text: YtmService.searching ? Tr.t("Searching…")
                        : (YtmService.note !== "" ? YtmService.note
                            : Tr.t("Press Enter to search"))
                    elide: Text.ElideRight
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.textMuted
                }

                Repeater {
                    model: ScriptModel {
                        values: YtmService.results
                    }

                    Rectangle {
                        id: row

                        required property var modelData

                        Layout.fillWidth: true
                        Layout.preferredHeight: 24
                        radius: Theme.radiusSmall
                        color: rowMouse.containsMouse ? Theme.surfaceHoverIn(QsWindow.window) : "transparent"

                        Behavior on color { ColorAnimation { duration: Theme.durationFast } }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 6
                            anchors.rightMargin: 8
                            spacing: 10

                            Text {
                                Layout.fillWidth: true
                                text: row.modelData.title
                                elide: Text.ElideRight
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeSmall
                                color: Theme.text
                            }

                            Text {
                                text: row.modelData.detail
                                font.family: Theme.fontMono
                                font.pixelSize: Theme.fontSizeLabel
                                color: Theme.textMuted
                            }
                        }

                        MouseArea {
                            id: rowMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: YtmService.play(row.modelData)
                        }
                    }
                }

                Item { Layout.fillHeight: true }
            }
        }
    }
}
