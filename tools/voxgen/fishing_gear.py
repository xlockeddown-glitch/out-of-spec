"""Spare bamboo poles and a little fish cutout on a river rack, in meters."""
from prop491_kit import Prop, CORAL, TEAL, SUN, WHITE, WOOD, WOOD_LIT, WOOD_DARK, ROPE, FWD, slab, pole, hoop, wrap


def rod(p, x, y, z, paint):
    def at(h):
        return x, y + h, z

    p.put(WOOD_LIT, pole(at(.25), at(2.1), .045, .021))
    p.put(WOOD_DARK, pole(at(0), at(.42), .062))
    p.put(paint, pole(at(.04), at(.34), .067))
    for h, r in ((.43, .048), (1.24, .036), (2.06, .025)):
        p.put(paint, wrap(at(h), r, .012, 3, sides=10))
        p.put(ROPE, hoop((x, y+h, z-r-.025), .027, .010, n=10))
    # Reel cheeks and the little winding peg.
    p.put(WHITE, pole((x-.07, y+.5, z-.12), (x+.07, y+.5, z-.12), .09))
    for s in (-1, 1):
        p.put(paint, pole((x+s*.05, y+.5, z-.12), (x+s*.08, y+.5, z-.12), .105))
    p.put(WOOD_DARK, pole((x+.07, y+.55, z-.12), (x+.13, y+.55, z-.12), .026))


def build():
    p = Prop("spare")
    p.name = "fishing_pole"
    rod(p, 0, 0, 0, TEAL)
    p.done()

    p = Prop("rack")
    p.name = "fishing_rack"
    for s in (-1, 1):
        x = s*.55
        p.put(WOOD, slab((x, .65, .16), (.13, 1.3, .13), .035))
        p.put(TEAL, slab((x, .1, 0), (.21, .2, .6), .045))
        p.put(SUN, slab((x, 1.29, .16), (.16, .12, .16), .04))
    for h in (.2, 1.03):
        p.put(WOOD_LIT, slab((0, h, .08), (1.3, .2, .12), .035))
    for i, paint in enumerate((CORAL, SUN, TEAL)):
        rod(p, (i-1)*.38, .14, -.025, paint)
    p.put(TEAL, slab((0, .38, -.205), (1.3, .32, .1), .04))
    p.put(WHITE, slab((0, .38, -.265), (.35, .18, .06), .045))
    p.put(WHITE, slab((.21, .38, -.265), (.10, .22, .055), .03))
    p.put(WOOD_DARK, pole((-.1, .4, -.29), (-.1, .4, -.31), .026))
    p.done()


if __name__ == "__main__":
    build()
