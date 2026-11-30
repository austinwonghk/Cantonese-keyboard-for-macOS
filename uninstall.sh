#!/bin/bash
set -euo pipefail
[[ "$(uname -s)" == Darwin && "$(id -u)" != 0 ]] || exit 1
app="$HOME/Library/Input Methods/GoogleCantonese.app"
[[ -d "$app" ]] || { echo 'Not installed.'; exit 0; }
bid="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$app/Contents/Info.plist")"
[[ "$bid" == local.cantonese.inputmethod.GoogleCantonese || "$bid" == local.cantonese.googleime ]] || exit 1
echo 'Switch to an English keyboard and remove Cantonese from System Settings > Keyboard > Text Input > Edit before continuing.'
read -r -p 'Continue? [y/N] ' answer
[[ "$answer" == y || "$answer" == Y ]] || exit 0
backup="$HOME/Library/Application Support/GoogleCantonese/Backups/uninstall-$(date +%Y%m%d-%H%M%S)-$$"
mkdir -p "$backup"
/usr/bin/killall GoogleCantonese 2>/dev/null || true
mv "$app" "$backup/GoogleCantonese.app"
echo "Removed from Input Methods. Backup: $backup. Log out and back in."
