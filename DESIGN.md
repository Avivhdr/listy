---
name: Listy
description: A quick list you summon from anywhere, jot into, and dismiss.
colors:
  light:
    surface-top: "#F7F2E4"
    surface-bottom: "#EEE7D5"
    field: "#EAE5D8"
    row-selected: "#ECE7DA"
    text: "#1E1B16"
    text-dim: "#5C5548"
    placeholder: "#6B6457"
    glyph: "#7A7264"
    danger: "#B8402E"
    highlighter: "#FFD23F"
    on-highlighter: "#1E1B16"
  dark:
    surface-top: "#1F2027"
    surface-bottom: "#15161B"
    field: "#2F3036"
    row-selected: "#2A2B31"
    text: "#F5F1E8"
    text-dim: "#B9B5AC"
    placeholder: "#A29F98"
    glyph: "#8A877F"
    danger: "#FF8C7A"
    highlighter: "#FFD23F"
    on-highlighter: "#15161B"
typography:
  capture:
    fontFamily: "New York (system serif)"
    fontSize: "26px"
    fontWeight: 400
  note:
    fontFamily: "SF Pro Text (system-ui)"
    fontSize: "14px"
    fontWeight: 400
    lineHeight: 1.35
  tab:
    fontFamily: "SF Pro Text (system-ui)"
    fontSize: "12px"
    fontWeight: 600
  caption:
    fontFamily: "SF Pro Text (system-ui)"
    fontSize: "11px"
    fontWeight: 500
rounded:
  panel: "16px"
  row: "7px"
  tab: "capsule"
spacing:
  panel-inset: "18px"
  field-to-tabs: "14px"
  tabs-to-list: "10px"
  row-gap: "1px"
  row-inset: "8px"
motion:
  easing: "ease-out-quart, cubic-bezier(0.25, 1, 0.5, 1)"
  summon: "200ms; fade in, scale 0.97 to 1, drop 8px"
  dismiss: "140ms; fade out, rise 4px"
  row-in: "240ms; slide down 10px from under the field, fade in"
  check-sweep: "280ms; highlighter band left to right, slightly uneven each time"
  check-hold: "220ms"
  row-out: "180ms; fade, slide left 12px"
  undo-wash: "600ms; highlighter wash fades out"
  reduced: "120ms fade for every transition above"
---

# Design

## Overview

Listy looks like an index card. In light mode it's warm off-white paper with ink text, and in dark
mode the same card is near-black ink with paper-coloured text. The user picks Light, Dark, or Match
System in Settings, and Match System is the default.

Either way the card is opaque. It floats over any app and wallpaper, and its legibility can't
depend on what's behind it.

The one colour is a highlighter yellow, and it is only ever a fill behind text, the way a real
highlighter works. It marks the active list's tab, sweeps across a note when you check it off,
shows where a dragged note will land, and washes over a note that comes back with ⌘Z. Nothing is
ever written in yellow.

The capture field is large and set in New York, the macOS serif. Typing into it is the main thing
the app is for, so it is the biggest thing on the card. Below a hairline rule, the tabs and the list
are small and quiet, in SF Pro, with each row's controls hidden until you hover.

## Colors

All text colors clear WCAG AA (4.5:1) against every surface in their scheme: both gradient ends,
the field, and the selected row. `Tests/ListyTests/ListyPaletteTests.swift` checks both schemes.
Change a color only with those tests green, and update this frontmatter to match.

- `surface-top` to `surface-bottom`: the card, a top-to-bottom gradient. Opaque.
- `field`: the inline editor's fill. The capture field has no fill. It sits on the card above
  a hairline rule.
- `row-selected`: a hovered or keyboard-selected row.
- `text`: note text, typed text, the active tab's label.
- `text-dim`: idle tab labels, captions, empty-state text.
- `placeholder`: capture field placeholder.
- `glyph`: the gripper and idle row controls. Non-text, needs 3:1.
- `danger`: the delete control on hover. Never text.
- `highlighter`: fill only, as above. Text on it uses `on-highlighter`.

## Components

### Panel

A borderless, non-activating panel with `panel` radius, a hairline rim, and a soft shadow. Top to
bottom: the capture field, a hairline rule, the tab strip, the list. In quick-add mode, only the
capture field and a caption naming the target list are shown.

### Capture field

No box. New York 26pt on the card, with the placeholder "Add to <list name>". A hairline rule runs
under it across the card.

### Tab strip

Capsule tabs in `tab` type. The active tab gets a highlighter fill with `on-highlighter` text, and
idle tabs are `text-dim` with no fill. An optional emoji accent sits before the name. A small "+" is
pinned at the trailing end. While a note is dragged over an idle tab, that tab gets a highlighter
outline.

### Row

Gripper, note text, then check, edit, and delete on hover. `row` radius. Hover and keyboard
selection both use `row-selected`. Text wraps, and the controls stay on the first line.

### Empty list

A short `text-dim` line in the list area that teaches the next step: "Nothing here yet. Type above
and press Return." When a check-off empties the list, it reads "All clear." instead, with a
highlighter swipe under it and the list-emptied sound.

### Menu bar icon

The SF Symbol `checklist`, as a template image. While an update waits, it has a dot in its top
right corner. That dot is the whole notice.

### App icon

An index card with a cut tab and one highlighted line, on warm paper. `make icon` draws it, and
`web/favicon.svg` is the same drawing.

## Motion

The hero moment is the check-off: a highlighter band sweeps across the note, the text gets struck
through, and the row slides out. The band's edges are slightly uneven and differ a little every
time, like a real pen stroke, so it doesn't feel canned on the hundredth check.

Everything else is quieter and exists to show where things came from and went:

- Summon: fade in, scale up from 0.97, drop 8pt into place.
- Dismiss: fade out and rise 4pt, faster than the summon.
- New note: the row slides down from under the field and fades in.
- Delete: the row fades and slides left. No swipe.
- Undo: the row comes back with a highlighter wash that fades out.
- Panel height changes animate with the row that caused them.

Motion never delays input. Keystrokes during an animation still land, and the panel is ready to
type into from its first frame. Easing is ease-out-quart throughout, with no bounce or overshoot.
With Reduce Motion on, every transition becomes a 120ms fade.

## Sound

Two quiet system sounds: one on check-off, a different one when check-off empties a list. Both are
off when Settings turns sounds off.

## Don'ts

- Don't write text in yellow. Yellow is a fill.
- Don't add a second accent color.
- Don't make the card translucent.
- Don't let a reward animation block typing or outlast a second.
