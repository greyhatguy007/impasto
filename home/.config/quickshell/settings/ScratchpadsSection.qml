// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   S C R A T C H P A D S   S E C T I O N                                  │
// │   scratchpads · a special workspace, its key, icon and command           │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

import QtQuick
import QtQuick.Layouts
import Quickshell

import "../theme"
import "../services"
import "../components"

// A scratchpad is a special workspace with a name: its key shows or hides it,
// and starts its command on it first when it holds no window. They are stored
// in `overviewScratchpads`; `ShortcutService` writes them for Hyprland, and
// the overview shows each as a tile.
SettingsSection {
    id: root

    // Unused: this page has no parts, but `SettingsPanel` sets it on all pages.
    property string tab: ""

    readonly property var pads: Array.from(SettingsService.overviewScratchpads ?? [])

    // While you type, edits stay in a draft and reach the settings after a
    // short pause. Otherwise every letter renames the workspace and rewrites
    // the key in Hyprland.
    property var draft: []
    property bool dirty: false

    function copyPads(list: var): var {
        return Array.from(list ?? []).map(pad => Object.assign({}, pad))
    }

    function syncDraft(): void {
        if (!root.dirty)
            root.draft = root.copyPads(root.pads)
    }

    function padAt(index: int): var {
        return root.draft[index] ?? ({ name: "", label: "", glyph: "", keys: "", command: "" })
    }

    function edit(index: int, field: string, value: string): void {
        const next = root.copyPads(root.draft)
        if (!next[index])
            return
        next[index][field] = value
        root.draft = next
        root.dirty = true
        root.commit.restart()
    }

    function flush(): void {
        root.commit.stop()
        if (!root.dirty)
            return
        root.dirty = false
        SettingsService.set("overviewScratchpads", root.copyPads(root.draft))
    }

    readonly property Timer commit: Timer {
        interval: 800
        onTriggered: root.flush()
    }

    function remove(index: int): void {
        const next = root.copyPads(root.draft)
        next.splice(index, 1)
        root.draft = next
        root.dirty = true
        root.flush()
    }

    function add(): void {
        const next = root.copyPads(root.draft)
        let number = next.length + 1
        while (next.some(pad => pad.name === `pad${number}`))
            number++
        next.push({ name: `pad${number}`, label: `Scratchpad ${number}`, glyph: "󰐕",
                    keys: "", command: "" })
        root.draft = next
        root.dirty = true
        root.flush()
    }

    Component.onCompleted: root.syncDraft()
    // Leaving the page or closing the window drops the section: write what
    // was typed but not yet committed.
    Component.onDestruction: root.flush()

    Connections {
        target: SettingsService

        function onOverviewScratchpadsChanged(): void {
            root.syncDraft()
        }
    }

    // The name is what Hyprland calls the workspace (`special:NAME`), so only
    // letters, digits, - and _ are kept, and no two share one.
    function clean(text: string): string {
        return text.replace(/[^A-Za-z0-9_-]/g, "")
    }

    SettingGroup {
        title: Tr.t("Scratchpads")
        note: Tr.t("Special workspaces you toggle with a key. Each has a name, an icon, a key and what to run. Super+Z is the one that is always there.")
        hint: Tr.t("The key opens the scratchpad, or hides it when it is open; when it holds no window, the command starts first. A command is an app, or the path of a script, and runs through the shell, so arguments work. Write the key as Super+Ctrl+M or Super+grave. A key you set here replaces any other bind on it. Leave the command empty for a plain scratchpad you send windows to.")
    }

    // The count is the model, not the list of pads: the delegates stay when a
    // pad changes, so the field keeps the keyboard focus while you type.
    Repeater {
        model: root.draft.length

        SettingGroup {
            id: card

            readonly property var pad: root.padAt(card.index)
            required property int index

            title: card.pad.label || card.pad.name
            note: `special:${card.pad.name}`

            SettingField {
                label: Tr.t("Icon")
                reading: Tr.t("An application's icon name (firefox), the path of an image, or a glyph")
                value: card.pad.glyph ?? ""
                onEdited: value => root.edit(card.index, "glyph", value)

                PadIcon {
                    anchors.right: parent.right
                    anchors.rightMargin: 330
                    anchors.verticalCenter: parent.verticalCenter
                    value: card.pad.glyph ?? ""
                    size: 22
                    color: Theme.text
                }
            }

            SettingField {
                label: Tr.t("Label")
                reading: Tr.t("What the tile and the key sheet call it")
                value: card.pad.label ?? ""
                onEdited: value => root.edit(card.index, "label", value)
            }

            SettingField {
                label: Tr.t("Workspace name")
                reading: Tr.t("Letters, digits, - and _; the workspace is special:name")
                alarm: root.draft.some((pad, at) => at !== card.index && pad.name === card.pad.name)
                value: card.pad.name ?? ""
                onEdited: value => {
                    const cleaned = root.clean(value)
                    if (cleaned !== "")
                        root.edit(card.index, "name", cleaned)
                }
            }

            SettingField {
                id: keysField

                readonly property string clashWith: ShortcutService.spell(card.pad.keys) === ""
                    ? "" : ShortcutService.clash(ShortcutService.spell(card.pad.keys),
                                                  `Workspaces · Scratchpad ${card.pad.label || card.pad.name}`)

                label: Tr.t("Key")
                reading: keysField.clashWith !== ""
                    ? Tr.t("Replaces %1").arg(keysField.clashWith)
                    : Tr.t("For example Super+Ctrl+M; empty for none")
                alarm: false
                value: card.pad.keys ?? ""
                onEdited: value => root.edit(card.index, "keys", value)
            }

            SettingField {
                label: Tr.t("Command")
                reading: Tr.t("An app or the path of a script; empty for none")
                value: card.pad.command ?? ""
                onEdited: value => root.edit(card.index, "command", value)
            }

            SettingRow {
                label: Tr.t("Open it now")

                PillButton {
                    text: Tr.t("Toggle")
                    icon: "󰖲"
                    implicitWidth: 100
                    implicitHeight: 30
                    onClicked: HyprlandService.toggleScratchpad(card.pad.name,
                                                                card.pad.command ?? "")
                }
            }

            SettingRow {
                label: Tr.t("Remove")

                PillButton {
                    text: Tr.t("Remove")
                    icon: "󰆴"
                    implicitWidth: 100
                    implicitHeight: 30
                    onClicked: root.remove(card.index)
                }
            }
        }
    }

    SettingGroup {
        title: Tr.t("Add")

        SettingRow {
            label: Tr.t("A new scratchpad")
            reading: Tr.t("Then give it a name, a key and a command")

            PillButton {
                text: Tr.t("Add")
                icon: "󰐕"
                implicitWidth: 100
                implicitHeight: 30
                onClicked: root.add()
            }
        }
    }
}
