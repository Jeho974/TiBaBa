"""Résume les relevés de `sample` : ce qui occupe l’app, fil principal d’abord. Usage : python3 Tools/stacks.py fichiers"""
import re,sys
line=re.compile(r'^([ +!:|]*)(\d+) (.+)$'); noisy=re.compile(r'\((dyld|dyld_sim|libdispatch|libsystem_pthread|CoreFoundation|GraphicsServices|UIKitCore)')
def threads(path):
    out=[]
    for l in open(path,errors='replace'):
        if l.startswith('Total number in stack'): break
        m=line.match(l.rstrip())
        if not m: continue
        d,n,t=len(m[1]),int(m[2]),m[3]
        if t.startswith('Thread_'): out.append((t,[]))
        elif out: out[-1][1].append((d,n,t))
    return out
def heaviest(rows):
    """Suit à chaque niveau l’appel le plus fréquent."""
    way=[]; i=0
    while i<len(rows):
        d=rows[i][0]; level=[]
        for j in range(i,len(rows)):
            if rows[j][0]<d: break
            if rows[j][0]==d: level.append(j)
        k=max(level,key=lambda j:rows[j][1]); way.append(rows[k]); i=k+1
        if i>=len(rows) or rows[i][0]<=d: break
    return way
for p in sys.argv[1:]:
    print('==',p.split('/')[-1])
    for name,rows in threads(p):
        main='main-thread' in name; way=heaviest(rows)
        if not way or (not main and re.search(r'mach_msg|workq|semwait|kevent|__psynch|wait',way[-1][2])): continue
        keep=[w for w in way if not noisy.search(w[2])]; keep=(keep if len(keep)<=(22 if main else 9) else keep[:4]+keep[-(18 if main else 5):])+([way[-1]] if way[-1] not in keep else [])
        print(' ',name[:90]); [print('    ',n,re.sub(r' \+ \d.*','',t).replace('  (in ',' (')[:150]) for _,n,t in keep]
