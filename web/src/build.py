import re
tpl = open('page.tpl.html', encoding='utf-8').read()
lib = open('package/dist/qrcode.js', encoding='utf-8').read()
app = open('app.js', encoding='utf-8').read()

def strip_block(text, open_m, close_m):
    return re.sub(re.escape(open_m) + r'[\s\S]*?' + re.escape(close_m) + r'\n?', '', text)

def build(t, a, pre):
    return (t.replace('/*__QRLIB__*/', lib)
             .replace('/*__PRECONFIG__*/', pre)
             .replace('/*__APPJS__*/', a))

app_prod = strip_block(app, '/*__MOCK_BEGIN__*/', '/*__MOCK_END__*/')
tpl_prod = strip_block(tpl, '<!--__MOCK_BEGIN__-->', '<!--__MOCK_END__-->')
tpl_prod = '\n'.join(l for l in tpl_prod.split('\n') if not l.startswith('.mockbar'))

assert '__MOCK_BEGIN__' not in app_prod and 'mockbar' not in app_prod, 'mock leaked into production app'
assert '<div class="mockbar"' not in tpl_prod, 'mockbar leaked into production template'
assert 'QS.get("mock")' not in app_prod, 'URL mock flip leaked into production'

open('pairing.html', 'w', encoding='utf-8').write(build(tpl_prod, app_prod, ''))
open('pairing.mock.html', 'w', encoding='utf-8').write(build(tpl, app, 'window.PAIR_CONFIG={mock:true};'))
print('built pairing.html (production, no mock) and pairing.mock.html (dev)')
