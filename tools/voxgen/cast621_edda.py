"""Edda Fairweather. Her dipping rule still comes out of the tank straight."""
from cast474_kit import *

SKIN, RED, FOLD = "#CD8C65", "#C0422D", "#965940"
SILVER, LIGHT, STEEL, SHADE = "#C8D2D5", "#F6F2E5", "#A0ADB9", "#687182"
OIL, WAX, PINE, HIDE = "#21544A", "#337062", "#133631", "#532E21"
RUST, WOOL, BRASS, GOLD = "#BE4725", "#E07136", "#D28A36", "#FFCE72"
T, H, STICK = "torso", "head", "arm_r__Dipstick"
GRIP = A([.345, 1.139, -.337])
at = A([0, 1.552, -.115])
edda = Person("edda", {T: (0,.67,0), H: (0,1.292,-.088),
                       "arm_r": (.183,1.203,-.062), "arm_l": (-.183,1.203,-.062),
                       "leg_r": (.104,.67,0), "leg_l": (-.104,.67,0), STICK: GRIP})
add = edda.add


def face():
    skull = blend(.074, egg((0,.008,.013), (.178,.187,.166)),
                  egg((0,-.094,-.025), (.163,.122,.139)),
                  egg((0,-.176,-.060), (.087,.058,.086)),
                  *[egg((s*.081,-.098,-.066), (.085,.074,.092)) for s in (-1,1)])
    nose = blend(.016, limb([(0,-.013,-.163),(0,-.085,-.201)], [.011,.019]),
                 egg((0,-.090,-.197), (.031,.023,.032)))
    whole = blend(.012, skull, nose)
    add(H, SKIN, skin(whole, (-.22,-.27,-.26), (.22,.23,.21), .009, 1660), "skin",
        blushed(SKIN, RED, [((.106,-.094,-.139),(.060,.042,.055),.62,3),
                             ((0,-.091,-.22),(.034,.021,.042),.55,3)]))
    f = Face.on(skull, (0,-.035,0))
    Eyes(edda, f, .072,.005,.036,.041, iris="#728493", ink="#20202A", lash="#36212A",
         look=(.003,-.003), lid=.71, line=.0055, tilt=-.105, big=1.01, pupil=.63)
    for s in (-1,1):
        ear(edda, SKIN, RED, (.175,-.059,.008), 1, s)
        brow(edda, f, "#62565B", A([(.020,.084),(.049,.086+s*.006),(.086,.073),(.119,.055)])*[s,1], .010)
        for path,r in [([(.034,.043),(.065,.051),(.095,.044),(.107,.032)],.003),
                       ([(.042,-.046),(.066,-.055),(.097,-.049)],.0025),
                       ([(.117,.005),(.129,.009),(.139,.008)],.002),
                       ([(.114,-.004),(.124,-.009),(.133,-.016)],.0018),
                       ([(.039,-.085),(.052,-.101),(.056,-.120)],.0022),
                       ([(.006,.066),(.011,.085),(.009,.106)],.0022)]:
            q = smooth_path(np.c_[A(path)*[s,1],np.zeros(len(path))], 2)
            add(H,FOLD,f.line(q[:,:2], .0004+r*np.sin(np.linspace(0,pi,len(q))),.0007,5),"skin")
        for x,y,r in [(.124,-.048,.0029),(.105,-.064,.0036),(.117,-.073,.0019),(.085,-.067,.0017)]:
            add(H,"#A35136",f.dot(s*x,y,r,.0011,sides=5),"skin")
    t = np.linspace(-1,1,12)
    for color,w,y,r in [("#AE5443",.034,-.125,.006),("#672D27",.045,-.116,.0033)]:
        add(H,color,f.line(np.c_[w*t,y+.009*t*t+.002*t],.0008+r*(1-t*t),.0015,6),"skin")


def hair():
    dome = A([0,.021,.028])
    under = cut(.013, egg(dome,(.194,.194,.199)),egg((0,-.077,-.176),(.183,.208,.201)))
    add(H,SHADE,skin(under,(-.23,-.22,-.21),(.23,.24,.25),.014,480),"satin")
    curl = tresses(edda,dome)
    # A side part swept from the high temple to the nape.
    for s in (-1,1):
        for i in range(8):
            t = i/7
            a = .77 + t*1.63
            path = [[.35,sin(a),-cos(a)], [s*(.57-.35*t),.65+.56*t,-.68+1.42*t],
                    [s*(1-.83*t),.15+.58*t,-.38+1.53*t],
                    [s*(1-.92*t),-.18+.43*t,.16+.9*t], [s*.54-.5*t,-.49,.84],
                    [-.43,-.75,.62]]
            q = unit(smooth_path(A(path),3))
            p = dome + q * [.212,.209,.213]
            curl([SILVER,STEEL,SILVER,LIGHT,SILVER,STEEL][(i+s)%6], p,.054,.49,1,8,
                 root=.48,tip=.19,groove=.11)
    for path,w,col in [
        ([(.075,.169,-.117),(.008,.151,-.166),(-.104,.12,-.157),(-.174,.012,-.100),(-.181,-.052,-.065)],.045,SILVER),
        ([(.070,.175,-.116),(.024,.147,-.201),(-.045,.11,-.209),(-.089,.087,-.187)],.018,LIGHT),
        ([(.071,.164,-.118),(.135,.094,-.14),(.169,.015,-.092),(.187,-.086,-.094),(.170,-.133,-.103)],.028,LIGHT),
        ([(-.142,.063,-.101),(-.184,-.019,-.098),(-.166,-.109,-.105),(-.180,-.15,-.089)],.021,STEEL)]:
        curl(col,path,w,.63,3,7)
    rot = roll(-.036) @ pitch(-.105)
    for part,_,p,n,*_ in edda.bits:
        p[:] = p @ rot.T * 1.225 + at
        n[:] = n @ rot.T


def braid():
    # The braid rests on the coat. Its root stays deep in the swept-back hair when she turns.
    path = [(-.072,1.433,.077),(-.166,1.367,.075),(-.23,1.326,-.035),
            (-.244,1.27,-.172),(-.189,1.178,-.259),(-.156,1.022,-.257),
            (-.171,.894,-.2),(-.154,.775,-.183)]
    c,d,r = plait(edda,T,path,.061,[LIGHT,STEEL,SILVER],3.5,5,.57)
    end = c[-1]
    for i in range(3):
        cuffed(edda,T,HIDE if i!=1 else RUST,end+Y*(i-1)*.013,Y,.042,.018,.004,sides=10)
        k = i-1
        add(T,[SILVER,LIGHT,STEEL][i],lock(end+A([[k*.014,0,0],[k*.024,-.054,-.014],
                    [.018+k*.033,-.100,-.015],[.042+k*.032,-.125,.002]]),.019,.84,2,6,root=.65),"satin")
    add(T,BRASS,turn([(.015,-.005),(.021,0),(.015,.005)],9,pitch(pi/2),end-Z*.044),"metal")


# The skirt hangs in angular flutes which die away at the waist.
LEVELS = A([(.31,.269,.224,.019),(.49,.255,.216,.019),(.70,.224,.193,.013),
            (.865,.193,.164,-.003),(.968,.195,.177,-.025),(1.10,.212,.189,-.053),
            (1.188,.201,.163,-.062),(1.24,.166,.137,-.068),(1.31,.081,.086,-.094)])


def oilskin(a,y,lift=0):
    a,y = np.broadcast_arrays(a,y)
    w,d,z = [np.interp(y,LEVELS[:,0],v) for v in LEVELS.T[1:]]
    wave = a+.06*np.sin(6*y+3*a)
    folds = (.011*np.cos(10*wave)+.007*np.cos(15*wave)) * np.clip((.86-y)*2.4,0,1)
    folds += .004*np.sin(7*a+12*y)
    hem = (.011*np.cos(5*a+.6)+.008*np.cos(9*a))*np.clip((.56-y)*5,0,1)
    return np.stack([(w+lift+folds)*np.sin(a),y+hem,z-(d+lift+folds)*np.cos(a)],-1)


def coat():
    a = np.arange(56)*pi/28
    rows = [oilskin(a,.452,-.057),oilskin(a,.325,-.022),oilskin(a,.307,-.011),oilskin(a,.31,.002)]
    rows += [oilskin(a,y) for y in [.33,.49,.70,.865,.968,1.10,1.188,1.24,1.31]]
    rows += [oilskin(a,1.31,-.079)]
    add(T,OIL,sheet(rows,True,out=(0,.82,0)),"satin",
        lambda p,n: np.interp(p[:,1],[.31,.38,.44,.85,1.1],[1.36,1,.94,.9,1.05]))
    # Scuffed binding and long double-stitched lap.
    add(T,"#70836A",sheet([oilskin(a,y,l) for y,l in [(.308,-.005),(.31,.006),(.327,.005),(.332,-.004)]],out=(0,.4,0)))
    ys = np.linspace(.32,1.24,25)
    for ang in (-1.48,1.48,pi):
        add(T,PINE,sweep(oilskin(ang,ys,.001),.003,sides=4,normal=X if ang!=pi else Z))
    g = oilskin(np.linspace(-.13,.22,5),ys[:,None],.007)
    add(T,WAX,cloth(g,.013),"satin")
    edging(edda,T,"#94AB85",g,[[(0,3.45),(24,3.45)]],.014,.0018,.022)
    # Rain shield, dipped at the back and caught under the uppermost stud.
    a = np.linspace(.12,2*pi-.12,35)
    fall = 1.052-.041*np.cos(a*2)-.032*np.sin(a/2)**6
    g = A([oilskin(a,fall+(1.286-fall)*t,.009+.022*(1-t)+.008*np.cos(a*7)*(1-t)) for t in [0,.15,.43,.67,.84,1]])
    add(T,WAX,cloth(g,.014),"satin")
    add(T,PINE,sweep(g[0],.0055,sides=5,normal=Y))
    edging(edda,T,"#92AB84",g,[[(.42,0),(.42,34)]],.014,.0019,.027)
    for y in np.arange(.472,1.18,.112):
        p = oilskin(.065,y,.014 if y<1.01 else .026)
        add(T,HIDE,turn([(.0,0),(.024,.002),(.025,.008),(.018,.011),(0,.011)],12,pitch(-pi/2),p),"satin")
        add(T,BRASS,turn([(.020,.009),(.020,.015),(.014,.018),(0,.021)],12,pitch(-pi/2),p),"metal")
    # Funnel neck and broad points of the turned collar.
    add(T,SKIN,turn([(.077,1.22),(.080,1.44),(0,1.45)],16,at=(0,0,-.096)),"skin")
    for i in range(3):
        cuffed(edda,T,[RUST,WOOL,RUST][i],(0,1.235+i*.037,-.115),Y,.131-i*.009,.067,.013,sides=12,wobble=.003,seed=i)
    a = np.linspace(.25,2*pi-.25,25)
    front = np.maximum(0,np.cos(a))
    g = []
    for t in [0,.18,.54,.90,1]:
        y = 1.335-.09*front-t*(.12+.077*front**4)
        p = oilskin(a,y,.03+.034*np.sin(t*pi)+.022*front)
        p[:,2] -= .079*(1-t)*front
        g.append(p)
    g = A(g)
    add(T,"#438373",cloth(g,.019),"satin")
    for j in (0,-1):
        add(T,PINE,sweep(g[:,j],.010,.008,6,X),"satin")
    edging(edda,T,"#AFBC87",g,[[(3.68,0),(3.68,30)]],.019,.0021,.024)
    for s in (-1,1):
        pocket(s)


def pocket(s):
    a = s*np.linspace(.43,1.25,11)
    loose = np.sin(np.linspace(0,pi,11))
    g = []
    for t in [0,.1,.45,.88,1]:
        y = .499+.186*t+.024*(1-loose)*(1-t)-.026*loose*t
        g.append(oilskin(a,y,.005+.035*loose*(.35+.65*t)))
    g = A(g)
    add(T,OIL,cloth(g,.014),"satin")
    edging(edda,T,"#97A980",g,[[(3.9,.6),(.6,.6),(.6,9.4),(3.9,9.4)]],.014,.002,.021)
    add(T,WAX,sweep(g[-1],.017,.011,7,outward(g)[-1]),"satin")
    if s==1:
        a = np.linspace(.51,1.09,10)
        q = np.linspace(0,1,10)
        g = []
        for t in [0,.24,.4,.52,.69,1]:
            y = .625+.102*np.sin(t*pi)-.046*t+.056*q*t
            g.append(oilskin(a,y,.019+.069*t+.010*np.sin(q*5*pi)))
        g = A(g)
        add(T,"#F4D5A1",cloth(g,.009))
        add(T,"#BC502E",cloth(g[-2:]+.005*outward(g)[-2:],.003))


def arm(s):
    part = "arm_r" if s==1 else "arm_l"
    a = edda.joints[part]
    if s==1:
        e,w = A([.297,.981,-.077]),GRIP+[.027,-.049,.076]
    else:
        e,w = A([-.278,.961,-.007]), A([-.288,.748,-.112])
    v = long_sleeve(edda,s,a,e,w,[.086,.09,.081,.075,.058],.012,510,OIL,PINE,.012,"satin")
    cuffed(edda,part,WAX,w-v*.021,v,.065,.069,.011,"satin",.002)
    cuffed(edda,part,RUST,w+v*.026,v,.045,.041,.007,sides=14)
    if s==1:
        palm = limb([w-v*.018,w+v*.046,GRIP+[.043,.011,.012]],[.034,.043,.041])
        fingers = []
        for i in range(4):
            y = .044-i*.028
            p = GRIP+A([[.049,y,.01],[.041,y,-.027],[.01,y-.003,-.038],
                        [-.019,y-.005,-.031],[-.031,y-.006,-.01]])
            fingers.append(limb(p,[.018,.016,.015,.014,.012]))
        thumb = limb(GRIP+A([[.02,0,.051],[-.012,.03,.04],[-.035,.047,.018],[-.038,.035,-.01]]),[.024,.022,.019,.017])
        grip = blend(.007,blend(.02,palm,thumb),*fingers)
        mid = GRIP
    else:
        mid = w+v*.069
        grip = blend(.014,moved(hand(1.33,(.36,.45,.49,.55),.38,.08,-1,1.12),w,aim(v,(.87,0,.4),-1)),
                     limb([w-v*.03,w+v*.042],[.033,.032]))
    add(part,SKIN,skin(grip,mid-.132,mid+.132,.005,1060 if s==1 else 770),"skin",
        lambda p,n: .93+.08*n[:,1])


def stick():
    base = GRIP* [1,0,1]
    def piece(color,profile,finish="metal",n=12):
        add(STICK,color,turn(profile,n,at=base),finish)
    # The dark edge of every cut is actually recessed into the rule.
    profile = [(.021,.025)]
    for i in range(1,20):
        y = i*.1
        profile += [(.021,y-.006),(.018,y-.001),(.021,y+.005)]
    profile += [(.021,2.04)]
    pos,nor,faces = turn(profile,8,at=base)
    grain = np.resize([.93,.84,1,.81,1,.92,.78,.97],len(pos))
    add(STICK,"#C77D40",(pos,nor,faces),"satin",
        lambda p,n: grain*np.where(np.linalg.norm((p-base)[:,[0,2]],axis=1)<.02,.33,1))
    for i in range(1,4):
        piece(BRASS,[(.021,i*.5-.019),(.025,i*.5-.016),(.025,i*.5+.016),(.021,i*.5+.019)])
    piece(BRASS,[(0,0),(.018,0),(.025,.014),(.025,.071),(.028,.074),(.028,.085),(.021,.088)])
    piece(GOLD,[(.021,1.958),(.026,1.961),(.026,1.972),(.021,1.976)])
    piece(BRASS,[(.021,2.008),(.028,2.012),(.029,2.037),(.024,2.05),(0,2.054)])


def leg(s):
    part = "leg_r" if s==1 else "leg_l"
    x = s*.115
    boot(edda,part,x,s,1.05,.95,.291,"#343039","#231B22","#977443",toe_out=.18+s*.11,
         shaft=.079,tris=430,laced=False)
    shaft = yaw(-s*(.18+s*.11)) @ (Z*.0357) + X*x
    cuffed(edda,part,"#504046",shaft+.264*Y,Y,.077,.055,.011,"satin")
    cuffed(edda,part,"#D9A344",shaft+.248*Y,Y,.086,.010,.003,"satin",sides=18)
    add(part,HIDE,sweep([(x,.246,.034),(x,.36,.028),(s*.095,.65,0)],A([.058,.067,.079]),sides=12))
    for name,_,p,*_ in edda.bits:
        if name==part:
            p[:,2] -= s*.034


face()
hair()
coat()
braid()
for side in (-1,1):
    arm(side)
    leg(side)
stick()
print("To crown:",max(b[2][:,1].max() for b in edda.bits if b[0]==H))
edda.write()
