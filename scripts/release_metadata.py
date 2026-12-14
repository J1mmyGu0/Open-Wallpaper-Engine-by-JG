"""Validate the release manifest and emit safe GitHub Actions outputs."""
from pathlib import Path
import json
import os
import re

root = Path(__file__).resolve().parents[1]
manifest = json.loads((root / 'release.json').read_text(encoding='utf-8'))
tag, version = manifest['tag'], manifest['version']
assert re.fullmatch(r'\d+\.\d+\.\d+', version), 'Invalid app version'
assert re.fullmatch(r'v' + re.escape(version) + r'(?:-[A-Za-z0-9]+(?:\.[A-Za-z0-9]+)*)?', tag), 'Invalid release tag'
assert isinstance(manifest['build'], int) and manifest['build'] > 0, 'Invalid build number'
assert isinstance(manifest['prerelease'], bool), 'prerelease must be boolean'
assert manifest['prerelease'] == ('-' in tag), 'Tag and preview status disagree'
assert '\n' not in manifest['title'] and '\r' not in manifest['title'], 'Invalid title'
notes = f'releases/{tag}.md'
assert (root / notes).is_file(), 'Release notes are missing'
outputs = {
    **manifest,
    'prerelease': str(manifest['prerelease']).lower(),
    'notes': notes,
    'asset': f'Open-Wallpaper-Engine-{tag}-macOS-universal.zip',
}
lines = '\n'.join(f'{key}={value}' for key, value in outputs.items()) + '\n'
if os.environ.get('GITHUB_OUTPUT'):
    with open(os.environ['GITHUB_OUTPUT'], 'a', encoding='utf-8') as output:
        output.write(lines)
print(lines, end='')
