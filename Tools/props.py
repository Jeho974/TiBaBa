"""Illustrations 3D originales : fruits de comparaison, objets de la boîte à outils et logo.
Usage : python3 props.py nom1,nom2 | tout"""
import sys,os,math,numpy as np,bpy
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from preview import reset,light,cam,world
from sculpt import Field
ROOT=os.path.dirname(os.path.dirname(os.path.abspath(__file__))); OUT=ROOT+'/Shared/Resources/Objects.xcassets'
C=lambda h:tuple(((int(h[i:i+2],16)/255)**2.2) for i in (0,2,4))
R3=np.array
def mat(col,rough=.5,sss=.12,bump=0,scale=20,col2=None,nscale=3,coat=0,metal=0,stripe=None):
    m=bpy.data.materials.new('m'); m.use_nodes=True; nt=m.node_tree; b=nt.nodes['Principled BSDF']; N=nt.nodes.new; L=nt.links.new
    b.inputs['Base Color'].default_value=(*C(col),1); b.inputs['Roughness'].default_value=rough; b.inputs['Subsurface Weight'].default_value=sss; b.inputs['Subsurface Radius'].default_value=(.6,.4,.3); b.inputs['Subsurface Scale'].default_value=.08; b.inputs['Coat Weight'].default_value=coat; b.inputs['Metallic'].default_value=metal
    if col2:
        t=N('ShaderNodeTexCoord'); r=N('ShaderNodeValToRGB'); r.color_ramp.elements[0].color=(*C(col),1); r.color_ramp.elements[1].color=(*C(col2),1)
        if stripe=='z': g=N('ShaderNodeSeparateXYZ'); L(t.outputs['Generated'],g.inputs[0]); L(g.outputs['Z'],r.inputs[0]); r.color_ramp.elements[0].position=.25; r.color_ramp.elements[1].position=.8
        elif stripe:
            g=N('ShaderNodeSeparateXYZ'); L(t.outputs['Object'],g.inputs[0]); a=N('ShaderNodeMath'); a.operation='ARCTAN2'; L(g.outputs['Y'],a.inputs[0]); L(g.outputs['X'],a.inputs[1]); w=N('ShaderNodeMath'); w.operation='MULTIPLY'; w.inputs[1].default_value=stripe; L(a.outputs[0],w.inputs[0]); s=N('ShaderNodeMath'); s.operation='SINE'; no=N('ShaderNodeTexNoise'); no.inputs['Scale'].default_value=6; ad=N('ShaderNodeMath'); ad.operation='MULTIPLY_ADD'; ad.inputs[1].default_value=3; L(no.outputs['Fac'],ad.inputs[0]); L(w.outputs[0],ad.inputs[2]); L(ad.outputs[0],s.inputs[0]); L(s.outputs[0],r.inputs[0]); r.color_ramp.elements[0].position=.3; r.color_ramp.elements[1].position=.7
        else: n=N('ShaderNodeTexNoise'); n.inputs['Scale'].default_value=nscale; L(t.outputs['Object'],n.inputs['Vector']); L(n.outputs['Fac'],r.inputs[0]); r.color_ramp.elements[0].position=.38; r.color_ramp.elements[1].position=.64
        L(r.outputs[0],b.inputs['Base Color'])
    if bump: n=N('ShaderNodeTexNoise'); n.inputs['Scale'].default_value=scale; n.inputs['Detail'].default_value=3; p=N('ShaderNodeBump'); p.inputs['Strength'].default_value=bump; p.inputs['Distance'].default_value=.05; L(n.outputs['Fac'],p.inputs['Height']); L(p.outputs[0],b.inputs['Normal'])
    return m
def add(v,f,m,sub=0,smooth=True):
    me=bpy.data.meshes.new('o'); me.from_pydata([tuple(map(float,x)) for x in v],[],[tuple(map(int,x)) for x in f]); me.update(); me.polygons.foreach_set('use_smooth',[smooth]*len(me.polygons)); o=bpy.data.objects.new('o',me); bpy.context.scene.collection.objects.link(o); o.data.materials.append(m)
    if sub: s=o.modifiers.new('s','SUBSURF'); s.levels=s.render_levels=sub
    return o
def tf(o,loc=(0,0,0),rot=(0,0,0),sc=1): o.location=loc; o.rotation_euler=[math.radians(a) for a in rot]; o.scale=(sc,)*3 if np.isscalar(sc) else sc; return o
def lathe(P,m,seg=64,wob=None):
    from scipy.interpolate import PchipInterpolator
    P=R3(P,float); t=np.concatenate([[0],np.cumsum(np.linalg.norm(np.diff(P,axis=0),axis=1))]); T=np.linspace(0,t[-1],56); r=PchipInterpolator(t,P[:,0])(T).clip(0); z=PchipInterpolator(t,P[:,1])(T); V=[];F=[]
    for i in range(56):
        for j in range(seg): a=2*math.pi*j/seg; k=wob(a,T[i]/t[-1]) if wob else 1; V.append((r[i]*k*math.cos(a),r[i]*k*math.sin(a),z[i]))
    for i in range(55):
        for j in range(seg): F.append((i*seg+j,i*seg+(j+1)%seg,(i+1)*seg+(j+1)%seg,(i+1)*seg+j))
    return add(V,F,m)
def ball(r,m,loc=(0,0,0),rot=(0,0,0)): 
    a=np.linspace(0,math.pi,24); return tf(lathe([(math.sin(x),-math.cos(x)) for x in a],m,40),loc,rot,r)
def box(sz,m,loc=(0,0,0),rot=(0,0,0),bev=.08):
    x,y,z=[s/2 for s in sz]; o=add([(a*x,b*y,c*z) for a in(-1,1) for b in(-1,1) for c in(-1,1)],[(0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(0,2,6,4),(1,5,7,3)],m); b=o.modifiers.new('b','BEVEL'); b.width=bev; b.segments=6; return tf(o,loc,rot)
def tube(P,r,m,closed=False,seg=16):
    from scipy.interpolate import CubicSpline
    P=R3(P,float); n=90; c=CubicSpline(np.arange(len(P)),P)(np.linspace(0,len(P)-1,n)); T=np.gradient(c,axis=0); T/=np.linalg.norm(T,axis=1)[:,None]; U=np.cross(T,[.31,.2,.93]); U/=np.linalg.norm(U,axis=1)[:,None]; W=np.cross(T,U); rr=np.interp(np.linspace(0,1,n),np.linspace(0,1,len(r)),r) if hasattr(r,'__len__') else np.full(n,r); V=[];F=[]
    for i in range(n):
        for j in range(seg): a=2*math.pi*j/seg; V.append(c[i]+rr[i]*(math.cos(a)*U[i]+math.sin(a)*W[i]))
    for i in range(n-1):
        for j in range(seg): F.append((i*seg+j,(i+1)*seg+j,(i+1)*seg+(j+1)%seg,i*seg+(j+1)%seg))
    F+= [tuple(range(seg)),tuple(range((n-1)*seg+seg-1,(n-1)*seg-1,-1))]; return add(V,F,m)
def torus(R,r,m,loc=(0,0,0),rot=(0,0,0)): return tf(tube([(R*math.cos(a),R*math.sin(a),0) for a in np.linspace(0,2*math.pi,13)],r,m),loc,rot)
def leaf(l,w,m,loc=(0,0,0),rot=(0,0,0),curl=.3,ruf=0):
    V=[];F=[];n=18;k=9
    for i in range(n):
        t=i/(n-1); ww=w*math.sin(math.pi*min(1,t*.92+.04))**.8
        for j in range(k): s=j/(k-1)*2-1; V.append((s*ww,t*l,curl*l*t*t+.25*abs(s)*ww+ruf*math.sin(t*17+j*2.3)*abs(s)))
    for i in range(n-1):
        for j in range(k-1): F.append((i*k+j,(i+1)*k+j,(i+1)*k+j+1,i*k+j+1))
    o=add(V,F,m,1); s=o.modifiers.new('t','SOLIDIFY'); s.thickness=.025; return tf(o,loc,rot)
def sdf(fn,m,lo,hi,h=.02):
    F=Field(lo,hi,h); fn(F); v,f=F.mesh(); return add(v,f,m)
G=lambda c='5F8F4E',**k: mat(c,.55,.15,**k)
def stem(m='7A5A3A',h=.3,z=.9): return tube([(0,0,z-.1),(.02,0,z+h*.5),(.09,0,z+h)],[.05,.04,.055],mat(m,.7))
def bloom(m,n,rad,z,l,w,tilt,curl=.3,ruf=0): return [leaf(l,w,m,(rad*math.cos(a),rad*math.sin(a),z),(tilt,0,math.degrees(a)-90),curl,ruf) for a in [2*math.pi*i/n for i in range(n)]]
O={}
def art(f): O[f.__name__.replace('_','-')]=f; return f
AP=[(0,-.72),(.35,-.80),(.72,-.55),(.92,-.05),(.88,.38),(.58,.70),(.25,.68),(0,.50)]
@art
def fruit_graine(): ball(1,mat('4B4464',.45,bump=.5,scale=14),rot=(0,20,0)).scale=(.62,.55,.78); ball(.3,mat('5B5478',.45,bump=.5,scale=14),(.75,-.3,-.5)); ball(.26,mat('5B5478',.45,bump=.5,scale=14),(-.8,-.2,-.55))
@art
def fruit_lentille():
    for l,r,s in [((-.55,.1,-.35),(12,-8,0),.72),((.55,.05,-.4),(10,10,0),.72),((0,-.1,.05),(38,6,0),.74)]: ball(1,mat('B5713F',.4,.2,col2='C98A55'),l,r).scale=(s,s,s*.42)
@art
def fruit_myrtille():
    m=mat('3F4C8C',.55,.2,col2='5C6AA8'); ball(.9,m); [leaf(.26,.12,mat('2E3768',.6),(.20*math.cos(a),.20*math.sin(a),.84),(38,0,math.degrees(a)-90),.2) for a in np.linspace(0,2*math.pi,6)[:5]]; ball(.42,m,(.95,-.6,-.45)); 
@art
def fruit_framboise():
    m=mat('D2405F',.35,.35,coat=.2)
    for i in range(70):
        z=1-2*(i+.5)/70; a=i*2.39996; r=math.sqrt(1-z*z); t=(z+1)/2; ball(.2,m,(r*math.cos(a)*(.42+.36*t),r*math.sin(a)*(.42+.36*t),z*.85-.05))
    bloom(G(),6,.1,.76,.5,.13,12,.25); stem('6B8F4E',.25,.85)
@art
def fruit_cerise():
    m=mat('B8203F',.18,.25,coat=.6); ball(.6,m,(-.55,0,-.45)); ball(.6,m,(.55,-.15,-.55)); g=mat('6B8F4E',.6); tube([(-.55,0,.1),(-.35,0,.6),(.1,0,1.1)],.035,g); tube([(.55,-.15,0),(.42,-.05,.6),(.1,0,1.1)],.035,g); leaf(.7,.24,G(),(.1,0,1.08),(10,0,-100),.1)
@art
def fruit_fraise():
    P=[(0,-1),(.2,-.92),(.5,-.5),(.74,.05),(.72,.42),(.4,.64),(0,.62)]; lathe(P,mat('E0384C',.28,.35,coat=.3)); s=mat('F6D27A',.4)
    for i in range(70):
        z=-.85+1.3*(i+.5)/70; r=np.interp(z,[-1,-.92,-.5,.05,.42],[0,.2,.5,.74,.72]); a=i*2.39996; ball(1,s,(r*1.0*math.cos(a),r*1.0*math.sin(a),z)).scale=(.026,.026,.04)
    bloom(G(),9,.08,.62,.6,.15,8,.3); stem('6B8F4E',.25,.7)
@art
def fruit_figue(): lathe([(0,-.8),(.4,-.82),(.8,-.45),(.78,0),(.45,.45),(.2,.8),(.13,1),(0,1.02)],mat('5B3560',.45,.2,col2='7E8A55',stripe='z'),wob=lambda a,t:1+.02*math.sin(12*a)); stem('7E8A55',.1,1.02)
def citrus(c,c2): return lathe([(0,-1.05),(.12,-1.0),(.3,-.88),(.68,-.5),(.8,0),(.68,.5),(.3,.88),(.14,1.0),(0,1.08)],mat(c,.4,.2,bump=.35,scale=38,coat=.15,col2=c2))
@art
def fruit_citronvert(): tf(citrus('7DB04A','93C25C'),rot=(0,62,20)); leaf(.7,.25,G(),(.85,.2,.45),(10,0,-70))
@art
def fruit_citron(): tf(citrus('F4CC3C','F8DA62'),rot=(0,62,20)); leaf(.7,.25,G(),(.85,.2,.45),(10,0,-70))
@art
def fruit_abricot(): lathe(AP,mat('F2A04E',.55,.3,col2='EE7F52',nscale=1.6),wob=lambda a,t:1-.09*math.exp(-((a-4.4)/.2)**2)); stem(h=.18,z=.62); leaf(.6,.22,G(),(0,0,.72),(12,0,-60))
@art
def fruit_pomme(): lathe(AP,mat('D93B45',.22,.2,coat=.5,col2='E9824F',nscale=1.8),wob=lambda a,t:1+.025*math.cos(5*a)); stem(h=.42,z=.65); leaf(.65,.24,G(),(.04,0,.85),(14,0,-70))
PEAR=[(0,-.95),(.4,-.98),(.76,-.6),(.76,-.2),(.5,.25),(.33,.62),(.25,.9),(0,1.0)]
@art
def fruit_poire(): tf(lathe(PEAR,mat('C5C24E',.4,.2,bump=.1,col2='DDB74E',nscale=2)),rot=(0,8,0)); tf(stem(h=.35,z=1),(.14,0,-.01)); leaf(.6,.22,G(),(.2,0,1.05),(10,0,-80))
@art
def fruit_avocat():
    o=lathe(PEAR,mat('3F5B33',.55,.05,bump=.6,scale=22)); tf(o,(-.5,.35,0),(0,-10,0)); h=[(0,-.9),(.36,-.93),(.70,-.56),(.70,-.2),(.45,.25),(.29,.6),(.2,.82),(0,.9)]
    a=lathe(PEAR,mat('3F5B33',.55)); tf(a,(.42,-.3,-.05),(0,8,0),(1,.4,1)); b=lathe(h,mat('DDE08A',.5,.3)); tf(b,(.42,-.43,-.05),(0,8,0),(.98,.36,.98)); ball(.36,mat('8A5633',.3,coat=.4),(.36,-.70,-.42))
@art
def fruit_poivron(): lathe([(0,-.72),(.3,-.88),(.62,-.7),(.76,-.1),(.8,.4),(.58,.72),(.2,.66),(0,.56)],mat('D9352F',.18,.15,coat=.6),wob=lambda a,t:1+.11*math.cos(4*a)*(1-.3*t)); tube([(0,0,.55),(.02,0,.8),(.14,0,1.05)],[.13,.09,.1],G('6B8F4E'))
@art
def fruit_mangue():
    def f(F): F.ell((0,0,0),(.72,.6,.92),.1); F.ell((.18,0,-.3),(.62,.55,.58),.2)
    tf(sdf(f,mat('F0A23C',.38,.25,coat=.25,col2='D8573F',nscale=1.3),(-1,-1,-1.2),(1,1,1.2),.03),rot=(0,-28,0)); stem(h=.12,z=.88).location=(-.42,0,-.05); leaf(.8,.2,G(),(-.42,0,.9),(12,0,-60))
@art
def fruit_banane():
    for i,a in enumerate([-24,0,24]):
        o=tube([(.95,0,.95),(.80,0,.72),(.42,0,-.1),(-.25,0,-.55),(-.95,0,-.45),(-1.12,0,-.38)],[.07,.09,.27,.30,.18,.05],mat('F3CB45',.45,.2)); tf(o,(0,.1*i-.1,0),(a*.6,0,a*.5))
    ball(.17,mat('6E5A33',.7),(.95,0,.98))
@art
def fruit_carotte():
    tf(lathe([(0,-1.2),(.06,-1.1),(.2,-.6),(.33,0),(.42,.45),(.3,.66),(0,.68)],mat('EE7F2E',.5,.25),wob=lambda a,t:1+.03*math.sin(t*46)),(-.1,0,-.05),(0,28,0))
    for i in range(7): tube([(.22,0,.56),(.34+.1*math.cos(i*2),.12*math.sin(i*2),.9),(.4+.36*math.cos(i*2.1),.35*math.sin(i*2.1),1.25)],[.035,.05,.02],G('6FA052'))
@art
def fruit_mais():
    m=mat('F5C83F',.3,.3,coat=.3)
    for r in range(20):
        z=-.95+r*.1; k=.42*math.sqrt(max(0,1-((z-.0)/1.12)**2))**.7
        for j in range(13): a=2*math.pi*(j+.5*(r%2))/13; ball(1,m,(k*math.cos(a),k*math.sin(a),z)).scale=(.095,.095,.07)
    g=G('8DB35A'); [leaf(1.5,.38,g,(.28*math.cos(a),.28*math.sin(a),-1.12),(66,0,math.degrees(a)-90),-.08) for a in (0.3,2.6,4.0,5.2)]
@art
def fruit_papaye(): tf(lathe([(0,-1.05),(.3,-1),(.68,-.5),(.66,.05),(.44,.55),(.25,.9),(0,1)],mat('F0A23F',.4,.25,col2='8DB04E',stripe='z',coat=.2),wob=lambda a,t:1+.03*math.cos(5*a)),rot=(0,14,0)); stem(h=.12,z=1).location=(.24,0,-.03)
def cauli(c,g):
    m=mat(c,.75,.3,bump=.8,scale=26)
    for i in range(46):
        z=1-(i+.5)/46*1.05; a=i*2.39996; r=math.sqrt(max(0,1-z*z)); ball(.24,m,(r*.74*math.cos(a),r*.74*math.sin(a),z*.66-.02))
    ball(.7,m,(0,0,-.05)); bloom(G(g),8,.35,-.55,1.05,.42,48,-.12,.03)
@art
def fruit_choufleur(): cauli('F7EBD3','86AF62')
@art
def fruit_laitue():
    for k,(n,r,l,w,t,c) in enumerate([(9,.25,1.15,.52,22,'6FA04C'),(8,.18,1.05,.46,42,'86B458'),(7,.10,.95,.38,60,'A6CC70'),(5,.04,.85,.28,76,'C8E092')]): bloom(G(c),n,r,-.55+.05*k,l,w,t,.05,.07)
@art
def fruit_chou():
    ball(.72,G('9CC47C'),(0,0,-.02)); 
    for n,r,w,t,c in [(6,.45,.62,62,'8DB86C'),(7,.5,.62,40,'78A65C'),(8,.5,.6,16,'658F4E')]: bloom(G(c),n,r,-.55,1.15,w,t,-.16,.03)
@art
def fruit_aubergine(): tf(lathe([(0,-1.05),(.35,-1.0),(.62,-.6),(.55,0),(.38,.5),(.26,.8),(0,.86)],mat('4A2350',.14,.1,coat=.8)),(0,0,-.05),(0,30,0)); g=G('6B8F4E'); [tf(leaf(.45,.15,g,curl=-.5),(.40,0,.72),(-10,0,i*72)) for i in range(5)]; tube([(.38,0,.66),(.5,0,.92),(.62,0,1.12)],[.1,.07,.08],g)
@art
def fruit_butternut(): tf(lathe([(0,-1),(.4,-1),(.72,-.65),(.66,-.25),(.42,.1),(.36,.5),(.38,.85),(.2,1.02),(0,1)],mat('E9B77A',.5,.2),wob=lambda a,t:1+.015*math.cos(9*a)),rot=(0,12,0)); stem('8A7A4A',.2,1.05).location=(.2,0,-.03)
@art
def fruit_coco():
    ball(.78,mat('7A5233',.85,.02,bump=1,scale=16),(-.35,.35,.05)); o=lathe([(0,-.8),(.5,-.66),(.8,-.12),(.8,0),(.68,0),(.62,-.12),(.42,-.46),(0,-.56)],mat('6E4A2F',.85,bump=.8,scale=18)); tf(o,(.35,-.5,-.02),(38,10,0)); i=lathe([(.80,.005),(.74,.03),(.64,0),(.58,-.14),(.38,-.44),(0,-.52)],mat('FFF8EC',.5,.3)); tf(i,(.35,-.5,-.02),(38,10,0))
@art
def fruit_ananas():
    ball(.5,mat('C98A2E',.6),(0,0,-.35)).scale=(.58,.58,.8); m=mat('E3A63C',.5,.2)
    for i in range(110): z=1-2*(i+.5)/110; a=i*2.39996; r=math.sqrt(1-z*z); ball(.115,m,(r*.6*math.cos(a),r*.6*math.sin(a),z*.82-.35))
    for n,l,t in [(8,.75,38),(7,.9,58),(5,1.0,76)]: bloom(G('5D9150'),n,.1,.38,l,.12,t,-.22)
@art
def fruit_melon(): lathe([(0,-.85),(.5,-.75),(.9,-.25),(.92,.2),(.6,.7),(0,.85)],mat('D9C98A',.7,.1,bump=.9,scale=30),wob=lambda a,t:1-.035*abs(math.sin(5*a))**14); stem('8A8A4A',.2,.85)
@art
def fruit_potiron(): lathe([(0,-.55),(.4,-.68),(.95,-.4),(1.08,0),(.92,.4),(.4,.58),(0,.42)],mat('EC8133',.4,.2,coat=.2),96,wob=lambda a,t:1-.09*abs(math.cos(5*a))**6); tube([(0,0,.38),(.03,0,.7),(.2,0,.92)],[.15,.1,.11],G('7E8A4A'))
@art
def fruit_pasteque(): lathe([(0,-.88),(.5,-.78),(.92,-.3),(.94,.2),(.6,.72),(0,.88)],mat('3C7A44',.3,.1,coat=.4,col2='8CC070',stripe=9)); stem('7A8A4A',.16,.88)
ROSE,BLUSH,CREAM,MAUVE,GOLD='D9738E','F3BDB8','FFF1E6','A98AC4','DDAA6B'
@art
def tool_pieds():
    for x,r,s in [(-.52,14,-1),(.52,-14,1)]:
        def f(F): 
            F.ell((0,-.42,0),(.27,.30,.15),.1); F.ell((-.05*s,.12,0),(.33,.38,.15),.2)
            for i,(a,b,q) in enumerate([(-.24,.52,.17),(-.02,.60,.125),(.14,.56,.115),(.26,.47,.105),(.35,.35,.095)]): F.ell((a*s,b,0),(q,q,.12),.02)
        tf(sdf(f,mat('EFA09E',.5,.4),(-.6,-.9,-.3),(.6,.95,.3),.018),(x,0,.12*s),(58,0,r))
@art
def tool_chrono():
    ry=(90,0,0); tf(lathe([(0,-.16),(.80,-.16),(.88,-.08),(.88,.08),(.80,.16),(0,.16)],mat(ROSE,.35,coat=.4)),(0,0,-.1),ry); tf(lathe([(0,.16),(.70,.165),(.72,.19),(0,.19)],mat(CREAM,.5)),(0,0,-.1),ry); box((.2,.2,.26),mat(GOLD,.3,metal=.3),(0,0,.9),bev=.05); box((.16,.16,.18),mat(GOLD,.3),(.64,0,.62),(0,45,0),.04)
    for i in range(12): a=i*math.pi/6; box((.05,.03,.13),mat(MAUVE,.5),(.56*math.sin(a),-.2,-.1+.56*math.cos(a)),(0,math.degrees(a),0),.015)
    box((.07,.05,.5),mat('8A3A5C',.4),(.13,-.23,.08),(0,35,0),.02); ball(.09,mat('8A3A5C',.4),(0,-.24,-.1))
@art
def tool_valise():
    m=mat('E8A0A4',.5,.2); box((1.7,.75,1.2),m,(0,0,-.15),bev=.2); d=mat('C76C82',.5); [box((.16,.79,1.23),d,(x,0,-.15),bev=.07) for x in(-.5,.5)]; tube([(-.3,0,.42),(-.28,0,.72),(0,0,.80),(.28,0,.72),(.3,0,.42)],.065,mat(GOLD,.35)); g=mat(GOLD,.3); [box((.2,.06,.14),g,(x,-.40,.1),bev=.03) for x in(-.5,.5)]
    tf(heart(mat(CREAM,.5)),(0,-.42,-.2),(0,0,0),.24)
def heart(m):
    V=[];F=[];n=72;k=14
    for i in range(k+1):
        q=math.sin(i/k*math.pi/2) ; y=.36*math.sqrt(max(0,1-q*q))
        for a in np.linspace(0,2*math.pi,n,endpoint=False): V.append((q*math.sin(a)**3*.94,-y,q*(13*math.cos(a)-5*math.cos(2*a)-2*math.cos(3*a)-math.cos(4*a))/16*.94+.12))
    b=len(V); V+=[(x,-y,z) for x,y,z in V]
    for i in range(k):
        for j in range(n): f=(i*n+j,i*n+(j+1)%n,(i+1)*n+(j+1)%n,(i+1)*n+j); F+=[f,tuple(b+t for t in f[::-1])]
    o=add(V,F,m); w=o.modifiers.new('w','WELD'); w.merge_threshold=.002; r=o.modifiers.new('r','REMESH'); r.mode='VOXEL'; r.voxel_size=.03; r.use_smooth_shade=True; z=o.modifiers.new('s','SMOOTH'); z.iterations=4; return o
@art
def tool_coeurs(): tf(heart(mat('DE7690',.3,.3,coat=.4)),(-.3,.2,.12),(0,-10,12),.95); tf(heart(mat('B99AD6',.3,.3,coat=.4)),(.55,-.4,-.42),(0,12,-10),.56)
@art
def tool_cloche(): lathe([(.0,.72),(.26,.70),(.42,.45),(.50,0),(.62,-.36),(.84,-.6),(.80,-.70),(0,-.66)],mat('E8B25E',.3,.1,coat=.5)); ball(.2,mat('C98A3E',.4),(0,0,-.78)); torus(.13,.05,mat(ROSE,.4),(0,0,.86),(90,0,0)); [tube([(x*.98,-.1,-.25),(x*1.12,-.1,.05),(x*1.02,-.1,.36)],.04,mat(BLUSH,.5)) for x in(-1,1)]
@art
def tool_cubes():
    def L(o,t,loc,rot): 
        c=bpy.data.curves.new('t','FONT'); c.body=t; c.size=.52; c.extrude=.02; c.align_x='CENTER'; c.align_y='CENTER'; q=bpy.data.objects.new('t',c); bpy.context.scene.collection.objects.link(q); c.materials.append(o); tf(q,loc,rot)
    w=mat(CREAM,.5); box((.8,.8,.8),mat('EFA3A8',.5),(-.45,0,-.42),(0,0,12),.1); box((.8,.8,.8),mat('B79AD2',.5),(.48,.05,-.42),(0,0,-14),.1); box((.8,.8,.8),mat('F0C27A',.5),(0,.05,.40),(0,0,4),.1); L(w,'A',(-.37,-.40,-.42),(90,0,12)); L(w,'B',(.385,-.345,-.42),(90,0,-14)); L(w,'C',(.03,-.355,.40),(90,0,4))
@art
def tool_assiette():
    lathe([(0,-.42),(.5,-.42),(.6,-.34),(1.02,-.16),(1.08,-.12),(1.04,-.10),(.6,-.24),(0,-.28)],mat(CREAM,.25,coat=.4)); ball(.3,mat('D93B45',.25,coat=.5),(-.38,-.1,.02)); ball(.26,mat('F2A04E',.4),(.18,-.42,-.02)); bloom(G('7FB05E'),5,.05,-.2,.62,.24,40,.1,.03); ball(.16,mat('5C6AA8',.5),(-.02,-.62,-.12)); ball(.15,mat('5C6AA8',.5),(-.28,-.6,-.13)); tf(lathe(PEAR,mat('C5C24E',.4)),(.42,.12,.14),(0,16,0),.42)
@art
def tool_calendrier():
    box((1.6,.32,1.45),mat(CREAM,.5),(0,0,-.1),bev=.1); box((1.62,.34,.42),mat(ROSE,.4,coat=.3),(0,0,.46),bev=.1); [tube([(x,-.22,.45),(x,-.24,.8),(x,0,.86),(x,.1,.7)],.05,mat(GOLD,.3)) for x in(-.42,.42)]
    for i in range(3):
        for j in range(4): (tf(heart(mat(ROSE,.4)),(-.51+j*.34,-.18,.04-i*.32),(0,0,0),.13) if (i,j)==(1,2) else ball(.075,mat('D9BFD0',.6),(-.51+j*.34,-.17,.04-i*.32)))
@art
def tool_biberon(): lathe([(0,-1),(.46,-.98),(.5,-.85),(.48,.2),(.42,.38),(0,.38)],mat(CREAM,.3,.4,coat=.4)); lathe([(0,.36),(.46,.36),(.48,.4),(.48,.56),(.44,.6),(0,.6)],mat(ROSE,.4)); lathe([(.36,.58),(.34,.68),(.16,.8),(.13,.98),(.07,1.06),(0,1.07)],mat('F2C29A',.35,.4)); [box((.2,.03,.035),mat(MAUVE,.5),(.18,-.475,z),bev=.01) for z in(-.6,-.35,-.1)]
@art
def tool_lune():
    def f(F): F.ell((0,0,0),(.85,.26,.85),.05); F.ell((.42,0,.2),(.70,.5,.70),.07,op='sub')
    sdf(f,mat('F2CF86',.4,.3,coat=.2),(-1,-.5,-1),(1,.6,1),.022); star=lambda l,s,c: tf(sdf(lambda F:[F.cap((0,0,0),(math.sin(a)*.8,0,math.cos(a)*.8),.36,.10,.12) for a in np.linspace(0,2*math.pi,6)[:5]],mat(c,.4,.2),(-1,-.5,-1),(1,.5,1),.03),l,(0,10,0),s); star((.42,-.1,.36),.36,BLUSH); star((.80,0,-.3),.2,'C9B0E0')
@art
def tool_parchemin():
    V=[];F=[]
    m=mat(CREAM,.6,.2); box((1.15,.06,1.35),m,(0,0,0),bev=.02); [tf(lathe([(0,-.68),(.13,-.68),(.13,.68),(0,.68)],mat('F2D9C4',.6)),(0,-.04,z),(0,90,0)) for z in(.72,-.72)]; [box((w,.03,.05),mat('D9B7C6',.6),(x,-.05,z),bev=.01) for w,x,z in[(.7,-.05,.36),(.8,0,.18),(.6,-.1,0)]]; tf(heart(mat(ROSE,.4)),(.28,-.08,-.34),(0,0,0),.17)
@art
def tool_dossier(): box((1.6,.12,1.1),mat('E3A97C',.5),(0,.12,-.02),bev=.06); box((.6,.12,.24),mat('E3A97C',.5),(-.46,.12,.56),bev=.06); box((1.36,.05,1.1),mat(CREAM,.6),(0,0,.12),bev=.02); box((1.6,.12,.95),mat('F0BF94',.5),(0,-.14,-.12),(-7,0,0),.06); tf(heart(mat(ROSE,.4)),(0,-.26,-.12),(0,0,0),.17)
@art
def tool_bulle():
    def f(F): F.ell((0,0,.12),(.92,.34,.68),.05); F.cap((-.35,0,-.35),(-.62,0,-.85),.2,.03,.12)
    sdf(f,mat('B99AD6',.35,.2,coat=.3),(-1.1,-.6,-1),(1.1,.6,1),.025); [ball(.11,mat(CREAM,.4),(x,-.33,.12)) for x in(-.36,0,.36)]
@art
def tool_enveloppe(): box((1.7,.2,1.15),mat('F6D3CB',.5),bev=.07); add([(-.8,-.13,.53),(.8,-.13,.53),(0,-.13,-.12)],[(0,2,1)],mat('EDB3AE',.5)).modifiers.new('s','SOLIDIFY').thickness=.05; tf(heart(mat(ROSE,.35,coat=.4)),(0,-.2,-.06),(0,0,0),.22)
@art
def tool_lotus():
    for n,l,w,t,c in [(9,1.05,.30,18,'E9A9B8'),(8,1.0,.28,42,'F0BDC4'),(6,.9,.24,64,'F8D6D6')]: bloom(mat(c,.45,.4),n,.1,-.4,l,w,t,.05)
    ball(.17,mat('F2CF86',.5),(0,0,-.15)); [leaf(1.0,.45,G('8DB58A'),(0,0,-.5),(2,0,a),.0) for a in(100,220,340)]
@art
def tool_sablier(): w=mat(GOLD,.4); [tf(lathe([(0,-.08),(.62,-.08),(.68,0),(.62,.08),(0,.08)],w),(0,0,z)) for z in(-.9,.9)]; lathe([(0,-.8),(.5,-.8),(.52,-.5),(.08,-.02),(.08,.02),(.52,.5),(.5,.8),(0,.8)],mat('F9E4E0',.15,.5,coat=.8)); lathe([(0,-.79),(.51,-.79),(.4,-.56),(0,-.38)],mat(ROSE,.6)); [tube([(x*.58,y*.3,-.9),(x*.58,y*.3,0),(x*.58,y*.3,.9)],.045,w) for x in(-1,1) for y in(1,)]
@art
def tool_telephone(): box((.92,.16,1.75),mat('8E5A86',.3,coat=.5),(0,0,0),(0,8,0),.14); box((.78,.05,1.5),mat('FCE6E0',.3),(0,-.07,0),(0,8,0),.06); tf(heart(mat('D9405A',.35)),(0,-.14,.08),(0,8,0),.26)
@art
def tool_carnet(): box((1.25,.3,1.6),mat(CREAM,.6),(.04,0,0),bev=.05); box((1.32,.06,1.7),mat(ROSE,.45),(0,-.17,0),bev=.05); box((1.32,.06,1.7),mat(ROSE,.45),(0,.17,0),bev=.05); box((.14,.38,1.7),mat('B4557A',.45),(-.62,0,0),bev=.06); tf(heart(mat(CREAM,.4)),(.06,-.22,.1),(0,0,0),.26); box((.1,.05,.6),mat(GOLD,.5),(.35,-.05,-.95),bev=.01)
@art
def tool_appareil(): box((1.7,.6,1.08),mat('B99AD6',.4,coat=.2),(0,0,-.08),bev=.2); box((.6,.5,.26),mat('9A7BBA',.4),(0,0,.52),bev=.09); tf(lathe([(0,-.1),(.44,-.1),(.46,.18),(.36,.24),(.32,.14),(0,.12)],mat(CREAM,.3)),(0,-.36,-.08),(90,0,0)); ball(.3,mat('4A2A4A',.08,coat=1),(0,-.38,-.08)).scale=(.3,.12,.3); ball(.09,mat('F2CF86',.3),(.6,-.32,.28))
# --- légumes et animaux de comparaison ---
@art
def legume_pois(): g=mat('86B84C',.35,.25,coat=.25); tf(lathe([(0,-1.15),(.10,-1.05),(.26,-.6),(.30,0),(.26,.6),(.10,1.0),(0,1.1)],mat('6FA443',.45,.2,col2='8CBF58')),(0,.14,0),(0,62,0),(1,.55,1)); [ball(.21,g,(x*.86,-.16,x*.46)) for x in(-.72,-.36,0,.36,.72)]; tf(stem('5F8A3C',.2,1.08),rot=(0,62,0))
@art
def legume_haricot(): m=mat('7DAE4A',.4,.2,coat=.2,col2='94C160'); [tube([(-1.05,y,z+.22),(-.5,y,z-.05),(.1,y,z-.10),(.7,y,z+.06),(1.08,y,z+.34)],[.05,.115,.125,.115,.03],m) for y,z in((-.22,-.18),(.10,.08),(.40,.30))]
@art
def legume_radis(): lathe([(0,-1.05),(.03,-.95),(.12,-.62),(.42,-.40),(.62,-.02),(.52,.32),(.2,.46),(0,.46)],mat('D8375F',.25,.25,coat=.5,col2='E8557A')); [leaf(.95,.30,G(),(0,0,.40),(t,0,a),.4,.08) for t,a in((62,-80),(74,20),(60,100),(68,200))]
@art
def legume_cornichon(): tf(lathe([(0,-1.1),(.22,-1.02),(.38,-.6),(.42,0),(.38,.6),(.2,1.0),(0,1.06)],mat('6E9440',.45,.2,bump=.8,scale=9,col2='8AAE58',coat=.2),wob=lambda a,t:1+.03*math.cos(8*a)),rot=(0,66,12)); tf(stem('8A9A50',.16,1.02),rot=(0,66,12))
@art
def legume_poireau():
    c=tf(lathe([(0,-1.2),(.16,-1.18),(.20,-1.05),(.17,-.8),(.17,.3),(.19,.45),(0,.5)],mat('F3EFD8',.4,.35,col2='A9C77A',stripe=None)),rot=(0,22,0)); b=[leaf(1.05,.22,G(c),(.18,0,.40),(62+8*(i%2),0,a),.5) for i,(a,c) in enumerate(((-90,'6E9A4C'),(-20,'5F8E48'),(50,'7BA656'),(150,'6E9A4C'),(210,'5F8E48')))]
    [tube([(-.44+.03*i,-.02*i,-1.08),(-.52+.06*i,-.05*i,-1.26)],.014,mat('E8DDBB',.6)) for i in range(-3,4)]
@art
def legume_celeri(): m=mat('A9CC6C',.4,.3,coat=.15,col2='C6DE92'); [tube([(x*.35,y,-1.0),(x*.55,y,-.2),(x*1.05,y*1.4,.62)],[.17,.13,.09],m) for x,y in((-.55,0),(-.2,-.16),(.2,-.18),(.55,0),(0,.16))]; [leaf(.55,.26,G('6FA443'),(x*1.05,y*1.4,.58),(58,0,a),.3,.10) for x,y in((-.55,0),(-.2,-.16),(.2,-.18),(.55,0),(0,.16)) for a in(-90,30,150)]
def eyes(x,y,z,r=.07): [ball(r,mat('1E1518',.08,coat=1),(q*x,y,z)) for q in(-1,1)]; [ball(r*.3,mat('FFFFFF',.2),(q*x-r*.25,y-r*.85,z+r*.35)) for q in(-1,1)]
def sc(o,s): o.scale=s; return o
def fur(c,c2=None): return mat(c,.75,.2,bump=.5,scale=26,col2=c2)
@art
def animal_fourmi():
    m=mat('7A3B2E',.25,.1,coat=.5,col2='9A4F3A'); sc(ball(.44,m,(.62,0,.02)),(.56,.40,.42)); sc(ball(.26,m,(0,0,0)),(.30,.22,.22)); sc(ball(.32,m,(-.58,0,.10)),(.32,.30,.30)); ball(.09,m,(.26,0,0)); eyes2=[ball(.055,mat('17100F',.08,coat=1),(-.72,q*.22,.18)) for q in(-1,1)]
    for q in(-1,1):
        for x,d in((-.16,-.40),(0,0),(.16,.42)): tube([(x,q*.14,-.04),(x+d*.5,q*.46,.20),(x+d,q*.72,-.40)],[.045,.035,.022],m)
        tube([(-.80,q*.10,.26),(-1.0,q*.20,.52),(-1.24,q*.26,.42)],[.026,.022,.026],m)
@art
def animal_coccinelle():
    def shell(F): F.ell((0,0,0),(.86,.98,.66),.05); F.cap((0,0,-2.02),(0,0,-2.0),2,2,.04,'sub')
    sdf(shell,mat('DE3B34',.15,.2,coat=.9),(-1,-1.1,-.4),(1,1.1,.8)); k=mat('221719',.3,coat=.4); sc(ball(.5,k,(0,-.86,.06)),(.46,.34,.34)); sc(ball(.8,k,(0,0,-.02)),(.80,.90,.10)); tube([(0,-.90,.30),(0,-.5,.585),(0,0,.672),(0,.5,.585),(0,.93,.22)],.020,k)
    for x,y in((.36,-.42),(.50,.10),(.30,.52)):
        for q in(-1,1): z=.66*math.sqrt(max(0,1-(x/.86)**2-(y/.98)**2)); sc(tf(ball(.15,k,(q*x,y,z-.01)),(q*x,y,z-.012),(-math.degrees(math.atan2(y/.98**2,z/.66**2)),math.degrees(math.atan2(q*x/.86**2,z/.66**2)),0)),(.155,.165,.035))
    [ball(.075,mat('FFF6EE',.3),(q*.24,-1.10,.20)) for q in(-1,1)]; [tube([(q*.12,-1.10,.30),(q*.24,-1.34,.50)],[.02,.035],k) for q in(-1,1)]
@art
def animal_abeille():
    y,k=mat('F2B93C',.6,.2,bump=.3,scale=30),mat('33231F',.5,coat=.2); [sc(ball(1,(y if i%2==0 else k),(.18+i*.19,0,-.02-i*.03)),(.16,r,r)) for i,r in enumerate((.42,.48,.48,.42,.30))]; sc(ball(.42,fur('E9A93C'),(-.18,0,.06)),(.36,.40,.40)); sc(ball(.34,k,(-.62,0,.05)),(.27,.33,.32)); [sc(ball(.13,mat('17100F',.08,coat=1),(-.72,q*.24,.10)),(.10,.09,.15)) for q in(-1,1)]
    w=mat('F6F1FA',.12,.6,coat=.8); [tf(ball(1,w),(.12+x,q*.52,.52),(q*38,0,q*(-20-a)),(.24,.60,.03)) for q in(-1,1) for x,a in((0,0),(.34,25))]
    [tube([(-.80,q*.08,.28),(-.98,q*.16,.50),(-1.12,q*.18,.44)],.022,k) for q in(-1,1)]; [tube([(x,q*.26,-.28),(x+.05,q*.42,-.55),(x+.16,q*.44,-.72)],[.035,.03,.02],k) for q in(-1,1) for x in(-.3,-.12,.08)]
@art
def animal_rainette():
    def f(F):
        F.ell((0,.05,-.05),(.52,.72,.40),.1); F.ell((0,-.62,.14),(.50,.42,.30),.14); [F.ell((q*.30,-.66,.40),(.17,.17,.16),.07) for q in(-1,1)]
        for q in(-1,1):
            F.path([(q*.36,.50,-.10),(q*.78,.05,-.02),(q*.62,.62,-.36)],[.19,.15,.09],.06); F.path([(q*.62,.62,-.36),(q*.86,.20,-.42)],[.08,.06],.04); F.path([(q*.36,-.36,-.08),(q*.62,-.42,-.24),(q*.56,-.74,-.42)],[.12,.09,.065],.05)
            for a in(-.5,0,.5):
                F.cap((q*.56,-.74,-.42),(q*(.56+.24*math.sin(a+.2)),-.74-.24*math.cos(a),-.43),.035,.028,.02); F.ell((q*(.56+.26*math.sin(a+.2)),-.74-.26*math.cos(a),-.43),(.055,.055,.03),.015); F.cap((q*.86,.20,-.42),(q*(.88+.26*math.sin(a+.5)),.20-.26*math.cos(a+.3),-.43),.035,.028,.02); F.ell((q*(.88+.28*math.sin(a+.5)),.20-.28*math.cos(a+.3),-.43),(.055,.055,.03),.015)
    sdf(f,mat('7DBB46',.22,.3,coat=.7,col2='98CF5E'),(-1.4,-1.35,-.6),(1.4,1.0,.75),.02); [sc(ball(.12,mat('E0A83A',.1,coat=1),(q*.36,-.74,.44)),(.10,.12,.12)) for q in(-1,1)]; [sc(ball(.05,mat('15100F',.05,coat=1),(q*.40,-.845,.45)),(.065,.03,.045)) for q in(-1,1)]; tube([(-.36,-.93,.12),(-.2,-1.02,.06),(0,-1.045,.05),(.2,-1.02,.06),(.36,-.93,.12)],.012,mat('4F7F2C',.5))
@art
def animal_souris():
    m=fur('A9958E','BBA8A0'); p=mat('EDB0AC',.5,.4)
    def f(F): F.ell((.20,0,-.05),(.72,.46,.46),.1); F.ell((-.62,0,.02),(.38,.30,.29),.16); F.ell((-.92,0,-.08),(.18,.14,.12),.10); [F.ell((.45,q*.34,-.30),(.26,.14,.22),.08) for q in(-1,1)]; [F.cap((-.30,q*.18,-.32),(-.42,q*.18,-.48),.08,.06,.05) for q in(-1,1)]
    sdf(f,m,(-1.2,-.7,-.65),(1.1,.7,.6),.02); [sc(ball(1,m,(-.48,q*.30,.36),(0,0,q*-25)),(.07,.22,.23)) for q in(-1,1)]; [sc(ball(1,p,(-.53,q*.30,.36),(0,0,q*-25)),(.045,.165,.175)) for q in(-1,1)]; ball(.055,p,(-1.09,0,-.06)); [ball(.055,mat('15100F',.06,coat=1),(-.80,q*.20,.12)) for q in(-1,1)]
    tube([(.86,0,-.30),(1.15,.05,-.42),(1.35,-.20,-.44),(1.25,-.50,-.46),(.95,-.62,-.47)],[.055,.045,.038,.030,.018],p); [tube([(-1.0,q*.10,-.06),(-1.10,q*.36,.02+z)],.006,mat('F6EDE8',.5)) for q in(-1,1) for z in(-.10,0,.10)]
@art
def animal_gecko():
    m=mat('5BB56A',.3,.3,coat=.4,col2='7ACB7A'); P=[(-.95,.0,.0),(-.62,.02,.0),(-.2,.12,-.02),(.25,.02,-.02),(.62,-.18,-.05),(.98,-.12,-.08),(1.28,.16,-.10)]
    def f(F):
        F.path(P,[.15,.17,.23,.21,.13,.075,.03],.05); F.ell((-1.0,0,.02),(.27,.20,.15),.06)
        for q in(-1,1):
            for x,d,y in((-.42,-.22,.05),(.36,.20,.0)):
                F.path([(x,y+q*.12,-.04),(x+d*.8,y+q*.42,.0),(x+d*1.7,y+q*.60,-.12)],[.085,.065,.05],.04)
                for a in(-.9,-.3,.3,.9): F.cap((x+d*1.7,y+q*.60,-.12),(x+d*1.7+.17*math.sin(a+(.5 if d>0 else -.5)),y+q*(.60+.17*math.cos(a)),-.13),.028,.034,.02)
    sdf(f,m,(-1.4,-1.0,-.3),(1.45,1.0,.35),.015); [ball(.055,mat('15100F',.06,coat=1),(-1.08,q*.165,.09)) for q in(-1,1)]; r=mat('D8483C',.35,coat=.4); [sc(ball(.05,r,(x,.12-.0*i+(-.10*(x-.0)*(x>0)),z)),(.075,.05,.022)) for i,(x,z) in enumerate(((-.5,.165),(-.25,.20),(0,.20),(.22,.185)))]
@art
def animal_moineau():
    m=fur('A2714C','B98A62'); c=mat('EFE2D2',.8,.3)
    def f(F): F.ell((.05,0,-.05),(.62,.50,.54),.1); F.ell((-.32,0,.52),(.36,.34,.33),.18)
    sdf(f,m,(-1,-.8,-.8),(1,.8,1),.02); sc(ball(1,c,(-.17,0,-.12)),(.50,.40,.44)); sc(ball(1,c,(-.44,0,.42)),(.255,.29,.20)); [sc(ball(1,fur('6E4730','8A5E40'),(.22,q*.44,.0),(0,24,q*6)),(.52,.09,.27)) for q in(-1,1)]; tf(box((.62,.24,.06),fur('6E4730'),bev=.02),(.80,0,-.22),(0,24,0)); tf(lathe([(0,0),(.105,0),(.05,.16),(0,.26)],mat('5C4A40',.35,coat=.3)),(-.65,0,.50),(0,-92,0)); [ball(.05,mat('15100F',.06,coat=1),(-.56,q*.24,.60)) for q in(-1,1)]
    l=mat('C98A6A',.6); [tube([(0,q*.18,-.50),(-.02,q*.19,-.80)],.03,l) for q in(-1,1)]; [tube([(-.02,q*.19,-.80),(-.02+.18*math.cos(a),q*.19+.18*math.sin(a),-.82)],[.026,.016],l) for q in(-1,1) for a in(2.5,3.14,3.8,0)]
def spines(n,fn,m,l,w,seed=1):
    r=np.random.RandomState(seed); V=[];F=[]
    for i in range(n):
        p,d=fn(r,i,n)
        if p is None: continue
        d=R3(d,float)+r.normal(0,.12,3); d/=np.linalg.norm(d); u=np.cross(d,[.3,.5,.8]); u/=np.linalg.norm(u); v=np.cross(d,u); k=len(V); q=l*r.uniform(.8,1.15); V+=[tuple(R3(p)+w*(math.cos(a)*u+math.sin(a)*v)) for a in(0,2.09,4.19)]+[tuple(R3(p)+d*q)]; F+=[(k,k+1,k+3),(k+1,k+2,k+3),(k+2,k,k+3)]
    return add(V,F,m)
def coat(cx,cz,a,b,c,front=-.45,low=-.35):
    def fn(r,i,n):
        z=1-2*(i+.5)/n; t=i*2.39996; q=math.sqrt(1-z*z); e=R3([q*math.cos(t),q*math.sin(t),z])
        return (None,None) if e[0]<front or e[2]<low else (R3([cx+e[0]*a,e[1]*b,cz+e[2]*c]),R3([e[0]/a+.6,e[1]/b,e[2]/c+.2]))
    return fn
@art
def animal_herisson():
    c=fur('D9B793','E6CBAA')
    def f(F): F.ell((.12,0,0),(.78,.60,.56),.1); F.ell((-.62,0,-.12),(.36,.32,.30),.16); F.ell((-.98,0,-.20),(.16,.11,.10),.10); [F.cap((x,q*.28,-.42),(x-.06,q*.30,-.62),.10,.08,.05) for q in(-1,1) for x in(-.35,.45)]
    sdf(f,c,(-1.3,-.8,-.8),(1.1,.8,.8),.02); spines(1500,coat(.14,.02,.77,.60,.57),mat('6B4A38',.6,col2='C9A889',nscale=6),.24,.017); ball(.075,mat('2A1C1C',.15,coat=.8),(-1.14,0,-.17)); [ball(.055,mat('15100F',.06,coat=1),(-.84,q*.20,.0)) for q in(-1,1)]; [sc(ball(1,c,(-.55,q*.29,.14),(0,0,q*-20)),(.05,.11,.11)) for q in(-1,1)]
@art
def animal_tangue():
    c=fur('B98E62','CDA678')
    def f(F): F.ell((.15,0,-.02),(.82,.52,.48),.1); F.ell((-.68,0,-.10),(.40,.27,.26),.16); F.path([(-.95,0,-.14),(-1.32,0,-.24)],[.14,.055],.08); [F.cap((x,q*.26,-.36),(x-.08,q*.28,-.58),.09,.07,.05) for q in(-1,1) for x in(-.30,.52)]
    sdf(f,c,(-1.5,-.8,-.75),(1.15,.8,.7),.02); spines(900,coat(.10,-.02,.86,.54,.50,-.75,-.25),mat('8A6340',.7,col2='D8B98C',nscale=5),.15,.012,3); spines(260,coat(-.42,.02,.30,.34,.34,-.4,.1),mat('E8D4AE',.6),.20,.012,4); ball(.055,mat('5A3838',.2,coat=.6),(-1.38,0,-.25)); [ball(.042,mat('15100F',.06,coat=1),(-.94,q*.17,.01)) for q in(-1,1)]; [sc(ball(1,c,(-.62,q*.25,.10),(0,0,q*-20)),(.045,.09,.10)) for q in(-1,1)]
@art
def animal_ecureuil():
    m=fur('B65C34','C97244'); c=mat('F4E3D0',.8,.3)
    def f(F): F.ell((.06,0,-.26),(.42,.38,.56),.1); F.ell((.12,0,-.56),(.46,.44,.36),.12); F.ell((-.20,0,.46),(.33,.28,.29),.14); F.ell((-.46,0,.38),(.15,.13,.12),.08); [F.path([(-.12,q*.30,.02),(-.40,q*.26,-.10),(-.52,q*.10,.06)],[.10,.08,.06],.04) for q in(-1,1)]; [F.cap((.10,q*.30,-.80),(-.42,q*.30,-.86),.11,.07,.05) for q in(-1,1)]
    sdf(f,m,(-1,-.7,-1.05),(.8,.7,.9),.02); sc(ball(1,c,(-.12,0,-.28)),(.31,.27,.44)); [tf(lathe([(0,0),(.09,0),(.07,.12),(0,.30)],m),(-.10,q*.17,.68),(q*-10,8,0)) for q in(-1,1)]
    def t(F): F.path([(.40,0,-.76),(.86,0,-.52),(.92,0,.12),(.70,0,.62),(.86,0,.90),(1.10,0,.78)],[.16,.27,.33,.31,.22,.10],.12)
    sdf(t,fur('A8502C','D28250'),(-.1,-.5,-1.1),(1.45,.5,1.3),.02); ball(.05,mat('3A2020',.15,coat=.8),(-.61,0,.41)); [ball(.055,mat('15100F',.06,coat=1),(-.38,q*.225,.53)) for q in(-1,1)]; lathe([(0,-.15),(.12,-.10),(.13,.05),(0,.10)],mat('A97444',.35,coat=.4)).location=(-.62,0,.10); sc(ball(.12,mat('7A5230',.7,bump=.5,scale=30),(-.62,0,.18)),(.145,.145,.08))
@art
def animal_lapin():
    m=fur('E6D3C2','F2E4D8'); p=mat('EDB6AE',.6,.4)
    def f(F): F.ell((.25,0,-.30),(.68,.48,.52),.1); F.ell((.45,0,-.40),(.52,.50,.44),.10); F.ell((-.42,0,.14),(.38,.33,.33),.18); F.ell((-.68,0,.02),(.18,.18,.15),.10); [F.cap((.42,q*.32,-.72),(-.02,q*.32,-.80),.13,.10,.06) for q in(-1,1)]; [F.cap((-.36,q*.17,-.40),(-.44,q*.17,-.80),.12,.09,.06) for q in(-1,1)]
    sdf(f,m,(-1.1,-.75,-1.0),(1.2,.75,.7),.02); [tf(ball(1,m),(-.24,q*.17,.78),(q*-10,14,0),(.075,.125,.44)) for q in(-1,1)]; [tf(ball(1,p),(-.30,q*.18,.77),(q*-10,14,0),(.040,.080,.34)) for q in(-1,1)]; ball(.24,mat('FFF9F3',.9,.4,bump=.8,scale=16),(.98,0,-.42)); sc(ball(1,p,(-.855,0,.07)),(.035,.055,.04)); [ball(.062,mat('2A1818',.06,coat=1),(-.62,q*.265,.22)) for q in(-1,1)]
@art
def animal_chat():
    m=fur('C98E5E','DBA878'); c=mat('F8EADC',.8,.3); p=mat('E8A79F',.5,.4)
    def f(F): F.ell((0,.12,-.44),(.44,.46,.52),.1); F.ell((0,.05,-.10),(.36,.34,.40),.12); F.ell((0,-.12,.48),(.42,.36,.36),.12); [F.ell((q*.09,-.44,.36),(.12,.10,.09),.05) for q in(-1,1)]; [F.cap((q*.17,-.18,-.30),(q*.18,-.32,-.88),.13,.11,.06) for q in(-1,1)]; [F.ell((q*.40,.02,-.74),(.18,.34,.22),.08) for q in(-1,1)]; [F.cap((q*.24,-.10,.72),(q*.32,-.10,.96),.13,.025,.06) for q in(-1,1)]
    sdf(f,m,(-.9,-.8,-1.15),(.9,.9,1.15),.02); sc(ball(1,c,(0,-.20,-.06)),(.21,.16,.28)); [sc(ball(1,c,(q*.18,-.40,-.90)),(.125,.13,.09)) for q in(-1,1)]; [sc(ball(1,c,(q*.075,-.505,.345)),(.085,.055,.065)) for q in(-1,1)]; sc(ball(1,p,(0,-.555,.415)),(.045,.03,.032)); [sc(ball(1,mat('8FB05A',.1,coat=1),(q*.165,-.445,.53)),(.075,.04,.075)) for q in(-1,1)]; [sc(ball(1,mat('15100F',.05,coat=1),(q*.165,-.480,.53)),(.028,.02,.058)) for q in(-1,1)]
    tube([(.30,.45,-.86),(.78,.25,-.92),(.82,-.25,-.94),(.46,-.52,-.95)],[.10,.10,.095,.07],m); [tube([(q*.14,-.53,.34+z),(q*.55,-.50,.36+z*2.2)],.006,mat('FFFFFF',.5)) for q in(-1,1) for z in(-.04,0,.04)]
def scene(tr=True,res=460,samples=30):
    s=reset(); s.render.film_transparent=tr; s.render.resolution_x=s.render.resolution_y=res; s.cycles.samples=samples; s.render.image_settings.color_mode='RGBA' if tr else 'RGB'
    world((.98,.90,.88),.75); light((-3,-3.4,4.2),260,2.2,(1,.96,.92)); light((3.4,-1.2,1.5),90,2.5,(1,.80,.80)); light((1.5,3,3),170,2,(1,.88,.94)); return s
def save(s,d):
    from PIL import Image,ImageEnhance
    os.makedirs(d,exist_ok=True); s.render.filepath=d+'/a.png'; bpy.ops.render.render(write_still=True)
    if 'Objects' in d: i=Image.open(d+'/a.png'); a=i.split()[3]; i=ImageEnhance.Color(ImageEnhance.Brightness(i.convert('RGB')).enhance(1.1)).enhance(1.18); i.putalpha(a); i.save(d+'/a.png')
    open(d+'/Contents.json','w').write('{"images":[{"idiom":"universal","filename":"a.png"}],"info":{"author":"xcode","version":1}}')
def fit(margin=1.12):
    from mathutils import Vector
    bpy.context.view_layer.update(); dg=bpy.context.evaluated_depsgraph_get(); P=[]
    for o in bpy.context.scene.objects:
        if o.type in('MESH','FONT'): e=o.evaluated_get(dg); P+=[e.matrix_world@Vector(c) for c in e.bound_box]
    P=np.array(P); return (P.min(0)+P.max(0))/2, np.linalg.norm(P.max(0)-P.min(0))/2
if __name__=='__main__':
    if sys.argv[1]=='logo':
        A=ROOT+'/App/Resources/Assets.xcassets'
        def mark():
            def f(F): F.ell((0,0,0),(.98,.42,.98),.05); F.ell((.36,-.05,.34),(.76,.8,.76),.10,op='sub')
            sdf(f,mat('FFF3EC',.35,.35,coat=.35,col2='F7C9CF',stripe='z'),(-1.1,-.6,-1.1),(1.1,.6,1.1),.02); tf(heart(mat('E2708F',.28,.35,coat=.5)),(.30,-.08,.30),(0,0,0),.40)
        s=scene(True,600,64); s.view_settings.view_transform='Standard'; s.view_settings.exposure=.25; mark(); cam((0,-7,.6),(0,0,0),110); save(s,A+'/Logo.imageset'); save(s,A+'/LaunchLogo.imageset')
        s=scene(True,1024,96); s.view_settings.view_transform='Standard'; s.view_settings.exposure=.25; mark(); cam((0,-7,.6),(0,0,0),92); s.render.filepath='/tmp/icon.png'; bpy.ops.render.render(write_still=True)
        from PIL import Image,ImageFilter; y,x=np.mgrid[0:1024,0:1024]/1023; t=((x*.35+y*.65))[...,None]; a,b,c=[R3([int(h[i:i+2],16) for i in(0,2,4)],float) for h in('F6B7BE','D98BB0','8E6BB5')]; g=np.where(t<.5,a+(b-a)*t*2,b+(c-b)*(t*2-1)); g+=38*np.exp(-(((x-.36)**2+(y-.26)**2)/.07))[...,None]
        bg=Image.fromarray(g.clip(0,255).astype('uint8')).convert('RGBA'); fg=Image.open('/tmp/icon.png'); al=fg.split()[3]; sh=Image.new('RGBA',bg.size,(90,30,80,0)); q=Image.new('L',bg.size,0); q.paste(al.point(lambda v:v*2//5),(0,38)); sh.putalpha(q.filter(ImageFilter.GaussianBlur(34))); bg=Image.alpha_composite(bg,sh); bg=Image.alpha_composite(bg,fg); D=A+'/AppIcon.appiconset'; bg.convert('RGB').save(D+'/icon.png'); open(D+'/Contents.json','w').write('{"images":[{"filename":"icon.png","idiom":"universal","platform":"ios","size":"1024x1024"}],"info":{"author":"xcode","version":1}}'); sys.exit()
    todo=list(O) if sys.argv[1]=='tout' else sys.argv[1].split(',')
    os.makedirs(OUT,exist_ok=True); open(OUT+'/Contents.json','w').write('{"info":{"author":"xcode","version":1}}')
    for n in todo:
        s=scene(); O[n](); c,r=fit(); cam((c[0]+1.6,c[1]-7,c[2]+2.6),tuple(c),(152/r if r>.2 else 150)); save(s,f'{OUT}/{n}.imageset'); print('ok',n,flush=True)
