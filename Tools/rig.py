"""Squelette, paupières, yeux et duvet du bébé. Tout est calculé à partir des repères de sculpt.py.
Les os pointent tous vers le haut : leurs axes locaux sont ceux de RealityKit (x côté, y haut, z avant)."""
import math,numpy as np,bpy,bmesh
import sculpt
from sculpt import rot,lerp
R3=np.array
LID=[(-.066,.008),(-.040,-.007),(-.010,-.014),(.022,-.013),(.052,-.005),(.078,.009)]      # ligne de la fente, comme dans sculpt.head
EYES=26                                                                                      # âge à partir duquel les paupières peuvent s'ouvrir
def unit(v): v=R3(v,float); return v/np.linalg.norm(v)
def frame(week):
    q=sculpt.pose(week); R=rot('x',q['tilt'])@rot('y',q['turn']); return q['head'],R
def joints(week):
    """nom -> (parent, pivot, segment a, segment b, rayon)"""
    if week<10:
        g,I,H,hs=sculpt.embryo_frame(week); J={}
        J['corps']=(None,I((0,-.12,-.40),(0,-.12,-.46)),I((0,-.16,-.45),(0,-.14,-.52)),I((0,-.10,-.14),(0,-.08,-.18)),.19)
        J['tete']=('corps',I((0,-.08,.04),(0,-.09,.04)),H+R3([0,.05,0])*hs,H+R3([0,.12,-.08])*hs,.28*hs)
        for i,q in enumerate((-1,1)):
            n='gd'[i]; sh,el,wr,hp,kn,an=sculpt.embryo_limbs(week,q)
            J['bras_'+n]=('corps',sh,sh*.4+el*.6,el,.055); J['avantbras_'+n]=('bras_'+n,el,el*.5+wr*.5,wr+R3([-q*.02,.07,.01]),.045)
            J['cuisse_'+n]=('corps',hp,hp*.4+kn*.6,kn,.06); J['jambe_'+n]=('cuisse_'+n,kn,kn*.5+an*.5,an+R3([-q*.01,.07,-.01]),.045)
        return J
    p=sculpt.params(week); q0=sculpt.pose(week); B=q0['B']; P=q0['P']; th=p['thick']; w=.80+.20*th; sp=q0['spine']; J={}
    J['corps']=(None,sp[3],sp[2]+P(0,.03,0),sp[4]+P(0,.05,0),.215*w*B)
    J['torse']=('corps',sp[2],sp[0]+P(0,.02,-.05),sp[2]+P(0,.05,.03),.205*w*B)
    H,R=frame(week); J['tete']=('torse',H+R3([0,-.12,-.22]),H+R3([0,.02,.05]),H+R3([0,.10,-.08]),.335)
    for i,(q,hd,up) in enumerate([(-1,(.70,.10,.66),(-.20,.96,.05)),(1,(-.92,.20,.22),(.12,.95,.25))]):
        n='gd'[i]; sh,el,wr=q0['shoulder'][i],q0['elbow'][i],q0['wrist'][i]; d=unit(hd); u=R3(up,float); u=unit(u-d*(u@d)); s=B*.98*(.92+.08*th)
        J['bras_'+n]=('torse',sh,sh*.75+el*.25,el,.078*th*B); J['avantbras_'+n]=('bras_'+n,el,el*.85+wr*.15,wr,.060*th*B)
        J['main_'+n]=('avantbras_'+n,wr,wr+d*.05*s,wr+d*.11*s,.045*s); k=wr+d*.125*s; J['doigts_'+n]=('main_'+n,k,k+d*.03*s-u*.005*s,k+d*.05*s-u*.055*s,.040*s)
        hp,kn,an=q0['hip'][i],q0['knee'][i],q0['ankle'][i]; fd=unit([-q*.42,.90,-.02])
        J['cuisse_'+n]=('corps',hp,hp*.65+kn*.35,kn,.105*th*B); J['jambe_'+n]=('cuisse_'+n,kn,kn*.85+an*.15,an,.074*th*B); J['pied_'+n]=('jambe_'+n,an,an+fd*.01-R3([0,0,.03])*B,an+fd*.17*B-R3([0,0,.045])*B,.045*B)
        if week>=EYES: e=H+R@R3([q*.130,.270,-.056]); J['paupiere_'+n]=('tete',e,None,None,0)
    return J
def seg(v,a,b):
    d=b-a; t=np.clip(((v-a)@d)/max(d@d,1e-9),0,1); return np.linalg.norm(v-a-t[:,None]*d,axis=1)
def weights(week,v,edges,lids):
    J=joints(week); names=list(J); W=np.zeros((len(v),len(names)))
    for i,n in enumerate(names):
        if J[n][2] is not None: W[:,i]=np.exp(-(seg(v,J[n][2],J[n][3])-J[n][4])/.018)
    W/=W.sum(1,keepdims=True)+1e-12; e=np.asarray(edges); deg=np.bincount(e.ravel(),minlength=len(v))[:,None]
    for _ in range(8):
        A=np.zeros_like(W); np.add.at(A,e[:,0],W[e[:,1]]); np.add.at(A,e[:,1],W[e[:,0]]); W=W*.4+.6*A/np.maximum(deg,1)
    for n,w in lids.items(): i=names.index(n); W*=(1-w)[:,None]; W[:,i]+=w
    low=np.sort(W,axis=1)[:,-4][:,None] if W.shape[1]>4 else 0; W=np.where(W<low,0,W); W[W<.01]=0; return names,W/W.sum(1,keepdims=True)
def slit(me,inv,week):
    """Découpe la fente des paupières et renvoie le poids de chaque paupière supérieure. `inv` : repère Blender -> sculpture."""
    H,R=frame(week); X=np.array([p[0] for p in LID]); Z=np.array([p[1] for p in LID])
    bm=bmesh.new(); bm.from_mesh(me); out={}
    def loc(co): return R.T@(inv(R3(co))-H)
    for i,q in enumerate((-1,1)):
        f=lambda p: p[2]+.056-np.interp(q*p[0]-.130,X,Z)                       # hauteur au-dessus de la fente
        near=lambda p,m=0: -.070+m<q*p[0]-.130<.080-m and p[1]>.27 and abs(p[2]+.056)<.10
        L={v:loc(v.co) for v in bm.verts}; cut=[]
        for e in list(bm.edges):
            a,b=e.verts
            if not (near(L[a]) and near(L[b])): continue
            fa,fb=f(L[a]),f(L[b])
            if fa*fb<0 and abs(fa)+abs(fb)<.08: ne,nv=bmesh.utils.edge_split(e,a,fa/(fa-fb)); cut.append(nv)
        cs=set(cut); se=[]
        for fc in {fc for v in cut for fc in v.link_faces}:
            vs=[v for v in fc.verts if v in cs]
            if len(vs)==2 and not bm.edges.get(vs):
                nf,l=bmesh.utils.face_split(fc,vs[0],vs[1]); se.append(l.edge)
        assert len(se)>5,('fente',week,len(se))
        bmesh.ops.split_edges(bm,edges=se)
    bmesh.ops.triangulate(bm,faces=[x for x in bm.faces if len(x.verts)>3])
    bm.verts.index_update(); bm.verts.ensure_lookup_table(); n=len(bm.verts); P=np.array([loc(v.co) for v in bm.verts])
    for i,q in enumerate((-1,1)):
        x=q*P[:,0]-.130; h=P[:,2]+.056-np.interp(x,X,Z); front=P[:,1]>.262
        up=np.array([np.mean([ (R.T@(inv(R3(fc.calc_center_median()))-H))[2]+.056-np.interp(q*(R.T@(inv(R3(fc.calc_center_median()))-H))[0]-.130,X,Z) for fc in v.link_faces])>0 if front[k] and abs(h[k])<.004 and abs(x[k])<.1 and v.link_faces else h[k]>0 for k,v in enumerate(bm.verts)])
        side=np.clip(1-((x-.004)/.064)**2,0,1)**.8; t=np.clip(h/.090,0,1); out['paupiere_'+'gd'[i]]=np.where(front&up,side*(1-t*t*(3-2*t)),0)
    bm.to_mesh(me); bm.free(); me.update(); return out
def ball(c,r,fwd,n=11,m=24):
    """Globe : blanc, iris et pupille selon l'angle avec le regard."""
    f=unit(fwd); a=unit(np.cross(f,[0,0,1])); b=np.cross(a,f); V=[c+f*r]; F=[]; M=[]; T=np.radians([19,41]+list(np.linspace(54,180,n)))
    for t in T:
        for j in range(m): p=2*math.pi*j/m; V.append(c+r*(math.cos(t)*f+math.sin(t)*(math.cos(p)*a+math.sin(p)*b)))
    for j in range(m): F.append((0,1+j,1+(j+1)%m)); M.append(2)
    for i in range(len(T)-1):
        for j in range(m): F.append((1+i*m+j,1+(i+1)*m+j,1+(i+1)*m+(j+1)%m,1+i*m+(j+1)%m)); M.append(1 if i==0 else 0)
    V=np.array(V); g=F[5]; nrm=np.cross(V[g[1]]-V[g[0]],V[g[2]]-V[g[0]])
    if nrm@(V[g[0]]-c)<0: F=[x[::-1] for x in F]
    return V,F,M
def hairtex(path):
    from PIL import Image; rng=np.random.RandomState(7); H,W=160,320; a=np.zeros((H,W))
    for _ in range(3600):
        u=rng.uniform(0,W); v0=rng.uniform(-.1,.92); l=rng.uniform(.10,.30); s=rng.uniform(-26,26); al=rng.uniform(.25,.75)*(1-max(0,v0+l*.5)**2.2)
        for t in np.linspace(0,1,60): y=(v0+l*t)*H; x=int(u+s*t)%W
        ys=((v0+l*np.linspace(0,1,70))*H).astype(int); xs=((u+s*np.linspace(0,1,70)).astype(int))%W; k=(ys>=0)&(ys<H); a[ys[k],xs[k]]=np.maximum(a[ys[k],xs[k]],al*np.sin(np.linspace(.35,3.1,70))[k])
    from scipy.ndimage import gaussian_filter
    a=np.clip(gaussian_filter(a,.6,mode='wrap')*1.6,0,1); fade=np.clip((1-np.linspace(0,1,H))/.35,0,1)[:,None]; a*=fade
    Image.fromarray(np.dstack([np.full((H,W,3),235,'uint8'),(a*31).round().astype('uint8')*8])).save(path,optimize=True)
def hair(v,f,week):
    """Coque de duvet posée sur le cuir chevelu, avec sa projection."""
    H,R=frame(week); P=(v-H)@R; c=R3([0,-.10,.30]); d=P-R3([0,-.045,.03]); r=np.linalg.norm(d,axis=1); u=d/r[:,None]; crown=unit([0,-.42,.90]); ang=np.degrees(np.arccos(np.clip(u@crown,-1,1)))
    az=np.arctan2(u[:,0],u[:,1]); lim=100-30*np.clip(np.cos(az),0,1)-12*np.exp(-((np.abs(az)-1.5)/.35)**2); k=ang/lim; ok=(k<1.02)&(P[:,2]>-.20)&(np.abs(P[:,0])<.345)
    fs=f[ok[f].all(1)]; used=np.unique(fs); mp=-np.ones(len(v),int); mp[used]=np.arange(len(used)); return v[used]+((u[used]*.007)@R.T),mp[fs],np.column_stack([az[used]/(2*math.pi)*3,np.clip(1-k[used],.012,.988)])
