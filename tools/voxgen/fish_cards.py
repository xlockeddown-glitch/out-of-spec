"""Catch portraits. From the project root, with NumPy and Godot 4.7 (real window):
python tools/voxgen/fish_cards.py
godot --path . --resolution 800x600 --script tools/pucker_fish_cards.gd -- portraits

The little sculptures are temporary. Only the pictures go into assets.
"""
from concurrent.futures import ProcessPoolExecutor
import cast_sculpt
from fish490_kit import *

CACHE = OUT.parents[1] / ".godot/fish-cards"

# Body, half length, height radius, crest and tail reach in mm, coat, skin, fins, marks, pose.
SPECIES = """
tilapia disk 99 76 47 76 bars 449995 eb7757 196082 -4
channel_catfish cat 123 62 57 96 dots 546e93 fbb54c 24344a 5
whiteleg_shrimp shrimp 94 49 68 63 rings f5a6a0 fff5db dd666f -5
red_claw_crayfish claw 98 53 65 56 rings 357e82 ef4436 fbbb46 4
koi_carp round 110 72 52 92 koi fff8dd ff7242 e93f25 8
sunrise_guppy tiny 69 48 42 113 flare fbb147 ff524a ffeb82 -6
spotted_pleco flat 100 46 85 68 dots 624452 ab6c50 f5d674 0
lantern_koi round 98 78 88 107 koi 333369 f58427 ffd447 -15
gilded_koi round 119 82 60 114 koi f9ba27 c58022 fff3a8 0
blind_cave_loach loach 120 49 37 65 bands f8c7a9 eb8683 b77774 -9
brine_shrimp shrimp 84 41 86 47 rings f68839 ffb835 fff596 10
aquifer_crab crab 72 64 65 0 dots 319eb9 3666bb 8bf0df -6
pale_cave_eel eel 105 55 52 158 stripe f2dcc4 f5a8b9 d187aa 5
ghost_tetra tiny 70 60 70 60 stripe b2e9ea 938fda ffffff 8
pump_house_barbel cat 110 56 38 75 bands a97740 e75a37 ffdc8a -10
mars_axolotl axolotl 90 61 69 106 dots ffbace f44c79 ff718a 3
glass_catfish cat 134 53 31 84 stripe a7dce5 63a5cb ffffff -2
old_mother_eel eel 127 66 89 175 moons 534375 cf698e f8c67a -6
dripstone_loach loach 105 51 58 81 bars b9634b ecb44c 793d47 6
sump_crayfish claw 120 45 89 82 rings 67499a c56b39 f8b33f -6
amber_cave_shrimp shrimp 107 57 49 72 rings f5ae23 ef5728 fff179 0
lamp_eye_cavefish tiny 86 67 29 73 moons 224661 27b8bd ffee55 4
mine_water_gar hunter 154 43 50 71 dots 657967 c77e53 f2d88b 3
quartz_trout river 120 65 59 94 dots d991bf 9266c0 fff6ff -8
ice_pool_copepod_swarm swarm 71 49 78 58 rings 69d6ee 4264c9 fffbef 0
glacier_char river 112 57 40 88 dots 2e7996 f68266 9af5ea 2
frost_blenny flat 81 55 63 58 bands 789ad8 324f8f f7f2dd -7
clear_icefish river 127 48 28 83 stripe c1ebff 689bd5 fdffff -4
rime_grayling river 130 63 96 88 bars 7399bd 5262a9 ff9385 7
ice_ghost_pike hunter 141 55 48 97 moons c7effa 88bbd7 ffffff -10
frost_flat_smelt river 109 40 32 67 stripe 8eb4cf f1b374 ffffda 7
salt_ice_amphipod shrimp 75 58 43 47 rings a4b7fc e6edff 636fbd -13
rime_pike hunter 137 49 73 84 bands 418496 60cdaa a6ffea 5
aurora_whitefish river 116 67 64 79 flare e5f3f7 3dcab1 b77be3 -3
thermal_vent_shrimp shrimp 111 43 94 61 rings d84936 632a54 ffd689 -3
basalt_blindfish disk 86 67 35 66 dots 423f57 b05d69 ff966b 8
ember_carp round 103 75 85 77 flare b32c35 fe6822 ffe358 -8
glow_worm_eel eel 98 48 71 181 dots 217270 72dba6 edff76 11
obsidian_lamprey eel 123 57 42 168 rings 352e49 8f4669 f98e68 -12
lava_lamp_leviathan hunter 136 74 87 112 koi 441e4f ed4240 ff9423 -1
red_mud_minnow tiny 85 48 31 63 dots b7483e f28e49 f6c782 0
canal_chub round 106 70 41 73 stripe 659276 f0b855 32584e 9
ford_dace river 111 50 51 81 stripe 65c3c2 ec5962 244672 -10
reed_darter flat 113 49 46 73 bars 89ab46 eaae48 346055 5
two_moon_loach loach 112 55 53 92 moons 34477d 7770bf fff2ad 12
lantern_perch disk 91 78 80 68 bands fb9f30 eb612d 983a3d 3
silt_sturgeon hunter 145 58 60 112 studs 6b6763 a59372 ecdea5 -5
canal_king disk 110 84 87 116 bands 12577b eda932 53cfc6 -8
meltwater_bleak river 99 43 30 81 stripe b1dee6 37a0b1 fffff2 0
sunbank_gudgeon cat 84 53 61 78 dots f3b742 d56a37 975145 10
copper_rudd disk 97 68 52 95 flare d77940 b34032 ffc968 -11
cold_bed_bream disk 85 81 41 80 bars 6388b7 36477a a8daeb 0
long_night_burbot cat 143 58 42 73 moons 383c68 ac7292 e6b472 9
dust_wake_skimmer flat 114 41 63 95 flare e9aa6c 99485e fff2bb -6
stormglass_eel eel 104 48 104 169 bands 444888 748edb 5df6ff 1
seep_minnow tiny 75 49 51 71 dots 81cd8d 1c937d fffca2 -11
ledge_loach loach 99 47 26 64 bands 7a8880 a54938 ffe1ab 1
echo_perch disk 96 68 71 89 moons 7c5197 f5898d f7cb6c 10
core_shrimp shrimp 81 39 59 83 rings 45b9bc 256384 c1fffa 15
slow_char river 119 62 39 79 bands 626bb4 e486a4 a6ddec 10
long_sleep_eel eel 112 60 62 140 stripe 798abf 545793 fff5c7 -4
vent_guppy tiny 70 51 56 89 flare e85e49 862956 fdc94b 7
kettle_carp round 96 81 36 94 dots e96853 695073 ffe2af 4
soot_catfish cat 106 63 59 83 dots 3a3c4b ec7240 f8a65a -5
hush_minnow tiny 79 47 26 87 stripe 8c79c4 5db4dc f4e2fd 3
lamp_darter flat 94 49 59 91 moons 2a766b f5ae30 fffe86 -1
humming_loach loach 126 50 52 72 stripe 2599aa 40478b e8f792 -3
dome_button disk 74 75 28 48 moons 23a593 ffc443 fff5cb 14
pea_puffer round 73 78 32 57 dots 96be43 57ac8b 385842 -17
dust_bunny cat 79 56 88 67 bars c76845 fcb393 8b373b -12
moon_bean tiny 92 43 53 82 moons 635798 58b5c6 ffe690 16
suit_zipper loach 132 37 23 61 studs 228ba5 f1a242 fff1af -14
float_crumb tiny 63 59 30 86 bands ff8758 f14b49 fff3d9 3
drip_skipper flat 83 47 89 112 stripe 439de3 523884 b7ffff 18
snow_pea tiny 64 55 67 46 dots c8f1c8 68bba2 427eb4 -20
"""


def build(row: str) -> None:
    ident, family, length, height, crest, reach, coat, skin_color, fin, mark, pose = row.split()
    l, h, top, tail = (int(v) / 1000 for v in (length, height, crest, reach))
    base, fin, mark = ("#" + v for v in (skin_color, fin, mark))
    fish = Fish(ident, {"body": (0, 0, 0)})
    crab = family == "crab"
    shell = family in ("shrimp", "claw", "swarm")
    hunter = family == "hunter"
    ribbon = family == "eel"
    w = .097 if crab else min(.069, h * (1.18 if family in ("cat", "flat", "axolotl") else .91))
    if family == "disk":
        w = h * .65
    nose = -.74 * l
    shape = egg((0, 0, 0), (w, h, l))
    if not crab:
        head = egg((0, 0, nose), (w * .86, h * .81, h * .89))
        end = egg((0, 0, l * .8), (w * .47, h * .53, l * .49))
        shape = blend(.035, shape, head, end)
    if hunter:
        shape = blend(.021, shape, egg((0, -.012, -l * 1.23), (.043, .023, .080)))

    def paint(p: np.ndarray, n: np.ndarray) -> np.ndarray:
        x, y, z = p.T
        u, v = z / l, y / h
        if coat == "koi":
            amount = np.sin(u * 7 + v * 1.9) + .6 * np.cos(v * 6 + u * 2) + .35 * np.sin(x * 100)
            color = mix(base, mark, amount * 3)
            if ident == "koi_carp":
                color = mix(color, "#332743", (-amount - 1.05) * 5)
        elif coat in ("bands", "bars", "rings"):
            band = np.cos(u * (14 if coat == "rings" else 10) + v * .88)
            color = mix(base, mark, (band - .26 - (.5 - v if coat == "bars" else 0)) * 2.2 * (u > -.66))
        elif coat in ("stripe", "flare"):
            line = abs(v - .12 - .14 * np.sin(u * 3))
            color = mix(base, mark, (1.3 - line * 5) * np.clip(2 * u + 1, 0, 1))
            if coat == "flare":
                color = mix(color, fin, np.clip(.5 + v, 0, 1))
        else:
            color = mix(base, mark, .12 * np.maximum(n[:, 1], 0))
        return mix("#fff0d7", color, .5 + .5 * np.tanh((n[:, 1] + .42) * 4))

    fish.clay("body", base, shape, 3000, .0045, "satin", paint, (-.15, -.13, -.34), (.15, .13, .27))

    def bead(at: np.ndarray, radii: tuple, color: str) -> None:
        angle = np.linspace(-pi / 2, pi / 2, 11)
        pos, nor, idx = turn(list(zip(np.cos(angle), np.sin(angle))), 16)
        fish.add("body", color, (pos * radii + at, unit(nor / radii), idx), "satin")

    def curl(points: list, size: float, color: str) -> None:
        fish.add("body", color, lock(A(points), size, .85, normal=Z, tip=.22), "satin")

    for s in (-1, 1):
        way = unit(A([s * .67, .34, -.69]))
        at = sit(shape, A([s * w * .85, h * .34, nose - h * .52])) if not crab else A([s * .055, .054, -.032])
        radius = min(.029, h * (.47 if family == "tiny" else .406))
        if ident in ("lamp_eye_cavefish", "lamp_darter"):
            bead(at - .013 * way, (radius * 1.24, radius * 1.33, radius * 1.24), mark)
            at = at + way * .008
        if ident in ("blind_cave_loach", "basalt_blindfish", "long_sleep_eel"):
            face = Face.on(shape, at, turned(way), .08)
            t = np.linspace(-1, 1, 9)
            fish.add("body", INK, face.line(np.c_[radius * t, .008 * (1 - t*t)], .004, .002))
        else:
            eye(fish, "body", at - way * radius * .16, way, radius)
        if coat in ("dots", "studs", "moons"):
            count = 2 if coat == "moons" else 7
            for i, z in enumerate(np.linspace(-.32 * l, .84 * l, count)):
                y = h * (.28 + .22 * (-1)**i)
                spot = sit(shape, [s * w, y, z])
                r = h * (.28 if count == 2 else (.11 + .04 * (i % 3)))
                bead(spot, (r * .78, r, r), mark)
        if family in ("cat", "loach", "flat"):
            span = (1.85 if family == "cat" else 1.27) * w
            for j in range(2 if family == "cat" else 1):
                start = sit(shape, [s * .025, -.016, nose - h])
                arc = np.linspace(0, pi * .92, 9)
                path = np.c_[start[0] + s * span * .69 * np.sin(arc), start[1] - (.056 + .024 * j) * (1 - np.cos(arc)) / 2,
                             start[2] + .032 * (1 - np.cos(arc))]
                curl(list(path), .006, mark if j else fin)
        if family == "axolotl":
            for j in range(3):
                curl([[s * .036, 0, -.039], [s * .081, .01 + j * .024, -.021],
                      [s * (.144 - j * .026), .028 + .042 * j, .009]], .018, fin)
            for z in [-.035, .076]:
                curl([[s * .028, 0, z], [s * .059, -.042, z], [s * .071, -.075, z - .028]], .016, base)
        elif shell or crab:
            for i in range(4):
                z = (.23 * i - .34) * l
                curl([[0, -.014, z], [s * w * 1.18, -h * .63, z], [s * w * 1.35, -h * 1.25, z + .023]], .012 if crab else .007, fin)
            if not crab:
                curl([[s * .012, h * .5, nose], [s * .035, h + top * .58, nose - .044],
                      [s * .068, h + top, nose - .098], [s * .073, h + top * .8, nose - .13]], .005, fin)
            if crab or family == "claw":
                tip = A([s * (w + .047), .023, nose - .032])
                curl([[s * w * .45, -.02, nose * .55], [tip[0], -.041, nose], tip], .023, base)
                bead(tip, (.041, .037, .04), fin)
                for j in [-1, 1]:
                    curl([tip, tip + [j * .023, .031, -.021], tip + [j * .016, .061, -.038]], .016, fin)
        else:
            fan(fish, "body", (s * w * .83, -h * .24, -.23 * l), (s * .7, -.5, .56),
                (0, 1, .2), h * (.99 if family == "disk" else .86), .85, 4, fin, thick=.007, curl=.18 * s)
    smile(fish, "body", shape, (0, -.015, -l * 1.42 if hunter else nose), np.eye(3),
          w * .36, h * .17, lift=.004, lift_by=.0016)
    if ribbon or shell:
        path = A([[0, 0, l * .70], [0, -.025, l * 1.18], [.025, -top, l * 1.33 + tail * .37],
                  [.03, -.022, l + tail * .88], [0, top * .82, l + tail]])
        if shell:
            path[1:, 1] *= -1
        else:
            t = np.linspace(0, 1, 10)
            path = np.c_[.032 * np.sin(t * pi), -top * .8 * np.sin(t * pi * 1.55), l * .73 + (l * .27 + tail) * t]
        p = smooth_path(path, 6)
        width = np.linspace(h * .72, .012, len(p))
        fish.add("body", base, sweep(p, width, width * .75, 16, X), "satin", paint)
        fan(fish, "body", p[-1], (0, -1 if shell else 1, .4), Z, .051, .94, 5, fin)
    elif not crab:
        if family != "axolotl":
            root = sit(shape, [0, h, l * (.68 if hunter else .04)])
            fan(fish, "body", root - .009 * Y, (0, .76, .64), (0, .64, -.76), top, .94, 5, fin,
                tall=lambda q: 1 - .3 * q*q)
        if family == "tiny" or family == "axolotl":
            fan(fish, "body", (0, 0, l * 1.09), Z, Y, tail, 1.07, 8, [fin, mark], curl=.15)
        else:
            for s in [-1, 1]:
                fan(fish, "body", (0, 0, l * 1.1), (0, s * .51, .88), Y, tail, .62, 4, fin,
                    tall=lambda q: 1 + .17 * q * s)
    fish.bake(.034, .95, .0045)
    if family == "swarm":
        pieces = fish.bits
        fish.bits = []
        for i, (x, y, z) in enumerate([(0, 0, 0), (0, .13, .25), (.06, -.12, .26), (0, .16, -.22), (0, -.12, -.25)]):
            for part, finish, pos, nor, idx, col in pieces:
                fish.bits.append([part, finish, pos * (.55 if i else .87) + [x, y, z], nor, idx, col])
    for bit in fish.bits:
        for i in (2, 3):
            bit[i] = bit[i] @ pitch(int(pose) * pi / 180).T
            if crab:
                bit[i] = bit[i] @ yaw(.68).T
            elif family == "claw":
                bit[i] = bit[i] @ yaw(.45).T
    cast_sculpt.OUT = CACHE
    fish.write(bake=False, standing=False)


if __name__ == "__main__":
    CACHE.mkdir(parents=True, exist_ok=True)
    with ProcessPoolExecutor(6) as pool:
        list(pool.map(build, [r for r in SPECIES.splitlines() if r and (not sys.argv[1:] or r.split()[0] in sys.argv[1:])]))
