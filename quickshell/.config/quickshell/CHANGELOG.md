# Quickshell changelog

## 2026-12-14 (overview: grid layout)
- `OverviewView.qml`: back to a grid, following the user's mock-up, with the same styling and motion:
  - header: weekday (bold) + date | time | "Workspace N" with N in the pop color (the number rolls);
    the ribbon is gone;
  - 3 columns, as many rows as needed; the selected card is slightly bigger with a pop border and glow
    (eased); cards grow in one after another;
  - empty workspaces show their number big in the middle; workspaces with windows get a small number
    pill on the corner;
  - workspaces 1-6 are always shown (`minWorkspaces`), more appear when used;
  - keys: left/right/h/l step, up/down/k/j move a row, Home/End, Enter, 1-9, P, Esc.
  - slider code (spring, strip layout, edge fade, ribbon) removed.
- The bar's `Workspaces.qml` was not touched: it still shows 1-4 + used ones. Set the same minimum there
  if you want the strip to match.

## 2026-12-14 (overview bottom row)
- `OverviewView.qml`: key hints smaller (14 instead of 17 at 1080p, tighter pill and separators), and the
  monitor name + line now size themselves to the space between the switch and the hints, so they can't overlap.

## 2026-12-14 (overview load fix 2)
- The rolling number is now its own file, `RollNumber.qml` (used by the ribbon in `OverviewView.qml`),
  instead of an inline component, which the shell refused ("Roll is not a type").

## 2026-12-14 (overview load fix)
- `OverviewView.qml`: "Roll is not a type". The inline `component Roll` was declared inside a child item;
  inline components have to be declared at the top level of the file's root object. Moved it there.

## 2026-12-14 (overview redesign)
- `OverviewView.qml` rewritten to the new design:
  - top left: weekday (bold) + time (light italic), date with a clock icon (pt-BR via the system locale);
  - top right: a ribbon in the pop color with the selected workspace number; the number rolls and the
    ribbon is tugged down with a small elastic bounce on every change;
  - middle: the workspaces as a one-row slider of cards. The slider position is a spring, the selected
    card is bigger with a pop border and a pop glow, the number sits above each card, cards fade out
    toward the screen edges;
  - bottom: "Live Preview" switch (off = app icons only, on = live thumbnails, key P), the monitor
    name over a fading line, and the key hints;
  - background: `Theme.bg` at 0.74 opacity (`bgOpacity`); blur comes from a Hyprland layer rule (below).
  - selection logic, drag and drop of windows, middle-click close, 1-9 jump, Esc/Tab close, the mouse
    vs keyboard fix: kept. Arrows/hjkl all step through the row; the wheel steps too.
- `Overview.qml`: owns the live-preview switch (default off, kept while the shell runs).
- `SoftCard.qml`: `shadowTint` and `shadowStrength` (used for the pop glow).
- Background blur: a compositor layer rule on the namespace `qs-overview`:
  - Hyprland before 0.53: `layerrule = blur, qs-overview` and `layerrule = ignorealpha 0.1, qs-overview`
  - Hyprland 0.53+: `layerrule = blur on, match:namespace qs-overview` and
    `layerrule = ignore_alpha 0.1, match:namespace qs-overview`
  - Your config is Lua: translate the same two rules (blur on, ignore alpha ~0.1) into whatever layer-rule
    call your Lua config already uses. Reload Hyprland, open the overview.

## 2026-12-13 (overview: fewer borders)
- `OverviewView.qml`: one ring instead of three. Removed the pop ring on the active workspace (the
  inverted number pill already marks it), the brighter card border on selection, and the white border
  on the focused window's preview. What is left: a quiet hairline on every card and preview, and a single
  outer white ring for the selected card / drop target.

## 2026-12-13 (overview: keyboard vs mouse)
- `OverviewView.qml`: the keyboard selection no longer snaps back to the card under a resting mouse.
  Cause: the selected card scales/rings, and Qt then sends position events for the unmoved pointer.
  Now the mouse only selects when the pointer really travelled (> 2 px); the first sample after
  opening is ignored.

## 2026-12-13 (overview keyboard)
- `OverviewView.qml`: keyboard selection. A white ring marks the selected card; it starts on the
  workspace you are on. Arrows or h/j/k/l move (clamped, no wrap), Home/End jump to first/last,
  Enter or Space goes there; 1-9 still jump directly, Esc/Tab still close. The mouse moves the same
  selection (real movement only), so keyboard and mouse never disagree. A small hint pill at the
  bottom lists the keys.

## 2026-12-13 (overview titles back at the bottom)
- `OverviewView.qml`: window titles are back along the bottom of each preview. The padded previews and
  the number pill on the first preview's corner stay.

## 2026-12-13 (overview header)
- `OverviewView.qml`: no more empty header row. The previews fill the card (12px padding), the
  workspace number is a pill on the first preview's top-left corner, and each window's title moved from
  the bottom to the top of its preview (the first one leaves room for the number, all keep clear of the
  close button).

## 2026-12-13 (overview fix)
- `OverviewView.qml`: only the dim background showed, with "Cannot read property ... of undefined" in
  the log. Cause: the cards are `SoftCard`s, and `SoftCard` has its own default property called
  `content`, which shadowed the overview's root item (also called `content`) inside every card. The
  root item is now `ovr`. Also: the entrance delay can no longer go negative.
- Lesson: never name an id `content` in a file that uses `SoftCard` / `SlidePopup` children.

## 2026-12-13 (workspace overview)
- `OverviewView.qml`: cards are `SoftCard`s (shadow, gradient, hairline) that fade and grow in one
  after another; pop ring on the active workspace; the workspace label is the inverted pill when
  active; drop target swells slightly; rounded thumbnails on a recessed background with hover/press
  feedback; title as a small pill; round close button that pops in (warn on hover); the dragged
  window is a floating `SoftCard`.
- The cards are fed through a `ScriptModel` of workspace keys, so they are no longer rebuilt (and the
  entrance animation replayed) every time Hyprland reports a change.
- Closing is still instant on purpose (it releases every live capture at once). `Overview.qml` unchanged.
- Needs `SoftCard.qml` (and the updated `Theme.qml`) in the same folder; the overview runs in the main
  shell instance, so nothing extra to copy.

## 2026-12-13 (quick settings tiles)
- `QuickSettings.qml`: an active tile is now the inverted pill, like the tray: filled with `Theme.fg`
  (dark in the light theme, light in the dark theme) with `Theme.bg` for the icon, title and status,
  instead of the pop-colored glow. The fill, border and text colors cross-fade with `amt`.

## 2026-12-13 (clipboard menu, dock instance)
- `ClipboardMenu.qml`: soft card (`SoftCard`) with shadow, fade + grow motion like the other panels,
  rounded recessed search pill, one highlight that glides between rows, rounded thumbnails, round
  remove button, soft "Clear all" pill, fading dividers.
- It lives in the dock's separate Quickshell instance: `SoftCard.qml` and `Divider.qml` must also exist
  in the dock folder (symlink them next to `ClipboardMenu.qml`), as must the updated `Theme.qml`
  (it needs `trough`, `edge`, `glint`, `surfaceHi`, `shadow*`, `animSnap`, `animSlow`).

## 2026-12-12 (power menu + notifications get the same style)
- `SlidePopup.qml`: `anchorItem` / `barWindow` are now optional (without them the panel is pinned to
  the far edge next to the bar: top-right on a horizontal bar, bottom-left on a vertical one), and
  it has a `keyPressed(event)` signal for content that wants keys (Esc still closes).
- `SoftCard.qml`: new `edgeColor` (e.g. warn for a critical notification).
- `Divider.qml` (new): the fading hairline, shared.
- `PowerMenu.qml`: the panel is now a `SlidePopup` (no own overlay); soft rows, press feedback, fading
  divider; keyboard shortcuts kept (J/K, arrows, Enter, letters, Esc).
- `Notifications.qml`
  - Popups are `SoftCard`s that fade in and grow (no more sliding), with shadow room around them
    (`shadowPad`); action buttons are soft pills.
  - History panel is a `SlidePopup` (no own window / focus grab), rows restyled.
  - Fixed: the time-left bar referenced a Timer that had no id (`dismissTimer`).
  - Removed the Pomodoro leftovers (`dndExempt` is now empty, comments).
- `HeaderButton.qml`: soft pill with hover/press feedback, active = glow of pop.
- `NotificationBell.qml`: grayscale glyph (white on hover/open), press feedback, badge pops in.
- `NotifIcon.qml`: the default bell is a round soft tile. `NotifState.qml`: comments only.

## 2026-12-12 (live detection fix)
- `MediaWidget.qml`: a YouTube live in Zen reports no `mpris:length` at all (checked with
  `playerctl metadata`), so the old check (length zero/huge) never matched. Now a player with no
  usable length counts as live after 2 s (so a video that is still loading doesn't flash LIVE).
  This is also why the seek line was sometimes missing: the player had no length yet.

## 2026-12-12 (live dot)
- `MediaWidget.qml`: the pulsing red dot is back, beside `LIVE` in the bar pill (both orientations).
  The popup is unchanged (no dot, no LIVE).

## 2026-12-12 (media widget, cava version)
- Based on the user's `MediaWidget_1.qml` (cava visualizer, time hidden on the vertical bar, title off).
- Vertical bar: the pill now shows `LIVE` for live streams (the elapsed time stays hidden).
- Panel: for live streams the dot, the `LIVE` text, the seek line and the times are all gone.
- Removed a stray `lvl` property at the top of the file (it referenced `index`, which doesn't exist there).
- cava bars drop to zero when playback pauses (cava stops, so they used to freeze at their last height).

## 2026-12-12 (media widget)
- `MediaWidget.qml`: elapsed / total time now sit under the seek line (left / right).
- Times past one hour read `1h 05m` instead of `65:03`.
- Live streams (length zero, infinite or over 24 h) show a pulsing dot + `LIVE` under the panel
  (no seek line) and `LIVE` in the bar pill instead of times.

## 2026-12-12 (bar volume)
- `Volume.qml` (bar): the new pill options were never turned on here (only `VolumeRow` used them).
  Horizontal bar: while open, the bar icon hands over to the icon on the pill's cap (left click =
  mute, right click = pavucontrol) and the % is inside the fill, fading in while the volume
  changes. Pill is 120x26. Vertical bar: unchanged (icon on top, vertical pill, % below).
- `PillSlider.qml`: new `iconRightClicked` signal; icon a bit larger (0.55 of the cap).

## 2026-12-12 (volume pills)
- `PillSlider.qml`: new `iconColor` (default `Theme.bg`) used by the icon and by a new optional
  `valueText` shown inside the fill. The text is invisible at rest, fades in to `hintOpacity`
  (0.7) when the value changes or while dragging, then fades out after ~0.9 s. It is hidden when
  the fill is too short to hold it.
- `VolumeRow.qml`: the % now lives inside the pill (no more number on the right), so the pill is
  wider.

## 2026-12-12 (workspaces tweak)
- `Workspaces.qml`: the glow (lit part + bloom) is now clipped to the strip itself
  (`ClippingRectangle`), so it can't spill outside it; strip thickness 6 -> 5 and bloom radius
  17 -> 14.
- Ticks only for workspaces that have windows (and alerts). Empty workspaces show a faint dot
  only while hovered (delete the `ma.containsMouse ? 0.5` part to remove that too).

## 2026-12-11 (workspaces): single light strip
- `Workspaces.qml` rewritten (the dots joined by necks are gone; old file kept as backup is up to you).
  - A thin strip that fades into the bar at both ends, laid out horizontally and rotated 90 degrees
    on the vertical bar.
  - A pop-colored glow (lit part + soft bloom) rides to the focused workspace on a spring
    (`SpringAnimation`, overshoots and settles) and stretches while it travels.
  - On every workspace change a round badge with the number grows out of the strip, the number
    scrubs through the workspaces it passes, then the badge shrinks away (`badgeHoldMs`, 1100).
  - Small ticks mark workspaces (brighter = has windows); hover swells one, press squeezes it.
  - Kept: alerts (pulsing ring), wheel to switch, click to focus, 1-4 always shown.
  - Tuning knobs at the top: `slot`, `pad`, `thick`, `badgeSize`, `badgeHoldMs`; spring feel is
    `spring` / `damping` in `Behavior on pos`.

## 2026-12-11 (cleanup): Pomodoro removed
- `shell.qml`: removed `dnd: PomodoroBridge.focusing` from `Notifications` (and its comment).
  Do Not Disturb now only comes from the quick-settings tile.
- `SlidePopup.qml`: comments no longer mention Pomodoro.
- Files to delete yourself (I never had them): the Pomodoro widget and popup, `PomodoroBridge`
  and any Pomodoro state/singleton file. Also remove any `Pomodoro {}` left in `Bar.qml`
  (the version I have has none).

## 2026-12-11 (latest): one popup panel for clock, media and quick settings

- `SlidePopup.qml` rewritten: it is now a full-screen transparent overlay with a `SoftCard`
  inside (what quick settings always did), not a `PopupWindow`. This removes the bug where the
  first draw was a few pixels too low. Same API as before (`anchorItem`, `barWindow`, `open`,
  `contentWidth`, `contentHeight`, `panelHeight`, `padding`, content as children).
  - Position: just off the bar (same gap quick settings had), centered on its widget, at least
    12px from the screen edges. Computed once when it opens.
  - Animation: fade + grow out of the widget (scale 0.94 to 1, small overshoot).
  - Click outside or Esc closes it.
- `QuickSettings.qml`: now uses `SlidePopup` instead of its own overlay (`open` is an alias of the
  popup's). Same look as before.
- `Clock.qml`, `MediaWidget.qml`: the `HyprlandFocusGrab` blocks were removed (the overlay closes
  the popup itself).
- `SoftCard.qml`: new `clipContent` option.
- Other popups that use `SlidePopup` get the new look automatically. Their
  `HyprlandFocusGrab` can stay or be removed.

## 2026-12-11 (later): media widget redesign + one animation for every popup

- `MediaWidget.qml` (the now-playing popup; this is what was called "volume OSD" in the chat)
  - Bar: small pill with a round cover, animated bars and the elapsed time. `showTitle: true`
    at the top of the file adds "artist - title" back next to it. Vertical bar: cover over bars.
  - Panel: round cover, title/artist, thin seek line (own soft `Seek`, no longer `PanelSlider`),
    round prev / play / next, soft player chips.
  - The bars are decorative (MPRIS has no audio data): they move while playing, settle on pause.
    Real reactive bars would need `cava` running.
- `SlidePopup.qml`: popups no longer slide out of the bar. They now fade in and grow from the
  edge touching the bar (scale 0.94 to 1, small overshoot), the same motion as the quick-settings
  panel. Defaults: `openDuration` 320, `closeDuration` 180. Affects every popup that uses it
  (calendar, media...).
- `VolumeOsd.qml`: no longer slides up; fades and grows from its bottom edge, same motion.
- `MediaWidget.qml` (update): the bar pill text ("artist - title") is cut to `maxChars` (22)
  characters with "…" in both orientations; `showTitle` is now on by default. On the vertical
  bar the time and title are rotated (`verticalTextAngle`, 90 = top to bottom, -90 = bottom to top).
- `MediaWidget.qml` (update 2): on the vertical bar the whole pill (cover, bars, time, title) is
  now the horizontal pill rotated by `verticalTextAngle` (cover turned back upright), instead of
  only rotating the text.
- Not touched yet: the notification popups and any other popup that has its own animation.

## 2026-12-11: prettify pass 1 (quick settings, volume)

Goal: softer, more modern look (soft shadows, hairline borders, grayscale icons/text,
monochrome gradients, snappier animations) without changing the Theme colors.

### New files
- `SoftCard.qml`: raised surface (gradient fill, blurred drop shadow, hairline border, top
  highlight). Needs `QtQuick.Effects` (Qt 6.5+). The window it sits in needs transparent
  room around it for the shadow. Use it instead of a plain `Rectangle` for panels.
- `PillSlider.qml`: Android-style volume pill (recessed track, gradient fill, round cap
  holding the icon; click the icon = mute). Supports `vertical`. Fill colors are
  `fillTip` / `fillBase` (default: `Theme.pop`; use `Theme.fg` / `Theme.muted` for grayscale).
- `AudioOut.qml` (singleton): picks which sink the volume sliders control (see "Volume fix").
  Has a `pinnedName` option to force a specific output.

### Changed files
- `Theme.qml`: only added tokens, no existing color changed.
  - Colors derived from the palette: `surfaceHi`, `trough`, `edge`, `glint`
  - `shadowColor`, `shadowOpacity`
  - Timings: `animSnap` (110), `animSlow` (320)
- `QuickSettings.qml`
  - Panel is a `SoftCard`; fades and scales out of the bar button corner
  - Tiles: hover and press feedback, grayscale icons/text, soft glow of `pop` when active
  - Output device list expands with an animation
  - Dividers fade out at both ends
  - Mixer: **one slider per app** (streams grouped by `application.name`; the slider sets
    every stream of that app, mute toggles all)
  - Main volume slider drives `AudioOut.target`
- `VolumeRow.qml`: uses `PillSlider`, 34px for output, mic and apps (one `pillHeight` default); the icon is on the cap
- `ActionButton.qml`: gradient fill, hover/press feel
- `Volume.qml` (bar widget): uses `PillSlider` (vertical on the vertical bar); drives `AudioOut.target`
- `VolumeOsd.qml`: floating pill with shadow, gradient bar; follows `AudioOut.target`

### 2026-12-11 (later): all volume pills are the same height (34px), set in `VolumeRow.qml`.

### Kept as it was
- `PanelSlider.qml`: the original thin slider, restored byte for byte. It is used by the
  now-playing seek slider, which must NOT look like the volume pills. Volume uses `PillSlider`.

### Volume fix (why the sliders did nothing)
Default sink is the virtual `easyeffects_sink`. Changing its volume does not change what you
hear; loudness is set on the real device behind it (analog sink, was at 0.25, raised with
`wpctl set-volume 90 1.0`). `AudioOut.qml` now points the sliders at the real output when the
default sink is an EasyEffects one. Default pick: first non-HDMI sink.

### Known notes / to check
- Hyprland volume keybinds that use `wpctl ... @DEFAULT_AUDIO_SINK@` still change the
  EasyEffects sink, not the real one.
- If the `SoftCard` is invisible or errors: check Qt version / `QtQuick.Effects`.
- New files must be in the same folder as the files that use them (and symlinked too if your
  config is symlinked from a dotfiles repo).
- None of this was run by the author before delivery; it was tested only by you.

### Next ideas
- Dock: soft shadow, gradient surface, search bar and results list
- Bar and popups (calendar, notifications, power menu): hairline/gradient only,
  since the bar window has no room for shadows
- Seek slider: keep it thin, soften with a fading fill and a small handle shadow
