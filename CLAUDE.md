# Listy

A native macOS (AppKit, Swift) menu bar app: a panel of named note lists that you summon with a
global shortcut, type into, and dismiss. It started as the list drawer of Focus Pill
(`~/repos/focus-pill`), pulled out on its own. It has no pill, timer or reminders.

Read [PRODUCT.md](PRODUCT.md) for what it does and why, and [DESIGN.md](DESIGN.md) for the
visual system (tokens in its YAML frontmatter) before changing behaviour or UI.

## Commands

- `make run` builds a Debug app and launches it.
- `make test` runs the unit tests.
- The Xcode project is generated from `project.yml` by XcodeGen and git-ignored. Edit
  `project.yml`, never the `.xcodeproj`.

## The pure-model rule

Every list rule lives in an AppKit-free type under `Sources/Listy/Model/`, with unit tests in
`Tests/ListyTests/`. The test target compiles `Model/` directly and runs without a host app, so a
Model file must not import AppKit or Cocoa.

Views render state and report intents through callbacks. They don't hold or change list state.
`AppDelegate` (via `ListController`) applies intents to the `Notebook` value, persists it, and
re-renders. If you find a list rule in a view (ordering, clamping, what counts as blank, where a
moved note lands, where a restored note goes), move it into Model and test it.

## Contrast is a tested invariant

The panel floats over any app and wallpaper. Its surface is opaque, and every text color in
`Model/ListyPalette.swift` must clear WCAG AA against every surface it can sit on, in both the light and dark schemes.
`Tests/ListyTests/ListyPaletteTests.swift` enforces this. Change a color only with those tests
green, and update DESIGN.md's frontmatter to match.

## Focus handoff

The panel is a non-activating `NSPanel` that becomes key without the app activating. Never call
`NSApp.activate` to show the list: it makes Listy frontmost and closing the panel then won't give
focus back to the app you came from. Only the Settings window activates the app.

## Releasing and auto-updates (not set up yet)

Distribution is deferred (see PRODUCT.md). When it is added, it copies Focus Pill's setup, and
these invariants carry over:

- To cut a release, bump only `MARKETING_VERSION` in `project.yml`, then run `./release.sh`.
  Don't hand-edit `CURRENT_PROJECT_VERSION`. `release.sh` owns it and increments it, and it is
  the number Sparkle compares. If it doesn't rise, no update is offered.
- `Sources/Listy/Info.plist` will be a partial plist holding only Sparkle's `SUFeedURL` and
  `SUPublicEDKey`, which can't be `INFOPLIST_KEY_*` build settings. Other Info.plist config
  stays in `project.yml`.
- The update-signing private key lives in the login Keychain, not the repo. Rotating
  `SUPublicEDKey` breaks auto-update for installed copies.
- Updates are hosted on a domain the user owns, from this repo's `web/` folder, not GitHub
  release assets (the repo is private, so those 404 for Sparkle).
- `SUFeedURL` is permanent once a build ships with it. Don't compile one in until the user has
  confirmed the domain.
