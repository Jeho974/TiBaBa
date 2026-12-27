"""Construit les modèles USDZ et les rendus 2D du bébé. Usage : python3 build_baby.py 12,16 [usdz,hero]"""
import sys,os,math,numpy as np,bpy
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import sculpt; from preview import reset,obj,light,cam,world
from sculpt import spline
ROOT=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT=ROOT+'/App/Resources/Baby'; ASSETS=ROOT+'/Shared/Resources/BabyArt.xcassets'
def cord(week,hero=False):
    """Cordon : du nombril vers le côté, puis derrière le corps (illustrations de 6 à 9 SA) ou jusqu'au placenta (3D)."""
    if week<10:
        P=[(0,.10,-.22),(-.02,.24,-.29),(-.10,.36,-.36)]+([(-.27,.34,-.52),(-.36,.10,-.66),(-.30,-.20,-.70),(-.10,-.34,-.62)] if hero else [(-.32,.32,-.58),(-.40,.04,-.68),(-.66,-.06,-.62),(-.92,-.04,-.42)]); R=.027
    else:
        B=sculpt.params(week)['body']; P=[np.array(p)*B for p in [(0,.10,-.42),(-.02,.27,-.40),(-.10,.44,-.33)]+[(-.34,.46,-.36),(-.52,.26,-.52),(-.80,.06,-.58),(-1.05,.0,-.50),(-1.25/B,-.02,-.40/B)]]; R=.030
    c=spline(P,150); T=np.gradient(c,axis=0); T/=np.linalg.norm(T,axis=1)[:,None]
    N=np.cross(T,[0.3,.2,1.]); N/=np.linalg.norm(N,axis=1)[:,None]; Bn=np.cross(T,N); V=[];F=[]; m=18
    s=np.linspace(0,1,150)
    for i in range(150):
        for j in range(m):
            a=2*np.pi*j/m; r=R*(.86+.17*math.cos(3*a+s[i]*46))*(1+.06*math.sin(s[i]*31)); V.append(c[i]+r*(math.cos(a)*N[i]+math.sin(a)*Bn[i]))
    for i in range(149):
        for j in range(m): F.append([i*m+j,i*m+(j+1)%m,(i+1)*m+(j+1)%m,(i+1)*m+j])
    return np.array(V),np.array(F)
def placenta(week):
    F=sculpt.Field((-1.75,-.75,-1.15),(-.6,.75,.45),.016); c=np.array([-1.32,0,-.36]) if week>=10 else np.array([-1.02,0,-.38]); k=1 if week>=10 else .72
    F.ell(c,np.array([.13,.54,.58])*k,.05); rng=np.random.RandomState(3)
    for i in range(34):
        a=i*2.4; r=.50*k*math.sqrt(i/34); F.ell(c+[-.06*k,r*math.cos(a),r*math.sin(a)*1.05],np.array([.10,.115,.115])*k*rng.uniform(.8,1.1),.035)
    return F.mesh()
def skinmat(week,hero):
    """Peau : teinte + translucidité simulée (épaisseur) + occlusion."""
    m=bpy.data.materials.new('peau'); m.use_nodes=True; nt=m.node_tree; N=nt.nodes; L=nt.links; b=N['Principled BSDF']
    y=np.clip((week-6)/26,0,1); base=np.array((.84,.45,.38))*(1-y)+np.array((.90,.60,.50))*y
    def n(t,**k):
        x=N.new(t); [setattr(x,a,v) for a,v in k.items()]; return x
    noise=n('ShaderNodeTexNoise'); noise.inputs['Scale'].default_value=5; noise.inputs['Detail'].default_value=6
    fine=n('ShaderNodeTexNoise'); fine.inputs['Scale'].default_value=60; fine.inputs['Detail'].default_value=4
    r=n('ShaderNodeValToRGB'); r.color_ramp.elements[0].position=.35; r.color_ramp.elements[1].position=.68
    r.color_ramp.elements[0].color=(*(base*[.94,.74,.72]),1); r.color_ramp.elements[1].color=(*(base*[1.05,1.10,1.10]).clip(0,1),1)
    L.new(noise.outputs['Fac'],r.inputs[0]); col=r.outputs[0]
    vc=n('ShaderNodeVertexColor',layer_name='teinte'); mt=n('ShaderNodeMix',data_type='RGBA',blend_type='MULTIPLY'); mt.inputs['Factor'].default_value=1
    L.new(vc.outputs[0],mt.inputs['B'])
    thin=n('ShaderNodeAmbientOcclusion',inside=True,samples=12); thin.inputs['Distance'].default_value=.16
    mx=n('ShaderNodeMix',data_type='RGBA'); inv=n('ShaderNodeMath',operation='MULTIPLY'); inv.inputs[1].default_value=.42
    L.new(thin.outputs['AO'],inv.inputs[0]); L.new(inv.outputs[0],mx.inputs['Factor']); L.new(col,mx.inputs['A']); mx.inputs['B'].default_value=(.90,.34,.26,1); L.new(mx.outputs['Result'],mt.inputs['A']); col=mt.outputs['Result']
    if not hero:
        ao=n('ShaderNodeAmbientOcclusion',samples=16); ao.inputs['Distance'].default_value=.45
        rr=n('ShaderNodeValToRGB'); rr.color_ramp.elements[0].color=(.55,.20,.18,1); rr.color_ramp.elements[1].color=(1,1,1,1); rr.color_ramp.elements[1].position=.85
        L.new(ao.outputs['AO'],rr.inputs[0]); mm=n('ShaderNodeMix',data_type='RGBA',blend_type='MULTIPLY'); mm.inputs['Factor'].default_value=.9
        L.new(col,mm.inputs['A']); L.new(rr.outputs[0],mm.inputs['B']); col=mm.outputs['Result']
        e=n('ShaderNodeEmission'); L.new(col,e.inputs[0]); L.new(e.outputs[0],N['Material Output'].inputs[0])
    else:
        L.new(col,b.inputs['Base Color']); b.inputs['Roughness'].default_value=.50; b.inputs['Coat Weight'].default_value=.05; b.inputs['Coat Roughness'].default_value=.25
        b.inputs['Subsurface Weight'].default_value=.28; b.inputs['Subsurface Radius'].default_value=(1,.42,.28); b.inputs['Subsurface Scale'].default_value=.06
        bp=n('ShaderNodeBump'); bp.inputs['Strength'].default_value=.05; bp.inputs['Distance'].default_value=.01; L.new(fine.outputs['Fac'],bp.inputs['Height']); L.new(bp.outputs[0],b.inputs['Normal'])
    return m
def cordmat(name='cordon',col=(.86,.66,.64,1)):
    m=bpy.data.materials.new(name); m.use_nodes=True; b=m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value=col; b.inputs['Roughness'].default_value=.35; b.inputs['Subsurface Weight'].default_value=.3; b.inputs['Subsurface Radius'].default_value=(.8,.35,.35); b.inputs['Subsurface Scale'].default_value=.05
    return m
def paint(o,week,v):
    a=o.data.color_attributes.new('teinte','FLOAT_COLOR','POINT'); t=sculpt.tint(week,v); a.data.foreach_set('color',np.column_stack([t,np.ones(len(t))]).ravel().astype('f'))
def pose(v,c,s): v=(v-c)*s; return np.column_stack([-v[:,0],-v[:,1],v[:,2]])
def grade(path):
    """Réchauffe et éclaircit le rendu pour l'accorder au modèle 3D."""
    from PIL import Image
    a=np.asarray(Image.open(path).convert('RGBA')).astype(float)/255; c=a[...,:3]; l=(c@[.2126,.7152,.0722])[...,None]
    c=(l+(c-l)*1.22).clip(0,1); c=c**.86*np.array([1.10,1.03,.99]); c=np.where(c>.8,.8+.2*np.tanh((c-.8)/.2),c).clip(0,1)
    Image.fromarray((np.dstack([c,a[...,3]])*255).round().astype('uint8')).save(path,optimize=True)
def outward(v,f):
    """RealityKit masque les faces vues de dos : le maillage doit être orienté vers l'extérieur."""
    vol=sum((v[f[:,0]]*np.cross(v[f[:,i]],v[f[:,i+1]])).sum()/6 for i in range(1,f.shape[1]-1)); assert vol>0,'maillage retourné'
def build(week,what):
    v,f=sculpt.sculpt(week,.0075); C=(v.min(0)+v.max(0))/2; S=1/np.linalg.norm(v-C,axis=1).max(); cv,cf=cord(week,True); outward(v,f); outward(cv,cf)
    if 'hero' in what:
        low='essai' in what
        s=reset(); o=obj(pose(v,C,S),f); paint(o,week,v); o.data.materials.append(skinmat(week,True)); objs=[o]
        if week<10: c=obj(pose(cv,C,S),cf); c.data.materials.append(cordmat()); objs.append(c)
        for x in objs: x.rotation_euler=(0,0,math.radians(50))
        s.render.film_transparent=True; s.render.resolution_x=s.render.resolution_y=420 if low else 840; s.cycles.samples=14 if low else 40
        world((.55,.33,.34),.55); light((-2.6,-3,3),170,1.6,(1,.92,.86)); light((3.2,1.6,1.6),230,1.6,(1,.55,.48)); light((-3,2.2,-.5),110,2,(.95,.55,.75)); light((0,-3,-3),30,3,(1,.72,.75))
        cam((0,-6.2,.9),(0,0,-.02),100)
        d=f'/tmp/essai/bebe-{week:02d}.imageset' if low else f'{ASSETS}/bebe-{week:02d}.imageset'; os.makedirs(d,exist_ok=True); s.render.image_settings.color_mode='RGBA'; s.render.filepath=d+'/b.png'; bpy.ops.render.render(write_still=True); grade(d+'/b.png')
        open(d+'/Contents.json','w').write('{"images":[{"idiom":"universal","filename":"b.png"}],"info":{"author":"xcode","version":1}}')
    if 'usdz' in what:
        s=reset(); o=obj(pose(v,C,S),f,'bebe'); paint(o,week,v); bpy.context.view_layer.objects.active=o; o.select_set(True)
        d=o.modifiers.new('d','DECIMATE'); d.ratio=min(1,34000/len(f)); bpy.ops.object.modifier_apply(modifier='d')
        bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.smart_project(angle_limit=math.radians(72),island_margin=.004); bpy.ops.object.mode_set(mode='OBJECT')
        m=skinmat(week,False); o.data.materials.append(m); img=bpy.data.images.new(f'peau{week:02d}',1024,1024); t=m.node_tree.nodes.new('ShaderNodeTexImage'); t.image=img; m.node_tree.nodes.active=t
        s.cycles.samples=6; s.cycles.use_denoising=False; bpy.ops.object.bake(type='EMIT',margin=8)
        tmp=f'/tmp/claude-0/s/659140640940/scratchpad/bake'; os.makedirs(tmp,exist_ok=True)
        img.filepath_raw=f'{tmp}/peau{week:02d}.jpg'; img.file_format='JPEG'; img.save()
        m2=bpy.data.materials.new('peau'); m2.use_nodes=True; b=m2.node_tree.nodes['Principled BSDF']; t2=m2.node_tree.nodes.new('ShaderNodeTexImage'); t2.image=bpy.data.images.load(f'{tmp}/peau{week:02d}.jpg'); m2.node_tree.links.new(t2.outputs[0],b.inputs['Base Color']); b.inputs['Roughness'].default_value=.45
        o.data.materials.clear(); o.data.materials.append(m2)
        o.data.color_attributes.remove(o.data.color_attributes['teinte'])
        cv,cf=cord(week); pv,pf=placenta(week); outward(cv,cf); outward(pv,pf); pl=obj(pose(pv,C,S),pf,'placenta'); pl.data.materials.append(cordmat('placenta',(.62,.20,.20,1))); bpy.context.view_layer.objects.active=pl; dm=pl.modifiers.new('d','DECIMATE'); dm.ratio=.35; bpy.ops.object.modifier_apply(modifier='d')
        c=obj(pose(cv,C,S),cf,'cordon'); c.data.materials.append(cordmat())
        os.makedirs(OUT,exist_ok=True)
        bpy.ops.wm.usd_export(filepath=f'{OUT}/bebe-{week:02d}.usdz',export_animation=False,export_materials=True,generate_preview_surface=True,export_textures_mode='NEW',convert_orientation=True,export_global_forward_selection='NEGATIVE_Z',export_global_up_selection='Y',export_lights=False,export_cameras=False)
if __name__=='__main__':
    what=sys.argv[2].split(',') if len(sys.argv)>2 else ['usdz','hero']
    for w in sys.argv[1].split(','): build(int(w),what); print('fini',w,flush=True)
