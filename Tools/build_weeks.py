"""Construit les 42 modèles animables et leurs illustrations. Usage : python3 Tools/build_weeks.py 1-42 [usdz,hero] [dossier d'essai]"""
import sys,os,math,time,numpy as np,bpy
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import sculpt,rig,mend_skin,build_baby as bb
from preview import reset,obj,light,cam,world
from sculpt import Field,rot
R3=np.array; TRIS=12500
OUT=bb.OUT; ASSETS=bb.ASSETS
def simple(name,col,rough=.4,alpha=1,sss=.2):
    m=bpy.data.materials.new(name); m.use_nodes=True; b=m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value=(*col,1); b.inputs['Roughness'].default_value=rough; b.inputs['Alpha'].default_value=alpha
    b.inputs['Subsurface Weight'].default_value=sss; b.inputs['Subsurface Radius'].default_value=(.8,.35,.35); b.inputs['Subsurface Scale'].default_value=.05; return m
def decimate(o,n):
    import bmesh
    b=bmesh.new(); b.from_mesh(o.data); bmesh.ops.remove_doubles(b,verts=b.verts,dist=.0008); bmesh.ops.dissolve_degenerate(b,edges=b.edges,dist=.0008); bmesh.ops.triangulate(b,faces=[x for x in b.faces if len(x.verts)>3]); b.to_mesh(o.data); b.free(); o.data.polygons.foreach_set('use_smooth',[True]*len(o.data.polygons))
    bpy.context.view_layer.objects.active=o; k=len(o.data.polygons)
    if k>n: d=o.modifiers.new('d','DECIMATE'); d.ratio=n/k; bpy.ops.object.modifier_apply(modifier='d')
def arrays(me):
    v=np.zeros(len(me.vertices)*3); me.vertices.foreach_get('co',v); e=np.zeros(len(me.edges)*2,int); me.edges.foreach_get('vertices',e); f=np.array([p.vertices[:] for p in me.polygons]) ; return v.reshape(-1,3),e.reshape(-1,2),f
def export(path):
    os.makedirs(os.path.dirname(path),exist_ok=True)
    bpy.ops.wm.usd_export(filepath=path,export_animation=False,export_materials=True,generate_preview_surface=True,export_textures_mode='NEW',export_armatures=True,only_deform_bones=False,convert_orientation=True,export_global_forward_selection='NEGATIVE_Z',export_global_up_selection='Y',export_lights=False,export_cameras=False,triangulate_meshes=True)
def baby(week,what,out,assets,low):
    v,f=sculpt.sculpt(week,.0075); C=(v.min(0)+v.max(0))/2; S=1/np.linalg.norm(v-C,axis=1).max(); bb.outward(v,f)
    to=lambda p: bb.pose(np.atleast_2d(p),C,S); inv=lambda p: R3([-p[0],-p[1],p[2]])/S+C
    if 'hero' in what:
        s=reset(); o=obj(to(v),f); bb.paint(o,week,v); o.data.materials.append(bb.skinmat(week,True)); objs=[o]
        if week<10: cv,cf=bb.cord(week,True); c=obj(to(cv),cf); c.data.materials.append(bb.cordmat()); objs.append(c)
        for x in objs: x.rotation_euler=(0,0,math.radians(50))
        shoot(s,assets,week,low)
    if 'usdz' not in what: return
    s=reset(); o=obj(to(v),f,'bebe'); bb.paint(o,week,v); o.select_set(True); decimate(o,TRIS)
    lids=rig.slit(o.data,inv,week) if week>=rig.EYES else {}
    bpy.context.view_layer.objects.active=o; bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.smart_project(angle_limit=math.radians(72),island_margin=.004); bpy.ops.object.mode_set(mode='OBJECT')
    m=bb.skinmat(week,False); o.data.materials.append(m); img=bpy.data.images.new(f'peau{week:02d}',768,768); t=m.node_tree.nodes.new('ShaderNodeTexImage'); t.image=img; m.node_tree.nodes.active=t
    s.cycles.samples=6; s.cycles.use_denoising=False; bpy.ops.object.bake(type='EMIT',margin=8)
    tmp=out+'/../bake'; os.makedirs(tmp,exist_ok=True); jpg=f'{tmp}/peau{week:02d}.jpg'; s.render.image_settings.quality=82; img.filepath_raw=jpg; img.file_format='JPEG'; img.save(quality=82)
    m2=simple('peau',(1,1,1),.45); t2=m2.node_tree.nodes.new('ShaderNodeTexImage'); t2.image=bpy.data.images.load(jpg); m2.node_tree.links.new(t2.outputs[0],m2.node_tree.nodes['Principled BSDF'].inputs['Base Color'])
    o.data.materials.clear(); o.data.materials.append(m2); o.data.color_attributes.remove(o.data.color_attributes['teinte'])
    bv,e,bf=arrays(o.data); sv=np.column_stack([-bv[:,0],-bv[:,1],bv[:,2]])/S+C; names,W=rig.weights(week,sv,e,lids); parts=[o]
    def extra(verts,faces,mats,idx=None,uv=None):
        x=obj(to(verts),R3(faces) if len({len(q) for q in faces})==1 else faces_np(faces),'x'); [x.data.materials.append(k) for k in mats]
        if idx: x.data.polygons.foreach_set('material_index',idx)
        l=x.data.uv_layers.new(name=o.data.uv_layers[0].name)
        if uv is not None: l.data.foreach_set('uv',uv.ravel())
        w=np.zeros((len(verts),len(names))); w[:,names.index('tete')]=1; parts.append(x); return w
    WW=[W]
    if week>=rig.EYES:
        H,R=rig.frame(week); mats=[simple('oeil',(.92,.89,.88),.2),simple('iris',(.21,.26,.32),.15),simple('pupille',(.015,.012,.02),.08)]
        for q in (-1,1): bv2,bf2,bm=rig.ball(H+R@R3([q*.130,.270,-.056]),.0765,R@R3([q*.05,1,-.06])); WW.append(extra(bv2,bf2,mats,bm))
    if week>=28:
        png=f'{tmp}/duvet.png'
        if not os.path.exists(png): rig.hairtex(png)
        hv,hf,huv=rig.hair(sv,bf,week); uvl=huv[hf.ravel()].reshape(-1,3,2); sp=np.ptp(uvl[:,:,0],axis=1)>1.5; uvl[sp,:,0]=np.where(uvl[sp,:,0]<0,uvl[sp,:,0]+3,uvl[sp,:,0])
        hm=simple('duvet',(1,1,1),.6); ti=hm.node_tree.nodes.new('ShaderNodeTexImage'); ti.image=bpy.data.images.load(png); hb=hm.node_tree.nodes['Principled BSDF']; hm.node_tree.links.new(ti.outputs[0],hb.inputs['Base Color']); hm.node_tree.links.new(ti.outputs[1],hb.inputs['Alpha'])
        WW.append(extra(hv,hf,[hm],None,uvl))
    for x in parts: x.select_set(True)
    bpy.context.view_layer.objects.active=o; bpy.ops.object.join(); A=np.vstack(WW); assert len(A)==len(o.data.vertices),(len(A),len(o.data.vertices))
    for i,n in enumerate(names):
        g=o.vertex_groups.new(name=n); q=np.round(A[:,i],3)
        for val in np.unique(q[q>0]): g.add(np.nonzero(q==val)[0].tolist(),float(val),'REPLACE')
    J=rig.joints(week); ad=bpy.data.armatures.new('squelette'); ao=bpy.data.objects.new('squelette',ad); bpy.context.scene.collection.objects.link(ao); bpy.ops.object.select_all(action='DESELECT'); ao.select_set(True); bpy.context.view_layer.objects.active=ao
    bpy.ops.object.mode_set(mode='EDIT')
    for n,(p,piv,*_) in J.items():
        b=ad.edit_bones.new(n); h=to(piv)[0]; b.head=h; b.tail=h+[0,0,.05]; b.roll=0
        if p: b.parent=ad.edit_bones[p]; b.use_connect=False
    bpy.ops.object.mode_set(mode='OBJECT'); o.parent=ao; mod=o.modifiers.new('a','ARMATURE'); mod.object=ao
    cv,cf=bb.cord(week); pv,pf=bb.placenta(week); bb.outward(cv,cf); bb.outward(pv,pf)
    pl=obj(to(pv),pf,'placenta'); pl.data.materials.append(simple('placenta',(.62,.20,.20),.35)); decimate(pl,2600); c=obj(to(cv),cf,'cordon'); c.data.materials.append(simple('cordon',(.86,.66,.64),.35)); decimate(c,2600)
    if low and 'pose' in what: test_pose(o,ao,week,out)
    export(f'{out}/bebe-{week:02d}.usdz'); mend_skin.mend(f'{out}/bebe-{week:02d}.usdz')
def faces_np(faces):
    class L(list):
        def tolist(s): return [tuple(map(int,q)) for q in s]
    return L(faces)
def test_pose(o,ao,week,out):
    """Contrôle visuel de la déformation : yeux ouverts, membres bougés."""
    s=bpy.context.scene; s.render.engine='CYCLES'; s.cycles.samples=16; s.cycles.use_denoising=True; s.render.resolution_x=s.render.resolution_y=560; world((.55,.40,.42),.9); light((-2.6,-3,3),170,1.6,(1,.92,.86)); light((3.2,1.6,1.6),160,1.6,(1,.6,.5)); s.render.film_transparent=False
    H,_=rig.frame(week); 
    for name,mv in [('repos',0),('bouge',1)]:
        for b in ao.pose.bones:
            b.rotation_mode='XYZ'; n=b.name; k=mv*{'paupiere_g':(-24,0,0),'paupiere_d':(-24,0,0),'tete':(4,9,0),'bras_g':(-7,0,3),'avantbras_g':(-8,0,0),'main_g':(10,0,0),'doigts_g':(-25,0,0),'doigts_d':(-25,0,0),'jambe_g':(24,0,0),'cuisse_g':(-8,0,0),'pied_g':(14,0,0),'bras_d':(-8,0,0)}.get(n,(0,0,0)) if mv else (0,0,0)
            b.rotation_euler=[math.radians(a) for a in k]
        for vn,loc,tg,le in [('corps',(-3.4,-5,.5),(0,0,0),95),('visage',(-.9,-3.6,.75),(0,-.1,.42),105)]:
            cam(loc,tg,le); s.render.filepath=f'{out}/essai-{week:02d}-{name}-{vn}.png'; bpy.ops.render.render(write_still=True)
    for b in ao.pose.bones: b.rotation_euler=(0,0,0)
def shoot(s,assets,week,low):
    s.render.film_transparent=True; s.render.resolution_x=s.render.resolution_y=360 if low else 620; s.cycles.samples=12 if low else 36
    world((.55,.33,.34),.55); light((-2.6,-3,3),170,1.6,(1,.92,.86)); light((3.2,1.6,1.6),230,1.6,(1,.55,.48)); light((-3,2.2,-.5),110,2,(.95,.55,.75)); light((0,-3,-3),30,3,(1,.72,.75)); cam((0,-6.2,.9),(0,0,-.02),100)
    d=f'{assets}/bebe-{week:02d}.imageset'; os.makedirs(d,exist_ok=True); s.render.image_settings.color_mode='RGBA'; s.render.filepath=d+'/b.png'; bpy.ops.render.render(write_still=True); bb.grade(d+'/b.png')
    open(d+'/Contents.json','w').write('{"images":[{"idiom":"universal","filename":"b.png"}],"info":{"author":"xcode","version":1},"properties":{"compression-type":"lossy"}}')
# --- 1 à 5 SA : de l'ovocyte au sac gestationnel, schémas en coupe ---
def cut(F,c,s,lo): F.cap(R3([c[0],-3.,c[2]]) if False else R3([0,-2.2+lo,0]),R3([0,-2.2+lo,.001]),2.2,2.2,.03,'sub')
def cells(F,c,r,n,s,k=.03,cond=lambda p:True):
    for i in range(n):
        z=1-2*(i+.5)/n; a=i*2.39996; q=math.sqrt(1-z*z); p=R3([q*math.cos(a),q*math.sin(a),z])
        if cond(p): F.ell(R3(c)+p*r,[s]*3,k)
def early(week):
    """Liste (nom, sommets, faces, matière). La face avant est vers -y dans Blender."""
    out=[]; B=((-1.15,)*3,(1.15,)*3); h=.014
    def part(name,fn,mat,h=h):
        F=Field(*B,h); fn(F); v,f=F.mesh(); bb.outward(v,f); out.append((name,v,f,mat))
    open_=lambda F,y: F.cap([0,-3+y,-.0],[0,-3+y,.001],3,3,.02,'sub')      # retire tout ce qui est devant y
    rose=lambda n='tissu',c=(.80,.36,.38),r=.45,a=1: simple(n,c,r,a,.3)
    if week==1:
        def wall(F): F.ell([0,0,0],[1,.94,.96],.05); F.ell([0,0,0],[.80,.76,.78],.03,op='sub'); cells(F,[0,0,0],.82,150,.075,.03); open_(F,-.12)
        part('follicule',wall,rose())
        part('cellules',lambda F:cells(F,[-.30,.18,-.16],.36,90,.085,.03),rose('cellules',(.95,.72,.62)))
        part('ovocyte',lambda F:F.ell([-.30,.02,-.16],[.29,.29,.29],.03),rose('ovocyte',(.98,.86,.74),.3))
    if week==2:
        def corona(F): cells(F,[0,0,0],.80,230,.105,.02); cells(F,[0,0,0],.92,90,.075,.02); F.ell([0,0,0],[.70]*3,.02,op='sub'); open_(F,-.16)
        part('corona',corona,rose('corona',(.93,.62,.56)))
        def zona(F): F.ell([0,0,0],[.68]*3,.02); F.ell([0,0,0],[.585]*3,.01,op='sub'); open_(F,-.14)
        part('zone',zona,rose('zone',(.99,.86,.78),.25)); part('ovocyte',lambda F:F.ell([0,0,0],[.545]*3,.03),rose('ovocyte',(.98,.80,.66),.3)); part('noyau',lambda F:F.ell([.16,-.44,.10],[.17,.15,.17],.03),rose('noyau',(.72,.30,.40)))
    if week==3:
        def shell(F): cells(F,[0,0,0],.80,170,.135,.05); F.ell([0,0,0],[.76]*3,.05,op='sub'); open_(F,-.10)
        part('trophoblaste',shell,rose('trophoblaste',(.95,.68,.60)))
        def icm(F):
            r=np.random.RandomState(2)
            for i in range(26): F.ell(R3([-.34,.02,.34])+r.normal(0,.13,3),[.135]*3,.03)
            open_(F,-.32)
        part('bouton',icm,rose('bouton',(.80,.30,.42)))
    if week==4:
        def wall(F):
            F.ell([0,.12,0],[1.05,.80,1.0],.05); F.ell([0,-.05,.12],[.56,.56,.56],.06,op='sub'); r=np.random.RandomState(5)
            for i in range(60): a=r.uniform(0,6.28); q=r.uniform(.68,.98); F.ell([q*math.cos(a),-.18+r.uniform(-.05,.05),q*math.sin(a)*.95],[.07,.05,.07],.05,op='sub' if i%3 else 'add')
            open_(F,-.24)
        part('muqueuse',wall,rose('muqueuse',(.72,.26,.30),.55))
        def shell(F): cells(F,[0,-.02,.12],.44,110,.085,.04); F.ell([0,-.02,.12],[.42]*3,.03,op='sub'); open_(F,-.14)
        part('trophoblaste',shell,rose('trophoblaste',(.96,.72,.62))); part('disque',lambda F:F.ell([0,.02,.33],[.22,.18,.075],.03),rose('disque',(.80,.32,.44))); part('vesicule',lambda F:F.ell([0,.02,.08],[.20,.18,.17],.03),rose('vesicule',(.99,.82,.52),.3))
    if week==5:
        def wall(F):
            F.ell([0,.06,0],[1.05,.92,.96],.05); r=np.random.RandomState(4)
            for i in range(110): z=r.uniform(-1,1); a=r.uniform(0,6.28); q=math.sqrt(1-z*z); F.ell([q*math.cos(a)*.98,abs(q*math.sin(a))*.88,z*.92],[.10]*3,.05)
            F.ell([0,.0,0],[.80,.74,.72],.04,op='sub'); open_(F,-.10)
        part('sac',wall,rose('sac',(.78,.32,.35),.5)); part('vesicule',lambda F:F.ell([-.26,.05,-.10],[.27,.26,.26],.03),rose('vesicule',(.99,.82,.54),.3))
        def disc(F):
            F.path([[.02,.02,.30],[.20,-.03,.20],[.33,-.04,.02],[.34,-.02,-.16]],[.10,.105,.095,.055],.05); F.cap([-.05,.05,.05],[.24,0,.05],.05,.06,.05)
            for i in range(6): F.ell([.27+.095*math.sin(i*.4+.6),-.10,.20-i*.062],[.03,.035,.020],.015)
        part('embryon',disc,rose('embryon',(.96,.62,.56),.35)); part('pedicule',lambda F:F.path([[.10,.05,-.02],[.02,.40,.12],[-.10,.66,.20]],[.06,.05,.08],.03),rose('pedicule',(.86,.60,.58)))
    return out
def small(week,what,out,assets,low):
    P=early(week); allv=np.vstack([p[1] for p in P]); C=(allv.min(0)+allv.max(0))/2; S=1/np.linalg.norm(allv-C,axis=1).max()
    s=bpy.context.scene; tot=sum(len(p[2]) for p in P); objs=[]
    for n,v,f,m in P: o=obj((v-C)*S,f,'bebe' if False else n); o.data.materials.append(m); decimate(o,max(900,int(15000*len(f)/tot))); objs.append(o)
    if 'usdz' in what: export(f'{out}/bebe-{week:02d}.usdz')
    if 'hero' in what: 
        for o in objs: o.rotation_euler=(0,0,math.radians(18))
        shoot(s,assets,week,low)
if __name__=='__main__':
    a=sys.argv[1]; W=range(int(a.split('-')[0]),int(a.split('-')[1])+1) if '-' in a else [int(x) for x in a.split(',')]
    what=sys.argv[2].split(',') if len(sys.argv)>2 else ['usdz','hero']; low=len(sys.argv)>3; out=sys.argv[3] if low else OUT; assets=sys.argv[3]+'/art' if low else ASSETS
    for w in W:
        t=time.time()
        if w<6: reset(); small(w,what,out,assets,low)
        else: baby(w,what,out,assets,low)
        print('fini',w,round(time.time()-t),flush=True)
