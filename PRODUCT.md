# Product

## Register

product

## What it is

Listy is a macOS menu bar app that holds a few named lists of short notes. You summon it with a
global shortcut from any app, jot something down or look over what's there, and dismiss it. Focus
returns to the app you were in, and the note is saved.

It is the list drawer from Focus Pill, pulled out on its own. It has no pill, timer or reminder.

## Users

One person on a Mac who keeps running lists through the working day: things to do, things to
check, ideas to come back to. They open the list many times a day, for a few seconds each time,
in the middle of other work. Speed of the loop matters more than anything on screen.

## The loop

Summon, capture or review, dismiss. Every decision below serves that loop.

1. Press the shortcut (Hyper+L, ⌃⌥⇧⌘L by default) from any app.
2. The panel appears with the cursor in the capture field. Type, press Enter, and the note lands
   at the top of the list. The panel stays open for the next one.
3. Press Esc, click anywhere outside, or press the shortcut again. The panel closes and the app
   you were using is still frontmost and still has keyboard focus.

## Decisions

### Placement

- Until you move it, the panel opens centred horizontally on the screen the mouse is on. Its top
  edge sits at a fixed height in the upper third, like Spotlight, so the capture field is in the same place every time.
  The list grows downward from there.
- Width follows the longest note in the active list, or the text being typed if that is wider,
  between 420 and 840pt, and grows evenly around the centre line. While typing it widens in 48pt
  steps rather than per letter. A note longer than that wraps, and typing past 840pt scrolls the
  field to keep the cursor in view.
- The list grows to about half the screen height before it scrolls.
- Drag the card by its background (the padding, or the space around the tabs) to move it. Listy
  remembers where you dropped it, across relaunches, and opens there from then on, on that screen.
  Width still grows evenly around the centre line and the list still grows downward from the top
  edge. The panel always ends up fully on screen, and if its screen is unplugged it goes back to
  the default spot on the mouse's screen.

### Behaviour once open

- Summon only. The panel is a non-activating panel that takes key focus. Listy never activates
  itself to show the list, so the app you were in stays frontmost.
- Esc, a click outside the panel, and the shortcut each close it at once.
- There is no pin mode in v1.
- Text typed into the capture field but not yet added is a draft. Closing the panel by any route
  keeps it. It is still in the field the next time the panel opens, including after a relaunch.
  It becomes a note only when you press Enter.
- The panel opens over full-screen apps and on whatever Space is current.

### Rows

- Each row has a drag gripper, the note text (selectable, so ⌘C copies), and on hover a check,
  an edit and a delete control.
- Check off marks a note done: its text is struck through with a short animation and it leaves
  the list. Focus Pill's rule still holds: a note is on the list or it is gone. Checking off just
  feels different from deleting.
- ⌘Z restores the last note that left by check-off or delete, several steps back, to the list
  and position it came from. The history lasts until you quit.
- Inline edit: Return saves, Esc cancels, clicking away saves. Clearing the text and saving
  cancels the edit rather than deleting the note.
- Drag a row by its gripper to reorder. Drop it on another list's tab to move it there, at the top.

### Opening and keyboard

- The panel opens on the last active list, with the cursor in the capture field after any draft.
- New notes go on top, directly under the field.
- ⌃Tab and ⌃⇧Tab cycle through lists.
- ↓ from the field moves into the rows. There, ↑ and ↓ move the selection, Space checks off,
  Return edits, ⌫ deletes, and ⌥↑ and ⌥↓ move the note. ↑ from the first row returns to the field.

### Quick add

- A second shortcut (Hyper+J, ⌃⌥⇧⌘J by default) opens only the capture field, in the same place,
  labelled with the list the note will go to. Enter saves it to the active list and closes.
  ⌃Tab changes the target list. Esc closes and keeps the draft.

### Add from the shell

- `listy://add?text=<urlencoded>` adds a note the same way Enter does: on top of the active
  list, saved at once. The panel does not open, and Listy does not take focus.
- Add `&list=<name>` to put the note on the list with that name. The name matches the tab,
  ignoring spaces at the ends. If no list has that name, nothing is added.
- From a shell, while Listy is running: `open -g "listy://add?text=buy%20milk"` and
  `open -g "listy://add?text=buy%20milk&list=Inbox"`. Use `%20` for a space, not `+`.

### Lists

- Lists have a name and an optional single-emoji accent. Add, rename, delete, reorder and accent
  them from the tab strip.
- Right-click a tab and choose Copy Items to put all its notes on the clipboard as plain text,
  one "- " bullet per line in list order, ready to paste into a chat or a doc. The item is greyed
  out for an empty list.
- Deleting a list moves its notes to the neighbouring list. Deleting the only list clears it:
  its notes go and an empty Inbox takes its place.
- At most 20 lists. There is no cap on notes per list.
- A fresh install starts with one empty list. Nothing is imported from Focus Pill.

### App shell

- Menu bar only (`LSUIElement`). No Dock icon.
- Left-click on the menu bar icon toggles the panel. Right-click or ⌃-click shows a menu with
  Open List, Quick Add, Settings, Check for Updates, and Quit.
- Launch at login is on by default and can be turned off in Settings.
- Settings has both shortcuts (each with a recorder), launch at login, sounds on or off, and
  appearance (Light, Dark, or Match System, which is the default). If a shortcut can't be
  registered because another app holds it, Settings says so.

### Focus Pill

- Focus Pill is not changed. Listy defaults to Hyper+L, and the user rebinds Focus Pill's
  "Open List" shortcut in Focus Pill's own Settings.
- The two apps share no data.

### Scope

- v1: macOS only, local storage only, plus quick add and add-from-the-shell.
- Later candidates: search across lists, iCloud sync, Windows.

### Updates

- Listy checks for a new version once a day. A check that finds one opens no window: the menu bar
  icon gets a dot, and the menu item reads "Update to Listy <version>…". Sparkle's window opens only
  from that item.
- Nothing installs until the user says so.

### Distribution

- The repository is public. Listy is free, under the MIT license.
- Each version is a GitHub release with a Developer ID signed and notarized disk image, and a zip
  for updates. There is also a Homebrew cask, `avivhdr/tap/listy`.
- Updates come through Sparkle. The feed is `https://uselisty.vercel.app/appcast.xml`, served from
  `web/`. That address and Listy's own signing key are permanent.
- The website offers the download only when the feed has a release.

## Brand personality

Quick, crisp, a little playful. Listy should feel like grabbing a good pen: there the instant you
reach for it, and gone when you put it down.

It has its own identity, separate from Focus Pill's ember stone: an index card, paper in light
mode and ink in dark mode, with a highlighter yellow as its only colour. Delight is allowed and wanted,
in proportion: considered motion on every state change, and small rewards for finishing things
(a highlighter swipe and a soft sound on check-off, a distinct beat when a list is emptied). No
streaks, counters, points or confetti. A reward lasts under a second and never blocks the next
keystroke.

## Design principles

1. **The loop is the product.** Every frame between the shortcut and the first keystroke is cost.
   The panel is ready to type into the moment it appears, and closing never asks a question.
2. **Never lose a thought.** Drafts survive closing. Deleted notes come back with ⌘Z. A deleted
   list hands its notes to a neighbour, unless it is the only list.
3. **Legible over anything.** The panel carries its own opaque surface, and every text color in
   both the light and dark schemes clears WCAG AA against it. Tests enforce this.
4. **Motion explains, rewards punctuate.** Animation shows where things came from and went. The
   small rewards mark finishing something. Under Reduce Motion everything becomes a plain fade.
5. **Keyboard first, mouse welcome.** Everything in the loop works without the mouse, and
   everything works with it.

## Anti-references

- **Task manager.** No due dates, projects, priorities, or badges. It is a list.
- **Gamified productivity.** No streaks, scores, or celebrations that outstay a second.
- **Generic glassy SaaS.** No blurred card with a purple gradient. The surface is opaque.
- **Window to manage.** No resizing, docking, or pinning in v1. It comes and goes.

## Accessibility

- WCAG 2.1 AA for all text (4.5:1 body, 3:1 large or bold), enforced by palette tests.
- Every action has a keyboard path and a VoiceOver label. Rows offer VoiceOver actions for edit,
  check off, move up and move down.
- Reduce Motion replaces slides, scales and sweeps with short fades.
- Sounds can be turned off in Settings.
