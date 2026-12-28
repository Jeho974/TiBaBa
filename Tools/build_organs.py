"""Modèles d'organes, dans le repère du bébé de la même semaine. Schémas pédagogiques originaux : formes simplifiées, positions approchées.
Usage : python3 Tools/build_organs.py 6-42 [dossier d'essai]"""
import sys,os,math,numpy as np,bpy
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import sculpt,rig,build_baby as bb,build_weeks as bw
from preview import reset,obj,light,cam,world
from sculpt import Field,rot,spline,lerp
R3=np.array; I3=np.eye(3)
OUT=os.path.dirname(bb.OUT)+'/Organs'
COL=dict(cerveau=(.93,.60,.62),coeur=(.80,.12,.16),poumons=(.95,.62,.64),digestif=(.85,.48,.28),reins=(.60,.22,.24),squelette=(.96,.92,.82),muscles=(.78,.26,.24),nerveux=(.97,.80,.32),sens=(.40,.62,.86))
def marks(week):
    """Repères communs à l'embryon et au fœtus."""
    if week<10:
        g,I,H,hs=sculpt.embryo_frame(week); c=spline([I((0,-.10,.10),(0,-.12,.08)),I((0,-.25,-.06),(0,-.24,-.10)),I((0,-.28,-.26),(0,-.26,-.32)),I((0,-.17,-.45),(0,-.17,-.52)),I((0,.02,-.50),(0,-.02,-.58))],30)
        u=lerp(.52,.66,g); L=[sculpt.embryo_limbs(week,q) for q in(-1,1)]
        return dict(H=H+R3([0,.05,.04])*hs,R=I3,hs=.80*hs,face=H,spine=c,off=.050,chest=I((0,-.06,-.17),(0,-.05,-.20)),belly=I((0,-.03,-.33),(0,-.02,-.38)),pelvis=I((0,-.07,-.44),(0,-.05,-.50)),u=u,arms=[l[:3] for l in L],legs=[l[3:] for l in L],eye=[H+R3([q*.176,.262,-.060])*hs for q in(-1,1)],ear=[H+R3([q*.262,-.045,-.150])*hs for q in(-1,1)],nose=H+R3([0,.335,-.150])*hs,mouth=H+R3([0,.320,-.222])*hs,th=.7)
    q0=sculpt.pose(week); B=q0['B']; P=q0['P']; p=sculpt.params(week); H,R=rig.frame(week); A=lambda x,y,z: H+R@R3([x,y,z])
    return dict(H=A(0,-.01,.07),R=R,hs=1.0,face=H,spine=spline(q0['spine'],30),off=.060*B,chest=P(0,-.035,-.13),belly=P(0,-.005,-.35),pelvis=P(0,-.03,-.57),u=B,arms=[(q0['shoulder'][i],q0['elbow'][i],q0['wrist'][i]) for i in(0,1)],legs=[(q0['hip'][i],q0['knee'][i],q0['ankle'][i]) for i in(0,1)],eye=[A(q*.130,.270,-.056) for q in(-1,1)],ear=[A(q*.320,.0,-.03) for q in(-1,1)],nose=A(0,.385,-.117),mouth=A(0,.355,-.200),th=p['thick'])
def organs(week):
    m=marks(week); u=m['u']; w0=max(u,.90); H,R,hs=m['H'],m['R'],m['hs']; C,Bc,Pv=m['chest'],m['belly'],m['pelvis']; sp=m['spine']; T=float(np.clip((week-6)/34,0,1)); out={}
    lo,hi=(-.8,-.8,-1.25),(.8,1.05,.9)
    def make(n,fn,h,tris):
        F=Field(lo,hi,h); fn(F); v,f=F.mesh(.6); bb.outward(v,f); out[n]=(v,f,tris)
    A=lambda x,y,z: H+R@R3([x,y,z])*hs; up=lambda c,x,y,z: c+R3([x,y,z])*u
    def brain(F):
        gy=float(np.clip((week-20)/16,0,1))                                                       # les sillons apparaissent surtout après 24 SA
        for q in(-1,1):
            F.ell(A(q*.112,.015,.015),R3([.122,.235,.172])*hs,.02,R); F.ell(A(q*.130,-.02,-.095),R3([.095,.145,.080])*hs,.05,R)
        F.cap(A(0,-.34,.24),A(0,.34,.20),.012,.012,.03,'sub')
        F.ell(A(0,-.145,-.155),R3([.120,.075,.062])*hs,.03,R); F.cap(A(0,-.05,-.13),A(0,-.13,-.27),.042*hs,.032*hs,.04)
        if gy>0:
            r=np.random.RandomState(4)
            for i in range(46):
                z=r.uniform(-.2,1); a=r.uniform(0,6.28); s=math.sqrt(max(0,1-z*z)); d=R3([s*math.cos(a),s*math.sin(a),z]); t=np.cross(d,r.normal(size=3)); t/=np.linalg.norm(t); e=lambda k:(d+t*k)/np.linalg.norm(d+t*k); W=R3([.236,.262,.212])
                P=[A(*(e(k)*W+[0,.01,.0])) for k in(-.34,-.1,.12,.34)]; F.path(P,[.012*gy*hs]*4,.022,'sub')
    make('cerveau',brain,.011,1700)
    def heart(F):
        if week<8: F.path([up(C,.02,.10,-.10),up(C,-.06,.17,-.05),up(C,.05,.20,.0),up(C,-.02,.12,.08)],[.045*u,.066*u,.058*u,.035*u],.03); return    # tube cardiaque replié
        k=1.25-.35*T; c=up(C,.022,.055,.0); a=u*k
        for q in(-1,1): F.ell(c+R3([q*.036,.0,.030])*a,R3([.050,.052,.050])*a,.03*a)
        F.cap(c+R3([-.004,.004,.0])*a,c+R3([.044,.030,-.080])*a,.062*a,.020*a,.04*a)
        F.path([c+R3([0,.0,.05])*a,c+R3([.004,-.002,.112])*a,c+R3([.030,-.036,.128])*a,c+R3([.040,-.072,.09])*a,c+R3([.034,-.082,-.04])*a],[.022*a,.021*a,.019*a,.017*a,.014*a],.012); F.cap(c+R3([-.030,-.012,.05])*a,c+R3([-.034,-.02,.125])*a,.015*a,.014*a,.01)
    make('coeur',heart,.007,1000)
    def lungs(F):
        k=float(np.interp(week,[6,10,16,40],[.60,.78,.88,1.0])); t=C+R3([0,-.030,.02])*u
        F.cap(up(C,0,-.02,.17),up(C,0,-.03,.05),.014*u,.014*u,.01)
        for q in(-1,1):
            e=t+R3([q*.105,.0,-.01])*u; F.cap(up(C,0,-.03,.05),e,.012*u,.012*u,.01); F.ell(e,R3([.060,.095,.125])*u*k,.02); F.ell(e+R3([q*.008,-.012,-.065])*u*k,R3([.066,.092,.070])*u*k,.03)
            F.cap(e+R3([q*-.07,.10,.02])*u*k,e+R3([q*.08,-.06,-.045])*u*k,.006*u,.006*u,.012,'sub')
    make('poumons',lungs,.008,1200)
    def gut(F):
        g=float(np.interp(week,[6,12,40],[.70,.95,1.0])); c=Bc
        F.ell(up(c,-.055,.045,.085),R3([.125,.100,.070])*u*g,.02); F.ell(up(c,.060,.055,.100),R3([.075,.070,.045])*u*g,.04)                       # foie, volumineux avant la naissance
        F.path([up(c,.012,-.045,.24),up(c,.018,-.040,.13),up(c,.095,-.015,.075),up(c,.090,.03,.0),up(c,.020,.050,-.005)],[.012*u,.015*u,.040*u*g,.034*u*g,.016*u],.02)   # œsophage et estomac
        n=int(np.interp(week,[6,10,20,40],[2,4,6,7])); P=[]
        for i in range(n*8+1):
            t=i/8; s=t/n; P.append(up(c,.085*math.cos(math.pi*t)*(1-.3*s),.075+.022*math.sin(2*math.pi*t)-.02*s,-.020-.155*s+.010*math.sin(math.pi*t*2)))
        F.path(P,[.0185*u]*len(P),.006); F.cap(P[-1],up(Pv,0,-.05,.0),.018*u,.016*u,.01)
    make('digestif',gut,.0072,2000)
    def kidneys(F):
        z=float(np.interp(week,[6,9,12],[-.16,-.06,0])); k=float(np.interp(week,[6,10,20,40],[.95,1.0,1.02,1.06]))                                     # les reins remontent au premier trimestre
        for q in(-1,1):
            c=up(Bc,q*.095,-.090,.03+z); F.ell(c,R3([.036,.032,.058])*u*k,.01); F.ell(c+R3([-q*.036,.006,0])*u*k,R3([.018,.03,.020])*u*k,.02,op='sub'); F.path([c-R3([q*.015,0,0])*u,up(c,-q*.045,.03,-.08-z*.3),up(Pv,q*.012,.045,.03)],[.0098*w0]*3,.006)
        F.ell(up(Pv,0,.060,.010),R3([.040,.036,.042])*u,.01)
    make('reins',kidneys,.0068,1000)
    def bones(F):
        o=m['off']; N=len(sp)
        for i in range(N):
            d=sp[min(i+1,N-1)]-sp[max(i-1,0)]; n=R3([0,-d[2],d[1]]); n/=np.linalg.norm(n); n*=1 if n[1]<0 else -1; c=sp[i]+n*o; F.ell(c,R3([.026,.024,.0125])*u*(1.25 if i%1==0 else 1),.004)
        if week>=9:
            t=np.linspace(0,1,9)
            for j in range(9):
                k=3+int(j*1.15); a=sp[k]+R3([0,-.7*o,0]); w=(.150+.030*math.sin(math.pi*(j+1)/11))*u; z=-(.020+.010*j)*u
                for q in(-1,1): F.path([a+R3([q*w*math.sin(math.pi*x*.92),(.035+.185*(1-math.cos(math.pi*x*.92))/2*1.35)*u,z*2.2*x]) for x in t],[.0085*u]*9,.003)
            F.cap(up(C,0,.165,.05),up(C,0,.175,-.09),.012*u,.012*u,.01)
        for q in(-1,1): F.path([sp[-4]+R3([q*.02,-.6*o,0]),up(Pv,q*.085,-.045,.02),up(Pv,q*.070,.03,-.045),up(Pv,q*.015,.055,-.055)],[.020*u,.026*u,.018*u,.013*u],.02)
        r=.0135*w0*m['th']; e=lambda a,b,k:(a+(b-a)*k)
        for ch,w in((m['arms'],1),(m['legs'],1.35)):
            for a,b,c in ch:
                for s,t in((a,b),(b,c)): F.cap(e(s,t,.12),e(s,t,.88),r*w*.85,r*w*.85,.004); F.ell(e(s,t,.10),R3([1.5]*3)*r*w,.012); F.ell(e(s,t,.90),R3([1.5]*3)*r*w,.012)
        for i,(a,b,c) in enumerate(m['arms']):
            if week>=9:
                d=(c-b)/np.linalg.norm(c-b); s=np.cross(d,[0,0,1.]); s/=np.linalg.norm(s)+1e-9
                for j in(-1.5,-.5,.5,1.5): F.cap(c+d*.02*u+s*j*.012*u,c+d*.075*u+s*j*.018*u,.0055*u,.0045*u,.002)
        if week>=9:                                                                                              # voûte du crâne, orbites et fontanelle
            f=m['face']; A2=lambda x,y,z: f+R@R3([x,y,z])*(1 if week>=10 else hs/.80); k=1 if week>=10 else hs/.80
            F.ell(A2(0,.0,.055),R3([.262,.300,.270])*k,.02,R); F.ell(A2(0,.19,-.13),R3([.135,.120,.115])*k,.06,R); F.ell(A2(0,.0,.055),R3([.243,.281,.251])*k,.012,R,'sub'); F.ell(A2(0,.15,-.12),R3([.112,.105,.092])*k,.02,R,'sub')
            for q in(-1,1): F.ell(A2(q*.120,.300,-.050),R3([.056,.085,.050])*k,.012,R,'sub')
            F.ell(A2(0,.13,.32),R3([.055,.085,.08])*k*(1.15-.35*T),.012,R,'sub'); F.cap(A2(0,.30,.09),A2(0,.16,.36),.008,.008,.012,'sub'); F.ell(A2(0,-.05,-.30),R3([.16,.17,.11])*k,.02,R,'sub'); F.ell(A2(0,.325,-.130),R3([.022,.05,.026])*k,.01,R,'sub')
            F.path([A2(-.150,.02,-.155),A2(-.115,.17,-.235),A2(0,.265,-.262),A2(.115,.17,-.235),A2(.150,.02,-.155)],[.014*k,.018*k,.020*k,.018*k,.014*k],.01)
    make('squelette',bones,.0072,4200)
    def muscles(F):
        e=lambda a,b,k:(a+(b-a)*k); r=u*m['th']
        for ch,w in((m['arms'],.040),(m['legs'],.056)):
            for a,b,c in ch:
                for s,t,x in((a,b,1),(b,c,.82)):
                    n=np.cross(t-s,[.3,.9,.2]); n/=np.linalg.norm(n)+1e-9
                    for q in(-1,1): F.path([e(s,t,.04)+n*q*.008*r,e(s,t,.38)+n*q*.024*r,e(s,t,.68)+n*q*.020*r,e(s,t,.98)+n*q*.004*r],[.012*r,w*.70*x*r,w*.58*x*r,.011*r],.008)
        for q in(-1,1):
            F.path([up(C,q*.03,.135,.04),up(C,q*.10,.105,.06),e(m['arms'][0 if q<0 else 1][0],C,.12)],[.022*u,.042*u,.022*u],.02)                    # pectoraux
            for j in range(4): F.ell(up(Bc,q*.034,.165-.006*j,.115-.065*j),R3([.030,.020,.030])*u,.006)                                               # abdominaux
            F.path([up(C,q*.05,-.135,.10),up(C,q*.09,-.150,-.06),up(Bc,q*.05,-.150,.02),up(Pv,q*.05,-.110,.06)],[.018*u,.034*u,.030*u,.018*u],.02)     # dos
            F.path([up(C,q*.03,-.10,.19),up(C,q*.05,-.08,.12)],[.022*u,.030*u],.02)
    make('muscles',muscles,.0078,3200)
    def soft(F,P,a,b): Q=spline(P,22); F.path(list(Q),list(np.linspace(a,b,22)),.006)
    def nerves(F):
        o=m['off']*.55; N=len(sp); L=[sp[i]+R3([0,-o,0]) for i in range(N)]; F.path([A(0,-.05,-.12),A(0,-.13,-.27)]+L[1:N-3],[.030*hs,.024*hs]+[.0165*u]*(N-4),.02); F.ell(A(0,-.02,-.02),R3([.055,.060,.055])*hs,.03)
        e=lambda a,b,k:(a+(b-a)*k)
        for i,q in enumerate((-1,1)):
            a,b,c=m['arms'][i]; soft(F,[L[3],e(L[3],a,.6),a,e(a,b,.75),e(b,c,.3),c,c+(c-b)*.22],.0115*w0,.0055*w0); a,b,c=m['legs'][i]; soft(F,[L[-5],e(L[-5],a,.6),a,e(a,b,.8),e(b,c,.25),c,c+(c-b)*.10],.0125*w0,.0055*w0)
            for j in range(5,N-7,2): F.path([L[j],L[j]+R3([q*.09,.035,-.010])*u,L[j]+R3([q*.150,.115,-.03])*u],[.0068*w0,.0060*w0,.0045*w0],.004)
    make('nerveux',nerves,.0072,1900)
    def senses(F):
        for i,q in enumerate((-1,1)):
            F.ell(m['eye'][i],R3([.062]*3)*(hs if week>=10 else hs*.72),.004); E=m['ear'][i]; s=hs*(1 if week>=10 else .7)
            F.path([E+R3([0,.05*math.cos(t),.062*math.sin(t)])*s for t in np.linspace(-1.2,4.0,12)],[.014*s]*12,.006); F.cap(E,E-R3([q*.10,0,0])*s,.016*s,.012*s,.01); F.ell(E-R3([q*.12,0,0])*s,R3([.024,.024,.024])*s,.01)
        s=hs*(1 if week>=10 else .7); F.ell(m['nose'],R3([.034,.034,.030])*s,.01); F.ell(m['mouth']-R@R3([0,.045,0])*s,R3([.052,.070,.018])*s,.01)
        if week>=9:
            for a,b,c in m['arms']: F.ell(c+(c-b)/np.linalg.norm(c-b)*.10*u,R3([.028]*3)*u,.01)                                                       # toucher : bouts des doigts
    make('sens',senses,.0070,1500)
    return out
def build(week,test=None):
    v,f=sculpt.sculpt(week,.012 if week>=10 else .010); bbv=sculpt.sculpt(week,.0075)[0] if not test else v; C=(bbv.min(0)+bbv.max(0))/2; S=1/np.linalg.norm(bbv-C,axis=1).max()
    s=reset(); O=organs(week); L=[]
    for n,(ov,of,t) in O.items():
        o=obj(bb.pose(ov,C,S),of,n); o.data.materials.append(bw.simple(n,COL[n],.42)); bw.decimate(o,t); L.append(o)
    if not test: bw.export(f'{OUT}/organes-{week:02d}.usdz'); return
    b=obj(bb.pose(v,C,S),f,'corps'); mt=bpy.data.materials.new('v'); mt.use_nodes=True; nt=mt.node_tree; nt.nodes.clear(); a=nt.nodes.new('ShaderNodeBsdfTransparent'); d=nt.nodes.new('ShaderNodeBsdfDiffuse'); d.inputs[0].default_value=(1,.7,.62,1); w=nt.nodes.new('ShaderNodeLayerWeight'); w.inputs[0].default_value=.25; x=nt.nodes.new('ShaderNodeMixShader'); ot=nt.nodes.new('ShaderNodeOutputMaterial'); nt.links.new(w.outputs[1],x.inputs[0]); nt.links.new(a.outputs[0],x.inputs[1]); nt.links.new(d.outputs[0],x.inputs[2]); nt.links.new(x.outputs[0],ot.inputs[0]); b.data.materials.append(mt)
    s.cycles.samples=10; s.render.resolution_x=s.render.resolution_y=300; world((.35,.22,.26),.9); light((-2.6,-3,3),200,1.6,(1,1,1)); light((3.2,-1.6,1.6),140,1.6,(1,.8,.75)); cam((-3.6,-4.8,.7),(0,0,0),88)
    from PIL import Image
    W=Image.new('RGB',(5*300,2*300))
    for i in range(10):
        for j,o in enumerate(L): o.hide_render=(i<9 and j!=i) or (i==9 and list(O)[j] in('muscles','squelette'))
        s.render.filepath=f'/tmp/o{week}.png'; bpy.ops.render.render(write_still=True); W.paste(Image.open(f'/tmp/o{week}.png').convert('RGB'),(i%5*300,i//5*300))
    W.save(f'{test}/organes-{week:02d}.jpg',quality=88)
if __name__=='__main__':
    a=sys.argv[1]; W=range(int(a.split('-')[0]),int(a.split('-')[1])+1) if '-' in a else [int(x) for x in a.split(',')]
    for w in W: build(w,sys.argv[2] if len(sys.argv)>2 else None); print('fini',w,flush=True)
