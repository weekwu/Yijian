"""Validate the actual bundled offline artwork pack."""
import hashlib
import json
import sys
from pathlib import Path
root = Path(sys.argv[1])
items = json.loads((root / 'manifest.json').read_text())
assert len(items) == 50
assert len({i['objectID'] for i in items}) == 50
assert len({i['sha256'] for i in items}) == 50
for item in items:
    assert item['isPublicDomain'] is True and item['license'] == 'CC0 1.0'
    assert item['culture'] == 'China' and item['classification'] == 'Paintings'
    assert item['objectURL'].startswith('https://www.metmuseum.org/')
    data = (root / item['file']).read_bytes()
    assert data.startswith(b'\xff\xd8') and data.endswith(b'\xff\xd9')
    assert len(data) == item['bytes']
    assert hashlib.sha256(data).hexdigest() == item['sha256']
assert {p.name for p in root.glob('*.jpg')} == {i['file'] for i in items}
print(f'PASS: 50 unique offline JPEGs, provenance, byte counts and SHA-256; {sum(i["bytes"] for i in items):,} bytes')
