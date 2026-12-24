---
name: release
description: Cut and publish a Listy release (bump, notes, build, sign, publish, verify)
argument-hint: "[patch|minor|major|version] — omit to bump the patch, pass a bump kind, or an explicit version like 1.1.0"
# Only a human starts a release. It publishes a binary and a feed that every installed copy trusts.
disable-model-invocation: true
---

Cut a new release of Listy (macOS menu bar app, Sparkle updates).

`SUFeedURL` and `SUPublicEDKey` are permanent. Never change them.

Target version: read `$ARGUMENTS` against the current `MARKETING_VERSION` (`X.Y.Z`):

- Omitted, or `patch`: bump `Z` by 1.
- `minor`: bump `Y` by 1, reset `Z` to 0.
- `major`: bump `X` by 1, reset `Y` and `Z` to 0.
- Anything else: an explicit version. Stop and ask if it is not a valid `X.Y.Z`, or not greater than the current version.

## Steps

1. Work in the checkout that has `main` (`~/repos/listy`), and `git pull`. Stop and ask if it is not on `main`, or if anything other than `project.yml` has changes. Do not stash or discard work.

2. Write the notes. `release.sh` stops if `CHANGELOG.md` has no `## <version>` section, and people read that section in the update window.
   - Read `git log v<previous>..HEAD` and write only what a user sees.
   - An optional one-sentence lead, then a `- ` list with one change on each line. One or two short sentences each, in plain text, with no Markdown and no blank lines between items.
   - Commit as `docs: add the <version> notes` and push.

3. In `project.yml`, bump only `MARKETING_VERSION`. Leave `CURRENT_PROJECT_VERSION` alone: `release.sh` increments it, and it is the number Sparkle compares. Do not commit this change. The script commits both.

4. Run `./release.sh` with no flags and show the output. It needs `dist/homebrew-tap/`, a clone of `Avivhdr/homebrew-tap`. It builds and notarizes the app and the disk image, signs the feed, creates GitHub release `v<version>`, pushes the cask, then pushes `project.yml` and `web/appcast.xml` to `main`. Vercel deploys that push, and the script waits until the feed is live.

5. Verify from outside:
   - `https://uselisty.vercel.app/appcast.xml` shows the new version, a higher `sparkle:version`, and the notes as an HTML list.
   - The enclosure URL returns 200 and its size equals `length` in the feed.
   - `https://github.com/Avivhdr/listy/releases/latest/download/Listy.dmg` returns 200.
   - The "Get it" card on the website shows the new version.

6. Report the version, the build number, the checks and the release URL.

## Stop and ask first if

- The tag already exists.
- The build, the tests or notarization fail.
- The feed does not go live inside the script's wait.
- Anything would change `SUFeedURL` or `SUPublicEDKey`.

Do not add a co-author trailer to any commit.
