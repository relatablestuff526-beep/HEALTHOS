#!/usr/bin/env bash
set -euo pipefail

IPA_PATH="${1:-HEALTHOS-v1.0.0.ipa}"

if [[ ! -f "$IPA_PATH" ]]; then
  echo "ERROR: IPA not found at $IPA_PATH" >&2
  exit 1
fi

SIZE=$(wc -c < "$IPA_PATH")
if [[ "$SIZE" -lt 100000 ]]; then
  echo "ERROR: IPA appears too small ($SIZE bytes)" >&2
  exit 1
fi

echo "==> Testing ZIP integrity of $IPA_PATH ($SIZE bytes)..."
unzip -tq "$IPA_PATH"

TMP_DIR=$(mktemp -d)
trap 'rm -rf "$TMP_DIR"' EXIT
unzip -q "$IPA_PATH" -d "$TMP_DIR"

APP_DIR="$TMP_DIR/Payload/HEALTHOS.app"
if [[ ! -d "$APP_DIR" ]]; then
  echo "ERROR: Payload/HEALTHOS.app missing in IPA" >&2
  exit 1
fi

if [[ ! -f "$APP_DIR/HEALTHOS" ]]; then
  echo "ERROR: Main executable Payload/HEALTHOS.app/HEALTHOS missing" >&2
  exit 1
fi

if [[ ! -f "$APP_DIR/Info.plist" ]]; then
  echo "ERROR: Info.plist missing in app bundle" >&2
  exit 1
fi

if [[ ! -f "$APP_DIR/Assets.car" ]]; then
  echo "ERROR: Compiled Assets.car missing in app bundle" >&2
  exit 1
fi

if [[ ! -d "$APP_DIR/PlugIns/HEALTHOSWidgetExtension.appex" ]]; then
  echo "ERROR: Embedded WidgetKit extension HEALTHOSWidgetExtension.appex missing" >&2
  exit 1
fi

echo "==> Verifying Info.plist metadata..."
if command -v plutil >/dev/null 2>&1; then
  plutil -lint "$APP_DIR/Info.plist"
  BUNDLE_ID=$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$APP_DIR/Info.plist")
  SHORT_VER=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$APP_DIR/Info.plist")
  echo "Bundle ID: $BUNDLE_ID"
  echo "Version:   $SHORT_VER"
  if [[ "$BUNDLE_ID" != "com.healthos.app" ]]; then
    echo "ERROR: Unexpected bundle identifier: $BUNDLE_ID" >&2
    exit 1
  fi
fi

echo "==> IPA validation PASSED for $IPA_PATH"
