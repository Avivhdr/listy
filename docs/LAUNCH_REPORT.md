# Listy launch report

Status on 2026-12-24: everything is prepared and tested. Nothing is public yet: no GitHub release, no
cask, and an empty update feed.

## Links

| | |
|---|---|
| Site | https://uselisty.vercel.app |
| Repository | https://github.com/Avivhdr/listy |
| Update feed | https://uselisty.vercel.app/appcast.xml |
| Disk image, after the first release | https://github.com/Avivhdr/listy/releases/latest/download/Listy.dmg |
| Homebrew tap | https://github.com/Avivhdr/homebrew-tap |
| CI | https://github.com/Avivhdr/listy/actions/workflows/ci.yml |

## Permanent values

Do not change these after the first release. A new feed address or a new key leaves every installed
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

Not tested yet: an update that installs itself from the public feed. That needs a second release.

## Launch order

1. Merge the pull request. Vercel publishes the site with an empty feed.
2. Run `./release.sh` on `main`. It publishes the GitHub release, then the cask, then the feed.
3. Check the feed, the download, the cask and the site from outside.
4. Back up the Sparkle private key.
