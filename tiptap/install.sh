#!/bin/bash
# Builds TipTap.app into ~/Applications. Signing with a real certificate keeps
# the Accessibility permission valid across rebuilds.
set -euo pipefail
cd "$(dirname "$0")"

app="$HOME/Applications/TipTap.app"
swift build -c release
mkdir -p "$app/Contents/MacOS"
cp -f Info.plist "$app/Contents/Info.plist"
# Replace the file instead of overwriting it: a running signed binary must not change.
rm -f "$app/Contents/MacOS/tiptap"
cp .build/release/tiptap "$app/Contents/MacOS/tiptap"
codesign --force --sign "Apple Development" "$app"
codesign --verify --strict "$app"
echo "Installed $app"

# Restart it if the launch agent is loaded.
launchctl kickstart -k "gui/$UID/dotfiles.tiptap" 2>/dev/null ||
  echo "Launch agent not loaded yet, run: just rebuild"
