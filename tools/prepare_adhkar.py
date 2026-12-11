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
prayer_positions = {
    16:'الاستفتاح بعد التكبير', 17:'في الركوع', 18:'عند الرفع من الركوع',
    19:'في السجود', 20:'بين السجدتين', 21:'في سجود التلاوة',
    22:'التشهّد', 23:'الصلاة على النبي ﷺ بعد التشهّد',
    24:'بعد التشهّد الأخير وقبل السلام',
}
groups.update({chapter: 'inPrayer' for chapter in prayer_positions})
option_ranges = [(27,32), (33,37), (41,47), (48,49), (50,51), (53,54), (55,65)]
optional_forms = {n for a,b in option_ranges for n in range(a,b+1)}
prayer_repeats = {31:[3,3,3,None],33:[3],41:[3]}
instructions.update({
    30:'ورد في استفتاح صلاة الليل.',
    32:'ورد في التهجّد. ما بين المعقوفين ألفاظ من روايات مختلفة؛ هذه صيغة النسخة المعروضة.',
    36:'الزيادة المعقوفة من رواية أخرى كما في حصن المسلم.',
    38:'يُقال حال الرفع من الركوع.',
    39:'حمدٌ بعد الرفع من الركوع.',
    40:'زيادة في الثناء بعد الرفع من الركوع؛ ليست خطوة لازمة بعد الذكر السابق.',
    59:'أورده حصن المسلم هنا قبل السلام؛ الحديث يذكر دُبُر كل صلاة.',
})
groups.update({26:'istikharah', 29:'sleep', 30:'sleep', 31:'sleep', 32:'witr', 33:'witr'})
contexts.update({112:'عند التقلّب ليلًا', 113:'عند الفزع في النوم',
                 114:'عند رؤيا تسرّ أو حلم يكره', 115:'بعد حلم يكره',
                 116:'قنوت الوتر', 117:'قنوت الوتر', 118:'قنوت الوتر',
                 119:'بعد السلام من الوتر'})
instructions.update({
    74:'بعد ركعتين من غير الفريضة. يُسمّي حاجته عند الإشارة إلى الأمر؛ التوضيح بين المعقوفين ليس من الدعاء.',
    112:'مما يُقال عند التقلّب في الليل، لا على أنه جزء لازم من أذكار ما قبل النوم.',
    114:'إن رأى ما يسرّه، لا يحدّث به إلا من يحب. وإن رأى ما يكره، ينفث عن يساره ثلاثًا، ويستعيذ بالله من الشيطان ومن شرّ ما رأى ثلاثًا، ولا يحدّث به أحدًا، ويتحوّل عن جنبه.',
    115:'وله أن يقوم فيصلّي. لم يُذكر دعاء بلفظ معيّن في هذا البند.',
    116:'ما بين المعقوفين زيادة من رواية أخرى كما في حصن المسلم.',
    118:'أورده حصن المسلم من أثر عمر بن الخطاب رضي الله عنه.',
    119:'يقول الذكر ثلاث مرات، ويرفع صوته ويمدّه في الثالثة. والجملة الأخيرة زيادة في رواية الدارقطني.',
})
optional_forms.update({74,116,117,118})
difficulty_chapters = {
    34:('distress','الهمّ والحزن'), 35:('distress','الكرب'),
    36:('protection','عند لقاء خصم أو ذي سلطان'), 37:('protection','عند الخوف من ظلم السلطان'),
    38:('protection','دعاء على العدو في سياق الحديث'), 39:('protection','عند الخوف من أذى قوم'),
    40:('faith','عند الشك في الإيمان'), 41:('distress','لقضاء الدَّين'),
    42:('faith','عند الوسوسة في الصلاة أو القراءة'), 43:('distress','عند تعسّر أمر'),
    44:('faith','عند الوقوع في ذنب'), 45:('faith','للاستعاذة من الشيطان ووسوسته'),
    46:('distress','عند نزول مكروه'),
}
groups.update({c: group for c, (group, _) in difficulty_chapters.items()})
instructions.update({
    124:'هذا آخر آية ٨٧ من سورة الأنبياء، بالرسم العثماني كما في المصحف.',
    128:'هذا آخر آية ١٧٣ من سورة آل عمران، بالرسم العثماني كما في المصحف.',
    129:'«فلان» في الدعاء موضع ذكر اسم الشخص.',
    130:'يُذكر الاسم موضع «فلان». أورده حصن المسلم من أثر ابن عباس، وفيه التكرار ثلاثًا.',
    133:'يستعيذ بالله ويقطع الاسترسال مع الوسوسة. لا يذكر هذا البند صيغة بعينها.',
    135:'يقرأ الآية الثالثة من سورة الحديد.',
    138:'يستعيذ بالله عند الوسوسة وينفث عن يساره ثلاثًا. في لفظ مسلم، العدد للنفث ولا تُعيَّن صيغة للاستعاذة.',
    140:'من أذنب ثم تطهّر وصلّى ركعتين واستغفر الله، جاء في الحديث أن الله يغفر له.',
    141:'الاستعاذة بالله من الشيطان.',
    142:'ذكر حصن المسلم الأذان في هذا الباب.',
    143:'قراءة القرآن والأذكار والأدعية الصحيحة.',
    144:'في الحديث: يحرص على ما ينفعه ويستعين بالله، وإذا أصابه شيء فلا يسترسل في قول «لو».',
})
care_chapters = {
    47:('family','التهنئة بالمولود والردّ عليها'), 48:('family','التعويذ للصغار'),
    49:('illness','عند زيارة المريض'), 50:('illness','فضل زيارة المريض'),
    51:('illness','عند اشتداد المرض ودنو الأجل'), 52:('bereavement','تلقين المحتضر'),
    53:('bereavement','عند المصيبة'), 54:('bereavement','عند إغماض الميت'),
    55:('funeral','الدعاء للميت في صلاة الجنازة'), 56:('funeral','الدعاء للطفل في صلاة الجنازة'),
    57:('bereavement','التعزية'), 58:('funeral','عند وضع الميت في القبر'),
    59:('funeral','بعد الدفن'), 60:('funeral','عند زيارة القبور'),
}
groups.update({c: group for c,(group,_) in care_chapters.items()})
care_variant_labels = {
    (160,'primary'):'الجنازة على طفل · صيغة قصيرة', (160,'alternative'):'الجنازة على طفل · صيغة أخرى',
    (162,'primary'):'التعزية · لفظ الحديث', (162,'alternative'):'التعزية · صيغة عن بعض أهل العلم',
}
instructions.update({
    145:'تهنئة وردّ ذكرهما أهل العلم، وليسا هنا لفظ حديث نبوي. يبدأ المهنّئ بالدعاء الأول، ويجيبه المهنَّأ بالثاني.',
    146:'اللفظ بالمثنّى كما ورد في الدعاء للحسن والحسين رضي الله عنهما.',
    148:'في الحديث: عند عيادة مريض لم يحضر أجله، يقول الدعاء سبع مرات.',
    149:'في الحديث بيان فضل عيادة المريض: يُغمر العائد بالرحمة، ويصلّي عليه سبعون ألف مَلَك إلى المساء أو الصباح بحسب وقت الزيارة. هذا خبر عن الفضل، وليس دعاءً للقراءة.',
    151:'مما قالت عائشة رضي الله عنها إن النبي ﷺ قاله في مرض وفاته.',
    153:'يُلقَّن المحتضر برفق كلمة التوحيد.',
    154:'تبدأ الصيغة بآخر آية ١٥٦ من سورة البقرة، ثم الدعاء كما في الحديث.',
    155:'يُذكر اسم المتوفّى موضع «فلان»؛ جاء في الحديث اسم أبي سلمة.',
    158:'يُذكر اسم المتوفّى موضع «فلان».',
    161:'ذكره حصن المسلم عن الحسن البصري.',
    164:'في الحديث: يُستغفر للميت ويُسأل له الثبات بعد دفنه. المعروض مثال للدعاء، لا لفظٌ لازم.',
})
optional_forms.update({156,157,158,159,160,161,162})
weather_chapters = {
    61:('weather','عند هبوب الريح'), 62:('weather','عند سماع الرعد'),
    63:('weather','دعاء الاستسقاء'), 64:('weather','عند نزول المطر'),
    65:('weather','بعد نزول المطر'), 66:('weather','عند طلب انصراف المطر عن موضع الضرر'),
    67:('fasting','عند رؤية الهلال'), 68:('fasting','عند الإفطار'),
    71:('food','دعاء الضيف لصاحب الطعام'), 72:('food','لمن سقاه أو عرض عليه الشراب'),
    73:('fasting','لأهل البيت بعد الإفطار عندهم'), 74:('fasting','إذا دُعي إلى طعام وهو صائم'),
    75:('fasting','إذا سابّه أحد وهو صائم'), 76:('food','عند رؤية أول الثمر'),
}
groups.update({c: group for c,(group,_) in weather_chapters.items()})
instructions.update({
    168:'أورده حصن المسلم عن عبد الله بن الزبير عند سماع الرعد، لا كدعاء مرفوع إلى النبي ﷺ.',
    170:'ورد الطلب ثلاث مرات في نص هذه الصيغة؛ لا يلزم تكرار النص المعروض ثلاث مرات أخرى.',
    177:'هذا الدعاء من قول عبد الله بن عمرو عند الإفطار كما في رواية ابن ماجه.',
    185:'إذا دُعي إلى طعام فليُجب؛ فإن كان صائمًا دعا لأهل الطعام، وإن كان مفطرًا أكل. لا يذكر هذا البند لفظًا معيّنًا للدعاء.',
    186:'في الصيغة المعروضة تكررت العبارة في النص نفسه.',
})
optional_forms.update({166,167,169,170,171,176,177})
social_chapters = {
    77:('social','تشميت العاطس والردّ'), 78:('social','إذا حمد الله عاطس غير مسلم'),
    79:('family','الدعاء للمتزوّج'), 80:('family','عند الزواج أو شراء بعير في سياق الحديث'),
    81:('family','قبل الجماع'), 82:('distress','عند الغضب'), 83:('distress','عند رؤية مبتلى'),
    84:('social','الاستغفار في المجلس'), 85:('social','كفّارة المجلس'),
    86:('social','ردّ الدعاء بالمغفرة'), 87:('social','لمن أسدى معروفًا'),
    88:('faith','الوقاية من فتنة الدجّال'), 89:('social','لمن قال أحبّك في الله'),
    90:('social','لمن عرض شيئًا من ماله'), 91:('social','لصاحب القرض عند سداده'),
    92:('faith','عند الخوف من الشرك'), 93:('social','ردّ الدعاء بالبركة'),
    94:('faith','عند التطيّر'),
}
groups.update({c: group for c,(group,_) in social_chapters.items()})
instructions.update({
    189:'يُقال هذا الجواب إذا حمد الله بعد عطاسه.',
    191:'ذكر الحديث هذا الدعاء في سياق الزواج، وذكر في سياقه التاريخي شراء أَمَة، وذكر الدعاء أيضًا عند شراء بعير.',
    194:'يُقال سرًّا، لا على مسمع من أصابته البلوى.',
    195:'ورد إحصاء هذا الذكر مائة مرة في مجلس واحد.',
    199:'ورد حفظ عشر آيات من أول سورة الكهف، وفي رواية من آخرها. ويُستعاذ من فتنة الدجّال بعد التشهّد الأخير؛ انظر أيضًا البندين ٥٥ و٥٦ في «داخل الصلاة».',
    202:'في أصل الرواية قاله المقترض للمُقرض بعد ردّ القرض، لا عند استلامه.',
    204:'المعروض ردٌّ بالمفرد. وفي أثر عائشة في حصن المسلم ورد الردّ على جماعة بلفظ الجمع.',
})
travel_contexts = {206:'عند ركوب وسيلة السفر',208:'عند دخول بلدة',209:'عند دخول السوق',210:'إذا عثرت وسيلة النقل',211:'دعاء المسافر لمن يودّعه',212:'دعاء المقيم للمسافر',213:'دعاء المقيم للمسافر',214:'عند الصعود والنزول في السفر',215:'دعاء المسافر عند السَّحَر',216:'عند النزول في منزل أثناء السفر',217:'عند الرجوع من الحج أو العمرة أو الغزو'}
groups.update({c:'travel' for c in range(95,106)})
instructions.update({
    206:'في النص حمدٌ وتكبيرٌ مكرّران كما في الرواية، وليس عدًّا إضافيًّا.',
    209:'أورده حصن المسلم من رواية في ذكر دخول السوق؛ اختلف أهل الحديث في ثبوتها.',
    214:'عن جابر رضي الله عنه: كانوا يكبّرون عند الصعود، ويسبّحون عند النزول.',
    217:'ثبت عن ابن عمر أن النبي ﷺ كان يكبّر ثلاثًا على كل مرتفع عند الرجوع من الحج أو العمرة أو الغزو، ثم يقول هذا الذكر.',
})
pilgrimage_chapters = {106:('daily',None),107:('praise','فضل الصلاة والسلام على النبي ﷺ'),
 108:('social','إفشاء السلام'),109:('social','ردّ تحية أهل الكتاب في الحديث'),
 110:('daily','عند سماع صياح الديك أو نهيق الحمار'),111:('daily','عند سماع نباح الكلاب ليلًا'),
 112:('social','الدعاء لمن وقع عليه سبّ'),113:('social','عند مدح شخص'),114:('social','عند سماع المدح'),
 115:('pilgrimage','التلبية في الحج والعمرة'),116:('pilgrimage','التكبير بمحاذاة الحجر الأسود'),
 117:('pilgrimage','بين الركن اليماني والحجر الأسود'),118:('pilgrimage','عند الصفا والمروة'),
 119:('pilgrimage','يوم عرفة'),120:('pilgrimage','عند المشعر الحرام بمزدلفة'),121:('pilgrimage','عند رمي الجمرات')}
groups.update({c:group for c,(group,_) in pilgrimage_chapters.items()})
instructions.update({
 219:'في الحديث: من صلى على النبي ﷺ مرةً صلى الله عليه بها عشرًا. العشر في بيان الأجر وليست عدّادًا للقراءة.',
 220:'يحث الحديث على الصلاة على النبي ﷺ، ويبيّن أنها تبلغه حيث كان المصلّي، وينهى عن اتّخاذ قبره عيدًا.',
 221:'في الحديث ذمّ ترك الصلاة على النبي ﷺ عند ذكره.',
 222:'في الحديث أن لله ملائكةً يبلّغون النبي ﷺ سلام أمته.',
 223:'في الحديث بيان ردّ النبي ﷺ السلام على من سلّم عليه.',
 224:'يحث الحديث على إفشاء السلام وجعله سببًا للمحبّة بين الناس.',
 225:'من قول عمّار رضي الله عنه: الإنصاف من النفس، وبذل السلام للعالم، والإنفاق مع قلّة المال.',
 226:'في الحديث الحثّ على إطعام الطعام والسلام على من تعرف ومن لا تعرف.',
 227:'ورد هذا الجواب في الحديث عند سلام أهل الكتاب.',
 228:'عند سماع صياح الديك يسأل الله من فضله؛ وعند سماع نهيق الحمار يستعيذ بالله من الشيطان. لم تُعيّن هنا صيغة.',
 229:'إذا سمع ليلًا نباح الكلاب أو نهيق الحمير استعاذ بالله. لا لفظ معيّن في هذا البند.',
 231:'يقول ذلك إن احتاج إلى المدح، ويذكر من الصفات ما يعلم؛ «فلانًا» موضع الاسم.',
 232:'ذكره حصن المسلم من آثار السلف، والعبارة المعقوفة زيادة في صيغة منقولة.',
 234:'في الرواية كبّر النبي ﷺ عند محاذاة الحجر في الطواف.',
 236:'يقرأ الآية ويقول «أبدأ بما بدأ الله به» عند الدنوّ من الصفا أول مرة. ثم عند الصفا والمروة يستقبل القبلة ويكبّر ويوحّد الله؛ يكرّر التهليل ثلاثًا، ويدعو بين المرّات. الدعاء الشخصي لا لفظ ثابت له هنا.',
 238:'في حديث جابر: يستقبل القبلة عند المشعر الحرام ويدعو الله ويكبّره ويهلّله ويوحّده حتى يسفر، ثم يدفع قبل طلوع الشمس. لا صيغة مركّبة ثابتة في البند.',
 239:'يكبّر مع كل حصاة. ورد الوقوف والدعاء بعد الجمرة الأولى والثانية دون الثالثة.',
})
quran = {4: [(3, 190, 200)], 70: [(112, 1, 4),(113, 1, 5),(114, 1, 6)],
         71: [(2,255,255)], 75: [(2,255,255)], 76: [(112,1,4),(113,1,5),(114,1,6)],
         99: [(112,1,4),(113,1,5),(114,1,6)], 100: [(2,255,255)], 101: [(2,285,286)],
         110: [(32,1,30),(67,1,30)], 135: [(57,3,3)]}
notes = {
    70:'في نسخة حصن المسلم: تُقرأ السور مرةً بعد الظهر والعصر والعشاء، وثلاثًا بعد الفجر والمغرب.',
    72:'بعد صلاتَي الفجر والمغرب.',73:'بعد السلام من صلاة الفجر.',
    76:'تُقرأ كلّ سورة ثلاث مرات.',92:'عشر مرات، أو مرة واحدة عند الكسل، كما ورد في حصن المسلم.',
    96:'مائة مرة في اليوم، وليس لكلٍّ من الصباح والمساء على حدة.',
    99:'قبل النوم: يجمع كفّيه وينفث فيهما ويقرأ الإخلاص والفلق والناس، ثم يمسح ما استطاع من جسده، ثلاث مرات.',
    104:'ذُكرت ثلاث مرات في إحدى الروايات، ولم يثبت العدد عند بعض المحدثين.',
    110:'قراءة سورة السجدة وسورة الملك قبل النوم.',
}
variant_labels = {'before-eating':'قبل الأكل','when-forgotten':'إذا نسي التسمية','food':'إذا رزقه الله طعامًا','milk':'إذا شرب لبنًا','outbound':'عند السفر','returning':'عند الرجوع من السفر','religion-life-outcome':'الاستخارة · ديني ومعاشي وعاقبة أمري','immediate-and-later':'الاستخارة · عاجل أمري وآجله','pleased':'إذا سرّه أمر','displeased':'إذا كره أمرًا'}
output = {'version':'0.0.5','entries':[]}
for item in catalogue['entries']:
    chapter = int(item['chapterId'].split('-')[-1])
    if chapter not in groups: continue
    no = int(item['sourceReference'])
    variants = item.get('variations', [{'id':'standard','steps':item.get('steps', [])}])
    for variant in variants:
        assert variant['id'] in {'standard','morning','evening',*variant_labels} or (no, variant['id']) in care_variant_labels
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
        if chapter in prayer_positions:
            assert [p['count'] for p in parts] == prayer_repeats.get(no, [None])
            if no in {35,43}:
                # Normalize the inconsistent vowel marks to the cited Muslim wording.
                parts[0]['arabic'] = 'سُبُّوحٌ، قُدُّوسٌ، رَبُّ الْمَلَائِكَةِ وَالرُّوحِ'
            if no == 50:
                text, sep, quote = parts[0]['arabic'].partition('﴿')
                assert sep and quote.endswith('﴾')
                parts[0]['arabic'] = text.rstrip()
                parts[0]['quranTail'] = [23,14,'فَتَبَارَكَ']
        if no == 74:
            assert parts[0]['arabic'].count('{{need}}') == 1
            parts[0]['arabic'] = parts[0]['arabic'].replace('{{need}}', '[يُسمّي حاجته]')
        if no == 119:
            assert [p['count'] for p in parts] == [3, None]
        if chapter in difficulty_chapters:
            if no == 138:
                # The Arabic report counts the light spitting, not a fixed phrase.
                assert [p['count'] for p in parts] == [3]
                parts = []
            elif no in {124,128}:
                assert [p['count'] for p in parts] == [None]
                tail = [21,87,'لَّآ إِلَٰهَ'] if no == 124 else [3,173,'حَسْبُنَا']
                parts = [{'arabic':'', 'quranTail':tail, 'count':None}]
            else:
                expected = [] if no in {133,140,141,142,143} else [3 if no == 130 else None]
                assert [p['count'] for p in parts] == expected
                if no == 136:
                    text = parts[0]['arabic']
                    assert text.count('بِفَضْلِكِ') == 1
                    parts[0]['arabic'] = text.replace('بِفَضْلِكِ', 'بِفَضْلِكَ')
        note = instructions.get(no) or notes.get(no)
        if chapter in care_chapters:
            assert [p['count'] for p in parts] == ({145:[None,None], 148:[7], 149:[]}.get(no, [None]))
            if no == 145:
                parts[0]['label'] = 'المهنّئ'
                parts[1]['label'] = 'ردّ المهنَّأ'
            if no == 154:
                prefix, sep, prayer = parts[0]['arabic'].partition('، ')
                assert sep and prayer.startswith('اللَّهُمَّ')
                parts = [{'arabic':'', 'quranTail':[2,156,'إِنَّا لِلَّهِ'], 'count':None}, {'arabic':prayer, 'count':None}]
            if no == 155:
                assert parts[0]['arabic'].count('لِـ{{deceasedName}}') == 1
                parts[0]['arabic'] = parts[0]['arabic'].replace('لِـ{{deceasedName}}','لِفُلَانٍ')
            if no == 162:
                note = ('اللفظ الأخير خطاب لمؤنث؛ يُراعى المخاطَب عند التعزية.' if variant['id']=='primary'
                        else 'صيغة تعزية ذكرها بعض أهل العلم، وليست لفظ حديث نبوي.')
        if chapter in weather_chapters:
            assert [p['count'] for p in parts] == ([] if no == 185 else [None])
        if chapter in social_chapters:
            expected = {188:[None,None,None],195:[100],199:[]}.get(no,[None])
            assert [p['count'] for p in parts] == expected
            if no == 188:
                for part,label in zip(parts, ['العاطس','مَن سمعه','ردّ العاطس']):
                    part['label'] = label
        if no in {206,207}:
            assert all(p['count'] is None for p in parts)
            before, mark, rest = parts[0]['arabic'].partition('﴿')
            _, endmark, after = rest.partition('﴾')
            assert mark and endmark and before and after
            before = before.strip().lstrip('(').rstrip('، ')
            after = after.lstrip('، (').rstrip(')')
            parts = ([{'arabic':before,'count':None},
                      {'arabic':'','quranTail':[43,13,'سُبْحَٰنَ',14],'count':None},
                      {'arabic':after,'count':None}] + parts[1:])
            if no == 207 and variant['id'] == 'returning':
                parts[-1]['label'] = 'زيادة عند الرجوع'
        if no == 209:
            text = parts[0]['arabic']
            assert text.count('لاِ يَمُوتُ') == 1
            parts[0]['arabic'] = text.replace('لاِ يَمُوتُ','لَا يَمُوتُ')
        if no == 214:
            assert not parts
            parts = [{'arabic':'اللَّهُ أَكْبَرُ','count':None,'label':'عند الصعود'},
                     {'arabic':'سُبْحَانَ اللَّهِ','count':None,'label':'عند النزول'}]
        if no == 217:
            parts.insert(0, {'arabic':'اللَّهُ أَكْبَرُ، اللَّهُ أَكْبَرُ، اللَّهُ أَكْبَرُ','count':None,'label':'التكبير على المرتفع'})
        if chapter in pilgrimage_chapters:
            incoming = {**{i:[] for i in [*range(219,227),228,229,234,238,239]},236:[None,None]}.get(no,[None])
            assert [part['count'] for part in parts] == incoming
            if no in {234,239}:
                parts = [{'arabic':'اللَّهُ أَكْبَرُ','count':None}]
            if no == 235:
                parts = [{'arabic':'','quranTail':[2,201,'رَبَّنَآ'],'count':None}]
            if no == 236:
                parts = [{'arabic':'','quranTail':[2,158,'إِنَّ','ٱللَّهِ'],'count':None,'label':'عند الدنوّ من الصفا'},
                         {'arabic':'أَبْدَأُ بِمَا بَدَأَ اللَّهُ بِهِ','count':None},
                         {'arabic':'لَا إِلَهَ إِلَّا اللَّهُ، اللَّهُ أَكْبَرُ','count':None,'label':'عند الصفا والمروة'},
                         {'arabic':'لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ، لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ، أَنْجَزَ وَعْدَهُ، وَنَصَرَ عَبْدَهُ، وَهَزَمَ الْأَحْزَابَ وَحْدَهُ','count':3,'label':'التهليل؛ يدعو بين المرّات'}]
        assert parts or (no in {24, 26, 114, 115, 133, 138, 140, 141, 142, 143, 149, 185, 199, *range(219,227), 228, 229, 238} and note)
        for p in parts:
            if 'arabic' in p: assert (p['arabic'] or 'quranTail' in p) and all(c not in p['arabic'] for c in '\u202a\u202b\u202c\u202d\u202e')
        output['entries'].append({'number':no,'scope':scope,'parts':parts,'note':note,'variant':pilgrimage_chapters.get(chapter,(None,None))[1] or travel_contexts.get(no) or social_chapters.get(chapter,(None,None))[1] or weather_chapters.get(chapter,(None,None))[1] or care_variant_labels.get((no,variant['id'])) or care_chapters.get(chapter,(None,None))[1] or prayer_positions.get(chapter) or difficulty_chapters.get(chapter, (None,None))[1] or contexts.get(no) or variant_labels.get(variant['id'])})
        if no in optional_forms or no == 40:
            output['entries'][-1]['optional'] = True
output['entries'].sort(key=lambda e:e['number'])
Path('assets/adhkar/catalogue.json').write_text(json.dumps(output,ensure_ascii=False,indent=2)+'\n')
print(len(output['entries']), len({e['number'] for e in output['entries']}))
