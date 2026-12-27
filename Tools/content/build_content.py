import json,re,os
D=os.path.dirname(os.path.abspath(__file__)); R=D+'/../../Packages/TiBaBaCore/Sources/TiBaBaCore/Resources'
K=dict(B='baby',O='organs',C='brain',S='senses',V='moves',M='body',Y='symptoms',T='tip',F='food',E='mood',P='partner')
W=[]
for l in open(D+'/weeks_a.txt').read().splitlines()+open(D+'/weeks_b.txt').read().splitlines():
    if not l.strip(): continue
    if l[0]=='#': n,t=l[2:].split(' ',1); W.append(dict(week=int(n),title=t)); continue
    assert l[1]==' ' and K[l[0]] not in W[-1],l; W[-1][K[l[0]]]=l[2:]
assert [w['week'] for w in W]==list(range(1,43)); assert all(len(w)==13 for w in W)
json.dump(W,open(R+'/weeks.json','w'),ensure_ascii=False,indent=0)
def table(f,keys):
    out=[]
    for l in open(D+'/'+f).read().splitlines():
        if l.strip() and l[0]!='#': p=[x.strip() for x in l.split('|')]; assert len(p)==len(keys),l; out.append(dict(zip(keys,p)))
    return out
for f,k in [('foods',['name','group','level','advice','ref','aliases']),('names',['name','sex','origin','meaning']),('articles',['id','section','icon','title','summary','body','ref']),('checklists',['list','group','title']),('tips',['from','to','text','ref'])]:
    if os.path.exists(D+f'/{f}.txt'):
        t=table(f+'.txt',k); print(f,len(t)); json.dump(t,open(R+f'/{f}.json','w'),ensure_ascii=False,indent=0)
