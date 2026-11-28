#!/bin/zsh
# Local packaging for the "Nimble Commander(lidwt)" fork (version 2.1.35).
# Base: cfanmaoli/nimble-commander 2.0 (commit 8bce1c5) + TC-style navigation.
# This script is separate from upstream scripts so it can be dropped with one file.
#
# Usage:  ./Scripts/package_lidw.sh [--install] [--no-build]
#   --install   copy the signed app to /Applications (default: leave in Scripts/)
#   --no-build  reuse an existing build instead of running xcodebuild
#
# Signing identity: "Vorssaint Utils Signing" — a stable self-signed identity in
# ~/Library/Keychains/vorssaint-signing.keychain-db. Reusing it keeps macOS
# permission grants across rebuilds (same designated requirement).

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
PROJECT="$ROOT_DIR/Source/NimbleCommander/NimbleCommander.xcodeproj"
SCHEME="NimbleCommander-Unsigned"
CONFIG="Release"
DERIVED="$HOME/Library/Developer/Xcode/DerivedData/NimbleCommander-glqhghlxuvnzeifepmjdpvtxtrpe"
BUILT="$DERIVED/Build/Products/Release_Unsigned"
APP_RAW="$BUILT/Nimble Commander-wl.app"
STAGE="$SCRIPT_DIR/lidw.tmp"
APP="$STAGE/Nimble Commander(lidwt).app"
BUNDLE_ID="com.magnumbytes.nimblecommander.lidw"
DISPLAY_NAME="Nimble Commander(lidwt)"
VERSION="2.1.35"
IDENTITY="Vorssaint Utils Signing"
KEYCHAIN="$HOME/Library/Keychains/vorssaint-signing.keychain-db"
PBUDDY=/usr/libexec/PlistBuddy
# lidw: keep old builds out of /Applications — LaunchServices registers the
# NSServices of EVERY .app bundle on disk, so leaving .bak copies there makes
# duplicate "Open Folder in Nimble Commander" / "Reveal in ..." entries appear
# in the Finder Services menu. Archive them elsewhere with a non-.app name.
BACKUP_DIR="$HOME/MacMigrationBackup-20261118/nc-app-backups-20261126"

DO_INSTALL=0
DO_BUILD=1
for arg in "$@"; do
    case "$arg" in
        --install) DO_INSTALL=1 ;;
        --no-build) DO_BUILD=0 ;;
        *) echo "Unknown arg: $arg" >&2; exit 2 ;;
    esac
done

security unlock-keychain -p vorssaint-signing "$KEYCHAIN" 2>/dev/null || true

if (( DO_BUILD )); then
    echo "▸ Building $SCHEME ($CONFIG, arm64) ..."
    cd "$ROOT_DIR"
    xcodebuild -project "$PROJECT" -scheme "$SCHEME" -configuration "$CONFIG" \
        -derivedDataPath "$DERIVED" \
        CODE_SIGNING_ALLOWED=NO CODE_SIGN_IDENTITY="" DEVELOPMENT_TEAM="" \
        ONLY_ACTIVE_ARCH=YES ARCHS=arm64 -jobs 4 build
else
    # lidw: previous packaging archived the raw build product as a .zip so
    # LaunchServices would not register its Services. Restore it for
    # --no-build reuse.
    # The .zip was made with --keepParent, so it contains a top-level
    # "Nimble Commander-wl.app/" folder. Extract into a temp dir, then move
    # that inner bundle into APP_RAW — extracting straight into APP_RAW leaves
    # a nested .app and every PlistBuddy write below fails with "No such file".
    # Check for Contents/Info.plist (not just the dir) so a half-restored /
    # nested bundle from a previous failed run is detected and repaired.
    if [[ ! -f "$APP_RAW/Contents/Info.plist" ]]; then
        RAW_ZIP=$(ls -1dt "$BACKUP_DIR"/raw-build-*.zip 2>/dev/null | head -1 || true)
        if [[ -n "$RAW_ZIP" ]]; then
            TMP_EXTRACT="$SCRIPT_DIR/.raw-extract-$$"
            rm -rf "$TMP_EXTRACT"
            mkdir -p "$TMP_EXTRACT"
            ditto -x -k "$RAW_ZIP" "$TMP_EXTRACT"
            INNER="$TMP_EXTRACT/Nimble Commander-wl.app"
            # Backups made before the 2.1.34 rename still hold the old bundle name.
            if [[ ! -f "$INNER/Contents/Info.plist" ]]; then
                INNER="$TMP_EXTRACT/Nimble Commander-Fork.app"
            fi
            if [[ -f "$INNER/Contents/Info.plist" ]]; then
                rm -rf "$APP_RAW"
                mv "$INNER" "$APP_RAW"
            fi
            rm -rf "$TMP_EXTRACT"
        fi
    fi
fi

if [[ ! -d "$APP_RAW" ]]; then
    echo "✗ Built app not found at $APP_RAW" >&2
    exit 1
fi

echo "▸ Staging and rewriting identity ..."
# Keep the previous staging tree as a reversible backup, but OUTSIDE the repo
# so `git status` stays clean. Old in-repo .old-* dirs were moved to the trash.
if [[ -e "$STAGE" ]]; then
    mkdir -p "$BACKUP_DIR"
    mv "$STAGE" "$BACKUP_DIR/lidw-staging-old-$(date +%Y%m%d%H%M%S)"
fi
mkdir -p "$STAGE"
ditto "$APP_RAW" "$APP"

# Rewrite bundle identity, display name and version.
P="$APP/Contents/Info.plist"
"$PBUDDY" -c "Set :CFBundleIdentifier $BUNDLE_ID" "$P"
"$PBUDDY" -c "Set :CFBundleName $DISPLAY_NAME" "$P"
"$PBUDDY" -c "Add :CFBundleDisplayName string $DISPLAY_NAME" "$P" \
    2>/dev/null || "$PBUDDY" -c "Set :CFBundleDisplayName $DISPLAY_NAME" "$P"
"$PBUDDY" -c "Set :CFBundleShortVersionString $VERSION" "$P"
"$PBUDDY" -c "Set :CFBundleVersion $VERSION" "$P"
# Finder Services menu must use our name too, otherwise it still reads
# "Open Folder in Nimble Commander-wl".
"$PBUDDY" -c "Set :NSServices:0:NSMenuItem:default \"Reveal in $DISPLAY_NAME\"" "$P"
"$PBUDDY" -c "Set :NSServices:1:NSMenuItem:default \"Open Folder in $DISPLAY_NAME\"" "$P"
# Don't let the upstream/fork Sparkle feed offer a signed build over this local one.
"$PBUDDY" -c "Delete :SUFeedURL" "$P" 2>/dev/null || true

# zh-Hans.lproj overrides CFBundleName / app-menu titles with the upstream
# fork name via binary .strings files. Patch them, otherwise the About window
# and the app menu still say "Nimble Commander-wl" under a Chinese locale.
DISPLAY_NAME="$DISPLAY_NAME" /usr/bin/python3 - "$APP" <<'PY' || true
import os, plistlib, sys
app = sys.argv[1]
new = os.environ["DISPLAY_NAME"]
old_names = ("Nimble Commander-wl", "Nimble Commander-Fork")
for rel in ("Contents/Resources/zh-Hans.lproj/InfoPlist.strings",
            "Contents/Resources/zh-Hans.lproj/MainMenu.strings"):
    path = os.path.join(app, rel)
    if not os.path.exists(path):
        continue
    with open(path, "rb") as f:
        data = plistlib.load(f)
    changed = False
    for key, value in list(data.items()):
        if not isinstance(value, str):
            continue
        patched = value
        for old in old_names:
            patched = patched.replace(old, new)
        if patched != value:
            data[key] = patched
            changed = True
    if changed:
        with open(path, "wb") as f:
            plistlib.dump(data, f, fmt=plistlib.FMT_BINARY)
PY

echo "▸ Signing with '$IDENTITY' ..."
# Deep-sign every Mach-O first, then the bundle itself.
find "$APP/Contents" -type f -perm -u+x -print0 2>/dev/null | while IFS= read -r -d '' f; do
    if file "$f" | grep -q "Mach-O"; then
        codesign --force --strip-disallowed-xattrs --sign "$IDENTITY" "$f" >/dev/null 2>&1 || true
    fi
done
codesign --force --deep --strip-disallowed-xattrs --sign "$IDENTITY" "$APP"
codesign --verify --deep --strict "$APP"

echo "✓ Signed app: $APP"
echo "  version: $("$PBUDDY" -c "Print :CFBundleShortVersionString" "$APP/Contents/Info.plist")"
echo "  bundle:  $("$PBUDDY" -c "Print :CFBundleIdentifier" "$APP/Contents/Info.plist")"

if (( DO_INSTALL )); then
    DEST="/Applications/$DISPLAY_NAME.app"
    echo "▸ Installing to $DEST ..."
    # Also retire the previous self-use name, otherwise two bundles register
    # the same Services and the Finder menu duplicates again.
    for old_dest in "/Applications/Nimble Commander (lidw).app" "$DEST"; do
        if [[ -e "$old_dest" ]]; then
            mkdir -p "$BACKUP_DIR"
            # Rename to a non-.app name so LaunchServices stops seeing it as a
            # bundle (and therefore stops registering its Services).
            # No ".app" anywhere in the archived name — LS keys off it.
            mv "$old_dest" "$BACKUP_DIR/Old-NC-lidw-$(date +%Y%m%d%H%M%S).archived"
        fi
    done
    ditto "$APP" "$DEST"
    echo "✓ Installed: $DEST"
fi

# lidw: the raw build product in DerivedData still carries the upstream
# bundle id and its NSServices (openFolderService / revealItemService).
# LaunchServices registers EVERY .app bundle on disk and keys off
# Contents/Info.plist — NOT the folder suffix — so merely renaming to
# ".archived" still registers duplicate "Open Folder in Nimble Commander-wl"
# / "Reveal in Nimble Commander-wl" entries. Compress into a .zip (no live
# Info.plist on disk) and remove the raw bundle. --no-build restores it above.
if [[ -d "$APP_RAW" ]]; then
    mkdir -p "$BACKUP_DIR"
    RAW_ZIP="$BACKUP_DIR/raw-build-$(date +%Y%m%d%H%M%S).zip"
    ditto -c -k --sequesterRsrc --keepParent "$APP_RAW" "$RAW_ZIP"
    # lsregister can hold the bundle for several seconds after build (seen on
    # macOS 27). Unregister first, then retry removal with a short backoff so
    # no live Info.plist is left on disk to register duplicate Services.
    LSREG="/System/Library/Frameworks/CoreServices.framework/Versions/A/Frameworks/LaunchServices.framework/Versions/A/Support/lsregister"
    "$LSREG" -u "$APP_RAW" >/dev/null 2>&1 || true
    removed=0
    for attempt in 1 2 3 4 5; do
        rm -rf "$APP_RAW" 2>/dev/null || true
        if [[ ! -d "$APP_RAW" ]]; then removed=1; break; fi
        sleep 1
    done
    if (( removed )); then
        echo "▸ Zipped raw build product to $RAW_ZIP (prevents duplicate Services)"
    else
        echo "⚠ Could not remove raw build product at $APP_RAW — Finder Services may duplicate" >&2
        echo "  Manual cleanup: $LSREG -u '$APP_RAW' && rm -rf '$APP_RAW' && /System/Library/CoreServices/pbs -flush" >&2
    fi
fi
