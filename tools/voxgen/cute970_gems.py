"""Rough gemstones. The display face looks along +Z. Ten units make one meter."""
import sys
from math import cos, pi, sin, tau

import numpy as np

from glb_joints import _read, _write
from prop497_kit import OUT, Prop, X, Y, Z, rgb, turned, unit

A = np.array
WHITE = rgb("#FFFAEA")


def ramp(colors, value):
    """Interpolate a mineral's color zones, from its darkest inclusion to a sunlit edge."""
    stops = A([rgb(c) for c in colors.split()])
    t = np.clip(value, 0, 1) * (len(stops) - 1)
    return np.stack([np.interp(t, np.arange(len(stops)), c) for c in stops.T], -1)


def mix(a, b, share):
    return a + (b - a) * np.clip(share, 0, 1)[..., None]


def xyz(x, y, z):
    return np.stack(np.broadcast_arrays(x, y, z), -1)


def angles(n):
    return np.arange(n) * tau / n


def grain(p):
    x, y, z = np.moveaxis(p, -1, 0)
    return (.43*np.sin(9*x+5*y+2*z) + .32*np.sin(11*y-7*z-3*x)
            + .18*np.sin(21*x-8*y+12*z) + .11*np.sin(33*y+37*z+17*x))


class Stone(Prop):
    def bake(self):
        p = np.concatenate([bit[2] for bit in self.bits])
        center = (p.max(0) + p.min(0)) / 2
        center[1] = p[:, 1].min()
        for bit in self.bits:
            bit[2] = (bit[2] - center) * (2.5 / np.ptp(p, 0).max())
        super().bake()
        # glTF vertex colors are linear. Keep the same color in a scene and on the card.
        for bit in self.bits:
            c = bit[5]
            bit[5] = np.where(c <= .04045, c/12.92, ((c+.055)/1.055)**2.4)

    def save(self):
        self.write(most=6000)
        path = OUT / (self.name + ".glb")
        doc, blob = _read(path)
        # The scene importer skips vertex paint on the first surface unless its
        # material is shared. Draw the first two triangles separately, reusing
        # the vertex and index buffers. Each triangle still appears exactly once.
        surfaces = doc["meshes"][0]["primitives"]
        first = surfaces[0]
        indices = doc["accessors"][first["indices"]]
        assert indices["componentType"] == 5123 and indices["count"] > 6
        surfaces.insert(0, {**first, "indices": len(doc["accessors"])})
        doc["accessors"].append({**indices, "count": 6})
        indices["byteOffset"] = 12
        indices["count"] -= 6
        for mat in doc["materials"]:
            if mat["name"] == "glow":
                mat["emissiveFactor"] = [1, .27, .035] if self.name.endswith("emberheart") else [.8, .55, .31]
            if mat["name"] == "metal":
                mat["pbrMetallicRoughness"]["metallicFactor"] = .48
        _write(path, doc, blob)

    def striae(self, p, c, count):
        """Tiny partial growth lines on a crystal face, tapered at both ends."""
        for _ in range(count):
            start = self.rng.integers(0, len(p)-2)
            end = self.rng.integers(start+2, len(p)+1)
            i = self.rng.integers(0, p.shape[1]-1)
            fraction = self.rng.uniform(.1, .9)
            a = p[start:end, i]
            d = p[start:end, i+1]-a
            edge = a+d*fraction
            normal = unit(np.cross(d, np.gradient(edge, axis=0)))
            if normal[:, 2].mean() < 0:
                normal *= -1
            w = self.rng.uniform(.0025, .006)*np.sin(np.linspace(.15, 3, len(a)))
            line = edge + normal*.003
            pos = A([line, line+unit(d)*w[:, None]])
            tint = mix(c[start:end, i], WHITE, self.rng.uniform(.18, .53))
            self.grid(pos, tint, line.mean(0)-normal.mean(0), "satin", closed=False)

    def grid(self, points, colors, center, finish="gloss", facets=False, closed=True):
        """Connect rings, or an open strip. Keep sharp cleavage planes separate."""
        rows, cols = points.shape[:2]
        p = points.reshape(-1, 3)
        c = np.broadcast_to(colors, points.shape).reshape(-1, 3)
        i = np.arange((rows-1)*cols)
        if not closed:
            i = i[i % cols != cols-1]
        j = i + 1 - cols * (i % cols == cols-1)
        f = np.vstack((np.c_[i, i+cols, j], np.c_[j, i+cols, j+cols]))
        a, b, d = p[f].transpose(1, 0, 2)
        face = np.cross(b-a, d-a)
        if np.sum((a-center)*face) < 0:
            face = -face
        if facets:
            live = np.linalg.norm(face, axis=1) > 1e-9
            p, c = p[f[live]].reshape(-1, 3), c[f[live]].reshape(-1, 3)
            n = np.repeat(unit(face[live]), 3, 0)
            f = np.arange(len(p)).reshape(-1, 3)
        else:
            n = np.zeros_like(p)
            for corner in f.T:
                np.add.at(n, corner, face)
            for edge in (slice(cols), slice(-cols, None)):
                if np.ptp(p[edge], 0).max() < 1e-6:
                    n[edge] = n[edge].sum(0)
            n = unit(n)
            # Break a few grains away from the smooth normals on weathered surfaces.
            if finish in ("cloth", "satin") and len(f) > 80:
                chosen = (self.rng.random(len(f)) < .23) & (np.linalg.norm(face, axis=1) > 1e-8)
                k = f[chosen].ravel()
                f[chosen] = len(p)+np.arange(len(k)).reshape(-1, 3)
                p = np.vstack((p, p[k]))
                tilt = np.repeat(unit(face[chosen]), 3, 0)
                n = np.vstack((n, unit(.54*n[k]+.46*tilt)))
                fleck = self.rng.uniform(.82, 1.16, (len(k)//3, 1))
                c = np.vstack((c, c[k]*np.repeat(fleck, 3, 0)))
        a, b, d = p[f].transpose(1, 0, 2)
        valid = np.linalg.norm(np.cross(b-a, d-a), axis=1) > 1e-9
        used, remap = np.unique(f[valid], return_inverse=True)
        if len(used):
            shape = p[used], n[used], remap.reshape(-1, 3)
            self.add("body", "#FFFFFF", shape, finish, lambda pos, normal: c[used])


MARBLE = "#765447 #C1957A #E8CCAA #FFF0D4 #FFFFF5"
ICE = "#243B68 #527BAD #94CCED #D9F6FF #FFFFFF"


def geode(m, center, radii, palette, lat=12, lon=23, rough=.1, shear=0, finish="cloth"):
    a = angles(lon)
    t = np.linspace(-pi/2, pi/2, lat)[:, None]
    d = xyz(np.cos(a)*np.cos(t), np.sin(t), np.sin(a)*np.cos(t))
    g = grain(d + center)
    p = d * radii * (1 + rough*g[..., None])
    p[..., 0] += shear*d[..., 1]
    p[..., 1] = np.maximum(p[..., 1], -.78*radii[1])
    light = .39 + .25*g + .18*d[..., 1] + m.rng.normal(0, .072, g.shape)
    m.grid(p+center, ramp(palette, light), center, finish)


def prism(m, foot, axis, profile, palette, phase, ribs=12, steps=14):
    """Six growth sectors. Each has a narrow bevel, streaks and a separate terminal face."""
    up = unit(A(axis))
    side = unit(np.cross(up, Z))
    front = np.cross(side, up)
    t = np.linspace(0, 1, steps+1)[:, None]
    radii = np.interp(t, *A(profile).T)
    a = angles(6) + phase
    corners = xyz(np.cos(a), 0, np.sin(a))
    cap, base = [], []
    for j, v in enumerate(corners):
        u = np.linspace(0, 1, ribs+1)
        u = np.r_[.035, u[1:-1], .965, 1.035]
        cross = v + u[:, None]*(corners[(j+1) % 6]-v)
        cross[-1] = corners[(j+1) % 6]*.965 + corners[(j+2) % 6]*.035
        rib = m.rng.uniform(-.01, .01, len(u))
        rib[[0, -1]] = 0
        shell = cross * (radii*(1+rib))[..., None]
        p = foot + axis*t[..., None] + shell[..., :1]*side + shell[..., 2:]*front
        band = .12*np.cos(13*t + j) + .08*np.sin(32*t)
        if ribs > steps:
            band *= .43
        else:
            band += .15*(np.arange(steps+1)[:, None] % 5 == 2)
        value = (.28 + .11*t + band + 9*rib + .23*(abs(u-.5) > .42)
                 + m.rng.normal(0, .047, (steps+1, len(u))))
        value[-1] += .16
        c = ramp(palette, value)
        m.grid(p[:, :-1], c[:, :-1], foot, closed=False)
        m.grid(p[:, -2:], ramp(palette, value[:, -2:]+.1), foot, closed=False)
        if cross[:, 2].mean() > .15:
            if steps > ribs:
                m.striae(p.transpose(1, 0, 2), c.transpose(1, 0, 2), 11)
            else:
                m.striae(p, c, 12)
        cap.extend(p[-1, :-1])
        base.extend(p[0, :-1])
    m.grid(A([base, np.broadcast_to(foot, (len(base), 3))]), rgb("#3C2E37"), foot+axis)
    peak = foot+axis
    r = A([1, .95, .83, .76, .42, 0])[:, None]
    p = peak+(A(cap)-peak)*r[..., None] + up*(1-r[..., None]**15)*.023
    value = .29 + .54*r**12 + .067*np.sin(18*r) + .15*grain(p)+.036*np.sin(37*p[..., 0]+16*p[..., 2])
    m.grid(p, ramp(palette, value), foot, "satin")


def matrix(m, palette=MARBLE, scale=1):
    for x, y, z, w, h, d in [(0, .32, 0, 1, .46, .79), (-.62, .49, .06, .41, .51, .6),
                             (-.46, .4, .49, .32, .43, .36), (.19, .31, .57, .54, .34, .32),
                             (.65, .43, -.03, .36, .45, .6)]:
        if palette == MARBLE and scale == 1:
            x -= .10*z
            y += .04*z
        elif palette != MARBLE:
            y *= .88
            d *= .94
        geode(m, (x, y*scale, z), (w, h*scale, d), palette, 10, 22, .13, .13)


def ruby(m):
    matrix(m)
    prism(m, A([.08, .4, 0]), A([.04, 1.36, 0]),
          [(0, .71), (.53, .73), (.55, .69), (.6, .72), (1, .606)],
          "#39072A #800622 #D00837 #FF2854 #FFB099", 1.45, 11, 21)


def emerald(m):
    matrix(m, scale=1.13)
    prism(m, A([-.06, .39, .06]), A([.54, 2.12, 0]), [(0, .53), (1, .477)],
          "#00281F #00593F #00A156 #46EA74 #D0FFAF", 1.26, 17, 12)


def star_sapphire(m):
    matrix(m, "#584251 #877087 #A69CC4 #D0C6DB #FFEBD7", .86)
    prism(m, A([0, .3, 0]), A([.05, 2, 0]), [(0, .96), (.41, .84), (.92, .4), (1, .31)],
          "#151640 #303178 #5C68BE #A8B2FC #FFE9E3", 1.86, 10, 22)


def alexandrite(m):
    jade = "#032429 #054C47 #16927D #6EE1BC #E1FFDE"
    for a in angles(6):
        up, across = Y*cos(a)+X*sin(a), X*cos(a)-Y*sin(a)
        t = A([0, .22, .45, .65, .76, .81, .89, .92, .97, 1, 1.01])[:, None]
        width = np.interp(t, [0, .64, .79, .96, 1, 1.01], [.035, .343, .31, .164, .13, 0])
        b = angles(36)
        rib = m.rng.uniform(-.01, .01, len(b))
        x = np.cos(b)
        z = np.sin(b)
        # A peaked roof on each arm, with all six ridges meeting at the hub.
        depth = np.sign(z)*(.445-.228*abs(x))*(1-.54*t)
        depth *= np.minimum(1, width/.13)
        depth[0] = .44*np.sign(z)
        p = up*t[..., None] + across*((width+rib*width)*x)[..., None] + Z*depth[..., None]
        v = .17+.19*t+.29*(1-abs(x))+17*rib+.08*np.sin(32*t)
        c = mix(ramp(jade, v), ramp("#807142 #D1BD61 #FFEEA9", v), (t-.65)*3)
        m.grid(p, c, .44*up, "satin")
        m.striae(p[:, 2:17], c[:, 2:17], 10)


def watermelon_tourmaline(m):
    up = unit(A([.69, -.13, .78]))
    right = unit(np.cross(Y, up))
    b = angles(78)
    rib = m.rng.uniform(-1, 1, len(b))
    w = .56*(1-.068*np.sin(3*b)+.023*rib)
    rim = w[:, None]*(right*np.cos(b)[:, None]+np.cross(up, right)*np.sin(b)[:, None])
    h = np.linspace(-.92, .92, 14)[:, None]
    p = h[..., None]*up + rim*(1+.008*np.sin(8*h[..., None]+b[:, None]))
    v = .43+.21*rib+.17*np.sin(b*3)+.12*np.sin(6*h+b)+.22*(h > .9)
    green = ramp("#18260C #354904 #6C8208 #AAC51D #FFFDAC", v)
    m.grid(p, green, A([0, 0, 0]))
    m.striae(p, green, 20)
    for end in [-1, 1]:
        r = A([1, .98, .9, .79, .73, .63, .6, .54, .43, .31, .2, .12, 0])[:, None]
        colors = "#A9D92C #568205 #8BAB24 #D4E06B #EDE99C #FFCCC0 #FF7292 #FF3B75 #ED145B #CF0847 #E31552 #F12761 #FA4983"
        f = (1-r)*.028 + .014*np.sin(8*b+21*r)*r
        q = end*up*(.92+f[..., None]) + r[..., None]*(p[-1 if end == 1 else 0]-end*up*.92)
        q[0] = p[-1 if end == 1 else 0]
        c = A([rgb(s) for s in colors.split()])[:, None]
        m.grid(q, c*(1+.09*grain(q)+.07*rib)[..., None], A([0, 0, 0]), "satin")


def cats_eye(m):
    # A waterworn honey pebble. Fine silk follows the diagonal of the fracture.
    b = angles(72)
    t = np.linspace(-pi/2, pi/2, 42)[:, None]
    d = xyz(np.cos(b)*np.cos(t), np.sin(t), np.sin(b)*np.cos(t))
    g = grain(d)
    p = d * [1, .77, .72] * (1+.061*g[..., None])
    x, y, z = np.moveaxis(p, -1, 0)
    x += .26*y
    # A pair of thumbprint hollows where the rind has broken away.
    hollow = np.maximum(0, 1-((x+.07)/.43)**2-((y-.48*x-.08)/.21)**2)
    hollow += np.maximum(0, 1-((x+.47)/.24)**2-((y-.33*x-.05)/.13)**2)
    z -= hollow*.077*np.sign(z)
    y[:] = np.maximum(y, -.57)
    silk = y-.42*x+.055*np.sin(6*x+2*z)
    fire = np.exp(-((silk+.19)/.14)**2) + .68*np.exp(-((silk+.58)/.07)**2)
    c = ramp("#612631 #A44903 #E78603 #FFC21D #FFF6AC",
             .36+.22*g+.44*fire+.04*y+.15*hollow)
    c = mix(c, WHITE, .10*np.sin(43*silk)**14+.65*np.maximum(y, 0))
    m.grid(p, c, A([0, 0, 0]), "satin")


def opal(m):
    # Two ironstone lips enclosing an undulating seam of spectral color.
    b = angles(80)
    x = np.cos(b)
    line = .34*x + .08*np.sin(7*x) + .03*np.sin(17*b)
    width = .157 + .03*np.sin(9*b) + .024*np.sin(4*b)
    t = np.linspace(-1, 1, 10)[:, None]
    v = np.vstack((np.linspace(-pi/2, line-width, 14)[:-1], line+width*t,
                   np.linspace(line+width, pi/2, 15)[1:]))
    d = xyz(np.cos(v)*x, np.sin(v), np.cos(v)*np.sin(b))
    g = grain(d)
    p = d * [1, 1.065, .77] * (1 + .072*g[..., None])
    p[..., 0] *= 1-.125*d[..., 1]
    p[..., 0] += .25*d[..., 1]
    p[..., 1] = p[..., 1].clip(-.8)
    p[13:23] *= 1-.052*(1-t[..., None]**4)
    c = ramp("#32172B #612F26 #A14B27 #EA8742 #FFD891",
             .31+.22*g+.18*np.sin(13*(v-line)+g*1.65)+.105*d[..., 1])
    c = mix(c, rgb("#FFC368"), .58*np.exp(-((abs(v-line)-width)/.058)**2))
    for sl in (slice(None, 14), slice(22, None)):
        m.grid(p[sl], c[sl], A([0, 0, 0]), "cloth")
    hue = (.96*x+.14*t+.14*np.sin(9*x+2*t)+.063*np.sin(17*b-3*t)) % 1
    c = ramp("#F32A8D #7840FF #1385FF #15FCCD #62FA22 #FFEA15 #FF8110 #F32A8D", hue)
    m.grid(p[13:23], c*(1-.4*t[..., None]**6), A([0, 0, 0]))


def tidestone(m):
    # A lens of deep green water with a backlit curl beneath the chalk crust.
    b = angles(58)
    x = np.cos(b)
    wave = .48*x+.074*np.sin(6*b)+.034*np.sin(23*b)
    w = .48+.14*np.sin(5*b)+.054*np.sin(12*b)
    t = np.linspace(-1, 1, 20)[:, None]
    v = np.vstack((np.linspace(-pi/2, wave-w, 12)[:-1], wave+w*t,
                   np.linspace(wave+w, pi/2, 12)[1:]))
    d = xyz(x*np.cos(v), np.sin(v), np.sin(b)*np.cos(v))
    g = grain(d)
    p = d * [1, .91, .81] * (1+.08*g[..., None])
    p[..., 0] += .26*d[..., 1]
    p[..., 1] += .18*p[..., 0]
    p[..., 1] = np.minimum(p[..., 1], .89-.54*(p[..., 0]-.36))
    p[..., 1] = p[..., 1].clip(-.78)
    p[11:31] *= .925
    p[:11] *= 1+m.rng.uniform(-.045, .045, (11, len(b), 1))*np.cos(v[:11, :, None])
    p[31:] *= 1+m.rng.uniform(-.045, .045, (11, len(b), 1))*np.cos(v[31:, :, None])
    salt = ramp("#71634C #C5B18D #F2DFBE #FFF5E0 #FFFFFF", .37+.21*g+m.rng.normal(0, .15, g.shape))
    for sl in (slice(None, 12), slice(30, None)):
        m.grid(p[sl], salt[sl], A([0, 0, 0]), "cloth")
    # Druses of salt grow into the window from the shore on either side.
    for i, j in [(31, 16), (32, 18), (34, 21), (35, 23), (36, 25), (32, 20),
                 (10, 26), (9, 27), (10, 12), (9, 10), (9, 8), (8, 13)]:
        geode(m, p[i, j]*.916, (.128, .113, .14), MARBLE, 7, 10, .24)
    curl = np.sin(t*4+x*4+g[11:31])
    value = .32+.15*g[11:31]+.32*t**2+.44*np.maximum(0, curl)**5
    m.grid(p[11:31], ramp("#00283E #005C5F #00AE91 #67FFD4 #FFF9C3", value), A([0, 0, 0]))


def dustrose(m):
    # Flattened gypsum blades in three interlocking whorls.
    palette = "#682337 #A23D33 #DF6749 #FF9E68 #FFDB9C"
    for count, tilt, length, phase in [(8, -.25, .96, .22), (6, .51, 1.02, -.28), (3, 1, .91, .46)]:
        for i, a in enumerate(angles(count)+phase):
            rot = turned(-a, 2) @ turned(tilt+m.rng.uniform(-.2, .2), 0)
            up = rot @ Y
            broad = rot @ turned(.66+.46*sin(i*4)) @ X
            thin = np.cross(broad, up)
            h = A([0, .24, .48, .64, .85, .94, 1, 1.04])[:, None]
            width = A([.14, .34, .415, .418, .277, .153, .055, 0])[:, None]
            width *= m.rng.uniform(.78, 1.07)
            b = angles(24)
            x = np.cos(b)
            z = np.sign(np.sin(b))*(1-.74*abs(x))
            z[[0, 12]] = 0
            p = (up*(h*length*m.rng.uniform(.9, 1.11))[..., None] +
                 broad*(width*x+.05*h**2)[..., None] + thin*(width*z*.34)[..., None])
            v = (.17+.34*h+.25*x**10+.08*np.sin(28*h)+.09*z
                 +m.rng.uniform(-.102, .102, len(b)) + .09*(h>.9))
            c = ramp(palette, v-.088)
            m.grid(p, c, up*.4, "satin")
            m.striae(p[:, 1:11], c[:, 1:11], 5)


def fern(m, base, up, across, length, width):
    # Tapered ice feathers beneath a clear face. Branchlets alternate along a curved midrib.
    def blade(a, b, thickness):
        side = unit(np.cross(b-a, Z))*thickness
        p = A([a-side, a+side, b])
        m.add("body", "#E3FCFF", (p, np.tile(Z, (3, 1)), [[0, 1, 2]]), "satin")

    def stem(t):
        return base + up*length*t + across*width*(.67*t**2-.34)

    for t in np.arange(12)/12:
        blade(stem(t), stem(t+.126), width*.045)
        for sign in (-1, 1):
            s = t+.035*sign
            start = stem(s)
            reach = (.9-.7*t**2)*width
            delta = (across*.68*sign + up*1.32)*reach
            blade(start, start+delta, width*.052)
            for k in range(1, 5):
                q = start+delta*(k*.17)
                blade(q, q+(across*sign+up*.54)*reach*(.32-.042*k), width*.027)
                blade(q, q+up*reach*(.44-.05*k), width*.025)


def frostlight(m):
    for x, y, z, angle, length, radius in [(.12, .04, -.1, .85, 1.64, .3),
                                         (-.25, .08, .05, -.33, 1.37, .29),
                                         (-.12, .06, .23, .4, 2.21, .41)]:
        foot = A([x, y, z])
        up = Y*cos(angle)+X*sin(angle)
        side = X*cos(angle)-Y*sin(angle)
        b = angles(6)
        cross = side*np.cos(b)[:, None]+Z*np.sin(b)[:, None]
        t = A([0, .22, .46, .67, .79, .98, 1])[:, None]
        r = A([.85, 1, 1, 1, 1, .19, 0])[:, None]
        for i in range(6):
            u = A([0, .038, .12, .49, .9, .963, 1])
            d = cross[i]+(cross[(i+1) % 6]-cross[i])*u[:, None]
            p = foot+up*length*t[..., None]+radius*d*r[..., None]
            p[0, :, 1] = .135
            v = .38+.38*abs(2*u-1)**9+.24*np.cos(6*t)+.15*grain(p)
            c = ramp(ICE, v)
            if i == 1:
                c = ramp(ICE, .28+.48*abs(2*u-1)**7+.12*np.sin(9*t)+.13*grain(p))
                m.grid(p[:5], c[:5], foot, "satin", closed=False)
                fern(m, foot+Z*radius*.874+up*.22*length, up, side, length*.51, radius*.51)
                m.grid(p[:5]+Z*.016, ramp(ICE, v+.14)[:5], foot, "glass", closed=False)
                m.grid(p[4:], c[4:], foot, facets=True, closed=False)
            else:
                m.grid(p, c, foot, facets=True, closed=False)
    for x, y, z, w in [(-.48, .3, .26, .38), (-.1, .25, .45, .39), (.33, .22, .32, .28),
                        (.66, .26, .04, .29), (-.25, .23, -.15, .41)]:
        geode(m, (x, y, z), (w, w*.93, w), ICE, 10, 20, .17, .1, "satin")


def cell(outline, seed, others):
    # Clip by each perpendicular bisector. Round the corners back into the nickel web.
    for other in others:
        delta = other-seed
        dist = (outline-(seed+other)/2) @ delta
        keep = []
        for i, a in enumerate(dist):
            b = dist[i-1]
            if (a < 0) != (b < 0) and a*b != 0:
                keep.append(outline[i]+a/(b-a)*(outline[i]-outline[i-1]))
            if a <= 0:
                keep.append(outline[i])
        outline = A(keep)
    center = outline.mean(0)
    edge = np.roll(outline, -1, 0)
    curved = A([outline*.77+edge*.23, (outline+edge)/2, outline*.23+edge*.77])
    return center, curved.transpose(1, 0, 2).reshape(-1, 2)-center


def peridot(m):
    outline = A([[-.98, -.54], [-.87, -.12], [-.62, .29], [-.16, .68], [.19, .75],
                 [.55, .8], [.69, .7], [.76, .34], [.95, .04], [.93, -.31],
                 [.72, -.62], [.4, -.73], [-.2, -.82], [-.71, -.87], [-.91, -.8]])
    seeds = A([[-.69, -.57], [-.66, -.23], [-.52, .08], [-.24, .29], [-.06, .5],
               [-.28, -.61], [-.09, -.12], [.25, .39], [.56, .66], [.59, .24],
               [.38, -.21], [.22, -.55], [.65, -.41], [.77, -.04]])
    edge = np.roll(outline, -1, 0)
    rim = np.concatenate([np.linspace(a, b, 6, endpoint=False) for a, b in zip(outline, edge)])
    z = A([-.61, -.55, -.43, -.26, -.07, .09, .18, .26, .29, .3])[:, None]
    w = A([0, .73, .96, 1, 1.02, 1.01, 1, .99, .94, 0])[:, None]
    p = xyz(w*rim[:, 0], w*rim[:, 1], z)
    p[1:-2] *= 1 + m.rng.normal(0, .021, p[1:-2].shape)
    rot = turned(.36) @ turned(-.1, 0)
    crust = ramp("#271E2A #56382A #965B31 #D79862", .36+.37*grain(p)+m.rng.normal(0, .13, p.shape[:2]))
    m.grid(p[:-1] @ rot.T, crust[:-1], A([0, 0, 0]), "cloth")
    m.grid(p[-2:] @ rot.T, rgb("#AC997F"), A([0, 0, 0]), "metal")
    for seed in seeds:
        center, edge = cell(outline, seed, seeds)
        r = A([.94, .86, .81, .72, .45, .18, 0])[:, None]
        depth = A([.291, .32, .317, .339, .356, .363, .36])[:, None]
        x, y = (center+edge*r[..., None]).transpose(2, 0, 1)
        p = xyz(x, y, depth)
        p[3:-1] += m.rng.normal(0, .012, p[3:-1].shape)
        c = ramp("#303005 #5F6803 #AEC800 #E8FB20 #FFFFBB",
                 .42+.23*grain(p)+.13*(y < center[1])+m.rng.normal(0, .14, x.shape)-.27*r**6)
        m.grid(p[:3] @ rot.T, rgb("#C8B293"), A([0, 0, 0]), "metal")
        m.grid(p[2:] @ rot.T, c[2:], A([0, 0, 0]), facets=True)


def ringlight(m):
    # The socket and its rim follow the rock, with impact bowls sunk into the surrounding rind.
    # Spend the finest angular samples around the exposed crater field.
    a = np.interp(np.arange(72), [0, 10, 55, 72], [0, 2.37, 5.1, tau])
    v = np.r_[np.linspace(-pi/2, -.12, 8), np.linspace(-.055, .93, 19), .965, 1.02][:, None]
    rot = turned(.34) @ turned(-.44, 0)
    d = xyz(np.cos(a)*np.cos(v), np.sin(a)*np.cos(v), np.sin(v)) @ rot.T
    x, y, z = np.moveaxis(d, -1, 0)
    g = grain(d)
    pits = np.zeros_like(x)
    for cx, cy, radius in [(-.48, .55, .207), (-.74, -.01, .115), (-.52, -.2, .194),
                           (-.23, -.48, .097), (.44, -.41, .084), (.16, -.55, .069),
                           (-.09, .9, .14), (.72, .44, .13), (-.8, -.33, .067)]:
        r = np.linalg.norm(d-[cx, cy, np.sqrt(1-cx*cx-cy*cy)], axis=-1)/radius
        pits += np.maximum(1-r**2, 0)-.245*np.exp(-((r-1)/.245)**2)
    irregular = np.clip((.98-v)*4, 0, 1)
    scale = 1+(.026*g-.139*pits)*irregular
    scale[-2:] *= A([[.97], [.87]])
    p = d*scale[..., None]*[1, .92, .87]
    p[..., 0] *= 1-.22*y*irregular
    p[..., 1] = p[..., 1].clip(-.74)
    c = ramp("#252238 #585265 #918D98 #CBC6CC #FFEEE5",
             .42+.12*g+.09*y-.47*pits+m.rng.normal(0, .05, x.shape)-.3*(v>.95))
    m.grid(p, c, A([0, 0, 0]), "cloth")
    # Use the very same ellipse for the crystal and the bottom of the rim.
    v_end = v[-1, 0]
    radius = cos(v_end)*.87

    def lens(u, v):
        depth = sin(v_end)*.87+.153*(1-u*u-v*v)
        return (xyz(radius*u, radius*v, depth) @ rot.T)*[1, .92, .87]

    center = lens(0, 0)

    r = np.linspace(1, 0, 11)[:, None]
    u, v = r*np.cos(a), r*np.sin(a)
    value = .42-.31*v-.22*r**7+.5*np.exp(-((u+.34)**2+(v-.47)**2)*19)
    m.grid(lens(u, v), ramp("#290E39 #50136D #A530B2 #F385FC #FFE6F8", value), center-Z)
    for i, orbit in enumerate([.16, .34, .54, .78]):
        b = angles(48)
        s = A([orbit-.016, orbit+.016])[:, None]
        u, v = s*np.cos(b), .37*s*np.sin(b)
        track = lens(u*.94-v*.38+.08, v*.94+u*.38-.24)
        color = rgb("#FFE0AB" if i%2 else "#FFAE51")
        m.grid(track+Z*.008, color, center-Z, "glow")


def fracture(m, outline, palette, depth, light, steps=8):
    """A conchoidal break. The curved ripples die away toward the impact point."""
    mid = outline.mean(0)
    edge = np.roll(outline, -1, 0)
    normal = unit(np.cross(outline-mid, edge-mid).sum(0))
    if normal @ mid < 0:
        normal = -normal
    line = np.concatenate([np.linspace(a, b, 4, endpoint=False) for a, b in zip(outline, edge)])
    t = np.linspace(0, 1, steps+1)[:, None]
    t[1] = .035
    arc = depth * (t*(2-t)+.061*np.sin(t*8*pi))
    p = line+(mid-line)*t[..., None]-arc[..., None]*normal
    v = light(p) + .21*(1-t)**24 + .035*np.sin(32*t)+.068*grain(p)
    m.grid(p, ramp(palette, v), mid-normal, "gloss")


def shard(m, outline, inside, faces, palette, light):
    # Cleavage on the show side, with a rough broken edge returning to the back.
    rim = A(outline)
    points = np.vstack((rim, inside))
    for face in faces:
        fracture(m, points[face], palette, m.rng.uniform(.081, .164), light)
    edge = np.roll(rim, -1, 0)
    line = np.concatenate([np.linspace(a, b, 4, endpoint=False) for a, b in zip(rim, edge)])
    t = A([0, .1, .32, .61, .82, .96, 1])[:, None]
    r = A([1, 1.07, 1.13, 1, .83, .61, 0])[:, None]
    p = r[..., None]*line
    p[..., 2] = (1-t)*line[:, 2]-t*.71
    p[1:-1] += m.rng.normal(0, .028, p[1:-1].shape)
    m.grid(p, ramp(palette, light(p)+.16*grain(p)), A([0, 0, 0]), "satin")


def duskglass(m):
    palette = "#160F2A #2D163B #5A255E #A6366A #F94C47 #FFA331 #FFF696"

    def sunset(p):
        x, y, z = np.moveaxis(p, -1, 0)
        return .19+.64*np.exp(-((y-.28*x+.58)/.32)**2)+.08*z

    shard(m, [(-.88, -.56, .16), (-.79, .13, .18), (-.34, .61, .22), (.16, .83, .1),
              (.4, .52, .42), (.8, .27, .23), (.86, -.14, .16), (.51, -.38, .29),
              (-.24, -.61, .23), (-.69, -.68, .24)],
          [(-.3, .39, .53), (-.21, -.1, .65), (.32, .03, .57), (-.61, .07, .42)],
          [[1, 2, 10, 13], [2, 3, 4, 10], [10, 4, 5, 12, 11], [13, 10, 11, 9, 0],
           [0, 1, 13], [11, 12, 8, 9], [12, 5, 6, 7, 8]], palette, sunset)


def emberheart(m):
    palette = "#0E0B1A #241621 #47212B #832928 #FC4213 #FFAC14 #FFF7A3"

    def coal(p):
        x, y, z = np.moveaxis(p, -1, 0)
        return .10+.13*(.5-x)+.3*np.exp(-((y-.64*x+.32)/.12)**2)

    rim = [(-.95, -.52, .21), (-.79, .04, .41), (-.54, .48, .29), (.06, .74, .16),
           (.47, .8, .1), (.66, .46, .38), (.93, .26, .25), (.97, -.29, .21),
           (.77, -.56, .25), (.32, -.65, .39), (-.12, -.58, .42), (-.49, -.68, .32)]
    inside = [(-.45, .12, .55), (.13, .39, .56), (-.04, -.28, .7), (.65, .19, .56),
              (.31, -.13, .67), (.33, -.33, .55), (-.69, -.3, .44)]
    shard(m, rim, inside, [[0, 1, 18], [1, 2, 13, 12], [2, 3, 4, 13], [4, 5, 15, 13],
                           [1, 12, 18], [12, 13, 15, 16, 14], [14, 11, 0, 18, 12],
                           [5, 6, 15], [15, 6, 7, 17, 16], [17, 7, 8, 9],
                           [14, 16, 17, 10], [10, 17, 9], [11, 14, 10]], palette, coal)
    # The bright core is nested in two ragged, cooling lips along the actual broken edges.
    pts = A(rim+inside)
    for path, width in [([11, 14, 16, 15, 5, 4], 1), ([16, 17, 10], .48), ([15, 6], .32)]:
        line = np.concatenate([np.linspace(pts[i], pts[j], 10, endpoint=False)
                               for i, j in zip(path, path[1:])] + [pts[path[-1:]]])
        line[:, 0:2] += m.rng.normal(0, .013, (len(line), 2))
        scale = np.maximum(.035, np.sin(np.linspace(0, pi, len(line)))**.55)
        scale *= width*m.rng.uniform(.52, 1.4, len(line))
        tangent = np.gradient(line, axis=0)
        tangent[1:-1] = tangent[1:-1]*.5 + .25*(tangent[2:]+tangent[:-2])
        offset = unit(np.cross(tangent, Z))
        r = A([-1, -.68, -.35, -.127, .127, .35, .68, 1])[:, None]
        p = line + Z*.028 + offset*(.092*r*scale)[..., None] - Z*(.064*r[..., None]**2)
        c = ramp(palette, .98-.73*abs(r)+m.rng.normal(0, .06, p.shape[:2]))
        m.grid(p, c, -Z, "satin", closed=False)
        m.grid(p[3:5]+Z*.003, c[3:5], -Z, "glow", closed=False)


def green(m):
    """What any unnamed green stone looks like: soft leaf-green facets in half a gray shell.
    It is a lump of its own, so it hints at no one gem."""
    axis = unit(A([.52, .80, .42]))
    side = unit(np.cross(axis, Z))
    front = np.cross(side, axis)
    b = angles(64)

    def way(polar):
        ring = side*np.cos(b)[:, None] + front*np.sin(b)[:, None]
        return axis*np.cos(polar)[..., None] + ring*np.sin(polar)[..., None]

    # Planes that share a high power meet in a rounded edge, as on a sucked sweet.
    cuts = [(.38, .55, .74, .80), (.93, .26, .26, .97), (-.28, .86, .42, .87), (.12, -.10, .99, .83),
            (.70, -.35, .62, .90), (.60, .78, -.17, .95), (-.72, .20, .66, .90), (-.35, -.62, .70, .86),
            (.02, .98, -.20, .92), (-.90, .43, -.05, .98), (.30, -.92, .25, .84), (.72, .05, -.69, .88),
            (-.2, .3, -.93, .84), (-.8, -.6, 0, .95)]
    normals = unit(A([c[:3] for c in cuts]))
    reach = A([c[3] for c in cuts])

    def lump(d, power):
        near = np.maximum(d @ normals.T, 0)/reach
        return (near**power).sum(-1)**(-1/power), np.sort(near, -1)

    t = np.linspace(0, 1, 33)[:, None]
    d = way(np.broadcast_to(t*1.95, (33, 64)))
    r, near = lump(d, 26)
    p = d*r[..., None]
    x, y, z = np.moveaxis(p, -1, 0)
    edge = np.exp(-(near[..., -1]-near[..., -2])/.05)
    # Each facet looks into a different depth of the stone.
    tone = A([.02, .13, -.03, .06, -.06, .10, .10, -.10, .16, .04, -.12, -.02, 0, 0])
    share = (np.maximum(d @ normals.T, 0)/reach)**40
    facet = (share*tone).sum(-1)/share.sum(-1)
    # Light pools low in the stone, opposite the lamp, as it does in clear crystal.
    pool = np.exp(-((x-.50)**2+(y+.10)**2)/.13)
    # Folded veils, like smoke caught in glass, with a few pale threads along them.
    fold = 6.5*x-8*y+3*z+1.7*np.sin(3.4*y+2.6*x)+.7*np.sin(9*x+4*z)
    veil = np.sin(fold)
    value = (.33+.14*y+1.15*facet+.31*pool+.25*edge+.10*veil+.13*np.maximum(veil, 0)**9
             +.05*grain(p)+m.rng.normal(0, .014, x.shape))
    c = ramp("#123F1E #2A7526 #4FAE35 #98DF5C #F4FFC2", value)
    m.grid(p, c, A([0, 0, 0]))

    # The shell is thick at its broken lip and turns in to meet the crystal.
    lip = 1.40+.13*np.sin(3*b+.6)+.07*np.sin(7*b+2)+.035*np.sin(13*b)
    s = A([0, .05, .13, .23, .34, .46, .58, .70, .81, .90, .96, 1, 1, 1])[:, None]
    d = way(pi-(pi-lip)*s)
    r, near = lump(d, 9)
    g = grain(d*1.3)
    thick = np.r_[np.full(10, .15), .14, .105, .05, -.03][:, None]
    p = d*(r+thick+.055*g*(s < 1))[..., None]
    p[..., 1] = np.maximum(p[..., 1], -.84)
    value = .43+.22*g+.16*d[..., 1]+m.rng.normal(0, .06, g.shape)
    value[10:12] += .24
    value[12:] -= .10
    m.grid(p, ramp("#3B3947 #6A6878 #9D9AA8 #CBC8D0 #F6F1F2", value), A([0, 0, 0]), "cloth")


# Pictures for a rough name that several gems share. Only tools/gem_cards.gd reads these models,
# so they stay out of the game's own art.
SHARED = OUT.parents[1] / ".godot" / "shared_gems"

if __name__ == "__main__":
    # Give names to build only those, such as: python cute970_gems.py green
    for build in (ruby, star_sapphire, emerald, opal, alexandrite, watermelon_tourmaline, cats_eye,
                  peridot, dustrose, frostlight, duskglass, tidestone, emberheart, ringlight, green):
        if sys.argv[1:] and build.__name__ not in sys.argv[1:]:
            continue
        stone = Stone("gem_rough_" + build.__name__)
        build(stone)
        stone.save()
        if build is green:
            SHARED.mkdir(parents=True, exist_ok=True)
            (OUT / (stone.name + ".glb")).replace(SHARED / "rough_green.glb")
