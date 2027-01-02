extends RefCounted
## A swing takes a number. Only its matching release may land a shoe.
## Leaving keeps the last number and the shoes that last landed ("past") until the
## day changes. The next swing waits for them, and a friend's next snapshot shows them.

const SITES := [Vector2(13, 45.5), Vector2(-17, 55), Vector2(-25, 69)]
const LINE := Vector2(0, 4.8)
## Bram stands by the line, and reaches it this many seconds after he sets out for each site.
const BRAM := Vector2(1.6, 5.5)
const BRAM_WALK: Array[int] = [21, 29, 37]
# His walk to and from the other two sites, in place of these points of his loop.
const BRAM_FROM := 17
const BRAM_STAND := 22
const BRAM_WAYS := {
	1: [Vector2(0, 42), Vector2(-1, 47), Vector2(-1, 54), Vector2(-10, 61.6), Vector2(-15.4, 61.6), Vector2(-15.4, 60.5), Vector2(-15.4, 61.6), Vector2(-10, 61.6), Vector2(-1.6, 54)],
	2: [Vector2(-0.3, 38), Vector2(-4, 43.5), Vector2(-7.8, 48.5), Vector2(-12, 60), Vector2(-20, 73), Vector2(-23.4, 74.5), Vector2(-20, 73), Vector2(-12, 60), Vector2(-7.8, 48.5)],
}
const TWISTS := [3, 6, 10]
const NEWS := ["Watch the ribbon. Aim into the breeze.", "Step back one meter for the far line.", "Call it! Pick a ringer or a leaner."]
const RESULTS := ["Sandy", "Close", "Leaner!", "Ringer!", "Double ringer!"]
const FLIGHT := 0.84
const DAILY := 3
# Seconds. The player's own screen puts a shoe back first, so a slow answer still counts.
const KEEP := 4.0
const HOLD := 45.0
const EXPIRE := 90.0
const LIMIT := 1000000000
# To a release sent again because the first answer was lost. The panel shows the shoe instead.
const COUNTED := "That shoe has landed."
static var _seed: int
static var _sites: Array[Vector2] = []


## The guest may see the day change before the host's empty round arrives. An ended round has no
## day, and still counts for the next round's number.
static func run_is_current(run: Dictionary) -> bool:
	return not FarmCommands.guest or not run.has("shots") or run.get("day") == GameClock.get_day_index()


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
# Picked once for a farm and then kept (KeptSpots).
static func site(farm: Node) -> Vector2:
	var kept := KeptSpots.lasting(farm, KeptSpots.PIT)
	if kept in SITES:
		return kept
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


static func by_pit(at: Vector2) -> bool:
	return SITES.any(func(pit: Vector2) -> bool: return lane(pit).grow(2).has_point(at))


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


## Bram's detour (NpcDetours) with his evening stop at the pit in use.
static func bram_walk(pit: Vector2, built: Array[Rect2], fixed: Array[Rect2]) -> Dictionary:
	var points := NpcRounds.route_points("bram")
	var index := SITES.find(pit)
	if not BRAM_WAYS.has(index):
		return NpcDetours.compute(points, built, fixed)
	var way: Array = BRAM_WAYS[index]
	for i: int in way.size():
		points[BRAM_FROM + i].at = way[i]
	var out := NpcDetours.compute(points, built, fixed)
	var legs: Dictionary = out.get_or_add("legs", {})
	for i: int in range(BRAM_FROM - 1, BRAM_FROM + way.size()):
		if not legs.has(i):
			legs[i] = PackedVector2Array([points[i].at, points[i + 1].at])
	out.faces = {BRAM_STAND: pit}
	return out


## Ground pieces hidden while the pit stands here. Seeded finds, animal homes and survey nails
## need no such rule. They are drawn on whole metres. Each of those from which a find would reach
## a lane, or a family would walk into one, is refused whatever the seed, by the fixed ground or the
## drawn paths (test_no_find_can_lie_in_a_lane).
static func clearing() -> Dictionary[Vector2i, bool]:
	return cells(site(GameState), 1.0)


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
		if r.has("past") and not _valid_past(r.past, r.number):
			return false
		var size: int = r.size() - int(r.has("past"))
		if size == 1:
			continue
		active += 1
		if not book.has(who) or size != 10 or not r.get("day") is int or r.day != day or r.get("at") not in SITES:
			return false
		if not r.get("held") is bool or not _valid_age(r.get("age"), EXPIRE if r.held else KEEP) or not r.get("first") is bool:
			return false
		if not r.get("mode") is int or r.mode not in MinigameSettings.Mode.values() or not r.get("line") is int or r.line not in [0, 1]:
			return false
		if not r.get("news") is int or r.news < -1 or r.news > 2 or not r.get("shots") is PackedVector3Array or r.shots.size() + int(r.held) not in range(1, 5):
			return false
		if not _valid_shots(r.shots):
			return false
	return active <= CoopSession.MAX_PLAYERS


static func _valid_age(age: Variant, most: float) -> bool:
	return age is float and is_finite(age) and age >= 0 and age <= most


static func _valid_shots(shots: PackedVector3Array) -> bool:
	for shot: Vector3 in shots:
		if not shot.is_finite() or absf(shot.x) > 0.8 or absf(shot.y) > 0.8 or shot.z < 0 or shot.z > 4 or shot.z != floorf(shot.z):
			return false
	return true


static func _valid_past(p: Variant, number: int) -> bool:
	return p is Dictionary and not p.is_typed() and p.size() == 6 and p.get("number") is int and p.number >= 1 and p.number <= number \
		and p.get("at") in SITES and p.get("line") is int and p.line in [0, 1] and p.get("first") is bool and _valid_age(p.get("age"), KEEP) \
		and p.get("shots") is PackedVector3Array and p.shots.size() in range(1, 5) and _valid_shots(p.shots)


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


## The shoes that landed with throw `n`, from the round or from what it left behind.
static func landed(r: Dictionary, n: int) -> Dictionary:
	if r.get("number") == n and r.has("shots") and not r.held:
		return r
	return r.past if r.get("past", {}).get("number") == n else {}


## Whether the last shoe is still in the hand or the air. Ending a round changes neither.
static func busy(r: Dictionary) -> bool:
	if r.has("shots") and not r.held:
		return r.age < FLIGHT
	return r.get("held", false) or r.get("past", {}).get("age", KEEP) < FLIGHT


static func _keep(r: Dictionary, into: Dictionary) -> void:
	if r.has("shots") and not r.held:
		into.past = {"number": r.number, "at": r.at, "line": r.line, "shots": r.shots.duplicate(), "age": r.age, "first": r.first}
	elif r.has("past"):
		into.past = r.past


## The runs without their clocks, which every snapshot moves.
static func timeless(runs: Dictionary) -> Dictionary:
	var out := PetFetch.timeless(runs)
	for r: Dictionary in out.values():
		if r.has("past"):
			r.past.erase("age")
	return out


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
		var old := r
		if n != r.number + 1 or busy(r):
			return "Wait for the shoe to land."
		var shots: PackedVector3Array = r.get("shots", PackedVector3Array()).duplicate()
		if shots.size() == 4 or r.get("at") != at or r.get("day") != day:
			shots = PackedVector3Array()
		var news := -1
		for i: int in TWISTS.size():
			if level >= TWISTS[i] and (tally[2] & (4 << i)) == 0 and (i > 0 or wind(farm.world_seed, day, level, mode) != 0):
				tally[2] |= 4 << i
				news = i
				break
		r = {"number": n, "day": day, "line": line, "mode": mode, "at": at, "shots": shots, "age": 0.0, "held": true, "first": false, "news": news}
		_keep(old, r)
		farm.pitch_runs[who] = r
	else:
		if not landed(r, n).is_empty():
			return COUNTED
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
		var ended := {"number": r.number}
		_keep(r, ended)
		farm.pitch_runs[who] = ended
		farm.pitch_changed.emit()


static func advance(farm: Node, delta: float) -> void:
	for who: String in farm.pitch_runs:
		var r: Dictionary = farm.pitch_runs[who]
		if r.has("past"):
			r.past.age = minf(KEEP, r.past.age + delta)
		if not r.has("shots"):
			continue
		r.age = minf(EXPIRE if r.held else KEEP, r.age + delta)
		if not FarmCommands.guest and (who not in farm.players_present() or r.day != GameClock.get_day_index() \
				or not near(farm, who, r.at, r.line) and (r.held or not near(farm, who, r.at, 1 - r.line))):
			cancel(farm, who)
		elif not FarmCommands.guest and (r.age >= EXPIRE if r.held else r.shots.size() == 4 and r.age >= KEEP):
			cancel(farm, who)
