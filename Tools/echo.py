"""Galerie d'échographies pédagogique : images entièrement synthétiques, calculées à partir de sculpt.py. Aucun cliché réel n'est utilisé.
Usage : python3 Tools/echo.py [identifiants|tout] [dossier d'essai]. Écrit aussi Tools/content/echoes.json (à lancer avant build_content.py)."""
import sys,os,json,math,numpy as np
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from scipy.ndimage import gaussian_filter,map_coordinates
ROOT=os.path.dirname(os.path.dirname(os.path.abspath(__file__))); OUT=ROOT+'/Shared/Resources/EchoArt.xcassets'
W,H=900,720; AP=(0,-250); FAN=math.radians(39); R0,R1=300,940            # sonde courbe en haut de l'image
yy,xx=np.mgrid[0:H,0:W].astype(np.float32); X=(xx-W/2)/300; Y=(yy-H/2)/300   # 1 unité = 300 px
def sm(d,w=.012): return 1/(1+np.exp(np.clip(d/w,-40,40)))                  # 1 à l'intérieur
def ell(cx,cy,a,b,rot=0):
    c,s=math.cos(rot),math.sin(rot); u=(X-cx)*c+(Y-cy)*s; v=-(X-cx)*s+(Y-cy)*c; k=np.sqrt((u/a)**2+(v/b)**2); return (k-1)*min(a,b)
def seg(a,b,r):
    a=np.array(a);b=np.array(b); d=b-a; t=np.clip(((X-a[0])*d[0]+(Y-a[1])*d[1])/(d@d),0,1); return np.hypot(X-a[0]-t*d[0],Y-a[1]-t*d[1])-r
def line(d,w): return np.exp(-(d/w)**2)
class Img:
    def __init__(s,base=.03): s.e=np.full((H,W),base,np.float32)
    def fill(s,d,v,w=.012): m=sm(d,w); s.e=s.e*(1-m)+v*m; return s
    def edge(s,d,v,w=.012): s.e=np.maximum(s.e,v*line(d,w)); return s
    def wall(s,d,v=.42):
        """Tissu maternel autour de la poche."""
        m=sm(-d,.03); n=noise(5,28)*.5+.75; s.e=s.e*(1-m)+v*n*m; return s.edge(d,.62,.02)
def noise(seed,sig): n=gaussian_filter(np.random.RandomState(seed).randn(H,W),sig); return (n-n.min())/(n.max()-n.min())
def shadow(e,d,k=.55):
    """Ombre derrière un os, dans l'axe des faisceaux."""
    r=np.hypot(xx-W/2,yy-AP[1]); a=np.arctan2(xx-W/2,yy-AP[1]); n=300; R=np.linspace(R0,R1,n); A=np.linspace(-FAN,FAN,600); aa,rr=np.meshgrid(A,R); px=W/2+rr*np.sin(aa); py=AP[1]+rr*np.cos(aa)
    b=map_coordinates(sm(d,.008),[py,px],order=1,mode='constant'); c=1-k*np.clip(np.cumsum(b,0)/14,0,1); i=np.clip((r-R0)/(R1-R0)*(n-1),0,n-1); j=(a+FAN)/(2*FAN)*599; return e*np.where(sm(d,.008)>.4,1,map_coordinates(c,[i,j],order=1,mode='nearest'))
def scan(e,seed):
    """Grain, flou latéral croissant avec la profondeur, secteur, gain."""
    r=np.hypot(xx-W/2,yy-AP[1]); a=np.arctan2(xx-W/2,yy-AP[1]); nr,na=640,420; R=np.linspace(R0,R1,nr); A=np.linspace(-FAN,FAN,na); aa,rr=np.meshgrid(A,R)
    p=map_coordinates(gaussian_filter(e,1.2),[AP[1]+rr*np.cos(aa),W/2+rr*np.sin(aa)],order=1,mode='nearest'); g=np.random.RandomState(seed); re,im=[gaussian_filter(g.randn(nr,na),(1.0,1.25)) for _ in(0,1)]; sp=np.hypot(re,im); sp/=sp.mean()
    p=np.maximum(p,.012)*(.30+.70*sp); p=gaussian_filter(p,(.55,.85)); tgc=1-.18*np.linspace(0,1,nr)[:,None]**2; p=np.clip(p*tgc,0,None); p=np.log1p(9*p)/math.log(10); p=np.clip((p-.10)*1.22,0,1)
    i=(r-R0)/(R1-R0)*(nr-1); j=(a+FAN)/(2*FAN)*(na-1); o=map_coordinates(p,[i,j],order=1,mode='constant'); m=np.clip(np.minimum(np.minimum(r-R0,R1-r),(FAN-np.abs(a))*r)/3,0,1); return o*m
def finish(a,tint=(1.0,.97,.92)):
    from PIL import Image,ImageDraw
    c=np.clip(a[...,None]*np.array(tint)*255,0,255); im=Image.fromarray(c.astype('uint8')); return im
def mark(im):
    """Mention inscrite dans l'image elle-même : elle reste visible après une capture d'écran."""
    from PIL import ImageDraw,ImageFont
    d=ImageDraw.Draw(im); f=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',21); t='IMAGE DE SYNTHÈSE · TiBaBa'; b=d.textbbox((0,0),t,font=f); x,y=(im.width-(b[2]-b[0]))//2,im.height-36; d.rounded_rectangle((x-12,y-5,x+b[2]-b[0]+12,y+27),13,fill=(38,24,34)); d.text((x,y),t,font=f,fill=(250,226,214)); return im
# --- coupes du corps, tirées du modèle 3D ---
_C={}
def body(week,plane=0.0):
    import sculpt
    if week not in _C:
        o=sculpt.Field.mesh; sculpt.Field.mesh=lambda s,smooth=.8: s
        try: _C[week]=(sculpt.embryo(week,.010) if week<10 else sculpt.fetus(week,.012))
        finally: sculpt.Field.mesh=o
    return _C[week]
def cut(week,plane,k,cz,cy,turn=0):
    """Coupe sagittale x = plane, tête à gauche et visage vers le haut. Distance signée en unités de l'image."""
    F=body(week); c,s=math.cos(turn),math.sin(turn); U=X*c+Y*s; V=-X*s+Y*c; z=cz-U/k; y=cy-V/k; p=[np.full_like(z,(plane-F.lo[0])/F.h),(y-F.lo[1])/F.h,(z-F.lo[2])/F.h]
    d=map_coordinates(np.clip(F.d,-1,1),p,order=1,mode='constant',cval=1.); to=lambda yv,zv: (lambda u,v:(u*c-v*s,u*s+v*c))(-(zv-cz)*k,-(yv-cy)*k); return d*k,to
def uterus(I,seed,cx=0,cy=.02,a=1.32,b=.92,rot=0):
    d=ell(cx,cy,a,b,rot)+.05*(noise(seed,60)-.5); I.wall(d); return d
def placenta(I,side=-1,seed=2):
    d=np.maximum(ell(.10*side,-.86,1.05,.42,.04*side),-(Y+1.02)); m=sm(d,.02); I.e=I.e*(1-m)+(.36+.16*noise(seed,7))*m; I.edge(np.where(Y>-.8,d,1),.55,.010)
def sagittal(week,k,cz,cy,turn=0,plane=0.0,seed=1,organs=True,plac=True):
    import sculpt
    I=Img(); uterus(I,seed); 
    if plac: placenta(I)
    d,to=cut(week,plane,k,cz,cy,turn); t=noise(seed+7,9); I.fill(d,0); m=sm(d,.010); I.e+=m*(.20+.13*t); I.edge(d,.70,.013)
    if week>=10:
        q=sculpt.pose(week); B=q['B']; hc=q['head']+np.array([0,-.005,.045]); u,v=to(hc[1],hc[2]); r=.292*k
        sk=ell(u,v,r*1.10,r*.98,turn); br=sm(sk,.01); I.e=I.e*(1-br)+(.085+.10*noise(seed+3,6))*br; I.edge(sk,1.0,.016)                        # crâne, cerveau
        P=sculpt.spline(q['spine'],24)
        for i in range(24):                                                                                                                   # colonne : points d'ossification
            y,z=P[i,1]-.055*B,P[i,2]; a,b=to(y,z); I.edge(ell(a,b,.022*k/2,.016*k/2,turn),.95,.012); 
        if organs:
            a,b=to(-.02*B,-.13*B); I.fill(ell(a,b,.135*k*B,.105*k*B,.5),.10); I.edge(ell(a,b,.05*k*B,.012*k*B,1.2),.45,.01)                      # cœur
            a,b=to(.03*B,-.36*B); I.fill(ell(a,b,.060*k*B,.042*k*B),.02)                                                                       # estomac
            a,b=to(.03*B,-.575*B); I.fill(ell(a,b,.045*k*B,.036*k*B),.02)                                                                       # vessie
        jn=q['head']+np.array([0,.27,-.20]); a,b=to(jn[1],jn[2]); I.edge(seg((a-.05*k,b+.015*k),(a+.02*k,b-.01*k),.006*k),.95,.012)             # mâchoire
    return I,to
def head_cut(size,seed,wall=True):
    I=Img(.03); uterus(I,seed,a=1.36,b=.95); a,b=.98*size,.76*size; d=ell(0,.04,a,b); I.fill(d,.10); I.e+=sm(d)*(.12*noise(seed+3,5)); I.edge(d+.035,1.15,.024); I.edge(ell(0,.04,a+.05,b+.05),.45,.012)
    I.edge(np.where(np.abs(X)<a*.93,np.where((X>-a*.60)&(X<-a*.34),1,np.abs(Y-.04)),1),.85,.010); return I,a,b
def thorax(size,seed,rib=True):
    I=Img(.03); uterus(I,seed,a=1.36,b=.96); r=.80*size; d=ell(0,.03,r*1.04,r); I.fill(d,.24); I.e+=sm(d)*(.14*noise(seed+3,7)-.05); I.edge(d+.012,.70,.018); I.edge(ell(0,.03,r*1.12,r*1.08),.50,.014)
    for q in(-1,1): I.edge(ell(q*.075,.03+r*.80,.040,.030),1.2,.02)
    I.edge(ell(0,.03+r*.66,.055,.045),1.2,.02); return I,r
# --- planches ---
PL=[]
def plate(id,week,kind,title,text,limits,marks): PL.append(dict(id=id,week=week,kind=kind,title=title,text=text,limits=limits,ref='examens',m=marks)); return lambda f:(PL[-1].__setitem__('f',f),f)[1]
LIM='Image de synthèse simplifiée. Une image réelle dépend de l’appareil, de la position de bébé et du corps de la mère.'
@plate('sac-5',5,'2D','Le sac gestationnel','Tout au début, on ne voit qu’une petite poche sombre entourée d’un anneau plus clair. La vésicule, ronde, apparaît souvent avant l’embryon.','À ce terme, ne pas encore voir l’embryon peut être simplement une question de jours. Seul le professionnel peut l’expliquer.',[('sac',.50,.52,'Sac gestationnel'),('v',.455,.545,'Vésicule vitelline')])
def _(): I=Img(.30); I.e*=.7+.6*noise(1,30); uterus(I,2,a=1.5,b=1.1); d=ell(0,.04,1.05,.70,.1); I.fill(d,.36); I.e+=sm(d)*.12*noise(4,10); d=ell(0,.06,.42,.31,.1); I.edge(d-.05,.95,.06); I.fill(d,.02); v=ell(-.13,.10,.085,.085); I.edge(v,.9,.016); return I.e
@plate('embryon-7',7,'2D','L’embryon dans sa poche','L’embryon ressemble à un petit grain clair près de la vésicule. L’activité du cœur peut souvent être vue à l’écran, même si rien ne s’entend.','Cette image est très agrandie : l’embryon mesure environ un centimètre.',[('e',.55,.55,'Embryon'),('v',.325,.61,'Vésicule vitelline'),('l',.62,.36,'Liquide')])
def _():
    I=Img(.03); uterus(I,3,a=1.05,b=.72,rot=.08); d,to=cut(7,0,.62,-.05,0,.25); I.fill(d,.42); I.e+=sm(d)*.18*noise(3,5); I.edge(d,.75,.014); v=ell(-.55,.27,.13,.13); I.edge(v,.85,.016); return I.e
@plate('embryon-9',9,'2D','La tête se distingue du corps','On reconnaît une grosse tête, un corps court et les ébauches des bras et des jambes. De petits mouvements sont parfois visibles.','L’image reste schématique : à ce stade, les détails sont très petits.',[('t',.36,.45,'Tête'),('c',.58,.55,'Corps'),('l',.76,.40,'Liquide')])
def _():
    I=Img(.03); uterus(I,4,a=1.22,b=.84); d,to=cut(9,.03,.95,-.10,0,.12); I.fill(d,.30); I.e+=sm(d)*.20*noise(5,6); I.edge(d,.75,.014); a,b=to(.05,.34); I.fill(ell(a,b,.15,.13),.10); return I.e
@plate('profil-12',12,'2D','Bébé de profil','La coupe de profil montre la tête, le ventre et le dos. C’est sur cette vue que se mesure la longueur de la tête aux fesses, qui sert à dater la grossesse.','Le professionnel vérifie que la position de bébé convient avant de mesurer.',[('tete',.34,.48,'Tête'),('profil',.44,.33,'Profil'),('ventre',.58,.50,'Ventre'),('dos',.57,.65,'Colonne')])
def _(): I,to=sagittal(12,1.05,-.10,.10,.03,seed=5,plac=False); return I.e
@plate('tete-12',12,'2D','La tête vue en coupe','Le crâne forme un ovale clair, partagé par une ligne au milieu. De chaque côté, deux zones claires en ailes de papillon sont des structures normales du cerveau.','Beaucoup de structures du cerveau ne sont pas encore formées.',[('crane',.27,.36,'Crâne'),('ligne',.50,.53,'Ligne médiane'),('plexus',.58,.42,'Plexus choroïde')])
def _():
    I,a,b=head_cut(.78,6); [I.fill(ell(.10,.04+q*.25,.36,.13,q*.28),.60,.02) for q in(-1,1)]; return shadow(I.e,ell(0,.04,a,b)*0+1)
@plate('profil-22',22,'2D','Le profil au deuxième trimestre','Le front, le nez, les lèvres et le menton se dessinent. La colonne apparaît comme une suite de petits points clairs.','Un nez ou une bouche mal visible tient souvent à la position. Ce n’est pas à vous de l’interpréter.',[('front',.37,.285,'Front'),('nez',.50,.30,'Nez et lèvres'),('crane',.245,.50,'Crâne'),('colonne',.65,.73,'Colonne')])
def _(): I,to=sagittal(22,1.30,.06,.13,.03,seed=8,plac=False); return I.e
@plate('tete-22',22,'2D','Mesurer la tête','Sur cette coupe, le professionnel mesure la largeur du crâne (BIP) et son tour (PC). Il observe aussi plusieurs repères du cerveau.','Une mesure isolée ne permet pas de conclure. Elle se lit avec le terme et les autres mesures.',[('bip',.50,.235,'Largeur : BIP'),('pc',.17,.53,'Contour : PC'),('med',.60,.53,'Ligne médiane'),('vent',.70,.67,'Ventricule')])
def _():
    I,a,b=head_cut(1.05,9); [I.edge(np.where((X>-.72*a)&(X<-.40*a),np.abs(Y-.04-q*.055),1),.75,.010) for q in(-1,1)]; [I.fill(ell(-.10,.04+q*.10,.13,.085,q*.4),.07) for q in(-1,1)]
    v=ell(.42,.40,.30,.065,-.22); I.fill(v,.02); I.edge(v,.65,.010); I.fill(ell(.42,.405,.20,.040,-.22),.55); 
    g=np.random.RandomState(2)
    for i in range(26): t=g.uniform(0,6.28); I.edge(ell(.88*a*math.cos(t),.04+.86*b*math.sin(t),g.uniform(.05,.12),.012,t+1.57),.38,.010)
    return I.e
@plate('coeur-22',22,'2D','Les quatre cavités du cœur','Sur cette coupe du thorax, le cœur montre quatre cavités sombres séparées par de fines parois. Les poumons l’entourent.','L’examen du cœur demande plusieurs coupes en mouvement. Une seule image fixe ne suffit jamais.',[('cav',.43,.45,'Cavités'),('cloison',.475,.56,'Cloison'),('poumon',.68,.50,'Poumon'),('col',.50,.80,'Colonne')])
def _():
    I,r=thorax(1.0,10); c=(-.12,.02); ro=.75; h=ell(*c,.40,.31,ro); I.fill(h,.46); I.edge(h,.55,.012); ca,sa=math.cos(ro),math.sin(ro)
    for u,v,a,b in[(-.15,-.115,.165,.088),(-.15,.115,.165,.088),(.175,-.105,.115,.082),(.175,.105,.115,.082)]: I.fill(ell(c[0]+u*ca-v*sa,c[1]+u*sa+v*ca,a,b,ro),.02)
    I.fill(ell(.05,.44,.05,.05),.02); I.edge(ell(.05,.44,.055,.055),.6,.010); return I.e
@plate('ventre-22',22,'2D','Mesurer le ventre','La coupe du ventre est presque ronde. Une petite poche sombre correspond à l’estomac, rempli de liquide avalé. Son tour s’appelle PA.','Le tour du ventre varie beaucoup selon la position de bébé et la coupe choisie.',[('estomac',.35,.55,'Estomac'),('veine',.51,.41,'Veine ombilicale'),('pa',.72,.30,'Contour : PA'),('col',.50,.80,'Colonne')])
def _():
    I,r=thorax(1.0,11); s=ell(-.46,.08,.17,.115,.3); I.fill(s,.015); I.edge(s,.5,.010); I.fill(np.minimum(seg((.02,-.30),(.05,-.16),.034),seg((.05,-.16),(.20,-.10),.030)),.02); I.e+=sm(ell(.25,-.10,.52,.44))*.07; I.fill(ell(-.08,.42,.045,.045),.02); I.edge(ell(-.08,.42,.05,.05),.55,.010); I.edge(ell(-.46+.02,.34,.10,.06,.5),.40,.016); return I.e
@plate('femur-22',22,'2D','Mesurer le fémur','L’os de la cuisse apparaît comme un trait très clair. Sa longueur, appelée LF, participe à l’estimation de la croissance.','L’os doit être bien horizontal pour être mesuré. La répétition des mesures est normale.',[('femur',.50,.485,'Fémur : LF'),('muscle',.25,.58,'Cuisse'),('ombre',.45,.60,'Ombre de l’os')])
def _():
    I=Img(.03); uterus(I,12,a=1.40,b=1.0); d=np.minimum(seg((-.72,.06),(.62,.0),.30),seg((.66,.0),(1.15,.38),.22)); I.fill(d,.22); I.e+=sm(d)*.14*noise(4,(6)); I.edge(d,.62,.014); f=seg((-.47,-.01),(.45,-.05),.030); I.edge(np.maximum(f,0),1.25,.014); [I.edge(ell(x,y,.055,.045),1.2,.014) for x,y in((-.48,-.01),(.46,-.05))]; f2=seg((.75,.06),(1.05,.30),.018); I.edge(np.maximum(f2,0),1.0,.012); return shadow(I.e,f,.62)
@plate('colonne-22',22,'2D','La colonne vertébrale','Les vertèbres dessinent deux lignes parallèles de points clairs, comme un collier. La peau du dos les recouvre.','Le professionnel regarde la colonne sous plusieurs angles, sur toute sa longueur.',[('vert',.42,.46,'Vertèbres'),('peau',.55,.355,'Peau du dos'),('cotes',.33,.68,'Côtes')])
def _():
    I=Img(.03); uterus(I,13,a=1.44,b=.98); d=ell(0,.22,1.30,.55); I.fill(d,.24); I.e+=sm(d)*.13*noise(6,8); I.edge(d,.70,.016)
    for i in range(23):
        x=-1.08+i*.098; y=-.10+.16*x*x*.6
        for q,w in((-1,.030),(1,.034)): I.edge(ell(x,y+q*(.062-.012*abs(x)),w,.018),1.15,.014)
    for i in range(8): x=-.85+i*.115; I.edge(np.maximum(seg((x,.16),(x-.02,.42),.014),0),.75,.012)
    return I.e
@plate('placenta-22',22,'2D','Le placenta et le cordon','Le placenta forme une bande grise appuyée contre la paroi de l’utérus. Le cordon s’y rattache et flotte dans le liquide, qui paraît noir.','Un placenta bas à ce stade remonte le plus souvent avec la croissance de l’utérus. Votre équipe vous dira s’il faut le revoir.',[('placenta',.45,.25,'Placenta'),('cordon',.56,.48,'Cordon'),('liquide',.25,.48,'Liquide')])
def _():
    I=Img(.02); uterus(I,14,a=1.38,b=.98); d=np.maximum(ell(-.05,-.72,1.22,.52,.03),-(Y+1.05)); m=sm(d,.02); I.e=I.e*(1-m)+(.36+.20*noise(9,7))*m; I.edge(np.where(Y>-.6,d,1),.70,.010)
    P=[(.10+.13*math.sin(t*1.9)+.18*t*.5,-.22+.20*t) for t in np.linspace(0,4,60)]
    for q in(-1,0,1):
        o=[(x+.045*q*math.cos(i*.42+q),y+.012*q) for i,(x,y) in enumerate(P)]; dd=np.minimum.reduce([seg(o[i],o[i+1],.018) for i in range(0,59)]); I.edge(dd,.72,.012); I.fill(dd+.004,.10,.006)
    b=ell(-.95,.62,.62,.30,-.25); I.fill(b,.26); I.edge(b,.7,.014); return I.e
@plate('visage-22',22,'3D','Le visage en relief','La machine assemble de nombreuses coupes pour reconstruire la surface. Les couleurs dorées sont ajoutées par l’appareil.','Le relief ne montre pas l’intérieur du corps. Une image floue ou incomplète est très fréquente.',[('front',.50,.24,'Front'),('yeux',.42,.54,'Paupières fermées'),('main',.75,.90,'Main')])
def _(): return ('3d',22)
@plate('corps-12',12,'3D','Bébé entier en relief','Au premier trimestre, bébé tient tout entier dans l’image. La tête est encore grande par rapport au corps.','Les proportions affichées sont indicatives.',[('tete',.48,.22,'Tête'),('bras',.47,.68,'Bras'),('jambes',.60,.83,'Jambes')])
def _(): return ('3d',12)
@plate('tete-32',32,'2D','La tête au troisième trimestre','Le crâne est plus grand et plus brillant. Les replis du cerveau sont plus nombreux. Les mêmes mesures sont reprises pour suivre la croissance.','L’os laisse moins passer les ultrasons : certaines zones sont naturellement moins nettes.',[('crane',.14,.42,'Crâne'),('replis',.68,.34,'Replis du cerveau'),('med',.60,.53,'Ligne médiane')])
def _():
    I,a,b=head_cut(1.20,15); g=np.random.RandomState(5)
    for i in range(70): t=g.uniform(0,6.28); q=g.uniform(.55,.92); I.edge(ell(q*a*math.cos(t),.04+q*b*math.sin(t),g.uniform(.06,.15),.010,t+g.uniform(.6,2.4)),.42,.010)
    I.edge(np.abs(Y-.04)+10*np.maximum(np.abs(X)-a*.93,0),.85,.010); return I.e
@plate('ventre-32',32,'2D','Le ventre au troisième trimestre','Le tour du ventre renseigne sur la croissance récente. L’estomac et la veine ombilicale servent de repères pour choisir la bonne coupe.','Le poids estimé à partir de cette mesure garde une marge d’erreur importante.',[('estomac',.31,.55,'Estomac'),('foie',.66,.44,'Foie'),('col',.50,.86,'Colonne')])
def _():
    I,r=thorax(1.13,16); s=ell(-.54,.08,.20,.13,.3); I.fill(s,.015); I.edge(s,.5,.010); I.e+=sm(ell(.30,-.08,.58,.52))*(.10+.05*noise(8,5)); I.fill(np.minimum(seg((.0,-.34),(.04,-.18),.040),seg((.04,-.18),(.22,-.10),.034)),.02); I.fill(ell(-.09,.48,.05,.05),.02); I.edge(ell(-.09,.48,.055,.055),.55,.010); return I.e
@plate('position-32',32,'2D','Le visage de près','Au troisième trimestre, bébé remplit l’image et l’on ne voit plus qu’une partie de son corps à la fois. Les joues sont plus rondes.','Il est normal de ne pas reconnaître grand-chose. Demandez au professionnel de vous guider.',[('front',.40,.225,'Front'),('nez',.57,.25,'Nez et lèvres'),('crane',.25,.50,'Crâne')])
def _(): I,to=sagittal(32,1.62,.20,.12,.03,seed=18,plac=False); return I.e
@plate('visage-32',32,'3D','Le visage au troisième trimestre','Les joues se sont arrondies et les traits sont plus nets. Bébé garde souvent une main près du visage, ce qui cache une partie de l’image.','Cette illustration n’est pas une prévision du visage de votre bébé.',[('joue',.39,.63,'Joue'),('bouche',.545,.735,'Bouche'),('main',.79,.87,'Main')])
def _(): return ('3d',32)
def relief(week,tmp):
    import bpy,sculpt,build_baby as bb; from preview import reset,obj,light,cam,world
    v,f=sculpt.sculpt(week,.0085); C=(v.min(0)+v.max(0))/2; S=1/np.linalg.norm(v-C,axis=1).max(); bb.outward(v,f); s=reset(); r=np.random.RandomState(week)
    vv=bb.pose(v,C,S); o=obj(vv,f); m=bpy.data.materials.new('or'); m.use_nodes=True; n=m.node_tree; b=n.nodes['Principled BSDF']; b.inputs['Base Color'].default_value=(.80,.36,.12,1); b.inputs['Roughness'].default_value=.62; b.inputs['Subsurface Weight'].default_value=.5; b.inputs['Subsurface Radius'].default_value=(.9,.4,.15); b.inputs['Subsurface Scale'].default_value=.10
    t=n.nodes.new('ShaderNodeTexNoise'); t.inputs['Scale'].default_value=11; t.inputs['Detail'].default_value=7; k=n.nodes.new('ShaderNodeBump'); k.inputs['Strength'].default_value=.55; k.inputs['Distance'].default_value=.03; n.links.new(t.outputs['Fac'],k.inputs['Height']); n.links.new(k.outputs[0],b.inputs['Normal']); o.data.materials.append(m)
    s.render.resolution_x,s.render.resolution_y=W,H; s.cycles.samples=40; world((.10,.035,.012),.5); light((-2.2,-3.2,3.4),190,.7,(1,.80,.55)); light((2.6,1.5,2.2),60,1.4,(1,.55,.25))
    if week==12: cam((-2.6,-5.2,1.1),(0,0,-.02),74)
    else: cam((-1.5,-4.6,.9),(-.02,-.1,.42 if week==22 else .40),118)
    s.render.filepath=tmp; bpy.ops.render.render(write_still=True)
    from PIL import Image
    a=np.asarray(Image.open(tmp).convert('RGB')).astype(float)/255; a=gaussian_filter(a,(1.6,1.6,0)); g=1+.16*(noise(week,1.6)-.5)*2; e=np.hypot((xx-W/2)/(W*.56),(yy-H/2)/(H*.60)); a=a*g[...,None]*np.clip((1.05-e)/.30,0,1)[...,None]; return Image.fromarray(np.clip(a*255,0,255).astype('uint8'))
if __name__=='__main__':
    ids=sys.argv[1] if len(sys.argv)>1 else 'tout'; out=sys.argv[2] if len(sys.argv)>2 else OUT; os.makedirs(out,exist_ok=True)
    for i,p in enumerate(PL):
        if ids!='tout' and p['id'] not in ids.split(','): continue
        r=p['f'](); im=relief(r[1],f'/tmp/echo-{p["id"]}.png') if isinstance(r,tuple) else finish(scan(r,40+i)); mark(im)
        if out!=OUT: im.save(f'{out}/{p["id"]}.png'); continue
        d=f'{out}/echo-{p["id"]}.imageset'; os.makedirs(d,exist_ok=True); im.save(d+'/a.jpg',quality=86); open(d+'/Contents.json','w').write('{"images":[{"idiom":"universal","filename":"a.jpg"}],"info":{"author":"xcode","version":1}}')
    if out==OUT:
        open(OUT+'/Contents.json','w').write('{"info":{"author":"xcode","version":1}}')
        json.dump([{**{k:p[k] for k in('id','week','kind','title','text','limits','ref')},'marks':[{'x':x,'y':y,'label':l} for _,x,y,l in p['m']]} for p in sorted(PL,key=lambda p:(p['week'],p['kind']))],open(ROOT+'/Tools/content/echoes.json','w'),ensure_ascii=False,indent=1)
    print(len(PL),'planches')
