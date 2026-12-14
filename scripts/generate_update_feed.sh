#!/usr/bin/env bash
# Run only after notarization, stapling and final DMG packaging. The private
# Sparkle key is read from stdin or Keychain and is never written to disk.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DIST="${1:?release assets directory required}"
TAG="${2:?release tag required}"
REPO="${3:-tokenzz-vip/JoyHarness}"
ARCH="${4:?target architecture required: arm64 or x86_64}"
case "$ARCH" in arm64|x86_64) ;; *) echo "Unsupported architecture: $ARCH" >&2; exit 1 ;; esac

ARCHIVE="$DIST/JoyHarness-$TAG-macos-$ARCH.dmg"
FEED="$DIST/appcast-$ARCH.xml"
if [[ ! "$TAG" =~ ^v(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)(-(alpha|beta|rc)\.[1-9][0-9]*)?$ ]]; then
  echo 'Expected vMAJOR.MINOR.PATCH optionally followed by -alpha.N, -beta.N or -rc.N.' >&2
  exit 1
fi
if [[ ! -f "$ARCHIVE" ]]; then
  echo 'Final release DMG is missing.' >&2
  exit 1
fi

TOOLS="$ROOT/.build/artifacts/sparkle/Sparkle"
if [[ ! -x "$TOOLS/bin/generate_appcast" ]]; then
  echo 'Sparkle tools missing; run swift package resolve first.' >&2
  exit 1
fi
ARGS=(
  --maximum-deltas 0
  --maximum-versions 1
  --download-url-prefix "https://github.com/$REPO/releases/download/$TAG/"
  --link "https://github.com/$REPO/releases/tag/$TAG"
  -o "$FEED"
)
if [[ "$TAG" == *-* ]]; then ARGS+=(--channel prerelease); fi
run_sparkle_tool() {
  local tool="$TOOLS/bin/$1"
  shift
  if [[ -n "${SPARKLE_PRIVATE_KEY:-}" ]]; then
    printf '%s' "$SPARKLE_PRIVATE_KEY" | "$tool" --ed-key-file - "$@"
  else
    "$tool" --account vip.tokenzz.rcharness "$@"
  fi
}
STAGE="$(mktemp -d "${DIST}/.joyharness-appcast.XXXXXX")"
trap 'rm -rf "$STAGE"' EXIT
cp "$ARCHIVE" "$STAGE/"
run_sparkle_tool generate_appcast "${ARGS[@]}" "$STAGE"
if [[ ! -f "$FEED" ]]; then
  echo 'No signed architecture-specific appcast was generated.' >&2
  exit 1
fi

if [[ "$TAG" == *-* ]]; then
  # CFBundleShortVersionString is numeric. Show the full tag in Sparkle
  # and sign the final XML, keeping the DMG enclosure and its signature intact.
  sed -E "s#(<(title|sparkle:shortVersionString)>)[0-9.]+</#\1${TAG#v}</#g" "$FEED" > "$STAGE/feed.xml"
  mv "$STAGE/feed.xml" "$FEED"
  run_sparkle_tool sign_update "$FEED"
fi
run_sparkle_tool sign_update --verify "$FEED"
python3 "$ROOT/scripts/validate_update_feed.py" "$FEED" "$ARCHIVE" "$TAG" "$REPO" "$ARCH"
