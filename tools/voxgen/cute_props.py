"""Hand-shaped props in the original local bounds. Scatter reads a single mesh."""
from math import cos, sin, pi
import numpy as np
from cute_mesh_glb import MeshModel, superquadric, tube, rotation_to
from cute_landforms import LANDFORMS, landform

# Width, height, depth, clay, lean, shoulder roundness
STONES = {
    "boulder_a": (25,20,20,"#DC886C", .24,.85),
    "boulder_b": (20,18,25,"#E8A078",-.32,.69),
    "boulder_c": (20,20,20,"#BC7978", .13,1.04),
    "boulder_d": (15,15,15,"#E49A81",-.2,.82),
    "env_lichen_crust_rock": (10,8,10,"#A79AAE",.22,.76),
    "env_ventifact_rock": (14,12,10,"#CD9187",.42,.85),
    "env_ventifact_rock_b": (16,7,12,"#BD8391",-.38,.73),
    "env_layered_outcrop": (20,14,12,"#A06F7D",.2,.8),
    "env_frost_rock": (12,9,10,"#869BCA",-.25,.83),
    "zone_moon_regolith_boulder": (8,6,8,"#A19EB3",.23,.79),
    "zone_phobos_grooved_rock": (8,5,6,"#AE7974",-.22,.84),
}
CROPS = ("crop_stage_wilted", "tuber_stage_wilted")
PROPS = ("mesa_scrub_bush", *STONES, *CROPS, *LANDFORMS, *(f"boulder_{i}_{s}" for i in "abcd"
                            for s in ("mossy","rain","snow","overrun")))


class Prop(MeshModel):
    def rings(self, grid, colors):
        skin(self, grid, colors)

    def put(self, color, shape):
        self.add("Body", color, shape)

    def oval(self, color, at, size, power=1., axis=None):
        rot = rotation_to(axis) if axis is not None else None
        self.put(color, superquadric(at, size, power, .94, rot, 8, 14))

    def fit(self, size):
        low, high = self.bounds()
        scale = size / (high-low)
        for chunks in self.parts["Body"].values():
            for p,n,_ in chunks:
                p[:] = (p-low)*scale - np.array(size)*[.5,0,.5]
                n /= scale
                n /= np.linalg.norm(n, axis=1)[:,None]
        return self


def skin(m, grid, colors):
    """Closed rings ordered from base to crown. Smooth across the wrap seam."""
    around = np.roll(grid,-1,1)-np.roll(grid,1,1)
    normals = np.cross(np.gradient(grid,axis=0),around)
    normals /= np.linalg.norm(normals,axis=2,keepdims=True)
    rows,cols = grid.shape[:2]
    a = np.arange((rows-1)*cols).reshape(-1,cols)
    b = np.roll(a,-1,1)
    faces = np.stack([a,b,a+cols,b,b+cols,a+cols],axis=2)
    for color in np.unique(colors):
        used, local = np.unique(faces[colors==color],return_inverse=True)
        m.put(color,(grid.reshape(-1,3)[used],normals.reshape(-1,3)[used],local))


# Offset, half-width, depth, height, shear and crown slope of each fracture block.
BLOCKS = {
    "boulder_a": [(-.36,.04,.69,.96,1.62,.09,-.12),(.36,0,.66,.89,1.29,.19,.14)],
    "boulder_b": [(0,0,.73,1,1.7,-.81,.33)],
    "boulder_c": [(0,0,1,1,1.12,.12,-.09),(-.36,-.33,1.02,.96,.67,-.06,.04)],
    "boulder_d": [(-.28,.17,.72,.82,1.75,-.16,.17),(.26,-.22,.71,.84,1.24,.18,-.22)],
}


def lichen_rock(m, clay):
    # Project both the pebble and its lichen through the same skewed dome.
    def pebble(cx, cz, rx, rz, height, lean, patches):
        def surface(directions):
            x, y, z = np.moveaxis(directions, -1, 0)
            swell = 1 + .075*z*(3*x*x-z*z) - .1*y
            return np.stack([cx + rx*x*swell + lean*y,
                             height*(y + .38)*(1 - .11*x + .06*z),
                             cz + rz*z*swell - lean*y*y*.5], axis=-1)

        a, t = np.meshgrid(np.arange(28)*pi/14, np.linspace(np.arccos(-.38), .0001, 11))
        grid = surface(np.stack([np.sin(t)*np.cos(a), np.cos(t), np.sin(t)*np.sin(a)], axis=-1))
        grid[0, :, 1] = 0
        base = grid[0].mean(axis=0)
        grid = np.vstack([base + .0001*(grid[:1]-base), grid])
        colors = np.full(grid[:-1].shape[:2], clay)
        colors[:2] = "#958294"
        skin(m, grid, colors)

        # Scalloped islands with a rolled dark edge that sinks into the stone.
        a = np.arange(20)*pi/10
        t = np.array([1, .98, .9, .72, .44, .23, .0001])[:, None]
        lift = np.array([.975, 1.015, 1.03, 1.04, 1.05, 1.055, 1.055])
        for axis, width, depth in patches:
            edge = 1 + .17*np.sin(3*a + axis[0]) + .12*np.cos(5*a + axis[2])
            r = t*edge
            # Move the pale growth off centre towards the uphill edge.
            u = r*np.cos(a) - .45*axis[0]*(1-t)
            v = r*np.sin(a) - .45*axis[2]*(1-t)
            local = np.stack([width*u, np.ones_like(r), depth*v], axis=-1)
            local /= np.linalg.norm(local, axis=-1, keepdims=True)
            patch = surface((local @ rotation_to(axis).T)*lift[:, None, None])
            moss = np.full((len(patch)-1, len(a)), "#79AE50")
            moss[:2] = "#477950"
            moss[-2:] = "#ABCF58"
            skin(m, patch, moss)

    pebble(-.23, -.17, .95, .93, 1.13, -.11, [
        ((.23, 1, .48), .91, .6), ((-.78, .75, -.36), .63, .36),
        ((.37, .62, -.85), .42, .25)])
    pebble(.63, -.28, .59, .7, .66, .08, [
        ((.58, 1, .27), .46, .77)])
    pebble(.02, .69, .64, .49, .41, -.06, [
        ((-.25, 1, .53), .42, .37)])


def stone(m):
    name, season = m.name, ""
    if name not in STONES:
        name, season = name.rsplit("_",1)
    w,h,d,clay,lean,_ = STONES[name]
    if name == "env_lichen_crust_rock":
        lichen_rock(m, clay)
        return m.fit((w,h,d))
    if season == "rain":
        clay = "#965966"
        m.roughness = .22
        m.oval("#85B8C2",(-.36,.045,-.55),(.67,.04,.56))
    if season in ("mossy","overrun"):
        clay = "#987984"
    snow = season=="snow" or "frost" in name
    layered = "layered" in name
    phase = list(STONES).index(name)*1.79
    angles = np.arange(48)*pi/24
    blocks = BLOCKS.get(name, [(0,0,1,1,1.4,lean,.19)])
    if season == "mossy":
        phase += .63
        blocks = {
            "boulder_a": [(-.42,.17,.71,.84,1.02,-.13,.17),(.27,-.1,.77,.95,1.74,.26,-.19)],
            "boulder_b": [(0,0,.88,1,1.55,.38,-.27)],
            "boulder_c": [(-.32,.08,.84,1,1.38,-.12,.22),(.47,-.22,.64,.73,.88,.14,-.1)],
            "boulder_d": [(-.19,-.21,.83,.89,1.46,.33,-.24),(.46,.31,.73,.72,.81,.32,.08)],
        }[name]
    for i,(cx,cz,rx,rz,height,shear,slope) in enumerate(blocks):
        a = angles+phase+i
        # Six broad planes with a radiused transition at each corner.
        corner = np.arccos(.92*np.cos(6*a))/6
        radius = (.87/np.cos(corner))*(1+.085*np.sin(3*a)+.045*np.cos(5*a))
        x,z = radius*np.cos(angles), radius*np.sin(angles)
        taper = .44 if name=="boulder_d" else .13 if name=="boulder_c" else .24
        def surface(t):
            # t runs along the side and then inward across the sloping top.
            r = np.interp(t,[0,.07,.21,.79,.93,1,1.08,1.19,2],
                          [.78,.96,1,.99-taper*.61,.96-taper,.88-taper,.77-taper,.61-taper,.0001])
            y = np.interp(t,[0,.79,.93,1,1.08,1.19,2],[0,.79,.91,.965,.99,1,1.01])
            rise = (slope*x+.08*z+.036*np.sin(3*a)*np.minimum(1,r*1.6))*r
            return np.stack([cx+rx*x*r+shear*y,height*y+rise*y+.035*y*(1-r),cz+rz*z*r],axis=-1)

        levels = [0,.07,.21,.29,.37,.46,.53,.61,.68,.79,.93,1,1.08,1.19,1.5,2]
        grid = surface(np.array(levels)[:,None])
        grid = np.concatenate([np.array([[[cx,0,cz]]*48]),grid])
        # Close the bottom with a tiny inner ring.
        grid[0] += (grid[1]-grid[0])*.0001
        colors = np.full((len(grid)-1,48),clay)
        colors[:3] = "#76738E" if "moon" in name or snow else "#805D73"
        if layered or "ventifact" in name or "grooved" in name:
            for j,row in enumerate((4,6,9)):
                wave = np.sin(a+j*2)+.5*np.cos(3*a)
                grid[row,:,1] += .043*wave
                grid[row,:,::2] *= 1-.045*(1+wave*.5)[:,None]
                colors[row,wave>-.95] = "#704751" if "grooved" in name else ("#BD7671","#F5B987","#DA9077")[j]
        if name=="boulder_b" and not season:
            for k in range(14):
                colors[7+k//5,25+k] = "#F5C298"
        skin(m,grid,colors)

        if not (snow or season in ("mossy","overrun")):
            continue
        if name=="boulder_d" and i and season=="mossy":
            continue
        edge = .92+.045*np.sin(9*a)+.034*np.sin(6*a)
        if name=="boulder_b":
            edge -= .49*np.maximum(0,-z)**3
        elif name=="boulder_a":
            edge += .26-.52*x*(-1)**i
        elif name=="boulder_c":
            edge += .16+.26*np.sin(3*a)
        if season=="overrun":
            edge -= .19
        if snow:
            edge = .87+.07*np.sin(5*a)
        # Roll the hem into the rock. Sample every shoulder break above it.
        rings = []
        for t,offset in [(edge,-.045),(edge+.012,.026),(edge+.044,.062)]+[
                (edge+.05+(1.95-edge)*l,.085) for l in (.06,.13,.21,.31,.46,.68,1)]:
            normal = np.clip((t-.86)*4,0,1)
            rings.append(surface(t)+offset*np.stack([x*(1-normal)+shear*normal*.14,normal,z*(1-normal)],axis=-1))
        shades = ("#DDEFFC","#FFF9FA","#FAFBFF") if snow else ("#477950","#79AE50","#ABCF58")
        moss = np.full((len(rings)-1,48),shades[1])
        moss[:2] = shades[0]
        moss[-2:] = shades[2]
        skin(m,np.array(rings),moss)
        if season=="mossy":
            for j in range({"boulder_a":1-i,"boulder_b":2,"boulder_c":0,"boulder_d":1}[name]):
                base = rings[-3][(24+j*22)%48]
                center = base+[0,.108,0]
                m.put("#507D49",tube([base-[0,.05,0],center],.024,6))
                for angle in np.arange(5)*2*pi/5:
                    m.oval("#FF928C" if j or name=="boulder_d" else "#FFF3D1",
                           center+[.104*cos(angle),.047*sin(angle),.087*sin(angle)],(.079,.049,.079))
                m.oval("#FFB22F",center+[0,.04,-.026],(.077,.066,.077))
        if season=="overrun" and not i:
            for k in (26,32,38,43):
                path = [surface(t)[k]+[.055*x[k],0,.055*z[k]] for t in np.linspace(edge[k]+.1,.24,9)]
                m.put("#477852",tube(path,.031,7))
                for j in (2,5,7):
                    axis = np.array([(-1)**j,-1,-.4])
                    m.oval(shades[j%3],path[j]+axis*.07,(.09,.16,.065),1,axis)
    if name in ("boulder_b","boulder_d"):
        for x,z,r in ((.58,-.68,.19),(.38,-.88,.09)):
            m.oval("#A36D70",(x,.39*r,z),(r,.42*r,.78*r),.52)
    # Seasonal crowns add the same height as their shipped counterparts.
    if season == "snow":
        h += 2
    elif (season == "mossy" and name[-1] in "ac") or (season == "overrun" and name[-1] in "ab"):
        h += 1
    return m.fit((w,h,d))


def shrivel(m, center, radius):
    # Pinch the crown and stagger the folds down the sides.
    a = np.arange(32)*pi/16
    rings = []
    for t in np.linspace(-1.56,1.56,15):
        fold = 5*a + .55*sin(5*t) + center[0]
        r = cos(t)*(1+.13*np.cos(fold)+.055*np.sin(9*a+4*t))
        y = .89*sin(t)-.17*sin(t)**9+.06*np.sin(fold)*cos(t)
        rings.append(center + radius*np.stack([r*np.cos(a),y,.88*r*np.sin(a)],axis=1))
    skin(m,np.array(rings),np.full((14,32),"#FFA981"))


def wilt(m):
    tuber = m.name.startswith("tuber")
    # Recess branching grooves into a low, uneven mound.
    a = np.arange(64)*pi/32
    rim = 5.37+.32*np.cos(5*a)+.31*np.sin(9*a)+.23*np.cos(3*a)
    soil = []
    colors = np.full((13,64),"#CC8D69")
    colors[:2] = "#9E6257"
    for j,r in enumerate([.001,.88,1,.96,.9,.8,.7,.6,.5,.4,.3,.2,.1,.001]):
        y = np.full(64,0. if j<2 else 1.33-1.05*r**3)
        if j>=2:
            y += r*(.12*np.cos(5*a)+.08*np.sin(11*a))
        if 4<=j<=10:
            for k in (5,22,37,54):
                slot = k+(j//2)%2
                y[slot] -= .15
                colors[j,slot-1:slot] = "#925854"
                if j in (4,5,6):
                    y[slot+7-j] -= .14
                    colors[j,slot+6-j] = "#925854"
        soil.append(np.stack([rim*r*np.cos(a),y,rim*r*np.sin(a)],axis=1))
    skin(m,np.array(soil),colors)
    for a,r in ((.2,.86),(.54,.55),(1.87,1.1),(3.1,.75),(4.25,.52),(5.5,.82)):
        m.oval("#E7AB78",(4.4*cos(a),.64,4.4*sin(a)),(r,.61*r,.8*r),.68)
    if tuber:
        for x,z,r in [(-1.75,-1.31,1.14),(1.15,-2.13,1.02),(-2.44,1.18,.94)]:
            shrivel(m,(x,1.58,z),r)
        stem = [[.88*t*t,1+9*t-6*t*t,.3*t] for t in np.linspace(0,1,25)]
    else:
        stem = [[-3.65*t*t,1+22*t-19*t*t,.63*t] for t in np.linspace(0,1,25)]
        shrivel(m,stem[-1],1.46)
    m.put("#D7C47D", tube(stem, .54 if tuber else .58, 12))

    # Broad blades fold over the bent stalk. Rotate each cross-section with
    # the droop so even the nearly vertical ends retain a plump edge.
    palette = ("#C1CD94", "#AFBF8D", "#FFBD90", "#FFE098",
               "#F6D28F", "#D5DCA2", "#F5AD84")
    t = np.linspace(0, 1, 19)
    angle = np.arange(12) * pi / 6
    for i, color in enumerate(palette):
        fallen = i == len(palette) - 1
        a = .32 + i * 2.4 if not fallen else -.76
        start = np.array(stem[7 + 2*i]) if not fallen else np.array([-4.57, 1.35, -.85])
        outward = np.array([cos(a), 0, sin(a)])
        side = np.cross(outward, [0, 1, 0])
        reach = (4.4 + .52*cos(i*1.7)) * (1 - (1-t)**2.25 - .095*t**5)
        height = start[1] + .76*np.sin(1.65*pi*t) - (start[1]-1.95)*t**1.65
        if fallen:
            height = 1.04 + .4*np.sin(pi*t) + .61*t**8
            reach = 4.5*t
        mid = start + np.outer(reach, outward) + np.outer(.4*np.sin(pi*t), side)
        mid[:, 1] = height
        up = np.cross(side, np.gradient(mid, axis=0))
        up /= np.linalg.norm(up, axis=1, keepdims=True)
        width = (.99 if fallen else 1.66 if tuber else 1.55) * np.sin(pi*t)**.62 + .015
        profile = .38*np.sin(angle) - .18*np.cos(angle)**2
        section = np.outer(np.cos(angle), side) + up[:, None, :]*profile[None, :, None]
        skin(m, mid[:, None, :] + width[:, None, None]*section, np.full((18, 12), color))
        rib = mid + up * (.38*width[:, None])
        m.put("#FFF0BD", tube(rib[2:-3], .093, 6))
    return m.fit((12,5 if tuber else 10,12))


def scrub_bush():
    # The original nine-voxel depth runs from -4 to +5.
    m = Prop("mesa_scrub_bush")
    m.oval("#765249", (0, .17, 0), (.23, .2, .21), .7)
    m.oval("#618459", (0, .33, 0), (.44, .27, .41))
    for i in range(5):
        x, z = cos(i*2*pi/5), sin(i*2*pi/5)
        m.oval("#94B566" if i%2 else "#799E5C", (.28*x, .49, .28*z),
               (.24, .27+.045*cos(3*i), .24), .88, (.44*x, 1, .44*z))
    m.oval("#A6C574", (-.04, .68, 0), (.32, .3, .32), .89)
    for s in (-1, 1):
        m.oval("#D3DF86", (.1*s, .96, .035*s), (.082, .16, .077), .95, (s, .8, .35*s))
    m.fit((10, 8, 9))
    m.offset = (0, 0, .5)
    return m


def build(name):
    if name == "mesa_scrub_bush":
        return scrub_bush()
    if name in LANDFORMS:
        return landform(Prop(name))
    return (wilt if name in CROPS else stone)(Prop(name))
