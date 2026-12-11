"""Extract audited Hisn al-Muslim chapters from pinned OpenDua data."""
import hashlib
import json
from pathlib import Path
import sys

raw = Path(sys.argv[1]).read_bytes()
assert hashlib.sha256(raw).hexdigest() == '3178b3d06c4248e25454f762b36814480c40c34a76558542e756eeab3c3d15f8'
catalogue = json.loads(raw)
assert catalogue['dataVersion'] == '0.0.5'
scopes = {93: 'morning', 94: 'morning', 95: 'morning', 96: 'daily', 97: 'evening'}
morning_counts = {76: 3, 80: 4, 82: 3, 83: 7, 86: 3, 87: 3, 91: 100, 92: 10,
                  93: 100, 94: 3, 96: 100, 97: 3, 98: 10}
groups = {1: 'waking', 10: 'home', 11: 'home', 25: 'prayer', 27: 'both',
          28: 'sleep', 69: 'food', 70: 'food', 96: 'travel'}
quran = {4: [(3, 190, 200)], 70: [(112, 1, 4),(113, 1, 5),(114, 1, 6)],
         71: [(2,255,255)], 75: [(2,255,255)], 76: [(112,1,4),(113,1,5),(114,1,6)],
         99: [(112,1,4),(113,1,5),(114,1,6)], 100: [(2,255,255)], 101: [(2,285,286)],
         110: [(32,1,30),(67,1,30)]}
notes = {
    70:'في نسخة حصن المسلم: تُقرأ السور مرةً بعد الظهر والعصر والعشاء، وثلاثًا بعد الفجر والمغرب.',
    72:'بعد صلاتَي الفجر والمغرب.',73:'بعد السلام من صلاة الفجر.',
    76:'تُقرأ كلّ سورة ثلاث مرات.',92:'عشر مرات، أو مرة واحدة عند الكسل، كما ورد في حصن المسلم.',
    96:'مائة مرة في اليوم، وليس لكلٍّ من الصباح والمساء على حدة.',
    99:'قبل النوم: يجمع كفّيه وينفث فيهما ويقرأ الإخلاص والفلق والناس، ثم يمسح ما استطاع من جسده، ثلاث مرات.',
    104:'ذُكرت ثلاث مرات في إحدى الروايات، ولم يثبت العدد عند بعض المحدثين.',
    110:'قراءة سورة السجدة وسورة الملك قبل النوم.',
}
variant_labels = {'before-eating':'قبل الأكل','when-forgotten':'إذا نسي التسمية','food':'إذا رزقه الله طعامًا','milk':'إذا شرب لبنًا','outbound':'عند السفر','returning':'عند الرجوع من السفر'}
output = {'version':'0.0.5','entries':[]}
for item in catalogue['entries']:
    chapter = int(item['chapterId'].split('-')[-1])
    if chapter not in groups: continue
    no = int(item['sourceReference'])
    variants = item.get('variations', [{'id':'standard','steps':item.get('steps', [])}])
    for variant in variants:
        assert variant['id'] in {'standard','morning','evening',*variant_labels}
        scope = scopes.get(no, groups[chapter]) if variant['id'] not in {'morning','evening'} else variant['id']
        items = [i for s in variant['steps'] if s['type']=='recitation' for i in s['items']]
        parts = [{'arabic':i['dua']['arabic'],'count':i.get('times')} for i in items]
        if chapter == 27:
            assert len(parts) == 1 and parts[0]['count'] == morning_counts.get(no)
        if no in quran:
            parts = [{'quran': quran[no],'count':parts[0]['count'] if parts else None}]
        if no == 67:
            # Both Arabic and English reference editions give this as a single
            # passage with no fixed repeat, unlike this OpenDua field.
            assert [p['count'] for p in parts] == [3,None]
            parts = [{'arabic': '، '.join(p['arabic'] for p in parts), 'count': None}]
        assert parts
        for p in parts:
            if 'arabic' in p: assert p['arabic'] and all(c not in p['arabic'] for c in '\u202a\u202b\u202c\u202d\u202e')
        output['entries'].append({'number':no,'scope':scope,'parts':parts,'note':notes.get(no),'variant':variant_labels.get(variant['id'])})
output['entries'].sort(key=lambda e:e['number'])
Path('assets/adhkar/catalogue.json').write_text(json.dumps(output,ensure_ascii=False,indent=2)+'\n')
print(len(output['entries']), len({e['number'] for e in output['entries']}))
