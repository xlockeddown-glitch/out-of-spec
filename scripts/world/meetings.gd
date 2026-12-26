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
			var cells: int = 80 * (Forage.BAND if ring else 80)
			var start := ZoneDepth.draw(ZoneDepth.stream(world_seed, id, 0, day), 0, cells)
			for attempt: int in cells:
				var index := (start + attempt * 1931) % cells
				var at := Vector2(index % 80 * 2 - 79, index / 80 * 2 + (81 if ring else -79))
				if side >= 2:
					at.y = -at.y
				if side % 2 == 1:
					at = Vector2(at.y, at.x)
				# Scatter margins apply to the home. Check actual footprints across the whole circle.
				if not ground.is_free(at, CLEAR, {Terrain.cell_at(at): true}):
					continue
				if OuterFill.on_drawn_path(at, CLEAR) or BiomeData.road_gap(at) <= BiomeData.ROAD_HALF_M + CLEAR:
					continue
				if FarmBorders._cells(at, CLEAR, 0).keys().any(func(c: Vector2i) -> bool: return ground.dressing.has(c)):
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


static func record_problem(record: Variant) -> String:
	if not record is Dictionary:
		return "'animals_met' must be a dictionary."
	if record.is_empty():
		return ""
	if record.size() != 2 or not record.get("day") is int or record.day < 0 or not record.get("players") is Dictionary:
		return "'animals_met' needs a day and its players."
	for who: Variant in record.players:
		if not who is String or who.strip_edges() == "" or not record.players[who] is Array:
			return "'animals_met' needs a player and a list."
		var valid: Array[String] = []
		for kind: String in KINDS:
			for i: int in KINDS[kind].spots:
				valid.append("%s_%d" % [kind, i])
		for id: Variant in record.players[who]:
			if not id is String or not valid.has(id):
				return "'animals_met' holds an unknown or repeated meeting."
			valid.erase(id)
	return ""
