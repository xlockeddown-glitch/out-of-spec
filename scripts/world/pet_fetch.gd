class_name PetFetch
extends RefCounted
## The book keeps a lifetime throw number. Even after a load, a late release
## cannot spend that number again. Only the current visit has a run and streak.

const FINDS := ["Old glove", "Bent spoon", "Lost button", "Tiny sock", "Flat whistle", "Left mitten"]
const LIMIT := 1000000000
const OFF := MinigameSettings.Mode.OFF
const BAND := 0.54
const REACH := 2.6
## A guest's bar runs one trip behind the host's clock, and the press takes another trip back.
## So the host waits this much longer for a guest, at the late end only. [PLACEHOLDER]
const LATE_S := 0.35


static func valid(books: Variant, guests: Variant) -> bool:
	if not books is Dictionary or books.is_typed() or books.size() > GameState.MAX_KNOWN_GUESTS + 1 or not guests is Dictionary:
		return false
	for who: Variant in books:
		var book: Variant = books[who]
		if not who is String or not GameState.Skipping._player(who) or (who != GameState.HOST_PLAYER_ID and who not in guests.values()):
			return false
		if not book is Dictionary or book.is_typed() or book.size() != 6:
			return false
		for key: String in ["day", "today", "total", "best"]:
			if not book.get(key) is int or book[key] < 0 or book[key] > LIMIT:
				return false
		if book.today < 1 or book.today > book.total or book.best > book.total:
			return false
		for key: String in ["pets", "finds"]:
			var seen: Variant = book.get(key)
			if not seen is Dictionary or seen.is_typed() or seen.size() > (FINDS.size() if key == "finds" else DataManager.get_ids(Pets.TABLE, "species").size()):
				return false
			for id: Variant in seen:
				if not id is String or not seen[id] is bool or not seen[id] or (id not in FINDS if key == "finds" else Pets.species(id).is_empty()):
					return false
	return true


## The host sends these only for a visit. A late join starts partway along
## the same segment. The guests advance their own clocks between snapshots.
static func valid_runs(runs: Variant, books: Dictionary) -> bool:
	if not runs is Dictionary or runs.is_typed() or runs.size() > CoopSession.MAX_PLAYERS:
		return false
	for owner: Variant in runs:
		var run: Variant = runs[owner]
		if not owner is String or not books.has(owner) or not run is Dictionary or run.is_typed() or run.size() != 10:
			return false
		if not run.get("kind") is String or not books[owner].pets.has(run.kind) or not run.get("number") is int or run.number != books[owner].total:
			return false
		if not run.get("mode") is int or run.mode not in MinigameSettings.Mode.values() or not run.get("streak") is int or run.streak < 0 or run.streak > run.number:
			return false
		if not run.get("age") is float or not is_finite(run.age) or run.age < 0 or run.age > 12:
			return false
		if not run.get("tried") is PackedStringArray or run.tried.size() > CoopSession.MAX_PLAYERS:
			return false
		for who: String in run.tried:
			if not GameState.Skipping._player(who) or run.tried.count(who) != 1:
				return false
		if not run.get("caught") is String or (run.caught != "" and not GameState.Skipping._player(run.caught)):
			return false
		if not run.get("find") is String or (run.find != "" and not books[owner].finds.has(run.find)):
			return false
		for key: String in ["home", "toy"]:
			var at: Variant = run.get(key)
			if not at is Vector2 or not at.is_finite() or maxf(absf(at.x), absf(at.y)) > Terrain.HALF_M:
				return false
		if run.home.distance_to(run.toy) > 12.001:
			return false
	return true


static func find_for(world_seed: int, day: int, who: String, number: int) -> String:
	var roll := ZoneDepth.draw(ZoneDepth.stream(world_seed, "fetch_" + who, number, day), 0, 8 * FINDS.size())
	return FINDS[roll] if roll < FINDS.size() else ""


static func on_foot(farm: Node, who: String) -> bool:
	var w: Node = farm._walkers()
	if not GameState.Gnats.outside(farm, who) or w.rolling.has(who) or w.driving.has(who) or w.on_moon.has(who):
		return false
	var at := ClaimCase.foot_of(farm, who).abs()
	return maxf(at.x, at.y) <= Terrain.HALF_M


static func ready(farm: Node, who: String, kind: String) -> bool:
	return kind != "" and farm.active_pet(who) == kind and farm.owned_pets(who).has(kind) and farm.pet_out_allowed(null, who) \
		and on_foot(farm, who) and not farm._walkers().pet_poses.has(who) and not farm._taming.has(who)


## Probe a corridor once. The toy and both legs share the same clear segment.
static func landing(farm: Node, home: Vector2, facing: Vector2, meters: float) -> Vector2:
	var last := home
	var solids := GolfCart.solids_for(farm)
	solids.append_array(NpcDetours.built_rects(farm.structures, farm.stone_pieces))
	for id: String in farm.rover_transforms:
		if id != GameState.TUNNEL_ROVER and not farm.rover_is_away(id):
			solids.append(GolfCart.bounds(GolfCart._rover_at(farm, id), Vector3(GolfCart.ROVER_HALF.x, 0, GolfCart.ROVER_HALF.y) * 2))
	for cart: Dictionary in farm.carts.values():
		solids.append(GolfCart.bounds(cart.at))
	var nearby: Array[Rect2] = []
	for box: Rect2 in solids:
		if box.grow(meters + 0.4).has_point(home):
			nearby.append(box.grow(0.3))
	for step: int in range(1, ceili(meters * 5) + 1):
		var at := home + facing * minf(meters, step * 0.2)
		if NpcDetours.hits_any(last, at, nearby):
			break
		for corner: Vector2 in GolfCart.CORNERS:
			var p := at + corner * 0.3
			if maxf(absf(p.x), absf(p.y)) >= Terrain.HALF_M or FirstWheels.wading(p) or farm.dug.has(Terrain.cell_at(p)):
				return last
		last = at
	return last


static func start(farm: Node, who: String, kind: String, number: int, power: float, mode: int) -> String:
	var book: Dictionary = farm.fetch_books.get(who, {"total": 0, "today": 0, "best": 0, "pets": {}, "finds": {}})
	if FarmCommands.guest or who not in farm.players_present() or (who != farm.HOST_PLAYER_ID and who not in farm.guest_ids.values()) \
			or not ready(farm, who, kind) or farm.fetch_runs.has(who):
		return "Walk outside with your pet first."
	if number != book.total + 1 or number > LIMIT or not is_finite(power) or power < 0 or power > 1 or mode not in MinigameSettings.Mode.values():
		return "That throw is out of turn."
	var home := ClaimCase.foot_of(farm, who)
	var yaw: float = farm._walkers().out[who][3]
	var meters := 8.0 if mode == OFF else 4.0 + 8.0 * power
	var toy := landing(farm, home, Vector2(-sin(yaw), -cos(yaw)), minf(meters, 4.0) if kind == "tortoise" else meters)
	var day := GameClock.get_day_index()
	book.today = book.today + 1 if book.get("day") == day else 1
	book.day = day
	book.total = number
	book.pets[kind] = true
	farm.fetch_books[who] = book
	farm.fetch_runs[who] = {"kind": kind, "number": number, "mode": mode, "home": home, "toy": toy, "age": 0.0,
		"caught": "", "find": "", "tried": PackedStringArray(), "streak": farm._walkers().fetch_streak.get(who, 0)}
	# Petting trains Taming. A throw is never a walk-area outing or quest step.
	if book.today <= 3:
		farm.give_skill_xp("taming", 1, who)
	farm.fetch_changed.emit()
	return ""


static func toss(run: Dictionary) -> float:
	return 2.4 + run.home.distance_to(run.toy) * (0.9 if run.kind == "tortoise" else 0.45)


static func width(run: Dictionary) -> float:
	return BAND * MinigameSettings.sweet_factor(run.mode)


## The runs without their clocks, which every snapshot moves.
static func timeless(runs: Dictionary) -> Dictionary:
	var out: Dictionary = runs.duplicate(true)
	for owner: Variant in out:
		out[owner].erase("age")
	return out


static func give_at(run: Dictionary) -> Vector2:
	return run.home.move_toward(run.toy, 1.35)


static func near(farm: Node, who: String, run: Dictionary) -> bool:
	return on_foot(farm, who) and BiomeData.segment_gap(ClaimCase.foot_of(farm, who), run.home, give_at(run)) <= REACH


static func take(farm: Node, who: String, owner: String, number: int) -> String:
	var run: Dictionary = farm.fetch_runs.get(owner, {})
	if FarmCommands.guest or who not in farm.players_present() or run.get("number") != number or run.caught != "" \
			or owner not in farm.players_present() or run.mode == OFF or not ready(farm, owner, run.kind) or not near(farm, who, run):
		return "Stay close for the toss."
	if who in run.tried or run.tried.size() >= CoopSession.MAX_PLAYERS:
		return "One try each."
	# An early press cannot turn into a catch on replay. Friends still get a turn.
	run.tried.append(who)
	var late: float = run.age - toss(run)
	if late < -width(run) or late > width(run) + (0.0 if who == farm.HOST_PLAYER_ID else LATE_S):
		farm.fetch_changed.emit()
		return "That one slipped by."
	run.caught = who
	run.streak += 1
	farm._walkers().fetch_streak[owner] = run.streak
	var book: Dictionary = farm.fetch_books[owner]
	book.best = maxi(book.best, run.streak)
	farm.fetch_changed.emit()
	return ""


static func cancel(farm: Node, who: String) -> void:
	farm._walkers().fetch_streak.erase(who)
	if farm.fetch_runs.erase(who):
		farm.fetch_changed.emit()


static func advance(farm: Node, delta: float) -> void:
	for owner: String in farm.fetch_runs.keys():
		var run: Dictionary = farm.fetch_runs[owner]
		var before: float = run.age
		run.age = minf(12, before + delta)
		if FarmCommands.guest:
			continue
		if not ready(farm, owner, run.kind) or owner not in farm.players_present():
			cancel(farm, owner)
			continue
		var center := toss(run)
		if run.age >= center and before < center:
			var book: Dictionary = farm.fetch_books[owner]
			run.find = find_for(farm.world_seed, book.day, owner, run.number)
			if run.find != "":
				book.finds[run.find] = true
			if run.mode == OFF:
				run.caught = owner
			farm.fetch_changed.emit()
		if run.age >= 12.0 or run.age >= center + 1.6:
			if run.caught == "":
				farm._walkers().fetch_streak.erase(owner)
			farm.fetch_runs.erase(owner)
			farm.fetch_changed.emit()
