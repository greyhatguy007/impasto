# Local changes on this copy of impasto

This checkout keeps upstream clean and our own changes separate.

## Branches

- `main` — unmodified upstream. Never commit here.
- `local` — `main` plus our local commits. Install from this branch.

## Update to the latest impasto

```
./update
```

`update` fetches `origin/main`, fast-forwards `main`, merges `main` into
`local` (no rebase, so history stays), and runs `./setup sync`.

If the merge stops on a conflict, fix the listed files, then run:

```
git add <files>
git commit
./setup sync
```

## Rules for local commits

1. One widget change = one commit (or a short series of commits). The commit
   message starts with `local:`.
2. Prefer new files. New files never conflict at merge time.
   - `services/CodingService.qml`
   - `scripts/coding.py`
   - `components/SourcePicker.qml`
   - `desktop/faces/CodingFace.qml`
   - `desktop/faces/analogue/CodingFace.qml`
   - `desktop/faces/sticker/CodingFace.qml`
   - `bar/modules/CodingModule.qml`
3. Keep edits to upstream files small and on their own lines. Put the new
   files and the wiring in the same widget commit, so a conflict is easy to
   find.
4. Keep upstream ids (`github`) and settings keys where possible. Desktop
   layouts, bar layouts and saved profiles keep working across updates.
5. Add new settings keys in `SettingsService.qml` as new lines, not by
   changing existing ones.

## Local changes

### Heatmap: GitHub, LeetCode and Codeforces

- `scripts/coding.py` — fetches LeetCode and Codeforces into the same
  week grid GitHub uses.
- `services/CodingService.qml` — adds the platforms up, switches view with
  `codingPlatform`, and reads GitHub through the upstream `GithubService`.
- `components/SourcePicker.qml` — small platform picker on desktop faces.
- `desktop/faces/CodingFace.qml`, `analogue/CodingFace.qml`,
  `sticker/CodingFace.qml` — faces for every theme.
- `bar/modules/CodingModule.qml` — island detail with the platform toggle.
- `theme/Theme.qml` — LeetCode, Codeforces and combined colour ramps.
- `services/SettingsService.qml` — `leetcodeUser`, `codeforcesUser`,
  `codingPlatform` keys.
- `settings/ModulesSection.qml` — LeetCode and Codeforces fields.
- Wiring: `qmldir`, `bar/modules/Module.qml`, `services/ModuleService.qml`,
  `desktop/faces/Wides.qml`, `Squares.qml`, `Bands.qml`,
  `desktop/faces/analogue/Analogue.qml`, `desktop/faces/sticker/Sticker.qml`.

The widget keeps the upstream id `github`, so existing layouts work. It is
also on the bar now, and the old local id `coding` is aliased to `github`
so old bar layouts keep working.

### YTM music player

- `services/YtmService.qml` — drives the terminal `ytm` player through its
  watch socket: transport, seek, search and quality. The probe also looks in
  `~/.local/bin` when `ytm` is not on the session PATH.
- `bar/modules/YtmModule.qml` — ring chip with play/pause, and the island
  detail: seek, transport, star toggle, quality picker, song/playlist search
  and results.
- `services/YtmService.qml` — keeps favourite tracks in
  `stateDirectory/ytm-favourites.json`. Only the music widget shows the star.
- `services/SettingsService.qml` — `ytmQuality` and `ytmMode` keys.
- Wiring: `qmldir`, `bar/modules/Module.qml`, `services/ModuleService.qml`
  (catalogue row `ytm`, glyph, figure, ring, runner, availability).

The module is hidden when `ytm` (1.2 or newer) is not installed.

The player is wired into the rest of the shell as a normal media player:

- `services/MediaService.qml` — gives `YtmService` the same player shape as
  an MPRIS player. The island, the bar media module, the desktop media and
  lyrics widgets, the lock media and the lyrics service all read
  `MediaService`, so they show and control `ytm` too.
- `services/YtmService.qml` — runs `ytm watch` while `ytm` is installed, so
  the media state is always known, and splits `Artist - Track` video titles
  so the lyrics lookup and the track displays get artist and title.
- `services/LyricsService.qml` — takes its first position from the media
  service, so a paused `ytm` track opens on the right line.
- `home/.config/hypr/modules/keybinds.lua` — media keys call
  `impasto media ...` first (the shell's media service, so `ytm` answers),
  then `playerctl` as fallback.

### Scratchpad settings wait for a pause

- `settings/ScratchpadsSection.qml` — edits to a scratchpad go into a
  draft and are saved 800 ms after the last key press. Leaving the page or
  closing the window saves what was typed. Add and Remove save at once.
  This stops every letter from renaming the workspace or rebinding the key.
  The repeater counts pads instead of listing them, so the delegate stays
  alive and the field keeps the keyboard focus while you type.
  `ShortcutService` still waits 900 ms more before it tells Hyprland.

### Glance clock in the bar's normal font

- `bar/island/IslandSummary.qml` — the time, weekday and date on the hover
  glance use the shell's normal weight and letter case (DemiBold time and
  weekday, muted date) instead of the heavy black capitals.

### qutebrowser black page

- `home/.config/hypr/modules/env.lua` — sets `QTWEBENGINE_FORCE_USE_GBM=1`.
  On this hybrid GPU machine, QtWebEngine falls back to Vulkan and draws
  a black page. With GBM forced on, pages render.
