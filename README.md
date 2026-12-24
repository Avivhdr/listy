# Listy

[![CI](https://github.com/Avivhdr/listy/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/Avivhdr/listy/actions/workflows/ci.yml)

A quick list for your Mac. Press a shortcut in any app, type a note, press Return. Press Esc and your cursor is back where you left it.

[uselisty.vercel.app](https://uselisty.vercel.app) has a working demo.

![Listy](web/og.png)

- **It opens on top.** The panel appears over any app, on a call or in full screen, and closes back to exactly where you were.
- **It keeps what you type.** Close the panel in the middle of a note and the text is there the next time.
- **Several lists.** Drag notes to order them or to move them to another list. Check them off, and undo with ⌘Z.
- **Quick add.** A second shortcut opens only the field.
- **Your agent can add notes.** So can any script. See below.

## Install

Listy needs macOS 13 or later.

**Disk image.** Download `Listy.dmg` from the [latest release](https://github.com/Avivhdr/listy/releases/latest), open it, and drag Listy to Applications.

**Homebrew.**

```sh
brew install --cask avivhdr/tap/listy
```

Listy lives in the menu bar and has no Dock icon. Open the list with ⌃⌥⇧⌘L and quick add with ⌃⌥⇧⌘J, or record your own shortcuts in Settings. Listy opens when you log in. You can turn that off in Settings.

## Add notes from an agent or a script

While Listy is running, this puts a note at the top of the current list. The panel stays closed and nothing takes focus.

```sh
open -g "listy://add?text=buy%20milk"
open -g "listy://add?text=buy%20milk&list=Inbox"
```

Use `%20` for a space. If no list has the name you give, nothing is added.

## Privacy

Your notes are stored only on your Mac, in `~/Library/Preferences/com.avivhadar.Listy.plist`. There is no account and no analytics. The only thing Listy uses the network for is updates: it reads the feed on uselisty.vercel.app and downloads new versions from GitHub.

## Updates

Listy looks for a new version once a day. When there is one, the menu bar icon gets a dot. Right-click the icon to install it, or to check at any time.

The feed is <https://uselisty.vercel.app/appcast.xml> and the public update key is `UC1Ub9UPRUFKKHx1dS01EY5jAtJaTU0qnt/H6/j5jMQ=`. Both are compiled into the app and must never change: a new address or a new key would leave every installed copy unable to update.

## Build from source

You need Xcode and [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

```sh
make test   # unit tests
make run    # Debug build, then launch
```

A Debug build uses the same saved notes as an installed Listy, and `make run` quits the running copy first.

See [CONTRIBUTING.md](CONTRIBUTING.md) to send a change. Report security problems in private, as [SECURITY.md](SECURITY.md) says.

[MIT license](LICENSE). The website's typeface is Literata, under the [SIL Open Font License](web/fonts/OFL.txt).
