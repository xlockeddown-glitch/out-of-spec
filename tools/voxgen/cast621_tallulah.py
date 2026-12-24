"""Tallulah Pym, who always has another brush handy."""
from cast474_kit import *

SKIN, ROSE, LIP = "#B86641", "#E03B25", "#862832"
LICORICE, CURL, SHINE = "#211321", "#361B28", "#512734"
SCARF, KNOT, CREAM, BERRY = "#EA4024", "#AF1C20", "#FFE3AB", "#AE1C48"
DENIM, BLUE, DEEP, GOLD = "#355385", "#5976A0", "#1C3057", "#FFB331"
TEAL, ORANGE, METAL = "#00B5A5", "#FF661A", "#ADB7B9"
H, T, BRUSH, POT = "head","torso","arm_r__Brush","arm_l__PaintPot"
R, L = A([.365,.829,-.299]), A([-.369,.555,-.174])
ROT = roll(-.40) @ pitch(-.22)
tallulah = Person("tallulah", {H:(0,.983,0),T:(0,.512,0),"leg_l":(-.121,.512,0),"leg_r":(.121,.512,0),
                              "arm_l":(-.19,.896,0),"arm_r":(.19,.896,0),BRUSH:R,POT:L})
add = tallulah.add


def face():
    skull = blend(.082,egg((0,.010,.012),(.195,.176,.178)),
                  egg((0,-.137,-.056),(.116,.066,.102)),
                  *[egg((s*.097,-.083,-.061),(.103,.09,.115)) for s in (-1,1)])
    nose = blend(.012,egg((0,-.061,-.203),(.034,.022,.026)),
                 egg((0,-.038,-.178),(.019,.035,.022),pitch(-.29)))
    add(H,SKIN,skin(blend(.014,skull,nose),(-.25,-.23,-.25),(.25,.22,.22),.009,1420),"skin",
        blushed(SKIN, ROSE, [((.124,-.09,-.137),(.059,.04,.09),.65,3),((0,-.064,-.217),(.028,.021,.034),.4,4)]))
    f = Face.on(skull,(0,-.026,0))
    Eyes(tallulah,f,.079,.009,.043,.05,iris="#A3571B",ink="#251317",lash=LICORICE,
         look=(.006,.003),lashes=3,pupil=.71,smile=.12,lid=.91,tilt=.11,line=.0065)
    grin(tallulah,f,(.008,-.081),.066,.012,.050,.52,LIP,"#411325","#E95A57",.014)
    for s in (-1,1):
        ear(tallulah,SKIN,LIP,(.201,-.046,-.013),1.06,s)
        high = .035 if s<0 else 0
        brow(tallulah,f,CURL,[(s*.035,.073+high),(s*.068,.079+high),(s*.106,.084+high),(s*.137,.073)],.012)
        for i,(u,v) in enumerate([(.124,-.049),(.138,-.058),(.11,-.061)]):
            add(H,"#672D24",f.dot(s*u,v,.0035-i*.00045,.001,sides=5),"skin")
        # The two flecks she missed when she washed her face.
        if s==1:
            for u,v,r in [(.144,-.077,.011),(.126,-.093,.005)]:
                add(H,TEAL,f.dot(u,v,r,.003,sides=9),"gloss")
        q = np.linspace(0,2*pi,16)
        add(H,GOLD,loop(np.c_[.021*np.cos(q),.03*np.sin(q),q*0] @ yaw(-s*.55).T+
                          [s*.22,-.106,-.026],.005,sides=5,normal=Z),"metal")


def hair():
    # Deep curls, gathered high at the back. Short ones roll out beneath the kerchief.
    under = cut(.018,egg((0,.048,.056),(.231,.216,.219)),
                egg((0,-.062,-.173),(.215,.210,.195)))
    add(H,LICORICE,skin(under,(-.265,-.20,-.22),(.265,.3,.31),.016,510),"satin")
    for i in range(13):
        a = i*2*pi/13
        n = A([sin(a),.24,-cos(a)])
        p = n*[.198,0,.206]+[0,.057+.044*cos(a)+.106*max(0,cos(a))**2,.042]
        add(H,[CURL,LICORICE,CURL,SHINE][i%4],snail(p,n,.073+.009*sin(7*a)-.014*max(0,cos(a)),(-1)**i,i,1.24,13,6),"satin")
    for i in range(8):
        a = i*2*pi/8
        n = A([sin(a),1,-cos(a)])
        p = [.123*sin(a),.221-.038*cos(a),.061-.119*cos(a)]
        add(H,[CURL,SHINE,LICORICE,CURL][i%4],snail(p,n,.095,1,i*1.5,1.26,13,6),"satin")
    for s in (-1,1):
        add(H,CURL,ringlet((s*.202,.122,-.119),(s*.216,-.119,-.129),.026,.025,1.43,s,s,7,17),"satin")
        # A lining brush between ear and hair, pointing up behind her.
        axis = unit(A([s*.33,.55,.79]))
        origin = A([s*.234,.002,-.019])
        for low,high,r,w,color,finish in [(-.109,.174,.008,.012,GOLD if s==1 else TEAL,"satin"),
                                         (.165,.235,.013,.015,METAL,"metal"),(.234,.332,.016,.002,ORANGE if s<0 else CREAM,"gloss")]:
            add(H,color,sweep(origin+np.outer([low,high],axis),A([r,w]),sides=8,normal=X),finish)
    # Tuck stray curl tips under the tied cloth.
    for name,finish,p,n,*_ in tallulah.bits:
        if name!=H or finish!="satin" or len(p)<40:
            continue
        q = p[:,[0,2]]-[0,.04]
        r = np.linalg.norm(q,axis=1).clip(.001)
        level = p[:,1]-.085+.095*q[:,1]/r
        w = np.interp(level,[-.051,0,.093,.16],[.31,.243,.195,.262])
        p[:,[0,2]] = [0,.04]+q*np.minimum(1,w/r)[:,None]
    # A folded band, wide over the crown and narrowing to one knot.
    a = np.arange(44)*2*pi/44
    def ring(a,t):
        r = .258+.014*np.sin(t*pi)-.029*t*t-.112*max(0,(t-1)/.19)
        return np.stack([np.sin(a)*r,.085+.095*np.cos(a)+.086*t,
                         .04-r*np.cos(a)+.026*t],-1)
    add(H,SCARF,sheet([ring(a,t) for t in [-.03,0,.18,.67,1,1.19]],out=(0,0,.04)))
    for t,col in [(0,KNOT),(.94,ORANGE)]:
        add(H,col,loop(ring(np.linspace(0,2*pi,37),t),.009,sides=5,normal=Y))
    for i in range(18):
        a = i*pi/9
        p = ring(a,.49)
        n = unit(A([sin(a),.36,-cos(a)]))
        add(H,CREAM,sweep([p-.004*n,p+.003*n],.011,sides=7,normal=Y))
    k = A([-.129,.231,-.139])
    for s in (-1,1):
        path = k+A([[0,0,0],[s*.062,.061,.006],[s*.112,.080,.041],[s*.15,.07,.050]])
        add(H,SCARF,lock(path,.055,.48,3,8,-Z,groove=.2))
    add(H,KNOT,lock([k+[-.012,-.043,-.007],k-Z*.03,k+[.015,.056,.011]],.046,.76,3,8,-Z,root=.74,tip=.3))
    rot = roll(.102) @ yaw(-.095)
    for _,_,p,n,*_ in tallulah.bits:
        p[:] = p @ rot.T * 1.073 + [-.014,1.173,-.036]
        n[:] = n @ rot.T


def torso():
    body = Quick(blend(.04,trunk([(.416,.185,.149,.018),(.46,.227,.186,.018),(.53,.236,.192,.014),(.66,.218,.186,0),
                (.72,.207,.18,-.005),(.83,.221,.183,-.01),(.90,.197,.15,.002),
                (.943,.149,.112,.012),(.99,.073,.066,0)]),
                limb([(-.16,.89,0),(0,.925,0),(.16,.89,0)],[.069,.067,.069])),
                (-.32,.34,-.27),(.32,1.09,.27))
    shell = Drape(body)
    add(T,SKIN,sweep([(0,.895,0),(0,1.091,0)],.082,sides=16),"skin")
    add(T,CREAM,skin(keep(.008,body,lambda p:.608-p[:,1]),(-.3,.57,-.24),(.3,1.04,.24),.014,670))
    a = np.arange(32)*pi/16
    for y in [.684,.759,.834,.909]:
        add(T,BERRY,sheet(shell.at(a,np.linspace(y-.017,y+.017,3)[:,None],.003),out=(0,.8,0)))
    cuffed(tallulah,T,BERRY,(0,.963,0),Y,.111,.052,.013)
    # Cut both legs out of the same seat, with overlap under the pockets.
    whole = trousers(body, ([(.125,.18,.02),(.129,.304,-.012),(.125,.421,.004),(.116,.52,.01)],
                    [.096,.116,.128,.135]),.654,.059,.017,
                    [((.19,.262,-.087),(.06,.289,-.103),.018,.012),
                     ((.2,.337,.077),(.08,.311,.1),.021,-.012)])
    # A gusset stays behind the moving inseams.
    add(T,DENIM,skin(egg((0,.473,.007),(.184,.097,.161)),(-.21,.34,-.19),(.21,.6,.19),.018,280))
    add(T,DENIM,dressed(seat_of(whole,.419),whole,(-.32,.39,-.3),(.32,.71,.3),.014,600))
    cuff = shell.at(a,np.linspace(.612,.672,5)[:,None],np.repeat([.014,.03,.032,.029,.009],32)[:,None])
    add(T,DEEP,sheet(cuff,out=(0,.6,0)))
    # One corner of the bib is falling. The other takes the whole load.
    u = np.linspace(-1,1,13)
    g = A([shell.at(u*(.94-.23*t),.651+t*(.2+.036*u-.026*u**2),.012+.028*(1-t)**5) for t in np.linspace(0,1,8)])
    add(T,DENIM,cloth(g,.014))
    edging(tallulah,T,GOLD,g,[[(0,.48),(6.58,.48),(6.58,11.52),(0,11.52)]],.014,.0021,.019)
    f = look(body,(0,.739,0))
    o = poly([(-.094,.047),(-.09,-.031),(-.024,-.063),(.08,-.047),(.088,.061)],.016,3)
    add(T,BLUE,f.inlay(o,.032,.12,(0,.54),bulge=.003))
    add(T,"#FFCE80",f.stitches(closed(o*.86),.002,.28,.02,.033))
    add(T,DEEP,f.line([(-.084,.04),(-.003,.044),(.078,.05)],.005,.031,6))
    for s in (-1,1):
        rivet(tallulah,T,f,.098*s,.079+.03*s,.016,.029,GOLD)
        back = look(body,(0,.546,0),yaw(pi-s*.58))
        o = poly([(-.08,.047),(.08,.047),(.077,-.039),(0,-.074),(-.077,-.039)],.012,2)
        add(T,DENIM,back.inlay(o,.031,.12,(0,.55),bulge=.007))
        add(T,"#E79B58",back.stitches(closed(o*.84),.002,.36,.022,.033))
    band(tallulah,T,BLUE,body,[(.105,.819,-.17),(.138,.889,-.132),(.153,.971,-.044),(.138,.955,.075),
              (.095,.879,.159),(.017,.756,.18),(-.098,.638,.186)],.067,.011,GOLD,4,.0018,.017)
    pos,rot = f.frame(.101,.119)
    buckle(tallulah,T,GOLD,(pos-rot@Z*.037,rot),.074,.04,.006)
    # The undone strap loops from the back to her hip, the slide loose on its end.
    path = smooth_path(A([[-.061,.637,.206],[-.113,.595,.219],[-.231,.517,.144],
                    [-.265,.475,.006],[-.232,.516,-.133],[-.183,.577,-.181],[-.156,.548,-.217]]),3)
    n = unit(path*[1,0,1])
    add(T,BLUE,sweep(path,.031,.009,8,n))
    add(T,GOLD,run(path+n*.009,n,.0021,.022))
    buckle(tallulah,T,GOLD,(path[-1],yaw(.54)@roll(-.22)),.073,.053,.006)
    front = look(Quick(whole,(-.32,.32,-.3),(.32,.72,.3)),(0,.54,0))
    add(T,DEEP,front.line([(0,.069),(0,.02),(.004,-.084)],.003,.002,5))
    add(T,"#EBB674",front.stitches([(.037,.067),(.037,-.026),(.026,-.058),(.003,-.064)],.002,.29,.02,.003))
    for s in (-1,1):
        side = Face.on(whole,(0,.55,0),yaw(-s*.66))
        q = A([[-.054,.056],[-.032,.013],[.014,-.018],[.067,-.029]])*[s,1]
        add(T,BLUE,side.line(q,.008,.003,6))
        add(T,GOLD,side.stitches(q-[0,.012],.002,.34,.021,.004))
    for u,v,r,c,h in [(.137,-.032,.022,TEAL,.04),(.105,-.016,.009,TEAL,0),(.103,-.053,.013,CREAM,0),
                      (-.085,.028,.014,ORANGE,.033),(-.104,.013,.006,GOLD,0)]:
        paint(T,front,u,v,r,c,h)
    return whole


def legs(s,whole):
    part = "leg_r" if s>0 else "leg_l"
    lo,hi = sorted([-.024*s,.31*s])
    add(part,DENIM,dressed(split(whole,.419,.178,s),grow(whole,-.001),(lo,.14,-.23),(hi,.57,.31),.012,679))
    x = .134*s
    cuffed(tallulah,part,BLUE,(x,.213,.01),Y,.106,.077,.018,wobble=.004,seed=5+s)
    a = np.linspace(0,2*pi,33)
    n = np.c_[np.cos(a),a*0,np.sin(a)]
    add(part,CREAM,run(n*.124+[x,.229,.01],n,.002,.023))
    if s==1:
        boot(tallulah,part,x,s,1.05,1.11,.202,ORANGE,DEEP,CREAM,CREAM,GOLD,.28,shaft=.084,tris=430)
    else:
        # A backless clog, with a bulbous toe and a cream sock.
        add(part,CREAM,sweep([(x,.048,.024),(x,.222,.018)],.072,sides=14))
        upper = keep(.012,blend(.052,egg((0,.078,-.088),(.113,.081,.123)),
                   egg((0,.049,.039),(.091,.058,.086))),lambda p:.03-p[:,1])
        add(part,TEAL,skin(upper,(-.15,0,-.25),(.15,.19,.16),.012,492),"satin")
        a = np.arange(24)*pi/12
        q = np.c_[.115*np.cos(a)*(1-.11*np.sin(a)),a*0,.169*np.sin(a)]
        add(part,"#9D5429",sheet([q*k+[0,y,-.041] for y,k in [(0,0),(0,.89),(.012,1),(.038,1),(.053,.91),(.054,0)]],
                                 True,-Y,Y,(0,.025,-.041)))
        top = Face.on(upper,(0,.085,-.115),pitch(.85))
        add(part,DEEP,top.line([(-.091,.002),(-.055,.004),(0,.012),(.055,.004),(.091,.002)],.013,.003,6,.006))
        for u in (-.082,.082):
            add(part,GOLD,top.dot(u,.004,.012,.01),"metal")
        rot = yaw(.36)
        for name,finish,p,n,*_ in tallulah.bits[-5:]:
            p[:] = p @ rot.T + [x,0,0]
            n[:] = n @ rot.T


def paint(part,f,u,v,r,color,tail=0):
    # Thick enough to bead at the lower end.
    a = np.arange(11)*2*pi/11
    w = r*(1+.16*np.sin(3*a+v*27)+.09*np.cos(5*a))
    outline = np.c_[u+w*np.cos(a),v+w*np.sin(a)]
    add(part,color,f.inlay(outline,.004,.27,(0,),bulge=.0015,sink=.002),"gloss")
    if tail:
        add(part,color,f.line([(u,v),(u+r*.16,v-tail*.57),(u+r*.22,v-tail)],
                             r*A([.43,.23,.31]),.002,6,.003),"gloss")


def arm(s):
    part = "arm_r" if s==1 else "arm_l"
    a = tallulah.joints[part]
    if s==1:
        e = A([.312,.710,-.034])
        w = R+ROT@[.029,-.031,.078]
    else:
        e,w = A([-.313,.745,.016]), L+[-.007,.064,.037]
    axis = unit(e-a)
    x = unit(np.cross(axis,Z))
    z = np.cross(x,axis)
    q = np.arange(18)*pi/9
    radial = np.outer(np.cos(q),x)+np.outer(np.sin(q),z)
    rings_ = [(a+(e-a)*t+radial*r) for t,r in [(-.44,.008),(-.37,.051),(-.22,.084),
                    (0,.098),(.18,.104),(.36,.103),(.54,.099),(.72,.106),(.85,.087),(.95,.067)]]
    for k,(low,high) in enumerate([(0,3),(3,4),(4,5),(5,6),(6,7),(7,9)]):
        add(part,CREAM if k%2==0 else BERRY,sheet(rings_[low:high+1],out=a))
    cuffed(tallulah,part,CREAM,a*.197+e*.803,axis,.099,.07,.016,wobble=.005,seed=s+4)
    v = unit(w-e)
    fore = limb([e-axis*.068,e,e+(w-e)*.31,w,w+v*.024],[.072,.078,.078,.045,.04])
    add(part,SKIN,skin(fore,np.minimum(e,w)-.162,np.maximum(e,w)+.17,.011,450),"skin")
    # Develop the paint around the forearm, measuring distances along its length and circumference.
    out = unit(A([s*.74,0,-1])-v*(v@A([s*.74,0,-1])))
    side = np.cross(out,v)
    def surface(u,t):
        normal = np.outer(np.cos(u/.07),out)+np.outer(np.sin(u/.07),side)
        p = e+np.outer(t,v)+normal*.076
        for _ in range(8):
            p -= normal*fore(p)[:,None]
        return p,slope(fore,p)
    f = Face(surface)
    for u,t,r,c,h in [(-.064,.032,.022,TEAL,.04),(.018,.075,.029,GOLD,.06),
                      (.006,.127,.012,CREAM,0),(.075,.032,.015,ORANGE,0),
                      (.099,.109,.023,TEAL,.036),(-.047,.113,.017,ORANGE,.027),
                      (-.105,.082,.011,CREAM,0),(.039,.032,.008,CREAM,0)]:
        paint(part,f,u*s,t,r,c,-h)

    if s>0:
        palm = limb([[.029,-.031,.096],[.04,-.007,.043],[.043,.007,.009]],[.039,.045,.042])
        thumb = limb([[.025,.008,.049],[-.02,.039,.037],[-.04,.033,-.012]],[.029,.022,.018])
        fingers = [limb([[.049,y,.008],[.039,y,-.029],[.001,y-.004,-.039],[-.028,y-.007,-.016]],
                        [.019,.017,.016,.013]) for y in [.043,.014,-.016,-.044]]
        grip = moved(blend(.006,blend(.021,palm,thumb),*fingers),R,ROT)
        center = R
    else:
        palm = limb([[-.007,.08,.037],[-.027,.031,.006],[-.037,-.002,0]],[.04,.049,.04])
        thumb = limb([[.005,.038,-.013],[.032,.021,-.039],[.025,-.014,-.056]],[.026,.022,.018])
        fingers = [limb([[-.045,.003,z],[-.034,-.032,z],[.003,-.041,z],[.03,-.021,z]],
                        [.019,.017,.016,.013]) for z in [-.043,-.014,.016,.044]]
        grip = moved(blend(.006,blend(.02,palm,thumb),*fingers),L)
        center = L
    add(part,SKIN,skin(grip,center-.148,center+.148,.005,990),"skin")


def brush():
    def flat(color,profile,finish):
        q = np.arange(16)*pi/8
        def square(x):
            return np.sign(x)*np.abs(x)**.47
        rows = [np.c_[w*square(np.cos(q)),q*0+y,d*square(np.sin(q))] for y,w,d in profile]
        add(BRUSH,color,sheet(rows,True,-Y,Y,(0,.165,0)),finish)
    add(BRUSH,BERRY,turn([(0,-.212),(.014,-.21),(.024,-.186),(.018,-.11),(.021,.06),(.032,.118)],13),"satin")
    flat("#A54825",[(.074,.022,.02),(.109,.056,.025),(.129,.08,.028)],"satin")
    flat(METAL,[(.113,.075,.024),(.119,.084,.032),(.17,.084,.032),(.178,.08,.03)],"metal")
    flat("#F5BA62",[(.16,.079,.028),(.209,.083,.029),(.245,.087,.028)],"cloth")
    flat(TEAL,[(.215,.082,.027),(.227,.089,.034),(.285,.094,.03),(.294,.091,.025),(.295,0,0)],"gloss")
    for x,h in [(-.059,.037),(-.038,.019),(.007,.056),(.066,.023)]:
        add(BRUSH,TEAL,sweep([[x,.24,-.025],[x,.221,-.03],[x,.22-h,-.032],[x,.214-h,-.03]],
            A([.016,.011,.007,.003]),.006,7,Z),"gloss")
    for x in (-.058,.058):
        add(BRUSH,DEEP,sweep([[x,.145,-.029],[x,.145,-.036]],.007,sides=7,normal=Y),"metal")
    for x in np.linspace(-.074,.074,8):
        add(BRUSH,"#BC632B",sweep([[x,.179,-.029],[x,.224,-.028]],.002,.002,4,Z))
    for name,_,p,n,*_ in tallulah.bits:
        if name==BRUSH:
            p[:] = p@ROT.T+R
            n[:] = n@ROT.T


def pot():
    def can(c,profile,finish="metal"):
        add(POT,c,turn(profile,20,at=L),finish)
    can(METAL,[(0,-.316),(.116,-.316),(.125,-.306),(.13,-.146),(.136,-.139),(.132,-.129),
               (.12,-.129),(.117,-.144),(.116,-.24)])
    can("#D6902E",[(.126,-.299),(.131,-.162)],"satin")
    can(TEAL,[(.121,-.153),(.109,-.154),(0,-.154)],"gloss")
    for a,h,w in [(-.36,.06,.023),(-.16,.095,.012),(.74,.038,.014),(1.67,.074,.023),(3.56,.036,.018)]:
        path = L+A([[0,-.157,-.105],[0,-.124,-.12],[0,-.125,-.134],
                    [0,-.14-h,-.133],[0,-.15-h,-.131]])@yaw(a).T
        add(POT,TEAL,sweep(smooth_path(path,2),w*A([.55,.85,1,1,.9,.7,.6,.55,.22]),.009,7,yaw(a)@Z),"gloss")
    for s in (-1,1):
        add(POT,METAL,sweep(L+A([[0,0,s*.05],[0,-.018,s*.093],[0,-.067,s*.13],[0,-.175,s*.136]]),.007,sides=7,normal=X),"metal")
        add(POT,DEEP,sweep(L+A([[0,-.175,s*.118],[0,-.175,s*.146]]),.017,sides=9,normal=X),"metal")
    add(POT,DEEP,sweep([L-Z*.068,L+Z*.068],.017,sides=10,normal=X),"satin")


def pose():
    # Load the left heel. The other leg steps out under a tipped waistband.
    for name,_,p,n,*_ in tallulah.bits:
        if name in (T,"leg_r","leg_l"):
            y = p[:,1].copy()
            p[:,0] -= .046*np.interp(y,[.232,.386,.605,.915],[.84 if name=="leg_l" else -.6,1,1,0])
            p[:,1] -= p[:,0]*.132*np.interp(y,[.22,.48,.64,.93],[0,1,1,0])
            if name=="leg_r":
                p[:,2] -= .062*np.clip((.395-y)/.169,0,1)


face()
hair()
pants = torso()
for side in (-1,1):
    legs(side,pants)
    arm(side)
brush()
pot()
pose()
tallulah.write()
