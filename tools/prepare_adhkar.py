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
batch_two = {2:'clothing', 3:'clothing', 4:'clothing', 5:'clothing',
             6:'purification', 7:'purification', 8:'purification', 9:'purification',
             12:'mosque', 13:'mosque', 14:'mosque', 15:'adhan'}
groups.update(batch_two)
contexts = {5:'عند لبس الثوب', 6:'عند لبس ثوب جديد',
            7:'لمن لبس ثوبًا جديدًا', 8:'لمن لبس ثوبًا جديدًا', 9:'عند خلع الثوب',
            10:'قبل دخول الخلاء', 11:'بعد الخروج من الخلاء',
            12:'قبل الوضوء', 13:'بعد الوضوء', 14:'بعد الوضوء', 15:'بعد الوضوء',
            19:'عند الذهاب إلى المسجد', 20:'عند دخول المسجد', 21:'عند الخروج من المسجد',
            22:'أثناء الأذان', 23:'عقب تشهّد المؤذّن',
            24:'بعد إجابة المؤذّن', 25:'بعد الأذان', 26:'بين الأذان والإقامة'}
instructions = {
    19:'جمع حصن المسلم ألفاظًا من روايات عدّة؛ ما بين المعقوفين من الزيادات المذكورة في الكتاب.',
    20:'يبدأ بالدخول بالرِّجل اليمنى.',
    21:'يبدأ بالخروج بالرِّجل اليسرى.',
    22:'يقول مثل ما يقول المؤذّن، إلا عند «حيَّ على الصلاة» و«حيَّ على الفلاح» فيقول ما يلي.',
    23:'يقول هذا الذكر عقب تشهّد المؤذّن.',
    24:'يصلّي على النبي ﷺ بعد الفراغ من إجابة المؤذّن.',
    25:'في حصن المسلم، تظهر الزيادة الأخيرة بين معقوفين لاختلاف الرواية.',
    26:'يدعو لنفسه بين الأذان والإقامة بما شاء؛ لم تُعيّن هنا صيغة للدعاء.',
}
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
        if chapter in batch_two:
            # The Arabic edition distinguishes instruction-only entries from recitations.
            assert len(parts) == (0 if no in {24, 26} else 1)
            assert all(p['count'] is None for p in parts)
            if no == 25:
                # The pinned data includes this ending without its variant brackets.
                text, sep, addition = parts[0]['arabic'].rpartition('، ')
                assert sep and addition.startswith('إِنَّكَ')
                parts[0]['arabic'] = f'{text}، [{addition}]'
        assert parts or (no in {24, 26} and instructions.get(no))
        for p in parts:
            if 'arabic' in p: assert p['arabic'] and all(c not in p['arabic'] for c in '\u202a\u202b\u202c\u202d\u202e')
        output['entries'].append({'number':no,'scope':scope,'parts':parts,'note':instructions.get(no) or notes.get(no),'variant':contexts.get(no) or variant_labels.get(variant['id'])})
output['entries'].sort(key=lambda e:e['number'])
Path('assets/adhkar/catalogue.json').write_text(json.dumps(output,ensure_ascii=False,indent=2)+'\n')
print(len(output['entries']), len({e['number'] for e in output['entries']}))
