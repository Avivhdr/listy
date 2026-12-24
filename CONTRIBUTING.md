# Contributing

Listy is a native macOS menu bar app in Swift and AppKit. Read [PRODUCT.md](PRODUCT.md) for what it does and why, and [DESIGN.md](DESIGN.md) before you change how it looks.

## Build and test

You need macOS 13 or later, Xcode and [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

```sh
make test   # unit tests
make run    # Debug build, then launch
```

`project.yml` is the source of the Xcode project and of `Sources/Listy/Info.plist`. Do not edit those by hand, and do not commit `Listy.xcodeproj`.

## Rules

- List rules live in `Sources/Listy/Model/`, with tests in `Tests/ListyTests/`. Model files do not import AppKit. Views show state and report what the user did.
- Every text color passes WCAG AA on every surface it can sit on. The palette tests check this.
- Yellow is a fill behind text, never the color of text.
- Motion follows the values in DESIGN.md and respects Reduce Motion.
- `web/` is the website, with no build step. Its panel is a copy of the app's, so change both.

## Pull requests

CI must pass. Releases are made by the maintainer, on one Mac that has the signing keys.
