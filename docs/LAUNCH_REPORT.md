# Listy launch report

Listy 1.0.0 (build 2) is public as of 2026-12-24. The app and the disk image are Developer ID signed,
notarized and stapled.

```sh
brew install --cask avivhdr/tap/listy
```

## Links

| | |
|---|---|
| Site | https://uselisty.vercel.app |
| Repository | https://github.com/Avivhdr/listy |
| Update feed | https://uselisty.vercel.app/appcast.xml |
| Release | https://github.com/Avivhdr/listy/releases/tag/v1.0.0 |
| Disk image | https://github.com/Avivhdr/listy/releases/latest/download/Listy.dmg |
| Homebrew tap | https://github.com/Avivhdr/homebrew-tap |
| CI | https://github.com/Avivhdr/listy/actions/workflows/ci.yml |

## Permanent values

Do not change these. A new feed address or a new key leaves every installed
copy unable to update.

- `SUFeedURL`: `https://uselisty.vercel.app/appcast.xml`
- `SUPublicEDKey`: `UC1Ub9UPRUFKKHx1dS01EY5jAtJaTU0qnt/H6/j5jMQ=`
- Bundle id: `com.avivhadar.Listy`, team `8PYS6TK87H`
- The Sparkle private key is in the login Keychain, account `listy`. It is not in this repository and
  not in this report.

## Checks before the launch

| Check | Result |
|---|---|
| Unit tests | 178 passed |
| `./release.sh --dry-run`, two runs | Exit 0. Apple accepted the app and the disk image. Both are stapled |
| Gatekeeper, app copied from the disk image and marked as a download | Accepted, Notarized Developer ID |
| Signature | Valid, Hardened Runtime, arm64 and x86_64 |
| Signed app with a test bundle id | Starts, loads Sparkle, no crash report |
| Update offer in a Debug build, against a local feed | The menu says "Update to Listy 1.1.0…". The icon shows a dot |
| Empty feed in a Debug build | "You're up to date!" |
| Website with a release, an empty feed, a broken feed and a server error | 50 checks passed in Chromium and WebKit |
| Website panel, keyboard, phone and reduced motion | All checks passed in Chromium and WebKit |
| Secrets in the tree and in the history | None found |

## Checks after the launch

| Check | Result |
|---|---|
| Public disk image | Same checksum as the cask. Gatekeeper accepts it |
| Update feed | Build 2. The zip has the length and the signature that the feed gives |
| Website | Shows version 1.0.0, the download and the Homebrew command in Chromium and WebKit |
| `brew install --cask avivhdr/tap/listy` over an older copy | Installs and starts. The notes and settings stay the same |
| Installed app | Reads the public feed |

Not tested yet: an update that installs itself from the public feed. That needs a second release.
