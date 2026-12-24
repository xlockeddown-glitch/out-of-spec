"""The photograph Philippa kept. A hand-coloured relief in a repaired pearwood frame."""
import cast_sculpt
from cast474_kit import *

WOOD, GRAIN, EDGE, GILT = "#904729", "#552E22", "#C77E48", "#E5AF65"
SKIN, ROSE, WHITE, SILVER = "#E6AF86", "#CB5949", "#FFF4DA", "#CDC4B9"
LENS, INK, LIGHT = "#49646B", "#432D30", "#B7E2D8"
RED, RUSSET, SUN = "#BA4331", "#81352C", "#EE7840"
P = "photo"
photo = Person("winifred_photo",{P:(0,0,0)})
add = photo.add
W, H = .162,.17
LEAN = pitch(.16)


def molding():
    def outline(inset,z):
        w,h = W-inset,H-inset
        r = .012-.21*inset
        q = []
        for i,(x,y) in enumerate([(w-r,h-r),(-w+r,h-r),(-w+r,-h+r),(w-r,-h+r)]):
            for a in np.linspace(i*pi/2,(i+1)*pi/2,4):
                q.append([x+r*cos(a),H+y+r*sin(a),z])
        return A(q)
    def rail(color,profile,finish="satin"):
        g = A([outline(d,z) for d,z in profile])
        # The profile travels round the rim, starting on the back.
        pos,n,f = sheet(g)
        add(P,color,(pos,n,f),finish,
            lambda p,n: .92+.12*np.sin(205*p[:,0]+17*p[:,1])+.08*np.cos(261*p[:,1]))
    rail(WOOD,[(.032,.011),(.007,.011),(.001,.007),(0,.002),(0,-.013),(.002,-.018),
               (.006,-.021),(.011,-.020),(.014,-.016),(.018,-.014),(.022,-.017),
               (.028,-.018),(.03,-.014),(.03,.007),(.032,.011)])
    rail(GILT,[(.021,-.016),(.022,-.019),(.025,-.021),(.027,-.02),(.029,-.015)],"metal")
    rail(EDGE,[(.002,-.018),(.004,-.021),(.007,-.022),(.009,-.020)])
    rail(GRAIN,[(.012,-.017),(.014,-.017),(.016,-.014)])
    # Sky on the front of the image board, dark wood on the back.
    q = outline(.024,0)
    center = A([0,H,0])
    for z,d,c in [(0,-1,"#B5D1CF"),(.009,1,GRAIN)]:
        pos = np.vstack([q,center])+Z*z
        i = np.arange(len(q))
        add(P,c,(pos,np.tile(Z*d,(len(pos),1)),np.c_[i,(i+1)%len(q),i*0+len(q)]),
            "cloth", lambda p,n: .94+.57*(.34-p[:,1]) if d<0 else .97+.065*np.sin(p[:,0]*51))
    # Long streaks in the polished wood, broken where the edges are worn smooth.
    for y,begin,end in [(.006,-.117,.047),(.334,-.139,.028),(.005,.072,.132)]:
        x = np.linspace(begin,end,5)
        path = np.c_[x,y+.001*np.sin(x*41),0*x-.022]
        add(P,"#E1A46A",sweep(path,A([.0001,.00056,.00064,.00039,.0001]),.0004,4,Z))
    # A rubbed corner splinted with a brass angle and three hammered tacks.
    for a,b in [([.148,.326,-.022],[.148,.267,-.022]),([.148,.326,-.022],[.085,.326,-.022])]:
        add(P,"#B57A44",sweep([a,b],.009,.0035,8,-Z),"metal")
    for x,y in [(.148,.326),(.148,.276),(.094,.326)]:
        add(P,GILT,turn([(.004,-.003),(.004,0),(.002,.002),(0,.002)],8,pitch(-pi/2),(x,y,-.025)),"metal")
    for x,y,l in [(-.156,.048,.021),(-.156,.091,.009),(.156,.189,.046),(-.156,.27,.034)]:
        add(P,"#E1A86C",sweep([[x,y,-.022],[x+.001,y+l*.4,-.022],[x,y+l,-.022]],
                               A([.0002,.0015,.0003]),.0006,5,Z))


def hopper():
    # The bonnet arcs up on her right, cropped by the mount. A strip of windshield above it.
    t = np.linspace(0,1,11)
    for c,hi,d in [("#638387",.251,.006),("#F5D19A",.199,.008),
                   ("#BC6641",.161,.009),("#844435",.129,.010)]:
        x = .012+.124*t
        y = hi-.112*(1-t)**2
        y = np.maximum(y,.030)
        g = []
        for v in (0,.64,1):
            g.append(np.c_[x,.026+(y-.026)*v,-d*(.3+.7*t)*(.80+.2*np.sin(pi*v))])
        add(P,c,sheet(g,False))
    x = .012+.124*t
    add(P,INK,sweep(np.c_[x,.251-.112*(1-t)**2,-.005*t-.001],.003,.002,5,Z))
    for i in range(5):
        x = .073+.014*i
        add(P,GILT,turn([(.002,0),(.002,.002),(0,.003)],6,pitch(-pi/2),
                        (x,.19-.112*((.136-x)/.124)**2,-.006)),"metal")
    for x,y in [(.116,.219),(.12,.211)]:
        add(P,"#D6DDBF",sweep([[x,y,-.006],[x+.01,y+.01,-.006]],.0018,.0008,5,Z),"gloss")


def laugh(f):
    # A dark bowl of a mouth with a bright upper crescent and the tongue low in it.
    for col,width,base,top,bottom,z in [(INK,.076,-.076,.014,.078,.003),
            ("#DB7667",.037,-.144,-.016,.003,.012)]:
        a = np.linspace(0,pi,12)
        o = np.vstack([np.c_[width*np.cos(a),base-top*np.sin(a)],
                       np.c_[width*np.cos(a[-2:0:-1]),base-bottom*np.sin(a[-2:0:-1])**.78]])
        add(P,col,f.inlay(o,z,.09,(0,.58),bulge=.001),"satin")
    # Follow the cheeks all the way across the teeth so the grin survives foreshortening.
    t = np.linspace(0,pi,17)
    rows = []
    for k,z in [(0,.011),(.18,.015),(.86,.015),(1,.009)]:
        pts,_ = f.at(.07*np.cos(t),-.08-.013*np.sin(t)-.021*k*np.sin(t)**.74)
        rows.append(pts-z*Z)
    add(P,WHITE,sheet(rows,False,out=(0,-.13,0)),"satin")
    t = np.linspace(0,pi,13)
    add(P,"#A34B42",f.line(np.c_[.076*np.cos(t),-.076-.078*np.sin(t)**.78],.004,.002,5),"skin")


def face():
    # Philippa's cheek planes, point of the chin, bridge and arch of each brow, relative to the skull.
    skull = blend(.09,egg((0,0,.012),(.170,.172,.164)),egg((-.064,-.107,-.052),(.092,.080,.102)),
                  egg((.064,-.107,-.052),(.092,.080,.102)),egg((0,-.167,-.076),(.058,.046,.068)))
    nose = blend(.010,egg((0,-.079,-.192),(.022,.018,.028)),egg((0,-.047,-.172),(.012,.036,.016),pitch(.25)))
    solid = blend(.010,skull,nose)
    p,n,i = skin(solid,(-.22,-.24,-.25),(.22,.206,.209),.009,1560)
    add(P,SKIN,(p,n,i[n[i,2].mean(1)<.22]),"skin",
        blushed(SKIN,ROSE,[((.106,-.105,-.13),[.052,.032,.1],.64,3),((0,-.081,-.216),[.02,.018,.024],.38,4)]))
    f = Face.on(skull,(0,-.030,0))
    laugh(f)
    for s in (-1,1):
        # The eyes nearly close when she laughs.
        x = s*.07
        for c,u,v,r,h,z in [(WHITE,x,.002,.039,.028,.004),("#607E91",x,.003,.026,.024,.008),
                (INK,x,.004,.019,.02,.012),("#FFFDE6",x+.008,.013,.007,.007,.016)]:
            add(P,c,f.dot(u,v,r,z,h,12,z-.005),"eye")
        a = np.linspace(0,pi,9)
        add(P,INK,f.line(np.c_[x+.04*np.cos(a),.001+.031*np.sin(a)],.006,.006,5),"satin")
        for j in (-1,1):
            add(P,"#BC7351",f.line(A([(.109,0),(.123,.005*j),(.136,.009*j)])*[s,1],
                                   A([.001,.0025,.0006]),.001,4),"skin")
        add(P,"#B57555",f.line(A([(.042,-.036),(.069,-.030),(.104,-.036)])*[s,1],.002,.002,4),"skin")
        add(P,"#A65B46",f.line(A([(.066,-.064),(.079,-.073),(.084,-.09)])*[s,1],
                                   A([.001,.004,.001]),.002,4),"skin")
    for q in [[(.03,.070),(.058,.088),(.09,.088),(.122,.064)],
              [(-.03,.078),(-.058,.106),(-.09,.110),(-.124,.084)]]:
        p = smooth_path(np.c_[q,np.zeros(4)],2)
        add(P,"#8D7979",f.line(p[:,:2],np.linspace(.012,.005,7),.005,5),"satin")


def flying():
    # Windswept locks stream in the same direction as the scarf ends.
    for j in range(6):
        a = j*.4-.61
        start = A([.159*sin(a),.191*cos(a),.024])
        path = [start*.69,start+[.009,.008,0],start+[-.094,.036,.006],start+[-.202-.014*j,.054-.051*sin(j*2.45),.008]]
        add(P,[SILVER,WHITE,"#E8DCCC"][j%3],lock(path,.047,.64,2,6,-Z,root=.74,groove=.14),"satin")
    for s in (-1,1):
        for j in range(3):
            path = A([[.095,.139,.012],[.151+.018*j,.078,-.04],[.165+.036*j,-.012+.026*j,-.071],
                      [.18+.042*j,-.083+.042*j,-.069],[.144+.065*j,-.141+.066*j,-.05]])*[s,1,1]
            if s<0:
                path[2:,0] -= [.014,.061,.098]
                path[-1,1] += .086
                path[-2,1] += .028
                path[-1,0] -= .021
            else:
                path[-1,0] -= .036
                path[-2,1] -= .014
                path[-2,0] -= .011
            path[1:,2] += .019*j
            add(P,[WHITE,SILVER,"#EFE2CD"][j],lock(path,.032,.71,3,6,-Z,root=.85),"satin")
    add(P,GRAIN,sweep([[-.19,.039,-.047],[-.125,.132,-.13],[0,.155,-.147],[.125,.132,-.13],[.186,.039,-.047]],
                      .017,.012,6,-Z),"satin")
    for s in (-1,1):
        add(P,GILT,sweep([[s*.17,.075,-.09],[s*.164,.067,-.085]],.023,.01,6,-Z),"metal")
        center = A([s*.083,.156,-.125])
        rot = yaw(-s*.34) @ pitch(-pi/2)
        for color,profile in [(GRAIN,[(.065,-.044),(.081,-.017),(.081,.002),(.075,.016),(.05,.021)]),
                     (GILT,[(.069,.013),(.072,.021),(.067,.032),(.058,.032)]),
                     (LENS,[(.062,.028),(.047,.038),(0,.043)])]:
            add(P,color,turn(profile,15,rot,center),"satin")
        for x,y,k in [(.012,.015,.022),(-.011,.035,.007)]:
            add(P,LIGHT,sweep(center+A([[x-k,.042,y+k*.55],[x+k,.042,y-k*.55]])@rot.T,
                             .004,sides=5,normal=rot@Y),"gloss")


def portrait():
    face()
    flying()
    # Tilt up into the wind, then compress the bust in depth. Keep the lighting of the photograph.
    rot = roll(.105) @ yaw(-.136) @ pitch(.153)
    for _,_,p,n,*_ in photo.bits:
        p[:] = p@rot.T*[.365,.365,.078]+[.021,.203,-.016]
        n[:] = unit(n@rot.T*[.79,.79,1])
    add(P,RUSSET,sweep([[.025,.064,-.012],[.022,.125,-.012],[.023,.16,-.012]],A([.068,.072,.038]),.01,12,Z))
    add(P,"#735044",sweep([[.012,.020,-.008],[.012,.075,-.011],[.023,.101,-.011],[.028,.128,-.010]],
                          A([.114,.114,.096,.052]),.009,16,-Z))
    photo.bits[-1][2][:,1] = np.maximum(.023,photo.bits[-1][2][:,1])
    for s in (-1,1):
        add(P,"#AB7651",sweep(A([[.02,.035,-.015],[.043,.065,-.018],[.066,.089,-.014]])*[s,1,1]+X*.019,
                              .014,.004,6,-Z))
    for y in (.039,):
        add(P,GILT,turn([(.005,0),(.005,.003),(0,.004)],8,pitch(-pi/2),(.022,y,-.018)),"metal")
    # Two loose ends of the same long scarf, then three turns round her neck.
    for k in range(2):
        path = [[-.024,.092,-.015],[-.058,.119,-.016],[-.091,.111+.036*k,-.014],
                [-.117,.103+.059*k,-.011],[-.14,.103+.079*k,-.006]]
        p = smooth_path(path,2)
        add(P,[RUSSET,RED][k],sweep(p,np.linspace(.012,.022,len(p)),.007,8,-Z))
        add(P,SUN,sweep(p+[0,.007,-.005],.002,.002,4,-Z))
    add(P,RUSSET,lock([[-.038,.088,-.017],[-.064,.110,-.019],[-.077,.132,-.017]],
                      .019,.55,3,8,-Z,root=.6,tip=.27))
    for j in range(3):
        x = np.linspace(-1,1,13)
        y = .063+.028*j+(.027-.007*j)*x*x+.010*(-1)**j*x
        p = np.c_[.018+.093*x,y,-.012-.016*(1-x*x)+.003*x*(-1)**j-.003*(j==1)]
        w = .020-.011*x**6
        add(P,[RED,RUSSET,RED][j],sweep(p,w,.008,8,-Z))
        add(P,SUN,sweep(p+np.c_[x*0,w*.41,x*0-.007],.002,.002,4,-Z))
        if j!=1:
            add(P,"#F2AA60",sweep(p+np.c_[x*0,w*.17,x*0-.0078],.001,.001,4,-Z))


def stand():
    for _,_,p,n,*_ in photo.bits:
        p[:] = p @ LEAN.T
        n[:] = n @ LEAN.T
    foot = -min(b[2][:,1].min() for b in photo.bits)
    for b in photo.bits:
        b[2][:,1] += foot
    hinge = LEAN@[0,.208,.011]+Y*foot
    add(P,GRAIN,sweep([[0,.006,.132],[0,.012,.131],hinge,hinge+Y*.006],
                      A([.036,.039,.026,.022]),.009,10,Z))
    add(P,"#BE884C",sweep([hinge-X*.04,hinge+X*.04],.008,sides=10,normal=Y),"metal")
    add(P,WOOD,sweep([[0,0,.132],[0,.007,.132]],.041,.013,12,Z))


class PropOutput:
    """Give the cast writer the shelf prop's filename directly."""
    def __truediv__(self, filename):
        return OUT / "prop_winifred_photo.glb"


portrait()
for bit in photo.bits:
    bit[2][:,2] *= .94
print("Relief from sky, m:", round(-min(bit[2][:,2].min() for bit in photo.bits), 5))
hopper()
molding()
stand()
cast_sculpt.OUT = PropOutput()
try:
    photo.bake(.042,.68,.004)
    photo.write(bake=False)
finally:
    cast_sculpt.OUT = OUT
