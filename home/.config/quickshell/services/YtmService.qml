// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   Y T M   S E R V I C E                                                  │
// │   the terminal player, from the bar · socket, transport, search           │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

import "."

// `ytm` with `-b` leaves a detached mpv behind and keeps a control socket
// open. This holds that player: one `ytm watch` process streams its state in
// JSON lines, and every control is one short `ytm` call — no terminal, no
// MPRIS plugin, and nothing of the player's own in the shell.
//
// The watch runs whenever `ytm` is installed: the media service mirrors it so
// the island, the bar, the desktop widgets and the media keys see it even when
// no piece shows this service itself.
Singleton {
    id: root

    // `ytm` on PATH is the documented install; YTM points at a checkout
    // instead, for a machine that has not installed it.
    readonly property string binary: Quickshell.env("YTM") || "ytm"

    // ── WHAT THE PLAYER SAYS ────────────────────────────────────────────────

    // A player is up and answering. False with a track on screen means it
    // ended or was stopped.
    property bool online: false
    property bool paused: true
    property real position: 0
    property real length: 0
    property string title: ""
    property string artist: ""
    property string album: ""
    // Where this track sits in the queue, and how long the queue is: a single
    // video is 0 of 1, so next has nothing to go to.
    property int index: -1
    property int count: 0
    property real volume: 0

    readonly property bool playing: root.online && !root.paused
    readonly property bool seekable: root.online && root.length > 0
    readonly property real progress: root.seekable
        ? Math.max(0, Math.min(1, root.position / root.length)) : 0

    // The chip's figure: the track, else that there is nothing.
    readonly property string nowTitle: root.title !== ""
        ? root.title : (root.online ? "Nothing playing" : "")

    // ── WHAT THE DETAIL ASKS FOR ────────────────────────────────────────────

    // Persisted in Settings, so a mode and a quality survive a reload.
    readonly property string mode: SettingsService.ytmMode
    readonly property string quality: SettingsService.ytmQuality

    property string query: ""
    property var results: []
    property bool searching: false
    // A failed search, or that the tool is missing, said in the detail.
    property string note: ""

    property bool installed: false
    property string version: ""
    property int watchers: 0

    // The executable the probe found. A session started by the display
    // manager does not always have ~/.local/bin on PATH, where ytm installs.
    property string path: ""

    function exe(): string {
        return root.path !== "" ? root.path : root.binary
    }

    // The subcommands this drives (`watch`, `status`, `toggle`, `find`) only
    // exist from 1.2 on. An older copy knows none of them and reads each as a
    // search to play, so merely watching the player would start music: the
    // version is checked before anything is started.
    readonly property bool supported: {
        const parts = root.version.split(".")
        const major = parseInt(parts[0])
        const minor = parseInt(parts[1])
        return major > 1 || (major === 1 && minor >= 2)
    }

    // ── THE TOOL ────────────────────────────────────────────────────────────

    Process {
        id: probe
        command: ["sh", "-c",
            'b=$(command -v "$1" 2>/dev/null || true); '
            + '[ -n "$b" ] || { [ -x "$HOME/.local/bin/$1" ] && b="$HOME/.local/bin/$1"; }; '
            + '[ -n "$b" ] || exit 127; '
            + 'printf "BIN\\t%s\\n" "$b"; exec "$b" --version 2>/dev/null',
            "ytm-probe", root.binary]
        running: true
        stdout: StdioCollector {
            id: probeText
        }
        onExited: exitCode => {
            const clean = probeText.text.replace(/^BIN\t.*$/m, "")
            const found = /^BIN\t(.+)$/m.exec(probeText.text)
            root.path = found ? found[1].trim() : ""
            const said = /(\d+)\.(\d+)/.exec(clean)
            root.version = said ? said[0] : ""
            root.installed = exitCode === 0 && root.supported
            if (root.version === "")
                root.note = "ytm not found — install it, or set YTM to its path"
            else if (!root.supported)
                root.note = `ytm ${root.version} is too old for these controls — install 1.2 or newer`
            else
                root.note = ""
            if (root.installed && !watcher.running)
                watcher.running = true
        }
    }

    // ── THE PLAYER, STREAMED ────────────────────────────────────────────────
    //
    // `ytm watch` answers about twice a second and waits for a player to
    // appear, so starting one from the search below needs no restart here. It
    // only exits if killed; the retry below starts it again.

    Process {
        id: watcher
        command: [root.exe(), "watch"]
        stdout: SplitParser {
            onRead: line => root.apply(line)
        }
        onExited: {
            root.online = false
            root.retry.restart()
        }
    }

    Timer {
        id: retry
        interval: 2000
        onTriggered: if (root.installed)
                         watcher.running = true
    }

    function apply(line: string): void {
        let data
        try {
            data = JSON.parse(line)
        } catch (error) {
            return
        }

        if (!data.ok) {
            root.online = false
            root.paused = true
            root.title = ""
            root.artist = ""
            root.album = ""
            root.position = 0
            root.length = 0
            root.index = -1
            root.count = 0
            return
        }

        // A YouTube title often carries the artist — "Artist - Track" — and
        // its metadata may leave the artist empty. Split it here, so the
        // lyrics lookup and the track displays get both parts.
        let title = data.title ?? ""
        let artist = data.artist ?? ""
        if (artist === "") {
            const split = /^(.{1,40}?)\s+[-–—]\s+(.+)$/.exec(title)
            if (split !== null) {
                artist = split[1]
                title = split[2]
            }
        }

        root.online = true
        root.paused = data.paused === true
        root.position = data.position ?? 0
        root.length = data.duration ?? 0
        root.title = title
        root.artist = artist
        root.album = data.album ?? ""
        root.index = data.index ?? -1
        root.count = data.count ?? 0
        root.volume = data.volume ?? 0
    }

    // Kept for the pieces that subscribe. The watch itself stays up while the
    // tool is installed, so media keys and the media service always have a
    // state to act on.
    function subscribe(): void {
        root.watchers += 1
    }

    function release(): void {
        root.watchers = Math.max(0, root.watchers - 1)
    }

    // ── THE CONTROLS ────────────────────────────────────────────────────────

    // One at a time, in order. Setting `command` and starting the process in
    // the same turn replaces whatever was already running, so two clicks in
    // one frame would lose the first — a seek right after a pause is exactly
    // that.
    property var queue: []

    Process {
        id: control
        command: []
        running: false
        stdout: SplitParser {
            onRead: line => root.apply(line)
        }
        onExited: {
            root.pump()
            root.poll()
        }
    }

    function tell(args: var): void {
        root.queue = root.queue.concat([args])
        root.pump()
    }

    function pump(): void {
        if (control.running || root.queue.length === 0)
            return
        const next = root.queue[0]
        root.queue = root.queue.slice(1)
        control.command = [root.exe()].concat(next)
        control.running = true
    }

    function toggle(): void {
        if (root.online)
            root.tell(["toggle"])
    }

    function next(): void {
        if (root.online && (root.count <= 0 || root.index < root.count - 1))
            root.tell(["next"])
    }

    function previous(): void {
        if (root.online && root.index > 0)
            root.tell(["prev"])
    }

    function stop(): void {
        if (root.online)
            root.tell(["stop"])
    }

    // `fraction` of the track, which is what a click on the strip knows.
    function seekTo(fraction: real): void {
        if (!root.seekable)
            return
        const value = Math.max(0, Math.min(1, fraction))
        root.position = value * root.length
        root.tell(["seek", `${(value * 100).toFixed(2)}%`])
    }

    // One reading right after a command: the stream answers on its own pace,
    // and a button must not look ignored for half a second.
    Process {
        id: oneShot
        command: [root.exe(), "status"]
        stdout: SplitParser {
            onRead: line => root.apply(line)
        }
    }

    Timer {
        id: poller
        interval: 60
        onTriggered: if (!oneShot.running) oneShot.running = true
    }

    function poll(): void {
        if (root.installed)
            poller.restart()
    }

    // ── FAVOURITES ──────────────────────────────────────────────────────────
    //
    // Starred tracks, in the state directory. ytm does not print a video id in
    // its watch output, so a track is its title and artist. The list survives
    // reloads; only the music widget shows the star.

    property var favourites: []

    readonly property FileView favouritesFile: FileView {
        path: `${SettingsService.stateDirectory}/ytm-favourites.json`
        watchChanges: true

        onFileChanged: reload()
        onAdapterUpdated: writeAdapter()
        onLoaded: root.favourites = kept.favourites ?? []
        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound)
                writeAdapter()
        }

        JsonAdapter {
            id: kept

            property var favourites: []
        }
    }

    readonly property string trackKey: root.title !== ""
        ? `${root.artist.trim().toLowerCase()}\n${root.title.trim().toLowerCase()}` : ""

    readonly property bool favourite: {
        if (!root.online || root.trackKey === "")
            return false
        return root.favourites.some(entry =>
            `${(entry.artist ?? "").trim().toLowerCase()}\n${(entry.title ?? "").trim().toLowerCase()}`
                === root.trackKey)
    }

    function toggleFavourite(): void {
        if (!root.online || root.trackKey === "")
            return
        const next = root.favourite
            ? root.favourites.filter(entry =>
                `${(entry.artist ?? "").trim().toLowerCase()}\n${(entry.title ?? "").trim().toLowerCase()}`
                    !== root.trackKey)
            : root.favourites.concat([{ title: root.title, artist: root.artist }])
        root.favourites = next
        kept.favourites = next
    }

    // ── SEARCH ──────────────────────────────────────────────────────────────

    Process {
        id: finder
        command: []
        running: false
        stdout: StdioCollector {
            id: foundText
            onStreamFinished: root.parse(foundText.text)
        }
        stderr: StdioCollector {
            id: foundError
        }
        onExited: exitCode => {
            root.searching = false
            if (exitCode !== 0) {
                root.results = []
                root.note = foundError.text.trim() !== ""
                    ? foundError.text.trim().split("\n")[0]
                    : "nothing found"
            }
        }
    }

    function search(): void {
        const asked = root.query.trim()
        if (asked === "" || root.searching || !root.installed)
            return

        root.searching = true
        root.note = ""
        root.results = []
        finder.command = [root.exe(), "find", "-n", "6"].concat(
            root.mode === "playlist" ? ["--playlists", "--", asked] : ["--", asked])
        finder.running = true
    }

    // Videos carry a duration and a channel, playlists only a channel: the
    // rows differ, so each keeps the fields the tool printed for it.
    function parse(text: string): void {
        const rows = []
        for (const line of text.split("\n")) {
            if (line.trim() === "")
                continue
            const parts = line.split("\t")
            if (parts[0] === "")
                continue
            rows.push(root.mode === "playlist"
                ? { id: parts[0], detail: parts[1] ?? "", title: parts[2] ?? "" }
                : { id: parts[0], detail: parts[1] ?? "", title: parts[3] ?? "" })
        }
        root.results = rows
        if (rows.length === 0 && !root.searching)
            root.note = "nothing found"
    }

    // A row plays on the same socket the transport drives, replacing whatever
    // was on it: a pick is meant now, not after the current album.
    function play(row: var): void {
        if (!row || row.id === undefined || row.id === "")
            return
        const url = root.mode === "playlist"
            ? `https://www.youtube.com/playlist?list=${row.id}`
            : `https://www.youtube.com/watch?v=${row.id}`
        root.note = ""
        root.tell(["-b", "-q", root.quality, url])
    }

    // Both live in Settings, whose accessors are read-only aliases: a mode or
    // a quality is stored through `set()`, the way every other setting is.
    function setMode(mode: string): void {
        SettingsService.set("ytmMode", mode)
        root.results = []
        root.note = ""
    }

    function setQuality(quality: string): void {
        SettingsService.set("ytmQuality", quality)
    }
}
