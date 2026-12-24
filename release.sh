#!/usr/bin/env bash
#
# release.sh — cut a signed Listy release.
#
#   ./release.sh              # build, sign, publish the GitHub release, the cask and the feed
#   ./release.sh --dry-run    # build and sign into dist/; publish nothing
#
# The feed is web/appcast.xml on https://uselisty.vercel.app. That address is compiled into every
# build. Do not change it. The zip and the disk images are GitHub Release assets: Sparkle
# downloads the zip, and the website's download button uses Listy.dmg.
#
# The feed goes last. The website shows its download button and the Homebrew command only when the
# feed has a release, so by then both must already work.
#
# A real run must be on main, level with origin, with a clean tree apart from project.yml.
# --dry-run runs on any branch, and restores the build number on the way out, even on failure.
set -euo pipefail
cd "$(dirname "$0")"
ROOT="$PWD"

SPARKLE_VER="2.11.1"
SPARKLE_ACCOUNT="listy"
REPO="Avivhdr/listy"
DIST="dist"
SITE="https://uselisty.vercel.app"
TAP_DIR="${LISTY_TAP:-$ROOT/dist/homebrew-tap}"
CASK="$TAP_DIR/Casks/listy.rb"

DRY_RUN=false
case "${1:-}" in
  "") ;;
  --dry-run) DRY_RUN=true ;;
  *) echo "usage: ./release.sh [--dry-run]"; exit 2 ;;
esac

# --- 0. version + preflight ---------------------------------------------------
VERSION="$(sed -nE 's/^ *MARKETING_VERSION: *"([^"]+)".*/\1/p' project.yml | head -1)"
OLD_BUILD="$(sed -nE 's/^ *CURRENT_PROJECT_VERSION: *"([0-9]+)".*/\1/p' project.yml | head -1)"
[ -n "$VERSION" ] && [ -n "$OLD_BUILD" ] || { echo "!! Could not read the version from project.yml"; exit 1; }
NEW_BUILD=$((OLD_BUILD + 1))
TAG="v${VERSION}"

STAGE="$(mktemp -d)"
awk -v ver="$VERSION" '
  $0 ~ "^## " ver "( |$)" { found=1; next }
  found && /^## / { exit }
  found { print }
' CHANGELOG.md > "$STAGE/notes.md"
grep -q '[^[:space:]]' "$STAGE/notes.md" || { echo "!! CHANGELOG.md has no section for ${VERSION}"; exit 1; }

# Everything that can stop a real run is checked here, before the slow build and before anything
# is public.
if ! $DRY_RUN; then
  BRANCH="$(git rev-parse --abbrev-ref HEAD)"
  [ "$BRANCH" = "main" ] || { echo "!! On '$BRANCH'. Release from main."; exit 1; }
  UNRELATED="$(git status --porcelain | grep -vE '^( M|M |MM) project\.yml$' || true)"
  [ -z "$UNRELATED" ] || { echo "!! The tree has changes beyond project.yml:"; echo "$UNRELATED"; exit 1; }
  git fetch --quiet origin main
  [ "$(git rev-parse HEAD)" = "$(git rev-parse origin/main)" ] || { echo "!! main is not level with origin/main."; exit 1; }
  gh auth status >/dev/null 2>&1 || { echo "!! gh is not signed in."; exit 1; }
  if gh release view "$TAG" --repo "$REPO" >/dev/null 2>&1; then
    echo "!! Release $TAG already exists. Bump MARKETING_VERSION in project.yml and retry."; exit 1
  fi
  [ -d "$TAP_DIR/.git" ] && [ -f "$CASK" ] || { echo "!! No cask at $CASK in a tap checkout. Set LISTY_TAP."; exit 1; }
  git -C "$TAP_DIR" pull --quiet --ff-only
  curl -fsS --max-time 20 -o /dev/null "$SITE/appcast.xml" || { echo "!! $SITE/appcast.xml is not live."; exit 1; }
fi

# --- 1. Sparkle tools ---------------------------------------------------------
TOOLS="$ROOT/.sparkle-tools/${SPARKLE_VER}"
if [ ! -x "$TOOLS/bin/generate_appcast" ]; then
  echo "==> Fetching Sparkle ${SPARKLE_VER} tools…"
  mkdir -p "$TOOLS"
  curl -fsSL "https://github.com/sparkle-project/Sparkle/releases/download/${SPARKLE_VER}/Sparkle-${SPARKLE_VER}.tar.xz" \
    | tar -xJ -C "$TOOLS"
fi

# An update signed with another key is refused by every installed copy, so compare first.
APP_KEY="$(sed -nE 's/^ *SUPublicEDKey: *([^ ]+).*/\1/p' project.yml)"
KEYCHAIN_KEY="$("$TOOLS/bin/generate_keys" --account "$SPARKLE_ACCOUNT" -p)"
[ "$APP_KEY" = "$KEYCHAIN_KEY" ] || { echo "!! The Sparkle key in the Keychain is not the one in project.yml."; exit 1; }

# --- 2. build number ----------------------------------------------------------
echo "==> Releasing Listy ${VERSION} (build ${OLD_BUILD} -> ${NEW_BUILD})"
set_build_number() {
  sed -i '' -E "s/(CURRENT_PROJECT_VERSION:[[:space:]]*\")[0-9]+(\")/\1${1}\2/" project.yml
}
# The number is compiled into the app, so a dry run needs the bump too. Until something is public,
# every way out puts the committed number back.
trap 'set_build_number "$OLD_BUILD"' EXIT
set_build_number "$NEW_BUILD"

# --- 3. signed app + disk image -----------------------------------------------
echo "==> Building the universal Release app and the disk image…"
./package.sh
APP="build/Build/Products/Release/Listy.app"
DMG="$DIST/Listy-${VERSION}.dmg"
ZIP="Listy-${VERSION}.zip"
[ -d "$APP" ] && [ -f "$DMG" ] || { echo "!! package.sh did not produce the app and the disk image."; exit 1; }
BUILT="$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' -c 'Print CFBundleVersion' -c 'Print SUFeedURL' "$APP/Contents/Info.plist" | tr '\n' ' ')"
[ "$BUILT" = "$VERSION $NEW_BUILD $SITE/appcast.xml " ] || { echo "!! The app says: $BUILT"; exit 1; }

# --- 4. Sparkle zip + appcast -------------------------------------------------
# The bundle sits at the archive root: Sparkle rejects a zip that wraps it in a folder.
FEED="$STAGE/feed"
mkdir -p "$FEED"
ditto -c -k --sequesterRsrc --keepParent "$APP" "$FEED/$ZIP"
./scripts/notes-to-html.sh < "$STAGE/notes.md" > "$FEED/Listy-${VERSION}.html"
echo "==> Signing the update and writing the appcast…"
"$TOOLS/bin/generate_appcast" \
  --account "$SPARKLE_ACCOUNT" \
  --download-url-prefix "https://github.com/${REPO}/releases/download/${TAG}/" \
  --embed-release-notes \
  --link "$SITE" \
  "$FEED"
[ -f "$FEED/appcast.xml" ] || { echo "!! generate_appcast did not write appcast.xml"; exit 1; }
SIGNATURE="$(sed -nE 's/.*sparkle:edSignature="([^"]+)".*/\1/p' "$FEED/appcast.xml" | head -1)"
"$TOOLS/bin/sign_update" --account "$SPARKLE_ACCOUNT" --verify "$FEED/$ZIP" "$SIGNATURE"
cp "$FEED/$ZIP" "$FEED/appcast.xml" "$DIST/"
# The website links to releases/latest/download/Listy.dmg, so the disk image also has a stable name.
cp "$DMG" "$DIST/Listy.dmg"
SHA="$(shasum -a 256 "$DMG" | awk '{print $1}')"

echo; echo "==> Appcast:"; sed -e 's/^/    /' "$DIST/appcast.xml"; echo

if $DRY_RUN; then
  echo "==> DRY RUN complete. Nothing committed or published."
  ls -lh "$DIST/appcast.xml" "$DIST/$ZIP" "$DMG"
  exit 0
fi

# --- 5. publish: GitHub release, cask, feed -----------------------------------
echo "==> Creating GitHub release ${TAG}…"
gh release create "$TAG" "$DIST/$ZIP" "$DMG" "$DIST/Listy.dmg" \
  --repo "$REPO" --target main --title "Listy ${VERSION}" --notes-file "$STAGE/notes.md"
trap - EXIT # The build number is public now. Keep it.

check_download() { # url, expected bytes
  local got
  got="$(curl -fsSL --retry 5 --retry-delay 3 --retry-all-errors --max-time 180 -o /dev/null -w '%{http_code} %{size_download}' "$1" || true)"
  echo "    $1: ${got:-unreachable}"
  [ "$got" = "200 $2" ] || { echo "!! Expected 200 and $2 bytes."; exit 1; }
}
DOWNLOADS="https://github.com/${REPO}/releases"
check_download "$DOWNLOADS/latest/download/Listy.dmg" "$(stat -f %z "$DMG")"
check_download "$DOWNLOADS/download/${TAG}/Listy-${VERSION}.dmg" "$(stat -f %z "$DMG")"

echo "==> Updating the cask to ${VERSION}…"
sed -i '' -E "s/^(  version \").*(\")/\1${VERSION}\2/; s/^(  sha256 \").*(\")/\1${SHA}\2/" "$CASK"
git -C "$TAP_DIR" add Casks/listy.rb
git -C "$TAP_DIR" commit --quiet -m "listy ${VERSION}"
git -C "$TAP_DIR" push --quiet

echo "==> Committing the feed and pushing main…"
cp "$DIST/appcast.xml" web/appcast.xml
git add project.yml web/appcast.xml
git commit --quiet -m "release: ${TAG} (build ${NEW_BUILD})"
git push --quiet origin HEAD:main

echo "==> Waiting for ${SITE}/appcast.xml to serve build ${NEW_BUILD}…"
LIVE=false
for _ in $(seq 1 60); do
  if curl -fsS --max-time 10 "${SITE}/appcast.xml" 2>/dev/null | grep -q "<sparkle:version>${NEW_BUILD}</sparkle:version>"; then
    LIVE=true; break
  fi
  sleep 5
done
$LIVE || { echo "!! The feed did not show build ${NEW_BUILD} within 5 minutes. Check the Vercel deployment."; exit 1; }
echo "    The feed is live."
check_download "$(sed -nE 's/.* url="([^"]+)".*/\1/p' web/appcast.xml | head -1)" \
  "$(sed -nE 's/.* length="([0-9]+)".*/\1/p' web/appcast.xml | head -1)"

echo
echo "==> Published Listy ${VERSION} (build ${NEW_BUILD})."
echo "    Release:  $DOWNLOADS/tag/${TAG}"
echo "    Download: $DOWNLOADS/latest/download/Listy.dmg"
echo "    Feed:     ${SITE}/appcast.xml"
