class_name Meetings
extends RefCounted

const CLEAR: float = 4.0
const KINDS: Dictionary[String, Dictionary] = {
	"chicks": {"animal": "hen", "count": 4, "spots": 1, "ring": false, "night": false, "radius": 1.6},
	"lookout": {"animal": "goat", "count": 1, "spots": 1, "ring": false, "night": false, "radius": 0.0},
	"pair": {"animal": "rabbit", "count": 2, "spots": 2, "ring": true, "night": false, "radius": 0.0},
	"file": {"animal": "goat", "count": 4, "spots": 1, "ring": true, "night": false, "radius": 2.4},
	"far_hen": {"animal": "hen", "count": 1, "spots": 1, "ring": true, "night": false, "radius": 0.0},
	"night_rabbits": {"animal": "rabbit", "count": 3, "spots": 2, "ring": false, "night": true, "radius": 1.3},
	"sleepers": {"animal": "goat", "count": 2, "spots": 1, "ring": true, "night": true, "radius": 0.0},
}


static func for_day(world_seed: int, day: int) -> Array[Dictionary]:
	var ground := FarmBorders.open_ground(world_seed)
	var finds := Forage.for_day(world_seed, day)
	var today: Array[Dictionary] = []
	var roll := ZoneDepth.stream(world_seed, "meetings", 0, day)
	var side := ZoneDepth.draw(roll, 0, 4)
	for kind: String in KINDS:
		var spec: Dictionary = KINDS[kind]
		for i: int in spec.spots:
			var id := "%s_%d" % [kind, i]
			# One rabbit family close to home and one in the ring.
			var ring: bool = spec.ring or (spec.night and i == 1)
			var cells: int = Forage.WIDTH * (Forage.BAND if ring else Forage.WIDTH)
			var start := ZoneDepth.draw(ZoneDepth.stream(world_seed, id, 0, day), 0, cells)
			for attempt: int in cells:
				var at := Forage._candidate((start + attempt * 1931) % cells, side, ring)
				if not ground.cell_open(Terrain.cell_at(at)) or not ground.is_free(at, CLEAR, FarmBorders._cells(at, CLEAR, 0)):
					continue
				if OuterFill.on_drawn_path(at, CLEAR) or SurfaceScatter._rough_ground(Terrain.cell_at(at)):
					continue
				if WildAnimals.HOME_SPOTS.values().any(func(p: Vector3) -> bool: return at.distance_to(Vector2(p.x, p.z)) < 15):
					continue
				if finds.any(func(f: Dictionary) -> bool: return at.distance_to(f.at) < 8):
					continue
				if today.any(func(m: Dictionary) -> bool: return at.distance_to(m.at) < 20):
					continue
				today.append({"id": id, "kind": kind, "at": at, "gift": ""})
				break
			side = (side + 1) % 4
	if not today.is_empty():
		today[ZoneDepth.draw(roll, 1, today.size())].gift = ["stone", "seed_stock"][ZoneDepth.draw(roll, 2, 2)]
	return today


static func at_time(meeting: Dictionary, minutes: float) -> Vector2:
	return meeting.at + Vector2.from_angle(TAU * fposmod(minutes, 24.0) / 24.0) * float(KINDS[meeting.kind].radius)
