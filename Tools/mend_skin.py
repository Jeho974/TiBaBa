"""Répare la texture de peau des modèles exportés : les pixels partagés par deux surfaces reprennent la teinte voisine, le fond noir est rempli.
Usage : python3 Tools/mend_skin.py fichier.usdz [...]"""
import sys,os,shutil,zipfile,tempfile,numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt,binary_dilation
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from pxr import Usd,UsdGeom,UsdShade,Sdf
def spans(U,N):
    """Pixels couverts par chaque face, avec leurs coordonnées barycentriques."""
    P=np.column_stack([U[...,0].ravel()*N-.5,(1-U[...,1].ravel())*N-.5]).reshape(-1,3,2)
    for i,t in enumerate(P):
        x0,y0=np.maximum(np.floor(t.min(0)-1).astype(int),0); x1,y1=np.minimum(np.ceil(t.max(0)).astype(int)+2,N); D=(t[1,0]-t[0,0])*(t[2,1]-t[0,1])-(t[1,1]-t[0,1])*(t[2,0]-t[0,0])
        if x1<=x0 or y1<=y0 or abs(D)<1e-9: continue
        X,Y=np.meshgrid(np.arange(x0,x1),np.arange(y0,y1)); b=((X-t[0,0])*(t[2,1]-t[0,1])-(Y-t[0,1])*(t[2,0]-t[0,0]))/D; c=((t[1,0]-t[0,0])*(Y-t[0,1])-(t[1,1]-t[0,1])*(X-t[0,0]))/D; yield i,Y,X,np.stack([1-b-c,b,c],-1)
def mend(path):
    with tempfile.TemporaryDirectory() as d:
        with zipfile.ZipFile(path) as z: names=z.namelist(); z.extractall(d)
        skin=[n for n in names if 'peau' in n]
        if not skin: return 0
        a=np.array(Image.open(f'{d}/{skin[0]}').convert('RGB'))
        s=Usd.Stage.Open(f'{d}/{names[0]}'); mesh=next(UsdGeom.Mesh(p) for p in s.Traverse() if p.IsA(UsdGeom.Mesh) and 'bebe' in p.GetName())
        n=np.array(mesh.GetFaceVertexCountsAttr().Get()); uv=np.array(UsdGeom.PrimvarsAPI(mesh).GetPrimvar('st').ComputeFlattened()); start=np.r_[0,np.cumsum(n)[:-1]]; ok=n==3
        subs=UsdGeom.Subset.GetAllGeomSubsets(mesh)
        if subs:
            keep=np.zeros(len(n),bool)
            for g in subs:
                m=UsdShade.MaterialBindingAPI(g.GetPrim()).ComputeBoundMaterial()[0]
                if m and 'peau' in m.GetPrim().GetName(): keep[np.array(g.GetIndicesAttr().Get())]=True
            ok&=keep
        L=start[ok][:,None]+np.arange(3); U=uv[L]; V=np.array(mesh.GetFaceVertexIndicesAttr().Get())[L]; X3=np.array(mesh.GetPointsAttr().Get(),float); N=a.shape[0]
        c=np.zeros((N*2,N*2),int); near=np.zeros((N,N),bool)
        for _,y,x,b in spans(U,N*2): c[y,x]+=(b>1e-4).all(-1)
        twice=c.reshape(N,2,N,2).max((1,3))>1; near=binary_dilation(twice,iterations=2); black=a.max(2)<40; f=a.astype(float)
        i=distance_transform_edt(black,return_distances=False,return_indices=True); f=f[i[0],i[1]]
        # Teinte de chaque sommet, lue hors des zones partagées, puis propagée de proche en proche.
        q=np.clip(np.floor(np.stack([1-U[...,1],U[...,0]],-1)*N).astype(int),0,N-1); fine=~binary_dilation(twice|black,iterations=2)[q[...,0],q[...,1]]
        T=np.zeros((len(X3),3)); W=np.zeros(len(X3)); np.add.at(T,V[fine],f[q[...,0],q[...,1]][fine]); np.add.at(W,V[fine],1)
        # Les surfaces cachées ne teintent pas les surfaces visibles.
        tree=BVHTree.FromPolygons(X3.tolist(),V.tolist()); C=X3[V].mean(1); G=np.cross(X3[V[:,1]]-X3[V[:,0]],X3[V[:,2]]-X3[V[:,0]]); G/=np.linalg.norm(G,axis=1)[:,None]+1e-12
        rng=np.random.RandomState(1); B=rng.normal(size=(24,3)); B/=np.linalg.norm(B,axis=1)[:,None]
        hit=np.zeros(len(V),bool); hit[[k for k,y,x,b in spans(U,N) if (near[y,x]&(b>-.05).all(-1)).any()]]=True
        ring=np.isin(V,np.unique(V[hit])).any(1); free=np.zeros(len(V))
        for k in np.nonzero(ring)[0]:
            r=[g if g@G[k]>0 else -g for g in B]; free[k]=np.mean([tree.ray_cast(Vector(C[k]+G[k]*2e-3),Vector(g))[0] is None for g in r])
        dark=np.ones(len(X3),bool); dark[V[~ring]]=False; dark[V[ring&(free>.25)]]=False
        T[dark]=0; W[dark]=0; known=W>0; T[known]/=W[known][:,None]
        E=np.vstack([V[:,[0,1]],V[:,[1,2]],V[:,[2,0]]]); E=np.vstack([E,E[:,::-1]])
        for _ in range(60):
            e=E[~known[E[:,0]]&known[E[:,1]]]
            if not len(e): break
            S=np.zeros_like(T); H=np.zeros(len(T)); np.add.at(S,e[:,0],T[e[:,1]]); np.add.at(H,e[:,0],1); g=H>0; T[g]=S[g]/H[g][:,None]; known|=g
        best=np.full((N,N),-1.)
        for k,y,x,b in spans(U,N):
            if not hit[k]: continue
            m=near[y,x]&(b>-.05).all(-1)&(free[k]>best[y,x])
            if m.any(): f[y[m],x[m]]=b[m]@T[V[k]]; best[y[m],x[m]]=free[k]
        del mesh,s; Image.fromarray(f.clip(0,255).astype(np.uint8)).save(f'{d}/{skin[0]}',quality=84)
        tmp=f'{d}/sortie.usdz'; z=Sdf.ZipFileWriter.CreateNew(tmp)
        for x in names: z.AddFile(f'{d}/{x}',x)
        z.Save(); del z; shutil.copyfile(tmp,path); return int(twice.sum())
if __name__=='__main__':
    for p in sys.argv[1:]: print(os.path.basename(p),mend(p),'pixels partagés repris',flush=True)
