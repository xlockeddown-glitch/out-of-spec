class_name MoonPlans
extends RefCounted
## Slice 306: the open decks of Phobos, Deimos and the Belt each have three outlines, picked by the
## world seed alone (ZoneDepth.hub_variant's draw on the zone's stream, the same for host and guest),
## as slice 301 did for the far tunnel hubs. A deck's outline is its crater pits (and, on Deimos, its
## dust drifts), all out on the rim of the deck. The pad, the shuttle, the console, the board, the
## hatch, the lift's way down, the camp and the way in never move, so the trail and the way down
## are reachable on every outline. Plan 0 is the original deck. Display only; nothing is saved or
## synced. Every number is a [PLACEHOLDER].
##  Phobos: 0 the original four pits, 1 the pits turned out to the corners, 2 three pits and a wide one.
##  Deimos: 0 the original two pits, 1 and 2 two pits in other corners, with the dust round them.
##  Belt:   0 the original five small pits, 1 and 2 the same five moved round the deck.

const PLANS: int = 3
## How far past its radius a pit's rim spokes stand (MoonLook.add_crater), for the overlap checks (slice 309).
const RIM_REACH_M: float = 1.2 # [PLACEHOLDER]
## The hash tag of the question (700 is the far hubs'; the zone's own stream keeps them apart).
const TAG_MOON_PLAN: int = 710

const PHOBOS_CRATERS: Array = [
	[Vector3(-14.0, -16.0, 4.0), Vector3(18.0, 12.0, 4.0), Vector3(-22.0, 14.0, 4.0), Vector3(6.0, -24.0, 4.0)],
	[Vector3(-26.0, -14.0, 4.0), Vector3(22.0, 16.0, 4.0), Vector3(-12.0, 22.0, 4.0), Vector3(20.0, -20.0, 4.0)],
	[Vector3(-20.0, -20.0, 4.0), Vector3(26.0, 8.0, 4.0), Vector3(-4.0, 26.0, 4.0), Vector3(14.0, 25.0, 3.0)],
]
const DEIMOS_CRATERS: Array = [
	[Vector3(18.0, 14.0, 3.4), Vector3(-24.0, -18.0, 3.8)],
	[Vector3(-22.0, 16.0, 3.6), Vector3(22.0, -18.0, 3.4)],
	[Vector3(8.0, 24.0, 3.8), Vector3(-26.0, -14.0, 3.4)],
]
const DEIMOS_DUST: Array = [
	[Vector3(-14.0, -24.0, 5.0), Vector3(27.0, 2.0, 5.0), Vector3(-27.0, 18.0, 5.0), Vector3(2.0, -28.0, 5.0), Vector3(25.0, -20.0, 5.0)],
	[Vector3(-8.0, -28.0, 5.0), Vector3(28.0, 6.0, 5.0), Vector3(-28.0, -13.0, 5.0), Vector3(-6.0, 28.0, 5.0), Vector3(26.0, 20.0, 5.0)],
	[Vector3(-16.0, -28.0, 5.0), Vector3(27.0, -6.0, 5.0), Vector3(-28.0, 14.0, 5.0), Vector3(26.0, 20.0, 5.0), Vector3(-8.0, 28.0, 5.0)],
]
const BELT_CRATERS: Array = [
	[Vector3(-18.0, -17.0, 2.6), Vector3(19.0, 18.0, 3.2), Vector3(20.0, -5.0, 2.0), Vector3(-5.0, 20.5, 2.4), Vector3(-21.0, 14.0, 1.8)],
	[Vector3(-20.0, -14.0, 2.6), Vector3(-19.0, 18.0, 3.2), Vector3(19.0, -11.0, 2.0), Vector3(8.0, 19.5, 2.4), Vector3(20.0, 11.0, 1.8)],
	[Vector3(0.0, -18.6, 2.6), Vector3(-18.0, 17.0, 2.4), Vector3(19.0, 16.0, 2.0), Vector3(-5.0, 19.0, 2.4), Vector3(20.0, -8.0, 1.8)],
]


## True for the decks that have outlines.
static func has_plans(zone: String) -> bool:
	return zone == Shuttle.PHOBOS or zone == Shuttle.DEIMOS or zone == BeltHub.BELT


## Which outline (0 to PLANS - 1) the world `world_seed` gets on `zone`; 0 for any other zone.
static func variant(zone: String, world_seed: int) -> int:
	if not has_plans(zone):
		return 0
	return ZoneDepth.draw(ZoneDepth.stream(world_seed, zone, 0, 0), TAG_MOON_PLAN, PLANS)


static func _pick(table: Array, zone: String, world_seed: int) -> Array[Vector3]:
	var out: Array[Vector3] = []
	out.assign(table[variant(zone, world_seed)])
	return out


## The crater pits of `zone`'s deck for `world_seed`: (x, z, radius); empty for other zones.
static func craters(zone: String, world_seed: int) -> Array[Vector3]:
	match zone:
		Shuttle.PHOBOS:
			return _pick(PHOBOS_CRATERS, zone, world_seed)
		Shuttle.DEIMOS:
			return _pick(DEIMOS_CRATERS, zone, world_seed)
		BeltHub.BELT:
			return _pick(BELT_CRATERS, zone, world_seed)
	return []


## The Deimos dust drifts for `world_seed`: (x, z, radius).
static func dust(world_seed: int) -> Array[Vector3]:
	return _pick(DEIMOS_DUST, Shuttle.DEIMOS, world_seed)
