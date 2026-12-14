"""Check source registration and structured resources without Xcode."""
from pathlib import Path
import json
import re
import plistlib
import xml.etree.ElementTree as ET

root = Path(__file__).resolve().parents[1]
project = (root / 'Open Wallpaper Engine.xcodeproj/project.pbxproj').read_text(encoding='utf-8')
definitions = re.findall(r'^\t\t([A-F0-9]{24})(?: /\*.*?\*/)? = ', project, re.M)
assert len(definitions) == len(set(definitions)), 'Duplicate Xcode object identifiers'
for source in (root / 'Open Wallpaper Engine').rglob('*.swift'):
    assert f'/* {source.name} in Sources */' in project, f'Unregistered source: {source}'
    assert f'path = {source.name};' in project or re.search(
        rf'path = "(?:[^"\n]*/)?{re.escape(source.name)}";', project), f'Missing file reference: {source}'
for path in (root / 'Open Wallpaper Engine').rglob('*.xcstrings'):
    json.loads(path.read_text(encoding='utf-8'))
for path in root.glob('*.plist'):
    plistlib.loads(path.read_bytes())
plistlib.loads((root / 'Open Wallpaper Engine/Open_Wallpaper_Engine.entitlements').read_bytes())
for path in (root / 'Open Wallpaper Engine.xcodeproj').rglob('*.xcscheme'):
    ET.parse(path)
print('PASS: Swift source registration, unique Xcode IDs, JSON, plist, and shared scheme XML')
