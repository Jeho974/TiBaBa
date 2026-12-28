"""Sculpture procédurale originale du bébé TiBaBa (champs de distance signés -> maillage).
Aucune ressource tierce : toutes les formes sont définies ici. Usage : voir build_baby.py"""
import numpy as np
from skimage import measure

def rot(ax, deg):
    a=np.radians(deg); c,s=np.cos(a),np.sin(a)
    return {'x':np.array([[1,0,0],[0,c,-s],[0,s,c]]),'y':np.array([[c,0,s],[0,1,0],[-s,0,c]]),'z':np.array([[c,-s,0],[s,c,0],[0,0,1]])}[ax]

class Field:
    """Grille SDF avec opérations locales (union / soustraction lisses)."""
    def __init__(s, lo, hi, h):
        s.lo=np.array(lo,float); s.h=h
        s.n=np.ceil((np.array(hi)-s.lo)/h).astype(int)+1
        s.d=np.full(s.n, 9.0, np.float32)
    def _box(s,c,r):
        a=np.clip(np.floor((c-r-s.lo)/s.h).astype(int),0,s.n); b=np.clip(np.ceil((c+r-s.lo)/s.h).astype(int)+1,0,s.n)
        sl=tuple(slice(i,j) for i,j in zip(a,b))
        ax=[(s.lo[i]+s.h*np.arange(a[i],b[i])).astype(np.float32) for i in range(3)]
        return sl,np.meshgrid(*ax,indexing='ij',sparse=True)
    def _put(s,sl,e,k,op):
        d=s.d[sl]
        if d.size==0: return
        if op=='add':
            m=np.maximum(k-np.abs(d-e),0)/k; s.d[sl]=np.minimum(d,e)-m*m*m*k/6
        else:
            e=-e; m=np.maximum(k-np.abs(d-e),0)/k; s.d[sl]=np.maximum(d,e)+m*m*m*k/6
    def ell(s,c,r,k=.05,R=None,op='add'):
        c=np.array(c,float); r=np.array(r,float); sl,(X,Y,Z)=s._box(c,r.max()+k*1.5+.02)
        P=[X-c[0],Y-c[1],Z-c[2]]
        if R is not None: P=[R[0,i]*P[0]+R[1,i]*P[1]+R[2,i]*P[2] for i in range(3)]
        k0=np.sqrt(sum((p/q)**2 for p,q in zip(P,r))); k1=np.sqrt(sum((p/q**2)**2 for p,q in zip(P,r)))
        s._put(sl,(k0*(k0-1)/np.maximum(k1,1e-6)).astype(np.float32),k,op)
    def cap(s,a,b,ra,rb,k=.05,op='add'):
        a=np.array(a,float); b=np.array(b,float); m=(a+b)/2
        sl,(X,Y,Z)=s._box(m,np.linalg.norm(b-a)/2+max(ra,rb)+k*1.5+.02)
        v=b-a; L=max(v@v,1e-9); P=(X-a[0],Y-a[1],Z-a[2])
        t=np.clip((P[0]*v[0]+P[1]*v[1]+P[2]*v[2])/L,0,1); t2=t*t*(3-2*t)*.4+t*.6
        s._put(sl,(np.sqrt((P[0]-t*v[0])**2+(P[1]-t*v[1])**2+(P[2]-t*v[2])**2)-(ra+(rb-ra)*t2)).astype(np.float32),k,op)
    def path(s,pts,rs,k=.03,op='add'):
        for i in range(len(pts)-1): s.cap(pts[i],pts[i+1],rs[i],rs[i+1],k,op)
    def mesh(s,smooth=.8):
        from scipy.ndimage import gaussian_filter
        d=gaussian_filter(s.d,smooth) if smooth else s.d
        v,f,_,_=measure.marching_cubes(d,0,spacing=(s.h,)*3)
        return v+s.lo,f

def lerp(a,b,t): return a+(b-a)*t
def spline(P,n=40):
    from scipy.interpolate import CubicSpline
    P=np.array(P,float); return CubicSpline(np.arange(len(P)),P)(np.linspace(0,len(P)-1,n))

def params(week):
    """Proportions indicatives : la tête passe d'environ 1/2 à 1/4 de la longueur totale."""
    t=np.clip((week-11)/29,0,1)
    return dict(t=t, body=np.interp(week,[10,12,16,20,24,28,32,36,40],[.77,.82,.92,1.0,1.06,1.11,1.16,1.20,1.24]),
      thick=np.interp(week,[10,12,16,20,24,28,32,36,40],[1.04,1.02,1.03,1.06,1.10,1.16,1.24,1.32,1.40]),
      cheek=np.interp(week,[10,16,24,32,40],[.45,.55,.70,.90,1.0]),
      limb=np.interp(week,[10,12,16,20,40],[.74,.80,.90,.97,1.0]))

def hand(F,w,d,up,s,curl,side,th):
    """Main : paume + 5 doigts articulés. d=direction, up=dos de la main."""
    d=np.array(d,float); d/=np.linalg.norm(d); up=np.array(up,float); up-=d*(up@d); up/=np.linalg.norm(up); lat=np.cross(d,up)*side
    pal=w+d*.075*s; F.ell(pal,[.062*s,.030*s*th**.5,.078*s],.03*s,np.column_stack([lat,up,d]))
    for i,(o,l) in enumerate([(-.048,.082),(-.017,.098),(.016,.094),(.046,.074)]):
        b=w+d*(.128-.012*abs(i-1.3))*s+lat*o*s; r=.0165*s*(.75+.25*th)
        d1=d*np.cos(curl*.55)-up*np.sin(curl*.55)+lat*o*1.4; d2=d*np.cos(curl*1.35)-up*np.sin(curl*1.35)+lat*o*.6; d3=d*np.cos(curl*2.1)-up*np.sin(curl*2.1)
        p1=b+d1*l*.46*s; p2=p1+d2*l*.34*s; p3=p2+d3*l*.26*s
        F.path([b-d*.03*s,b,p1,p2,p3],[r*1.05,r*1.12,r*1.02,r*.96,r*.84],.009*s)
    b=w+d*.035*s-lat*.045*s; p=b+(d*.55-lat*.8-up*.25)*.05*s; q=p+(d*.93-lat*.12-up*.3)*.045*s
    F.path([b,p,q],[.024*s,.019*s,.0155*s],.014*s)

def foot(F,a,d,up,s,side,th):
    d=np.array(d,float); d/=np.linalg.norm(d); up=np.array(up,float); up-=d*(up@d); up/=np.linalg.norm(up); lat=np.cross(d,up)*side
    F.ell(a-d*.025*s-up*.035*s,[.048*s,.046*s,.055*s],.04*s,np.column_stack([lat,up,d]))
    F.cap(a+d*.0*s-up*.025*s,a+d*.125*s-up*.045*s,.050*s,.042*s,.05*s)
    F.ell(a+d*.125*s-up*.052*s,[.060*s,.036*s,.052*s],.04*s,np.column_stack([lat,up,d]))
    for i,(o,r,l) in enumerate([(-.040,.0205,.200),(-.013,.0150,.196),(.008,.0142,.188),(.028,.0135,.178),(.046,.0130,.165)]):
        F.cap(a+d*(l-.045)*s+lat*o*s-up*.052*s,a+d*l*s+lat*o*1.08*s-up*.058*s,r*s*.95,r*s,.010*s)

def head(F,C,R,p,s):
    """Tête et visage de nourrisson dans un repère local (x latéral, y avant, z haut) : front bombé, joues pleines, petit nez, menton court."""
    ch=p['cheek']
    L=lambda x,y,z: C+R@(np.array([x,y,z])*s)
    E=lambda c,r,k,op='add',Q=None: F.ell(L(*c),np.array(r)*s,k*s,R if Q is None else R@Q,op)
    K=lambda a,b,ra,rb,k,op='add': F.cap(L(*a),L(*b),ra*s,rb*s,k*s,op)
    E((0,-.045,.065),(.336,.358,.318),.1)                 # crâne
    E((0,.120,.115),(.290,.246,.262),.14)                 # front
    E((0,.150,-.095),(.245+.012*ch,.215,.185),.14)        # massif facial
    E((0,.195,-.205),(.125+.030*ch,.125,.080),.11)        # mâchoire
    E((0,.300,-.232),(.044,.040,.032),.06)                # menton
    for q in (-1,1):
        E((q*(.158+.012*ch),.236+.018*ch,-.128-.016*ch),(.098+.030*ch,.096+.022*ch,.088+.024*ch),.10)  # joues
        E((q*.132,.400,-.030),(.082,.042,.044),.08,'sub')                # orbite, peu creusée
        E((q*.130,.276,-.038),(.096,.082,.068),.055)                     # globe et paupière
        pts=[(q*(.130+dx),y,-.056+z) for dx,y,z in [(-.066,.322,.008),(-.040,.348,-.007),(-.010,.360,-.014),(.022,.357,-.013),(.052,.338,-.005),(.078,.306,.009)]]
        for a,b in zip(pts,pts[1:]): K(a,b,.0085,.0085,.009,'sub')       # paupières closes
        E((q*.029,.372,-.123),(.021,.024,.018),.022)                     # aile du nez
        E((q*.0155,.398,-.139),(.0080,.011,.0060),.008,'sub')            # narine
        Q=rot('z',-q*14)@rot('x',-10); e=(q*.318,.000,-.030)            # oreille
        E(e,(.032,.058,.074),.045,Q=Q)
        E((q*.354,.012,-.028),(.018,.034,.046),.016,'sub',Q)
        E((q*.340,-.006,-.023),(.011,.023,.032),.014,Q=Q)
        E((q*.322,.022,-.088),(.023,.028,.024),.030,Q=Q)
        E((q*.340,.044,-.044),(.012,.013,.018),.016,Q=Q)
    K((0,.316,-.030),(0,.368,-.100),.020,.026,.070)                      # arête basse
    E((0,.388,-.117),(.033,.027,.026),.030)                              # bout du nez arrondi
    K((0,.366,-.152),(0,.370,-.170),.008,.009,.014,'sub')                # philtrum
    E((0,.308,-.190),(.092,.062,.050),.06)                               # muqueuse
    for q in (-1,1):
        K((q*.013,.378,-.180),(q*.056,.344,-.196),.0195,.0100,.016)      # lèvre sup.
        K((0,.366,-.212),(q*.042,.342,-.205),.0205,.0110,.016)           # lèvre inf.
    M=[(-.064,.340,-.200),(-.030,.379,-.1965),(0,.389,-.200),(.030,.379,-.1965),(.064,.340,-.200)]
    for a,b in zip(M,M[1:]): K(a,b,.0070,.0070,.008,'sub')
    E((0,.346,-.232),(.036,.014,.008),.02,'sub')                         # sillon mentonnier

def pose(week):
    """Repères du corps en position fœtale. La pose varie doucement d'un stade à l'autre."""
    p=params(week); B=p['body']; lb=p['limb']; a=np.sin(week*1.3); b=np.cos(week*.9); low=np.array([0,.02,-.075])*np.clip((23-week)/12,0,1)
    P=lambda x,y,z: np.array([x,y,z])*B
    return dict(B=B,P=P,
      head=P(0,.0,.0)+np.array([0,.130,.292]), tilt=-15-2.5*a, turn=5*b,
      spine=[P(0,-.075,.10),P(0,-.170,-.06),P(0,-.225,-.26),P(0,-.215,-.46),P(0,-.120,-.64)],
      hip=[P(q*.115,-.045,-.64) for q in (-1,1)],
      knee=[P(-.215,.350*lb+.01*a,-.40+.025*b),P(.205,.365*lb-.01*a,-.36-.02*b)],
      ankle=[P(.045,.315*lb,-.735),P(-.050,.405*lb,-.665)],
      shoulder=[P(q*.200,-.075,-.045) for q in (-1,1)],
      elbow=[P(-.290,.140,-.300),P(.290,.155,-.315)+low*.5],
      wrist=[P(-.185,.405,-.215+.015*b),P(.155,.375,-.262+.012*a)+low])

def fetus(week,h=.0075):
    p=params(week); q0=pose(week); B=q0['B']; P=q0['P']; th=p['thick']; t=p['t']; n=lambda *r: np.array(r)*B
    F=Field((-.76,-.76,-1.22),(.76,1.05,.86),h); w=.80+.20*th; sp=q0['spine']
    # tronc : dos rond, cage et ventre pleins
    F.path(sp,[.150*w*B,.185*w*B,.200*w*B,.200*w*B,.175*w*B],.10)
    F.ell(P(0,-.030,-.13),n(.220,.190,.175)*w,.12); F.ell(P(0,-.030,-.34),n(.225,.215,.215)*w,.13)
    F.ell(P(0,.050,-.40),n(.180,.165,.180)*w,.12)                          # ventre
    F.cap(P(0,-.03,.02),q0['head']+[0,-.09,-.10],.160*w*B,.215,.16)        # nuque courte
    for i,q in enumerate((-1,1)):
        F.ell(P(q*.095,-.135,-.665),n(.120,.135,.130)*w,.05)               # fesses
        F.cap(P(q*.08,-.10,-.02),q0['shoulder'][i],.095*th*B,.088*th*B,.09)
    # jambes : genoux remontés vers le ventre, chevilles croisées
    for i,q in enumerate((-1,1)):
        hp,kn,an=q0['hip'][i],q0['knee'][i],q0['ankle'][i]
        F.path([hp,hp*.45+kn*.55+n(q*.012,0,-.012),kn],[.128*th*B,.110*th*B,.084*th*B],.05); F.ell(kn,np.array([.082]*3)*th*B,.03)
        calf=kn*.6+an*.4+n(0,-.030,-.012); F.path([kn,calf,an],[.078*th*B,.082*th*B,.056*th*B],.035)
        fd=np.array([-q*.42,.90,-.02]); foot(F,an,fd,np.array([-q*.25,.10,.95]),B*.98*(.92+.10*th),-q,th)
    # bras repliés : une main près de la joue, l'autre sur la poitrine
    for i,(q,hd,up,cu) in enumerate([(-1,(.70,.10,.66),(-.20,.96,.05),1.0),(1,(-.92,.20,.22),(.12,.95,.25),.8)]):
        sh,el,wr=q0['shoulder'][i],q0['elbow'][i],q0['wrist'][i]
        F.path([sh,sh*.5+el*.5+n(q*.012,-.006,0),el],[.088*th*B,.080*th*B,.066*th*B],.045); F.ell(el,np.array([.064]*3)*th*B,.025)
        m=el*.62+wr*.38; F.path([el,m,wr],[.066*th*B,.067*th*B,.044*th*B],.03)
        hand(F,wr,hd,up,B*.98*(.92+.08*th),cu,q,th)
    head(F,q0['head'],rot('x',q0['tilt'])@rot('y',q0['turn']),p,1.0)
    return F.mesh()

def embryo_frame(week):
    g=float(np.clip((week-6)/3,0,1)); I=lambda a,b: lerp(np.array(a,float),np.array(b,float),g)
    return g,I,I((0,.06,.20),(0,.07,.32)),lerp(.72,1.0,g)

def embryo_limbs(week,q):
    """Épaule, coude, poignet, hanche, genou, cheville. À 6 SA, les membres ne sont que des bourgeons ; ceux des jambes ont quelques jours de retard."""
    g,I,_,_=embryo_frame(week); a=float(np.interp(week,[6,7,8,9],[.30,.62,.90,1])); l=float(np.interp(week,[6,7,8,9],[.16,.45,.82,1]))
    sh,el,wr=I((q*.135,-.05,-.08),(q*.175,-.05,-.08)),I((q*.200,.05,-.12),(q*.255,.10,-.22)),I((q*.190,.125,-.13),(q*.165,.255,-.150))
    hp,kn,an=I((q*.105,-.06,-.40),(q*.125,-.06,-.47)),I((q*.165,.04,-.39),(q*.200,.155,-.40)),I((q*.155,.105,-.40),(q*.095,.215,-.545))
    return sh,sh+(el-sh)*a,sh+(wr-sh)*a,hp,hp+(kn-hp)*l,hp+(an-hp)*l

def embryo(week,h=.005):
    """Embryon stylisé 6 à 9 SA : corps en C, bourgeons des membres, queue qui régresse."""
    F=Field((-.5,-.66,-.90),(.5,.72,.80),h); g,I,H,hs=embryo_frame(week)
    c=spline([I((0,-.10,.10),(0,-.12,.08)),I((0,-.25,-.06),(0,-.24,-.10)),I((0,-.28,-.26),(0,-.26,-.32)),I((0,-.17,-.45),(0,-.17,-.52)),I((0,.02,-.50),(0,-.02,-.58)),I((0,.17,-.40),(0,.08,-.55))],36)
    r=np.interp(np.linspace(0,1,36),np.linspace(0,1,6),[lerp(.14,.18,g),lerp(.145,.19,g),lerp(.135,.185,g),lerp(.105,.15,g),lerp(.065,.075,g),lerp(.024,.020,g)])
    F.path(list(c),list(r),.05)
    F.ell(H,np.array([.285,.330,.295])*hs,.10); F.ell(H+np.array([0,.17,.05])*hs,np.array([.235,.215,.225])*hs,.12)   # crâne et front
    F.ell(H+np.array([0,.215,-.165])*hs,np.array([.165,.150,.140])*hs,.10)                                            # face
    F.ell(H+np.array([0,.335,-.150])*hs,np.array([.034,.036,.030])*hs,.05)                                            # nez
    F.cap(H+np.array([-.052,.345,-.222])*hs,H+np.array([.052,.345,-.222])*hs,.007*hs,.007*hs,.018,'sub')               # bouche
    F.ell(I((0,-.05,-.16),(0,-.03,-.22)),I((.155,.18,.19),(.195,.21,.23)),.10); F.ell(I((0,.09,-.12),(0,.09,-.16)),I((.115,.115,.12),(.135,.125,.14)),.08)
    for q in (-1,1):
        e=H+np.array([q*.176,.262,-.060])*hs; F.ell(e,np.array([.052,.050,.050])*hs,.022)                             # œil
        if g>.5: F.cap(e+np.array([-q*.030,.048,-.012])*hs,e+np.array([q*.040,.020,-.012])*hs,.005,.005,.012,'sub')    # paupière
        o=H+np.array([q*.262,-.045,-.150])*hs; F.ell(o,np.array([.022,.040,.048])*hs,.03); F.ell(o+np.array([q*.022,.006,0])*hs,np.array([.012,.020,.026])*hs,.014,op='sub')
        sh,el,wr,hp,kn,an=embryo_limbs(week,q)
        F.path([sh,el,wr],[lerp(.064,.068,g),.058,.044],.04); F.ell(wr+[-q*.012,.030,.010],I((.034,.046,.046),(.036,.052,.044)),.03)
        F.path([hp,kn,an],[lerp(.064,.080,g),lerp(.056,.066,g),.044],.04); F.ell(an+[-q*.010,.036,-.010],I((.032,.044,.040),(.036,.060,.034)),.03)
        if g>.6:
            for j in range(4): F.cap(wr+[-q*.010,.050,(j-1.5)*.020+.010],wr+[-q*.030,.096,(j-1.5)*.027+.014],.0125,.0105,.011)
            for j in range(5): F.cap(an+[-q*.010+(j-2)*.013,.070,-.012],an+[-q*.012+(j-2)*.016,.104,-.016],.0095,.0085,.009)
    if g<.6:                                                                                                          # somites
        for i in range(9,28):
            n=c[i]-c[i-1]; o=np.array([0,n[2],-n[1]]); o/=np.linalg.norm(o)+1e-9
            if o@(c[i]-np.array([0,.05,-.2]))<0: o=-o
            for q in(-1,1): F.ell(c[i]+o*r[i]*.92+[q*.036,0,0],[.024,.018,.011],.016)
    return F.mesh()

def tint(week,v):
    """Teintes par sommet (multiplicateurs RVB) : lèvres, joues, paupières, mains et pieds ; œil pigmenté de l'embryon."""
    c=np.ones_like(v); spot=lambda x,r,k: np.clip(np.exp(-((np.linalg.norm(v-x,axis=1)/r)**2))*k,0,1)[:,None]
    def mix(m,col): c[:]=c*(1-m)+c*np.array(col)*m
    if week<10:
        g,I,H,hs=embryo_frame(week)
        for q in (-1,1):
            e=H+np.array([q*.196,.292,-.060])*hs; d=np.linalg.norm(v-e,axis=1); m=1/(1+np.exp((d-.040*hs)/(.011*hs))); mix((m*lerp(.86,.45,g))[:,None],(.20,.17,.24))
        return c
    q0=pose(week); R=rot('x',q0['tilt'])@rot('y',q0['turn']); L=lambda x,y,z: q0['head']+R@np.array([x,y,z]); B=q0['B']
    for q in (-1,1):
        mix(spot(L(q*.190,.300,-.140),.085,.55),(1.0,.76,.74)); mix(spot(L(q*.130,.360,-.045),.060,.30),(.95,.74,.76)); mix(spot(L(q*.350,.00,-.03),.070,.45),(1.0,.76,.74))
    for x in (-.038,0,.038): mix(spot(L(x,.376-abs(x)*.5,-.198),.030,.55),(.94,.58,.60))
    mix(spot(L(0,.405,-.117),.045,.35),(1.0,.80,.78))
    for k in ('wrist','ankle'):
        for x in q0[k]: mix(spot(x+np.array([0,.06,0]),.12*B,.35),(1.0,.80,.78))
    return c

def sculpt(week,h=None):
    return embryo(week,min(h or .005,.007)) if week<10 else fetus(week,h or .0075)
