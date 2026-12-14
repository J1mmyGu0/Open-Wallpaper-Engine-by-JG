#!/bin/bash
set -euo pipefail

app_path='build/DerivedData/Build/Products/Release/Open Wallpaper Engine.app'
app_binary="$app_path/Contents/MacOS/Open Wallpaper Engine"
asset_name="$(python3 scripts/release_metadata.py | sed -n 's/^asset=//p')"
mkdir -p build/release

# Bundle attribution with the application, before generating its code signature.
cp LICENSE "$app_path/Contents/Resources/LICENSE.txt"
cp AUTHORS.md "$app_path/Contents/Resources/AUTHORS.md"
cp INSTALL-macOS.md "$app_path/Contents/Resources/INSTALL-macOS.md"
codesign --force --deep --sign - --timestamp=none \
  --entitlements 'Open Wallpaper Engine/Open_Wallpaper_Engine.entitlements' "$app_path"
codesign --verify --deep --strict --verbose=2 "$app_path"
lipo -verify_arch arm64 x86_64 "$app_binary"
python3 - "$app_path" <<'PY'
import json, plistlib, sys
from pathlib import Path
manifest = json.loads(Path('release.json').read_text())
app = Path(sys.argv[1])
info = plistlib.loads((app / 'Contents/Info.plist').read_bytes())
assert info['CFBundleShortVersionString'] == manifest['version']
assert str(info['CFBundleVersion']) == str(manifest['build'])
assert info['LSMinimumSystemVersion'] == '13.0'
assert (app / 'Contents/Resources/LICENSE.txt').is_file()
print('PASS: app version, build number, macOS minimum and license resources')
PY
ditto -c -k --sequesterRsrc --keepParent "$app_path" "build/release/$asset_name"
cp INSTALL-macOS.md build/release/
(
  cd build/release
  shasum -a 256 "$asset_name" INSTALL-macOS.md > SHA256SUMS.txt
  shasum -a 256 -c SHA256SUMS.txt
)

# Verify the downloadable archive, rather than only the build directory.
verify_directory="$(mktemp -d "${TMPDIR:-/tmp}/jg-release.XXXXXX")"
trap 'rm -rf "$verify_directory"' EXIT
ditto -x -k "build/release/$asset_name" "$verify_directory"
codesign --verify --deep --strict --verbose=2 "$verify_directory/Open Wallpaper Engine.app"
lipo -verify_arch arm64 x86_64 "$verify_directory/Open Wallpaper Engine.app/Contents/MacOS/Open Wallpaper Engine"
echo 'PASS: packaged app signature and both architectures verified after extraction'
