#!/bin/zsh
set -euo pipefail

if [[ $# -ne 2 ]]; then
    print -u2 "usage: $0 /path/to/QCY-Mac.app /path/to/private/QCY-Mac.icns"
    exit 2
fi

app="$1"
icon="$2"
plist="$app/Contents/Info.plist"

if [[ ! -d "$app/Contents" || ! -f "$plist" ]]; then
    print -u2 "error: first argument is not an application bundle: $app"
    exit 1
fi
if [[ ! -f "$icon" ]]; then
    print -u2 "error: icon file does not exist: $icon"
    exit 1
fi

ditto "$icon" "$app/Contents/Resources/QCY-Mac.icns"
/usr/libexec/PlistBuddy -c 'Delete :CFBundleIconFile' "$plist" 2>/dev/null || true
/usr/libexec/PlistBuddy -c 'Add :CFBundleIconFile string QCY-Mac.icns' "$plist"
codesign --force --deep --sign - "$app"
print "Applied local icon to $app; the source tree was not modified."
