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
        return v+s.lo,f[:,::-1]

def lerp(a,b,t): return a+(b-a)*t
def spline(P,n=40):
    from scipy.interpolate import CubicSpline
    P=np.array(P,float); return CubicSpline(np.arange(len(P)),P)(np.linspace(0,len(P)-1,n))

def params(week):
    """Proportions indicatives : la tête passe d'environ 1/2 à 1/4 de la longueur totale."""
    t=np.clip((week-11)/29,0,1)
    return dict(t=t, body=np.interp(week,[10,12,16,20,24,28,32,36,40],[.74,.80,.90,.97,1.0,1.03,1.05,1.07,1.09]),
      thick=np.interp(week,[10,12,16,20,24,28,32,36,40],[1.06,1.04,1.06,1.10,1.14,1.20,1.29,1.38,1.46]),
      cheek=np.interp(week,[10,16,24,32,40],[.30,.36,.50,.80,1.0]),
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
    F.cap(a+d*.0*s-up*.025*s,a+d*.125*s-up*.05*s,.046*s,.036*s,.05*s)
    F.ell(a+d*.125*s-up*.052*s,[.058*s,.028*s,.05*s],.04*s,np.column_stack([lat,up,d]))
    for i,(o,r,l) in enumerate([(-.040,.0205,.200),(-.013,.0150,.196),(.008,.0142,.188),(.028,.0135,.178),(.046,.0130,.165)]):
        F.cap(a+d*(l-.045)*s+lat*o*s-up*.052*s,a+d*l*s+lat*o*1.08*s-up*.058*s,r*s*.95,r*s,.010*s)

def head(F,C,R,p,s):
    """Tête et visage dans un repère local (x latéral, y avant, z haut)."""
    ch=p['cheek']; t=p['t']
    L=lambda x,y,z: C+R@(np.array([x,y,z])*s)
    E=lambda c,r,k,op='add',Q=None: F.ell(L(*c),np.array(r)*s,k*s,R if Q is None else R@Q,op)
    K=lambda a,b,ra,rb,k,op='add': F.cap(L(*a),L(*b),ra*s,rb*s,k*s,op)
    E((0,-.070,.070),(.342,.412,.322),.1)                 # crâne
    E((0,.13,.09),(.300,.265,.270),.16)                   # front
    E((0,.17,-.12),(.225+.02*ch,.215,.215),.14)           # massif facial
    E((0,.215,-.262),(.105+.035*ch,.115,.075+.01*ch),.10) # mâchoire
    E((0,.318,-.268),(.050,.038,.036),.055)               # menton
    for q in (-1,1):
        E((q*(.150+.012*ch),.225+.03*ch,-.140-.02*ch),(.095+.040*ch,.090+.034*ch,.092+.034*ch),.10)  # joues
        E((q*.128,.392,-.012),(.080,.050,.050),.06,'sub')                # orbite
        E((q*.126,.303,-.016),(.084,.080,.066),.022)                     # globe et paupière
        pts=[(q*(.126+dx),y,-.034+z) for dx,y,z in [(-.074,.338,.012),(-.045,.366,-.006),(-.012,.381,-.015),(.022,.379,-.015),(.054,.360,-.006),(.080,.326,.010)]]
        for a,b in zip(pts,pts[1:]): K(a,b,.0085,.0085,.008,'sub')       # fente palpébrale
        E((q*.118,.350,.070),(.085,.026,.014),.05)                       # arcade
        E((q*.036,.398,-.116),(.025,.030,.021),.020)                     # aile du nez
        E((q*.0185,.424,-.134),(.0095,.013,.0075),.008,'sub')            # narine
        Q=rot('z',-q*14)@rot('x',-14); e=(q*.322,-.035,-.050)            # oreille
        E(e,(.034,.060,.074),.045,Q=Q)
        E((q*.360,-.022,-.050),(.020,.036,.046),.016,'sub',Q)
        E((q*.346,-.040,-.045),(.011,.024,.032),.014,Q=Q)
        E((q*.326,-.012,-.112),(.024,.030,.026),.030,Q=Q)
        E((q*.345,.012,-.066),(.012,.013,.018),.016,Q=Q)
    K((0,.335,.025),(0,.398,-.092),.028,.034,.055)                       # arête du nez
    E((0,.417,-.108),(.036,.032,.030),.030)                              # bout du nez
    K((0,.386,-.152),(0,.388,-.176),.009,.010,.014,'sub')                # philtrum
    E((0,.322,-.205),(.100,.062,.060),.06)                               # muqueuse
    for q in (-1,1):
        K((q*.014,.396,-.189),(q*.066,.352,-.207),.0200,.0100,.016)      # lèvre sup.
        K((0,.386,-.227),(q*.052,.354,-.218),.0215,.0110,.016)           # lèvre inf.
    M=[(-.076,.346,-.212),(-.034,.396,-.2085),(0,.408,-.212),(.034,.396,-.2085),(.076,.346,-.212)]
    for a,b in zip(M,M[1:]): K(a,b,.0075,.0075,.008,'sub')
    E((0,.360,-.250),(.045,.020,.010),.02,'sub')                         # sillon mentonnier

def fetus(week,h=.0075):
    p=params(week); B=p['body']; th=p['thick']; lb=p['limb']; t=p['t']
    F=Field((-.78,-.85,-1.62),(.78,1.02,.92),h)
    P=lambda x,y,z: np.array([x,y,z])*B
    # tronc : dos arrondi en C
    sp=[P(0,.02,.00),P(0,-.085,-.17),P(0,-.150,-.38),P(0,-.150,-.60),P(0,-.075,-.82),P(0,.03,-.96)]
    w=.74+.27*th
    F.cap(sp[0]+[0,.06,.10],sp[1],.155*w*B**.5,.165*w*B,.12)
    for c,r in [((0,-.055,-.20),(.215,.165,.160)),((0,-.055,-.40),(.225,.195,.200)),((0,-.020,-.61),(.225,.215,.200)),((0,-.045,-.83),(.205,.180,.170))]:
        F.ell(P(*c),np.array(r)*B*w,.13)
    F.ell(P(0,.105,-.56),np.array((.17,.12,.17))*B*w,.12)                # ventre
    for q in (-1,1):
        F.ell(P(q*.095,-.155,-.90),np.array((.112,.125,.125))*B*w,.045)  # fesses
        F.cap(P(q*.09,-.11,-.13),P(q*.225,-.04,-.17),.085*th*B,.080*th*B,.10) # épaules
    # jambes repliées, chevilles croisées
    kz=np.array([0,.02,.055])*np.sin(week*1.1); kn2=np.array([0,-.02,-.05])*np.cos(week*.8)
    for q,kn,an,fd in [(-1,P(-.265,.43*lb,-.60),P(.030,.42*lb,-.93),(.38,.70,-.30)),(1,P(.258,.46*lb,-.56),P(-.055,.57*lb,-.86),(-.42,.72,-.18))]:
        kn=kn+(kz if q>0 else kn2); an=an+(kz if q>0 else kn2)*.6; hp=P(q*.135,-.02,-.89)
        F.cap(hp,kn,.128*th*B,.086*th*B,.06); F.ell(kn,np.array([.082]*3)*th*B,.03)
        mid=kn*.62+an*.38+np.array([0,-.03,-.02])*B
        F.path([kn,mid,an],[.080*th*B,.079*th*B,.047*th*B],.03)
        foot(F,an,fd,np.array([fd[0]*.3,.5,.75]),B*.98*(.9+.1*th),-q,th)
    # bras : une main près de la bouche, l'autre sur la poitrine
    dz=np.array([0,-.02,-.10])*(1-min(1,t*2.2))
    for q,el,wr,hd,up,cu in [(-1,P(-.345,.185,-.41*lb),P(-.225,.440,-.275),(.10,.22,.95),(-.75,.62,.1),.85),(1,P(.345,.165,-.43*lb),P(.185,.420,-.335),(-.80,.22,.42),(.2,.93,.2),.45)]:
        wr=wr+dz; sh=P(q*.235,-.05,-.18)
        F.cap(sh,el,.082*th*B,.064*th*B,.05); F.ell(el,np.array([.062]*3)*th*B,.02)
        m=el*.6+wr*.4; F.path([el,m,wr],[.064*th*B,.063*th*B,.040*th*B],.025)
        hand(F,wr,hd,up,B*.95*(.92+.08*th),cu,q,th)
    hs=lerp(.93,1.0,t)
    head(F,P(0,.06,.0)+np.array([0,.125,.285])*hs,rot('x',-26-4*t+5*np.sin(week*1.3))@rot('y',4*np.cos(week*.9)),p,hs)
    return F.mesh()

def embryo(week,h=.005):
    """Embryon stylisé 6 à 9 SA : corps en C, bourgeons des membres, queue qui régresse."""
    F=Field((-.5,-.62,-.90),(.5,.72,.80),h); g=float(np.clip((week-6)/3,0,1)); I=lambda a,b: lerp(np.array(a,float),np.array(b,float),g)
    c=spline([I((0,-.10,.10),(0,-.14,.06)),I((0,-.24,-.04),(0,-.25,-.13)),I((0,-.28,-.24),(0,-.26,-.34)),I((0,-.18,-.44),(0,-.15,-.52)),I((0,.02,-.50),(0,.00,-.57)),I((0,.18,-.40),(0,.10,-.54))],30)
    r=np.interp(np.linspace(0,1,30),np.linspace(0,1,6),[lerp(.13,.17,g),lerp(.135,.18,g),lerp(.13,.17,g),lerp(.10,.13,g),.065,lerp(.022,.030,g)])
    F.path(list(c),list(r),.05)
    H=I((0,.05,.20),(0,.06,.32)); hs=lerp(.70,1.0,g)
    F.ell(H,np.array([.29,.35,.30])*hs,.10); F.ell(H+np.array([0,.24,-.16])*hs,np.array([.17,.16,.15])*hs,.12)
    F.ell(H+np.array([0,.16,.06])*hs,np.array([.24,.22,.22])*hs,.12)
    F.ell(I((0,-.06,-.16),(0,-.05,-.22)),I((.15,.17,.19),(.19,.20,.23)),.10); F.ell(I((0,.10,-.10),(0,.10,-.10)),I((.11,.11,.11),(.12,.10,.11)),.07)
    for q in (-1,1):
        e=H+np.array([q*.215,.235,-.045])*hs
        F.ell(e,np.array([.060,.066,.066])*hs,.03); F.ell(e+np.array([q*.045,.035,0])*hs,np.array([.030,.034,.034])*hs,.015,op='sub')
        F.ell(H+np.array([q*.245,-.05,-.17])*hs,np.array([.022,.036,.036])*hs,.03)
        F.ell(H+np.array([q*.045,.385,-.13])*hs,np.array([.014,.012,.012])*hs,.015,op='sub')
        F.path([I((q*.14,-.06,-.08),(q*.17,-.06,-.07)),I((q*.20,.03,-.10),(q*.255,.10,-.18)),I((q*.215,.10,-.10),(q*.19,.26,-.11))],[.062,.054,.042],.04)
        w=wh=I((q*.215,.13,-.10),(q*.165,.315,-.085)); F.ell(w,I((.034,.050,.050),(.034,.062,.056)),.03)
        F.path([I((q*.11,-.08,-.38),(q*.13,-.04,-.46)),I((q*.16,.02,-.38),(q*.215,.15,-.43)),I((q*.17,.07,-.38),(q*.14,.23,-.53))],[.062,.056,.042],.04)
        w=I((q*.17,.10,-.38),(q*.12,.275,-.55)); F.ell(w,I((.032,.048,.044),(.034,.064,.046)),.03)
        if g>.6:
            for j in range(4): F.cap(wh+[0,.03,(j-1.5)*.022],wh+[-q*.015,.082,(j-1.5)*.030],.013,.011,.012)
    for i in range(7,24):
        n=c[i]-c[i-1]; o=np.array([0,n[2],-n[1]]); o/=np.linalg.norm(o)+1e-9
        if o@(c[i]-np.array([0,.05,-.2]))<0: o=-o
        for q in(-1,1): F.ell(c[i]+o*r[i]*.90+[q*.038,0,0],[.026,.020,.013],.014)
    return F.mesh()

def sculpt(week,h=None):
    return embryo(week,min(h or .005,.007)) if week<10 else fetus(week,h or .0075)
