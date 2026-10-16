---
name: Listy
description: A quick list you summon from anywhere, jot into, and dismiss.
colors:
  ink: "#1F2027"
  ink-deep: "#15161B"
  field: "#2F3036"
  row-selected: "#2A2B31"
  paper: "#F5F1E8"
  paper-dim: "#B9B5AC"
  placeholder: "#A29F98"
  glyph: "#8A877F"
  highlighter: "#FFD23F"
  coral: "#FF8C7A"
typography:
  capture:
    fontFamily: "SF Pro Rounded (system-ui rounded)"
    fontSize: "20px"
    fontWeight: 500
  note:
    fontFamily: "SF Pro Text (system-ui)"
    fontSize: "14px"
    fontWeight: 400
    lineHeight: 1.35
  tab:
    fontFamily: "SF Pro Rounded (system-ui rounded)"
    fontSize: "12px"
    fontWeight: 600
  caption:
    fontFamily: "SF Pro Rounded (system-ui rounded)"
    fontSize: "11px"
    fontWeight: 500
rounded:
  panel: "18px"
  field: "11px"
  row: "8px"
  tab: "capsule"
spacing:
  panel-inset: "14px"
  section-gap: "12px"
  row-gap: "2px"
  row-inset: "8px"
motion:
  summon: "180ms ease-out; fade in, scale 0.97 to 1, drop 6px"
  dismiss: "120ms ease-in; fade out"
  row-in: "220ms ease-out; height from 0, fade in"
  check-sweep: "260ms ease-in-out; highlighter band left to right"
  check-hold: "200ms"
  row-out: "200ms ease-in; fade and collapse"
  reduced: "120ms fade for every transition above"
---

# Design

## Overview

Listy is a dark ink card with paper-coloured text and one bright highlighter yellow. The card is
opaque. It floats over any app and any wallpaper, and its legibility can't depend on what's
behind it. Yellow is for the things you act on: the caret, the active list, the check, and the
swipe that crosses a finished note out. Everything else is ink and paper.

The capture field is large (20pt rounded) because typing into it is the main thing the app is
for. The list below it is quieter: 14pt text, controls hidden until you hover.

## Colors

All text colors clear WCAG AA (4.5:1) against `ink`, `ink-deep`, `field` and `row-selected`.
`Tests/ListyTests/ListyPaletteTests.swift` enforces this. Change a color only with those tests
green.

- `ink` to `ink-deep`: the panel surface, a top-to-bottom gradient. Opaque.
- `field`: the capture field and the inline editor, white at 7% over `ink`.
- `row-selected`: the keyboard-selected row, and a hovered row.
- `paper`: note text and typed text.
- `paper-dim`: idle tab labels, the quick-add target label, empty-state text.
- `placeholder`: field placeholder.
- `glyph`: the gripper and idle row controls. Non-text, needs 3:1.
- `highlighter`: the caret, the active tab fill (with `ink-deep` text), the check control on hover,
  the check-off swipe, and the drop line while dragging.
- `coral`: the delete control on hover. Never used for text.

There is one appearance. The card stays dark in light mode, the way Spotlight's panel keeps its
own surface.

## Components

### Panel

A borderless, non-activating panel, `panel` radius, with a soft shadow. Top to bottom: capture
field, tab strip, list. In quick-add mode only the capture field and a caption showing the target
list are present.

### Capture field

44pt tall, `field` fill, `capture` type, highlighter caret. Placeholder: "Add to <list name>".

### Tab strip

Capsule tabs in `tab` type. The active tab is filled `highlighter` with `ink-deep` text, and idle
tabs are `paper-dim` text on no fill. An optional emoji accent sits before the name. A ghost "+"
is pinned at the trailing end. While a note is dragged over an idle tab, that tab gets a
highlighter outline.

### Row

Gripper, note text, then check, edit and delete on hover. `row` radius. Hover and keyboard
selection both use `row-selected`. Text wraps. The controls stay on the first line.

### Empty list

A short `paper-dim` line in the list area. When check-off empties a list, the line appears with a
highlighter underline swipe and the "list emptied" sound.

## Motion

Motion shows where a note came from and where it went. It never delays input: keystrokes typed
during an animation still land.

- Summon: fade in, scale up from 0.97, drop 6pt into place.
- Dismiss: quick fade out.
- New note: the row opens from zero height under the field and fades in.
- Check off: a highlighter band sweeps left to right behind the text, the text turns `ink-deep`
  and gets struck through, holds for a moment, then the row fades and collapses.
- Delete: the row fades and collapses, no swipe.
- Undo: the row comes back with a brief highlighter wash that fades out.
- Panel height changes animate with the row that caused them.

With Reduce Motion on, every one of these becomes a 120ms fade.

## Sound

Two soft system sounds, both off when Settings turns sounds off: one on check-off, a different
one when check-off empties a list.

## Don'ts

- Don't use yellow for decoration. If it's yellow, it's something you can act on, or a reward.
- Don't add a second accent color.
- Don't make the panel translucent.
- Don't let a reward animation block typing or outlast a second.
