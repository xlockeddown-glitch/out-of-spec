extends RefCounted
## A swing takes a number. Only its matching release may land a shoe.
## Keep just the last number after leaving, until the day changes.

const SITES := [Vector2(13, 45.5), Vector2(-17, 55), Vector2(-25, 69)]
const LINE := Vector2(0, 4.8)
const TWISTS := [3, 6, 10]
const NEWS := ["Watch the ribbon. Aim into the breeze.", "Step back one meter for the far line.", "Call it! Pick a ringer or a leaner."]
const RESULTS := ["Sandy", "Close", "Leaner!", "Ringer!", "Double ringer!"]
const FLIGHT := 0.84
const DAILY := 3
const LIMIT := 1000000000
static var _seed: int
static var _sites: Array[Vector2] = []


static func lane(at: Vector2) -> Rect2:
	return Rect2(at - Vector2(1.2, 1.3), Vector2(2.4, 7.1))


static func cells(at: Vector2, extra: float = 0.1) -> Dictionary[Vector2i, bool]:
	var out: Dictionary[Vector2i, bool] = {}
	if at.is_finite():
		var box := lane(at).grow(extra)
		SurfaceScatter._mark_box(out, box.get_center(), box.size * 0.5)
	return out


# Five seeds, sampled every 0.1 m through the far line. At the square the
# sand rises 0.053 m, with 1.53 m to the drawn road and 4.94 m to a lamp.
# Keep the rack on its own feet. The whole slope rises 0.64 m.
static func site(farm: Node) -> Vector2:
	if _seed != farm.world_seed or _sites.is_empty():
		_seed = farm.world_seed
		_sites.clear()
		var poles := EnvScatter.reserved_cells(_seed)
		var anchors := FarmEdges.anchors(_seed, [])
		for at: Vector2 in SITES:
			var box := lane(at).grow(0.5)
			if anchors.any(func(p: Dictionary) -> bool: return box.intersects(Rect2(p.at - p.half * 1.2, p.half * 2.4))):
				continue
			if not cells(at, 0.5).keys().any(func(c: Vector2i) -> bool: return poles.has(c)):
				_sites.append(at)
	for at: Vector2 in _sites:
		if _clear(farm, at):
			return at
	return Vector2.INF


static func _clear(farm: Node, at: Vector2) -> bool:
	var margin := cells(at, 1.0)
	for c: Vector2i in margin:
		var plot := Vector3i(c.x, 0, c.y)
		if farm.dug.has(c) or farm.stone_pieces.has(c) or farm.plantings.has(plot) or farm.tilled_cells.has(plot):
			return false
	if not farm.structures.is_empty():
		for origin: Vector2i in cells(at, 6):
			if farm.structures.has(origin):
				var row: Dictionary = farm.structures[origin]
				for c: Vector2i in Structures.footprint(origin, row.kind, row.get("rot", 0)):
					if margin.has(c):
						return false
	return true


static func clearing() -> Dictionary[Vector2i, bool]:
	return cells(site(GameState), 1.0)


static func nearby(p: Vector2, reach: float = Forage.RADIUS_M) -> bool:
	for at: Vector2 in SITES:
		if lane(at).grow(1 + reach).has_point(p):
			return true
	return false


static func valid(book: Variant, runs: Variant, guests: Array, day: int) -> bool:
	for table: Variant in [book, runs]:
		if not table is Dictionary or table.is_typed() or table.size() > GameState.MAX_KNOWN_GUESTS + 1:
			return false
		for who: Variant in table:
			if not who is String or not GameState.Skipping._player(who) or (who != GameState.HOST_PLAYER_ID and who not in guests):
				return false
	for tally: Variant in book.values():
		if not tally is PackedInt32Array or tally.size() != 3 or tally[0] < 0 or tally[0] > day or tally[1] < 0 or tally[1] > DAILY or tally[2] < 0 or tally[2] > 31:
			return false
	var active := 0
	for who: String in runs:
		var r: Variant = runs[who]
		if not r is Dictionary or r.is_typed() or not r.get("number") is int or r.number < 1 or r.number > LIMIT:
			return false
		if r.size() == 1:
			continue
		active += 1
		if not book.has(who) or r.size() != 10 or not r.get("day") is int or r.day != day or r.get("at") not in SITES:
			return false
		if not r.get("age") is float or not is_finite(r.age) or r.age < 0 or r.age > 4 or not r.get("held") is bool or not r.get("first") is bool:
			return false
		if not r.get("mode") is int or r.mode not in MinigameSettings.Mode.values() or not r.get("line") is int or r.line not in [0, 1]:
			return false
		if not r.get("news") is int or r.news < -1 or r.news > 2 or not r.get("shots") is PackedVector3Array or r.shots.size() + int(r.held) not in range(1, 5):
			return false
		for shot: Vector3 in r.shots:
			if not shot.is_finite() or absf(shot.x) > 0.8 or absf(shot.y) > 0.8 or shot.z < 0 or shot.z > 4 or shot.z != floorf(shot.z):
				return false
	return active <= CoopSession.MAX_PLAYERS


static func wind(world: int, day: int, level: int, mode: int) -> float:
	if level < TWISTS[0] or mode in [MinigameSettings.Mode.RELAXED, MinigameSettings.Mode.OFF]:
		return 0
	return 0.21 if (world ^ day) & 1 else -0.21


static func band(mode: int) -> float:
	return 0.105 * MinigameSettings.sweet_factor(mode)


# The third coordinate names the result. Only the host rolls for a leaner.
static func land(world: int, day: int, who: String, n: int, aim: float, power: float, mode: int, previous: int) -> Vector3:
	var miss := Vector2(aim * 0.65, (0.6 - power) * 1.5)
	if mode == MinigameSettings.Mode.OFF or miss.length() <= band(mode) * 1.5:
		return Vector3(0, 0, 4 if previous >= 3 else 3)
	if miss.length() < 0.45 and ZoneDepth.draw(ZoneDepth.stream(world, "pitch_" + who, n, day), 0, 8) == 0:
		return Vector3(0.14 if aim >= 0 else -0.14, 0, 2)
	miss = miss.limit_length(0.72)
	return Vector3(miss.x, miss.y, 1 if miss.length() < 0.45 else 0)


static func near(farm: Node, who: String, at: Vector2, line: int) -> bool:
	return at.is_finite() and PetFetch.on_foot(farm, who) and ClaimCase.foot_of(farm, who).distance_to(at + LINE + Vector2.DOWN * line) <= 0.85


static func play(farm: Node, who: String, n: int, day: int, line: int, mode: int, release: bool, aim: float = 0, power: float = 0) -> String:
	if FarmCommands.guest or who not in farm.players_present() or (who != farm.HOST_PLAYER_ID and who not in farm.guest_ids.values()) or day < 0 or day != GameClock.get_day_index():
		return "Check the day and the player."
	var at := site(farm)
	var level: int = farm.skill_level("stamina", who)
	if line not in [0, 1] or (line == 1 and level < TWISTS[1]) or not near(farm, who, at, line):
		return "Stand at the throwing line on foot."
	var r: Dictionary = farm.pitch_runs.get(who, {"number": 0})
	if n > LIMIT or mode not in MinigameSettings.Mode.values() or not is_finite(aim) or absf(aim) > 1 or not is_finite(power) or power < 0 or power > 1:
		return "Check your aim and swing."
	var tally: PackedInt32Array = farm.pitch_book.get(who, PackedInt32Array([day, 0, 0]))
	if not release:
		if n != r.number + 1 or (r.has("shots") and not r.held and r.age < FLIGHT):
			return "Wait for the shoe to land."
		var shots: PackedVector3Array = r.get("shots", PackedVector3Array())
		if shots.size() == 4 or r.get("at") != at or r.get("day") != day:
			shots = PackedVector3Array()
		var news := -1
		for i: int in TWISTS.size():
			if level >= TWISTS[i] and (tally[2] & (4 << i)) == 0 and (i > 0 or wind(farm.world_seed, day, level, mode) != 0):
				tally[2] |= 4 << i
				news = i
				break
		r = {"number": n, "day": day, "line": line, "mode": mode, "at": at, "shots": shots, "age": 0.0, "held": true, "first": false, "news": news}
		farm.pitch_runs[who] = r
	else:
		if n != r.number or not r.get("held", false) or r.at != at or r.day != day or r.line != line or r.mode != mode:
			return "That swing has ended."
		var last := -1 if r.shots.is_empty() else int(r.shots[-1].z)
		var shot := land(farm.world_seed, day, who, n, aim + wind(farm.world_seed, day, level, mode), power, mode, last)
		r.shots.append(shot)
		r.held = false
		r.age = 0.0
		var bit := 1 if shot.z == 2 else (2 if shot.z == 4 else 0)
		r.first = bit != 0 and (tally[2] & bit) == 0
		tally[2] |= bit
		var pet: String = farm.active_pet(who)
		if bit and PetFetch.ready(farm, who, pet) and not farm.fetch_runs.has(who):
			farm._walkers().pet_pose(who, pet, "lean" if bit == 1 else "spin")
		if r.shots.size() == 4:
			if tally[0] != day:
				tally[0] = day
				tally[1] = 0
			if tally[1] < DAILY:
				tally[1] += 1
				farm.pitch_book[who] = tally
				farm.give_skill_xp("stamina", 1, who)
	farm.pitch_book[who] = tally
	farm.pitch_changed.emit()
	return ""


static func cancel(farm: Node, who: String) -> void:
	var r: Dictionary = farm.pitch_runs.get(who, {})
	if r.has("shots"):
		farm.pitch_runs[who] = {"number": r.number}
		farm.pitch_changed.emit()


static func advance(farm: Node, delta: float) -> void:
	for who: String in farm.pitch_runs:
		var r: Dictionary = farm.pitch_runs[who]
		if not r.has("shots"):
			continue
		if not FarmCommands.guest and (who not in farm.players_present() or r.day != GameClock.get_day_index() \
				or not near(farm, who, r.at, r.line) and (r.held or not near(farm, who, r.at, 1 - r.line))):
			cancel(farm, who)
		else:
			r.age = minf(4, r.age + delta)
			if not FarmCommands.guest and r.shots.size() == 4 and r.age >= 4:
				cancel(farm, who)
