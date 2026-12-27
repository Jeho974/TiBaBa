"""Construit les modèles USDZ et les rendus 2D du bébé. Usage : python3 build_baby.py 12,16 [usdz,hero]"""
import sys,os,math,numpy as np,bpy
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import sculpt; from preview import reset,obj,light,cam,world
from sculpt import spline
ROOT=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT=ROOT+'/App/Resources/Baby'; ASSETS=ROOT+'/Shared/Resources/BabyArt.xcassets'
def cord(week):
    if week<10: P=[(0,.10,-.26),(-.02,.30,-.32),(-.14,.42,-.40),(-.32,.32,-.58),(-.34,.04,-.76),(-.16,-.22,-.82),(.10,-.34,-.76)]; R=.030
    else:
        B=sculpt.params(week)['body']; P=[np.array(p)*[1,1,B] for p in [(0,.16,-.58),(-.02,.42,-.50),(-.10,.64,-.46),(-.36,.72,-.62),(-.52,.40,-.92),(-.42,-.02,-1.12),(-.12,-.34,-1.16),(.20,-.46,-1.02)]]; R=.036
    c=spline(P,150); T=np.gradient(c,axis=0); T/=np.linalg.norm(T,axis=1)[:,None]
    N=np.cross(T,[0.3,.2,1.]); N/=np.linalg.norm(N,axis=1)[:,None]; Bn=np.cross(T,N); V=[];F=[]; m=18
    s=np.linspace(0,1,150)
    for i in range(150):
        for j in range(m):
            a=2*np.pi*j/m; r=R*(.86+.17*math.cos(3*a+s[i]*46))*(1+.06*math.sin(s[i]*31)); V.append(c[i]+r*(math.cos(a)*N[i]+math.sin(a)*Bn[i]))
    for i in range(149):
        for j in range(m): F.append([i*m+j,(i+1)*m+j,(i+1)*m+(j+1)%m,i*m+(j+1)%m])
    return np.array(V),np.array(F)
def skinmat(week,hero):
    """Peau : teinte + translucidité simulée (épaisseur) + occlusion."""
    m=bpy.data.materials.new('peau'); m.use_nodes=True; nt=m.node_tree; N=nt.nodes; L=nt.links; b=N['Principled BSDF']
    y=np.clip((week-6)/26,0,1); base=np.array((.80,.36,.29))*(1-y)+np.array((.86,.50,.40))*y
    def n(t,**k):
        x=N.new(t); [setattr(x,a,v) for a,v in k.items()]; return x
    noise=n('ShaderNodeTexNoise'); noise.inputs['Scale'].default_value=5; noise.inputs['Detail'].default_value=6
    fine=n('ShaderNodeTexNoise'); fine.inputs['Scale'].default_value=60; fine.inputs['Detail'].default_value=4
    r=n('ShaderNodeValToRGB'); r.color_ramp.elements[0].position=.35; r.color_ramp.elements[1].position=.68
    r.color_ramp.elements[0].color=(*(base*[.94,.74,.72]),1); r.color_ramp.elements[1].color=(*(base*[1.05,1.10,1.10]).clip(0,1),1)
    L.new(noise.outputs['Fac'],r.inputs[0]); col=r.outputs[0]
    thin=n('ShaderNodeAmbientOcclusion',inside=True,samples=12); thin.inputs['Distance'].default_value=.16
    mx=n('ShaderNodeMix',data_type='RGBA'); inv=n('ShaderNodeMath',operation='MULTIPLY'); inv.inputs[1].default_value=.55
    L.new(thin.outputs['AO'],inv.inputs[0]); L.new(inv.outputs[0],mx.inputs['Factor']); L.new(col,mx.inputs['A']); mx.inputs['B'].default_value=(.86,.24,.17,1); col=mx.outputs['Result']
    if not hero:
        ao=n('ShaderNodeAmbientOcclusion',samples=16); ao.inputs['Distance'].default_value=.45
        rr=n('ShaderNodeValToRGB'); rr.color_ramp.elements[0].color=(.42,.10,.09,1); rr.color_ramp.elements[1].color=(1,1,1,1); rr.color_ramp.elements[1].position=.85
        L.new(ao.outputs['AO'],rr.inputs[0]); mm=n('ShaderNodeMix',data_type='RGBA',blend_type='MULTIPLY'); mm.inputs['Factor'].default_value=.9
        L.new(col,mm.inputs['A']); L.new(rr.outputs[0],mm.inputs['B']); col=mm.outputs['Result']
        e=n('ShaderNodeEmission'); L.new(col,e.inputs[0]); L.new(e.outputs[0],N['Material Output'].inputs[0])
    else:
        L.new(col,b.inputs['Base Color']); b.inputs['Roughness'].default_value=.40; b.inputs['Coat Weight'].default_value=.12; b.inputs['Coat Roughness'].default_value=.25
        b.inputs['Subsurface Weight'].default_value=.28; b.inputs['Subsurface Radius'].default_value=(1,.32,.18); b.inputs['Subsurface Scale'].default_value=.07
        bp=n('ShaderNodeBump'); bp.inputs['Strength'].default_value=.05; bp.inputs['Distance'].default_value=.01; L.new(fine.outputs['Fac'],bp.inputs['Height']); L.new(bp.outputs[0],b.inputs['Normal'])
    return m
def cordmat():
    m=bpy.data.materials.new('cordon'); m.use_nodes=True; b=m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value=(.80,.58,.56,1); b.inputs['Roughness'].default_value=.35; b.inputs['Subsurface Weight'].default_value=.3; b.inputs['Subsurface Radius'].default_value=(.8,.35,.35); b.inputs['Subsurface Scale'].default_value=.05
    return m
def pose(v,c,s): v=(v-c)*s; return np.column_stack([-v[:,0],-v[:,1],v[:,2]])
def build(week,what):
    v,f=sculpt.sculpt(week,.0075); C=(v.min(0)+v.max(0))/2; S=1/np.linalg.norm(v-C,axis=1).max(); cv,cf=cord(week)
    if 'hero' in what:
        s=reset(); o=obj(pose(v,C,S),f); o.data.materials.append(skinmat(week,True)); c=obj(pose(cv,C,S),cf); c.data.materials.append(cordmat())
        for x in (o,c): x.rotation_euler=(0,0,math.radians(38))
        s.render.film_transparent=True; s.render.resolution_x=s.render.resolution_y=840; s.cycles.samples=40
        world((.55,.33,.34),.55); light((-2.6,-3,3),170,1.6,(1,.92,.86)); light((3.2,1.6,1.6),230,1.6,(1,.55,.48)); light((-3,2.2,-.5),110,2,(.95,.55,.75)); light((0,-3,-3),30,3,(1,.72,.75))
        cam((0,-6.2,.9),(0,0,-.02),100)
        d=f'{ASSETS}/bebe-{week:02d}.imageset'; os.makedirs(d,exist_ok=True); s.render.image_settings.color_mode='RGBA'; s.render.filepath=d+'/b.png'; bpy.ops.render.render(write_still=True)
        open(d+'/Contents.json','w').write('{"images":[{"idiom":"universal","filename":"b.png"}],"info":{"author":"xcode","version":1}}')
    if 'usdz' in what:
        s=reset(); o=obj(pose(v,C,S),f,'bebe'); bpy.context.view_layer.objects.active=o; o.select_set(True)
        d=o.modifiers.new('d','DECIMATE'); d.ratio=min(1,34000/len(f)); bpy.ops.object.modifier_apply(modifier='d')
        bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.smart_project(angle_limit=math.radians(72),island_margin=.004); bpy.ops.object.mode_set(mode='OBJECT')
        m=skinmat(week,False); o.data.materials.append(m); img=bpy.data.images.new(f'peau{week:02d}',1024,1024); t=m.node_tree.nodes.new('ShaderNodeTexImage'); t.image=img; m.node_tree.nodes.active=t
        s.cycles.samples=6; s.cycles.use_denoising=False; bpy.ops.object.bake(type='EMIT',margin=8)
        tmp=f'/tmp/claude-0/s/659140640940/scratchpad/bake'; os.makedirs(tmp,exist_ok=True)
        img.filepath_raw=f'{tmp}/peau{week:02d}.jpg'; img.file_format='JPEG'; img.save()
        m2=bpy.data.materials.new('peau'); m2.use_nodes=True; b=m2.node_tree.nodes['Principled BSDF']; t2=m2.node_tree.nodes.new('ShaderNodeTexImage'); t2.image=bpy.data.images.load(f'{tmp}/peau{week:02d}.jpg'); m2.node_tree.links.new(t2.outputs[0],b.inputs['Base Color']); b.inputs['Roughness'].default_value=.45
        o.data.materials.clear(); o.data.materials.append(m2)
        c=obj(pose(cv,C,S),cf,'cordon'); c.data.materials.append(cordmat())
        os.makedirs(OUT,exist_ok=True)
        bpy.ops.wm.usd_export(filepath=f'{OUT}/bebe-{week:02d}.usdz',export_animation=False,export_materials=True,generate_preview_surface=True,export_textures_mode='NEW',convert_orientation=True,export_global_forward_selection='NEGATIVE_Z',export_global_up_selection='Y',export_lights=False,export_cameras=False)
if __name__=='__main__':
    what=sys.argv[2].split(',') if len(sys.argv)>2 else ['usdz','hero']
    for w in sys.argv[1].split(','): build(int(w),what); print('fini',w,flush=True)
