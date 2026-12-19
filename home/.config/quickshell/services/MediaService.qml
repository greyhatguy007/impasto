// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   M E D I A   S E R V I C E                                              │
// │   the player worth showing · mpris over d-bus                            │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Mpris

import "."

// Picks one player and exposes it flatly: the one that is playing, otherwise
// the first controllable one, so a paused track stays on the island. A player
// with nothing in it does not count: a browser keeps one registered, stopped
// and without a title, after the tab that played has gone.
//
// The local `ytm` player has no MPRIS on the bus, so `YtmService` is given the
// same shape here: every piece of the shell reads this service and cannot tell
// the two apart.
Singleton {
    id: root

    // Not an MPRIS player: the fields its consumers read, mapped to `ytm`.
    QtObject {
        id: ytmPlayer

        readonly property bool canControl: YtmService.online
        readonly property bool isPlaying: YtmService.playing
        readonly property string identity: "ytm"
        readonly property string trackTitle: YtmService.title
        readonly property string trackArtist: YtmService.artist
        readonly property string trackAlbum: YtmService.album
        // `ytm` streams audio only: there is no artwork to ask for.
        readonly property string trackArtUrl: ""
        readonly property bool canGoNext: YtmService.online
            && (YtmService.count <= 0 || YtmService.index < YtmService.count - 1)
        readonly property bool canGoPrevious: YtmService.online && YtmService.index > 0
        readonly property bool canTogglePlaying: YtmService.online
        readonly property bool canSeek: YtmService.online && YtmService.length > 0
        readonly property real length: YtmService.online ? YtmService.length : 0
        readonly property real position: YtmService.online ? YtmService.position : 0

        // The method names an MPRIS player answers: the controls in the
        // service call these whatever the player is.
        function togglePlaying(): void {
            YtmService.toggle()
        }

        function next(): void {
            YtmService.next()
        }

        function previous(): void {
            YtmService.previous()
        }
    }

    readonly property var players: {
        const list = []
        if (YtmService.online && YtmService.title !== "")
            list.push(ytmPlayer)
        return list.concat(Mpris.players.values
            .filter(player => player.isPlaying || (player.trackTitle ?? "") !== ""))
    }

    // The player picked in the media panel; the one playing otherwise, and
    // the first it can control.
    property var chosen: null

    function choose(player: var): void {
        root.chosen = player
        // A player that is paused pushes no position: ask for one.
        if (root.available)
            root.active.positionChanged()
    }

    readonly property var active: {
        if (root.chosen && root.players.indexOf(root.chosen) >= 0)
            return root.chosen
        const playing = root.players.find(player => player.isPlaying)
        if (playing)
            return playing
        return root.players.find(player => player.canControl) ?? null
    }

    readonly property bool available: root.active !== null
    readonly property bool playing: root.available && root.active.isPlaying

    readonly property string title: root.available ? (root.active.trackTitle ?? "") : ""
    readonly property string artist: root.available ? (root.active.trackArtist ?? "") : ""
    readonly property string album: root.available ? (root.active.trackAlbum ?? "") : ""
    readonly property string artUrl: root.available ? (root.active.trackArtUrl ?? "") : ""
    readonly property string identity: root.available ? (root.active.identity ?? "") : ""

    readonly property bool canNext: root.available && root.active.canGoNext
    readonly property bool canPrevious: root.available && root.active.canGoPrevious
    readonly property bool canToggle: root.available && root.active.canTogglePlaying
    readonly property bool canSeek: root.available && root.active.canSeek && root.length > 0

    // Seconds. Streams report no length, so `progress` stays at 0.
    // A browser stream reports a length of days or none: neither is a length.
    readonly property real length: {
        const reported = root.available ? (root.active.length ?? 0) : 0
        return reported > 0 && reported < 86400 ? reported : 0
    }
    readonly property real position: root.available ? (root.active.position ?? 0) : 0
    readonly property bool seekable: root.length > 0
    readonly property real progress: root.seekable
        ? Math.max(0, Math.min(1, root.position / root.length))
        : 0

    // MPRIS does not push position, so it is polled only while something on
    // screen holds a subscribe().
    property int watchers: 0

    readonly property Timer positionTimer: Timer {
        // Often enough for a seek bar and lyrics to follow the music.
        interval: 250
        repeat: true
        running: root.watchers > 0 && root.playing && root.seekable
        onTriggered: {
            if (root.available && root.active !== ytmPlayer)
                root.active.positionChanged()
        }
    }

    function subscribe(): void {
        root.watchers += 1
    }

    function release(): void {
        root.watchers = Math.max(0, root.watchers - 1)
    }

    function toggle(): void {
        if (root.canToggle)
            root.active.togglePlaying()
    }

    function next(): void {
        if (root.canNext)
            root.active.next()
    }

    // `fraction` of the track's length.
    function seek(fraction: real): void {
        if (!root.canSeek)
            return
        if (root.active === ytmPlayer) {
            YtmService.seekTo(Math.max(0, Math.min(1, fraction)))
            return
        }
        root.active.position = Math.max(0, Math.min(1, fraction)) * root.length
    }

    function previous(): void {
        if (root.canPrevious)
            root.active.previous()
    }
}
