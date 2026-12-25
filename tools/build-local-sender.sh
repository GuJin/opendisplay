#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
base="${OPENDISPLAY_RESOURCE_APP:-/Applications/OpenDisplay.app}/Contents"
app="${1:?Provide a new destination ending in .app}"
[[ "$app" == /*.app && ! -e "$app" && -f "$base/Resources/Assets.car" ]] || exit 1
[[ "$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$base/Info.plist")" == 1.37.1 ]]
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
out="$tmp/OpenDisplay Local.app/Contents"
mkdir -p "$out/MacOS" "$out/Resources"
swiftc -O -D LOCAL_USB_SENDER -swift-version 5 -target arm64-apple-macos14.0 -import-objc-header Mac/OpenSidecarMac-Bridging-Header.h -parse-as-library -module-name OpenDisplayLocal Mac/*.swift Shared/*.swift -o "$out/MacOS/OpenDisplayLocal"
cp "$base/Resources/"{AppIcon.icns,Assets.car} "$out/Resources/"
cp LICENSE "$out/Resources/LICENSE"
python3 - "$base/Info.plist" "$out/Info.plist" <<'PY'
import sys,plistlib
with open(sys.argv[1],'rb') as f: p=plistlib.load(f)
p={k:v for k,v in p.items() if not k.startswith(('SU','DT','BuildMachine'))}
p.update(CFBundleIdentifier='com.peetzweg.opensidecar.mac.debug',CFBundleExecutable='OpenDisplayLocal',CFBundleDisplayName='OpenDisplay Local', CFBundleName='OpenDisplay Local')
with open(sys.argv[2],'wb') as f: plistlib.dump(p,f)
PY
codesign --force --sign - --requirements '=designated => identifier "com.peetzweg.opensidecar.mac.debug"' "$tmp/OpenDisplay Local.app"
codesign --verify --deep --strict "$tmp/OpenDisplay Local.app"
ditto "$tmp/OpenDisplay Local.app" "$app"
