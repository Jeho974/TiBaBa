import sys,os,numpy as np,bpy,time
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import sculpt
from mathutils import Vector
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True); s=bpy.context.scene
    s.render.engine='CYCLES'; s.cycles.device='CPU'; s.cycles.use_denoising=True; s.view_settings.view_transform='AgX'; s.view_settings.look='AgX - Medium High Contrast' if False else 'None'
    return s
def obj(v,f,name='o'):
    m=bpy.data.meshes.new(name); m.from_pydata(v.tolist(),[],f.tolist()); m.update(); m.polygons.foreach_set('use_smooth',[True]*len(m.polygons))
    o=bpy.data.objects.new(name,m); bpy.context.scene.collection.objects.link(o); return o
def light(loc,e,size,col,target=(0,0,0)):
    l=bpy.data.lights.new('l','AREA'); l.energy=e; l.size=size; l.color=col; o=bpy.data.objects.new('l',l); o.location=loc
    o.rotation_euler=(Vector(target)-Vector(loc)).to_track_quat('-Z','Y').to_euler(); bpy.context.scene.collection.objects.link(o)
def cam(loc,target,lens=60):
    c=bpy.data.cameras.new('c'); c.lens=lens; o=bpy.data.objects.new('c',c); o.location=loc; o.rotation_euler=(Vector(target)-Vector(loc)).to_track_quat('-Z','Y').to_euler()
    bpy.context.scene.collection.objects.link(o); bpy.context.scene.camera=o
def skin(base=(.86,.50,.42),sss=.35):
    m=bpy.data.materials.new('skin'); m.use_nodes=True; b=m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value=(*base,1); b.inputs['Roughness'].default_value=.42
    b.inputs['Subsurface Weight'].default_value=sss; b.inputs['Subsurface Radius'].default_value=(1,.35,.2); b.inputs['Subsurface Scale'].default_value=.10
    return m
def world(c,st=1):
    w=bpy.data.worlds.new('w'); bpy.context.scene.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(*c,1); w.node_tree.nodes['Background'].inputs[1].default_value=st
if __name__=='__main__':
    out=sys.argv[1]; weeks=[int(x) for x in sys.argv[2].split(',')]; views=sys.argv[3].split(',') if len(sys.argv)>3 else ['34']
    for w in weeks:
        t=time.time(); v,f=sculpt.sculpt(w,.0105); s=reset(); s.render.resolution_x=s.render.resolution_y=480; s.cycles.samples=24
        v=v-(v.min(0)+v.max(0))/2; v/=np.abs(v).max(); o=obj(v,f); o.data.materials.append(skin())
        world((.35,.22,.22),.5); light((-2.5,3,3),160,2,(1,.93,.88)); light((3,-1,1.5),140,2,(1,.65,.6)); light((0,3,-3),25,3,(1,.7,.75))
        for vw in views:
            loc={'34':(3.6,3.8,.8),'side':(5.3,0,0),'front':(0,5.3,.2),'face':(1.3,3.2,.5),'l34':(-3.6,3.8,.8)}[vw]
            cam(loc,(0,.1,.42) if vw=='face' else (0,0,0),85); s.render.filepath=f'{out}/w{w}_{vw}.png'; bpy.ops.render.render(write_still=True)
        print(w,len(v),round(time.time()-t,1))
