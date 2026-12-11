"""Extract the audited morning/evening chapter from pinned OpenDua data.
Run: python3 tools/prepare_adhkar.py /path/to/catalogue.json
"""
import hashlib
import json
from pathlib import Path
import sys

raw = Path(sys.argv[1]).read_bytes()
assert hashlib.sha256(raw).hexdigest() == '3178b3d06c4248e25454f762b36814480c40c34a76558542e756eeab3c3d15f8'
catalogue = json.loads(raw)
assert catalogue['dataVersion'] == '0.0.5'
# Chapter headings are not per-entry guidance: checked against Hisn al-Muslim
# numbers as indexed by Sunnah.com. No duplicate target for #96 (daily).
scopes = {93: 'morning', 94: 'morning', 95: 'morning', 96: 'daily', 97: 'evening'}
counts = {76: 3, 80: 4, 82: 3, 83: 7, 86: 3, 87: 3, 91: 100, 92: 10,
          93: 100, 94: 3, 96: 100, 97: 3, 98: 10}
output = {'version': '0.0.5', 'entries': []}
for item in catalogue['entries']:
    if item['chapterId'] != 'chapter-000027':
        continue
    no = int(item['sourceReference'])
    for variant in item['variations']:
        steps = [s for s in variant['steps'] if s['type'] == 'recitation']
        assert len(steps) == 1 and len(steps[0]['items']) == 1
        data = steps[0]['items'][0]
        assert counts.get(no) == data.get('times')
        assert variant['id'] in {'standard','morning','evening'}
        scope = scopes.get(no, 'both') if variant['id'] == 'standard' else variant['id']
        text = data['dua']['arabic']
        # The app takes verses from its verified Tanzil file, not the catalogue's
        # alternative Quran spelling. This asset keeps the source Arabic intact.
        assert text and all(c not in text for c in '\u202a\u202b\u202c\u202d\u202e')
        output['entries'].append({'number':no, 'scope':scope, 'arabic':text, 'count':data.get('times'),
                                  'source': f'https://sunnah.com/hisn:{no}'})
assert len(output['entries']) == 30
Path('assets/adhkar/morning-evening.json').write_text(json.dumps(output, ensure_ascii=False, indent=2)+'\n')
