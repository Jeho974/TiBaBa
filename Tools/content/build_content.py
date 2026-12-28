"""Convertit les contenus rédigés (*.txt) en JSON embarqué, avec des contrôles stricts.
Usage : python3 Tools/content/build_content.py"""
import json, re, os, glob, sys, unicodedata, difflib
D = os.path.dirname(os.path.abspath(__file__)); C = D + '/../../Packages/TiBaBaCore/Sources/TiBaBaCore'; R = C + '/Resources'
CHECKED = '2026-12-28'; VALIDATION = 'Non relu par un professionnel de santé'
REFS = set(re.findall(r'\.init\("([a-z0-9]+)", ', open(C + '/Sources.swift').read()))

def lines(f): return [l for l in open(f).read().splitlines() if l.strip()]
def glue(v, k=''):
    """Un nombre et son unité ne sont jamais séparés en fin de ligne."""
    if isinstance(v, dict): return {a: glue(b, a) for a, b in v.items()}
    if isinstance(v, list): return [glue(b, k) for b in v]
    return re.sub(r'(?<=\d) (?=(°C|%|h|min|kg|g|cm|mm|ml)(?![\w]))', '\u00a0', v) if isinstance(v, str) and k not in ('keywords', 'aliases', 'id') else v
def write(name, data):
    json.dump(glue(data), open(f'{R}/{name}.json', 'w'), ensure_ascii=False, indent=0); print(name, len(data))
def table(f, keys):
    out = []
    for l in lines(f):
        if l[0] == '#': continue
        p = [x.strip() for x in l.split('|')]; assert len(p) == len(keys), (f, len(p), l[:120]); out.append(dict(zip(keys, p)))
    return out
def ref(r, where): assert r in REFS, (r, where); return r
def key(t): return re.sub(r'[^a-z0-9 ]', ' ', unicodedata.normalize('NFD', t.lower()).encode('ascii', 'ignore').decode())

# Fiches des 42 semaines
K = dict(B='baby', O='organs', C='brain', S='senses', V='moves', M='body', Y='symptoms', T='tip', F='food', E='mood', P='partner'); W = []
for l in lines(D + '/weeks_a.txt') + lines(D + '/weeks_b.txt'):
    if l[0] == '#': n, t = l[2:].split(' ', 1); W.append(dict(week=int(n), title=t)); continue
    assert l[1] == ' ' and K[l[0]] not in W[-1], l; W[-1][K[l[0]]] = l[2:]
assert [w['week'] for w in W] == list(range(1, 43)) and all(len(w) == 13 for w in W); write('weeks', W)

for f, k in [('foods', ['name', 'group', 'level', 'advice', 'ref', 'aliases']), ('names', ['name', 'sex', 'origin', 'meaning']), ('checklists', ['list', 'group', 'title'])]: write(f, table(f'{D}/{f}.txt', k))

# 294 conseils : sept par semaine, un seul par jour, aucun doublon ni quasi-doublon
T = dict(P='prevention', B='bienetre', R='preparation', A='alimentation', O='organisation', C='couple', D='administratif'); tips = []; week = 0; n = 7
for l in lines(D + '/tips.txt'):
    if re.fullmatch(r'# \d+', l): assert n == 7, week; week += 1; n = 0; assert int(l[2:]) == week; continue
    if l[0] == '#': continue
    t, x, r = [p.strip() for p in l.split(' | ')]; n += 1; tips.append(dict(week=week, day=n, theme=T[t], text=x, ref=ref(r, l)))
assert len(tips) == 294 and n == 7
keys = [set(w for w in key(t['text']).split() if len(w) > 3) for t in tips]; close = 0
for i in range(294):
    for j in range(i):
        same = len(keys[i] & keys[j]) / max(1, min(len(keys[i]), len(keys[j])))
        if same >= .6: close += 1; print('conseils trop proches :', tips[i]['text'], '<>', tips[j]['text'])
assert not close; write('tips', tips)

# Bibliothèque
A = []
for f in sorted(glob.glob(D + '/articles/*.txt')):
    for a in table(f, ['id', 'section', 'icon', 'title', 'summary', 'body', 'refs', 'keywords', 'periods']):
        a['refs'] = [ref(r, a['id']) for r in a['refs'].split(',')]; a['periods'] = a['periods'].split(','); assert all(re.fullmatch(r'g([1-9]|[1-3]\d|4[0-2])-([1-9]|[1-3]\d|4[0-2])|n\d+-\d+', p) for p in a['periods']), a['id']
        words = len(a['body'].split()); assert words >= 75 and a['body'].count('¶') >= 3, (a['id'], words)
        a.update(checked=CHECKED, validation=VALIDATION); A.append(a)
order = ['1er trimestre', '2e trimestre', '3e trimestre', 'Développement', 'Symptômes et inconforts', 'Alimentation', 'Toxoplasmose et infections', 'Sommeil', 'Activité physique', 'Santé mentale', 'Échographies', 'Examens médicaux', 'Prématurité', 'Grossesses multiples', 'Préparation', 'Accouchement', 'Péridurale', 'Césarienne', 'Allaitement', 'Biberons', 'Post-partum', 'Santé du nouveau-né', 'Vaccination', 'Deuxième parent', 'Congés', 'CAF, Assurance maladie et CGSS', 'La Réunion']
A.sort(key=lambda a: order.index(a['section'])); assert len({a['id'] for a in A}) == len({a['title'] for a in A}) == len(A) >= 200
bodies = [set(w for w in key(a['body']).split() if len(w) > 4) for a in A]
for i in range(len(A)):
    for j in range(i):
        if len(bodies[i] & bodies[j]) / min(len(bodies[i]), len(bodies[j])) > .55: sys.exit(f"articles trop proches : {A[i]['id']} et {A[j]['id']}")
write('articles', A); print('mots par article : min', min(len(a['body'].split()) for a in A), 'moyenne', sum(len(a['body'].split()) for a in A) // len(A))

V = table(D + '/vaccines.txt', ['id', 'name', 'protects', 'kind', 'months', 'note', 'ref'])
for v in V: v['months'] = [int(m) for m in v['months'].split(',') if m]; ref(v['ref'], v['id'])
write('vaccines', V)
E = table(D + '/exams.txt', ['id', 'title', 'window', 'detail', 'fromDay', 'toDay'])
for e in E: e.update(fromDay=int(e['fromDay']), toDay=int(e['toDay']))
write('exams', E)
O = table(D + '/organs.txt', ['organ', 'from', 'title', 'text', 'ref'])
for o in O: o['from'] = int(o['from']); ref(o['ref'], o['title'])
write('organs', O)
S = table(D + '/sizes.txt', ['kind', 'from', 'to', 'name', 'art', 'length'])
for s in S: s.update({'from': int(s['from']), 'to': int(s['to'])})
for k in ('fruit', 'legume', 'animal'): assert sorted(w for s in S if s['kind'] == k for w in range(s['from'], s['to'] + 1)) [-38:] == list(range(5, 43)), k
write('sizes', S)
# Galerie d’échographies : repères produits par Tools/echo.py avec les images
if os.path.exists(D + '/echoes.json'):
    X = json.load(open(D + '/echoes.json')); [ref(x['ref'], x['id']) for x in X]; write('echoes', X)
