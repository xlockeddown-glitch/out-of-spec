extends RefCounted
## Slice 186: Abandoned Colony Mine "lost_gear" and "robot_parts" finds ([ASSUMPTION]):
## deterministic redraw of "scrap" finds via gear_kind(base, index, depth), both new kinds
## appear over many days (about a quarter of scrap-slot finds each, share bounded), robot_parts
## never at depth 1, only scrap finds change (ids, find count and ore+mineral count are checked
## here; cells and rooms at depth 1 by the test_mine_deep hash pin), colonist case still wins over
## gear, literal pins fix the draw, take_find pays the right credits at depth 1, 2 and 4 and says
## the new names, and the gear tag range keeps clear of later tags.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const HOST := "player_1"
const SEED := 424242
const ZONE := "colony_mine"
const ALL_FALLS: Array = ["r0", "r1", "r2"]
## seed, depth, day, find kinds by slot [PLACEHOLDER pins, filled from the shipped rule].
const GEAR_PINS: Array = [
	[424242, 1, 3, "lost_gear,ore,scrap,ore,colonist_case,ore,scrap"],
	[424242, 3, 7, "lost_gear,colonist_case,scrap,mineral,robot_parts,robot_parts,ore"],
	[7, 2, 5, "ore,ore,ore,ore,robot_parts,scrap,ore"],
	[7, 6, 60, "mineral,ore,colonist_case,scrap,lost_gear,robot_parts,scrap"],
]


func _state(level: int = 24, lift3: bool = true) -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(SEED)
	gs.local_player_id = HOST
	gs.lab_xp = gs.xp_for_level(level)
	gs.credits = 500
	gs.crystal_ore = 20
	if lift3:
		gs.lifts_repaired = { ZONE: [3] }
	return gs


func _at(elapsed: float, body: Callable) -> String:
	var held: float = GameClock.elapsed_days
	GameClock.elapsed_days = elapsed
	var out: Variant = body.call()
	GameClock.elapsed_days = held
	return out if out is String else "The test stopped early or did not return a String."


func _rover_at(gs: GameStateScript, depth: int, at: Vector3) -> void:
	gs.rover_zone = ZONE
	gs.rover_lent = true
	gs.rover_depth = depth
	gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, at)
	gs.player_places[HOST] = [ZONE, depth]


func _shore_all(gs: GameStateScript, depth: int, day: int) -> void:
	for plain: String in ALL_FALLS:
		gs.rooms_shored = ZoneDepth.with_taken(gs.rooms_shored, ZONE, day, MineDepth.storage_id(depth, plain))
	var data: Dictionary = MineDepth.layout(SEED, depth, day, ALL_FALLS)
	var pocket: Dictionary = data.get("bad_air", {})
	if not pocket.is_empty():
		gs.air_cleared = ZoneDepth.with_taken(gs.air_cleared, ZONE, day, MineDepth.storage_id(depth, str(pocket["id"])))
	for charge: Dictionary in data.get("charges", []):
		gs.charges_safe = ZoneDepth.with_taken(gs.charges_safe, ZONE, day, MineDepth.storage_id(depth, str(charge["id"])))


func _find_of_kind(depth: int, want_kind: String, from_day: int = 1) -> Dictionary:
	for day: int in range(from_day, from_day + 160):
		var data: Dictionary = MineDepth.layout(SEED, depth, day, ALL_FALLS)
		for find: Dictionary in data.get("finds", []):
			if str(find["kind"]) == want_kind:
				return { "day": day, "layout": data, "find": find }
	return {}


func test_determinism_distribution_and_depth_one_no_robot_parts() -> String:
	var seen_depth1: Dictionary = {}
	var seen_deep: Dictionary = {}
	for depth: int in range(1, MineDepth.MAX_DEPTH + 1):
		for day: int in range(1, 121):
			var a: Dictionary = MineDepth.layout(SEED, depth, day)
			var b: Dictionary = MineDepth.layout(SEED, depth, day)
			if var_to_str(a.get("finds")) != var_to_str(b.get("finds")):
				return "Depth %d day %d finds are not deterministic." % [depth, day]
			for find: Dictionary in a.get("finds", []):
				var kind: String = str(find["kind"])
				if depth == 1:
					if kind == "robot_parts":
						return "Depth 1 day %d placed robot_parts." % day
					seen_depth1[kind] = true
				else:
					seen_deep[kind] = true
	if not seen_depth1.has("lost_gear"):
		return "lost_gear never appeared at depth 1 over 120 days."
	if not seen_deep.has("lost_gear") or not seen_deep.has("robot_parts"):
		return "Deep depths did not produce both lost_gear and robot_parts (%s)." % str(seen_deep.keys())
	# Direct gear_kind() helper check: depth 1 never returns robot_parts; depth 2+ returns all three.
	var helper_d1: Dictionary = {}
	var helper_d2: Dictionary = {}
	for day: int in range(1, 41):
		var base: int = ZoneDepth.stream(SEED, ZONE, 2, day)
		for idx: int in range(MineDepth.find_count()):
			var k1: String = MineDepth.gear_kind(base, idx, 1)
			if k1 == "robot_parts":
				return "gear_kind returned robot_parts at depth 1."
			helper_d1[k1] = true
			helper_d2[MineDepth.gear_kind(base, idx, 2)] = true
	if not helper_d1.has("lost_gear") or not helper_d1.has("scrap"):
		return "gear_kind at depth 1 did not produce both lost_gear and scrap."
	if not helper_d2.has("lost_gear") or not helper_d2.has("robot_parts") or not helper_d2.has("scrap"):
		return "gear_kind at depth 2 did not produce all three kinds."
	return ""


func test_only_scrap_changes_and_case_wins_over_gear() -> String:
	var expected_kinds: Array[String] = ["ore", "ore", "ore", "mineral", "scrap", "scrap"]
	if MineDepth.KINDS != expected_kinds:
		return "MineDepth.KINDS was modified."
	var case_overrode_gear: bool = false
	for depth: int in range(1, MineDepth.MAX_DEPTH + 1):
		for day: int in range(1, 81):
			var data: Dictionary = MineDepth.layout(SEED, depth, day)
			var base: int = ZoneDepth.stream(SEED, ZONE, depth, day)
			var finds: Array = data.get("finds", [])
			if finds.size() != MineDepth.find_count():
				return "Depth %d day %d find count changed to %d." % [depth, day, finds.size()]
			var room_slots: Array[int] = []
			for i: int in finds.size():
				if int((finds[i] as Dictionary)["room"]) >= 0:
					room_slots.append(i)
			var case_slot: int = -1
			if not room_slots.is_empty() and MineDepth.has_case(base):
				case_slot = room_slots[ZoneDepth.draw(base, MineDepth.CASE_SLOT_TAG, room_slots.size())]
			var ore_mineral_actual: int = 0
			var ore_mineral_base: int = 0
			for i: int in finds.size():
				var find: Dictionary = finds[i]
				if str(find["id"]) != ZoneDepth.find_id(i, depth):
					return "Depth %d day %d find %d id changed." % [depth, day, i]
				var raw_kind: String = MineDepth.KINDS[ZoneDepth.draw(base, 200 + i, MineDepth.KINDS.size())]
				if i != case_slot and (raw_kind == "ore" or raw_kind == "mineral"):
					ore_mineral_base += 1
				var actual_kind: String = str(find["kind"])
				if actual_kind == "ore" or actual_kind == "mineral":
					ore_mineral_actual += 1
				if i == case_slot:
					if actual_kind != MineDepth.CASE:
						return "Depth %d day %d slot %d lost colonist_case." % [depth, day, i]
					if raw_kind == "scrap" and MineDepth.gear_kind(base, i, depth) != "scrap":
						case_overrode_gear = true
				elif raw_kind == "scrap":
					if actual_kind != MineDepth.gear_kind(base, i, depth):
						return "Depth %d day %d slot %d scrap did not match gear_kind." % [depth, day, i]
				elif actual_kind != raw_kind:
					return "Depth %d day %d slot %d non-scrap changed from %s to %s." % [depth, day, i, raw_kind, actual_kind]
			if ore_mineral_actual != ore_mineral_base:
				return "Depth %d day %d ore+mineral count changed." % [depth, day]
	if not case_overrode_gear:
		return "Did not observe a colonist_case overriding a gear-redrawn scrap slot."
	return ""


func test_names_and_take_find_payouts_at_depth_one_and_four() -> String:
	if str(MineDepth.NAMES.get("lost_gear", "")) != "lost gear":
		return "MineDepth.NAMES['lost_gear'] is wrong."
	if str(MineDepth.NAMES.get("robot_parts", "")) != "robot parts":
		return "MineDepth.NAMES['robot_parts'] is wrong."
	if MineDepth.reward("lost_gear", 1) != { "credits": 16 } or MineDepth.reward("lost_gear", 4) != { "credits": 31 }:
		return "lost_gear rewards at depth 1/4 are wrong."
	if MineDepth.reward("robot_parts", 1) != { "credits": 24 } or MineDepth.reward("robot_parts", 4) != { "credits": 48 }:
		return "robot_parts rewards at depth 1/4 are wrong."
	var cases: Array = [
		[1, "lost_gear", 16],
		[2, "robot_parts", 32],
		[4, "lost_gear", 31],
		[4, "robot_parts", 48],
	]
	for entry: Array in cases:
		var depth: int = int(entry[0])
		var kind: String = str(entry[1])
		var expected_credits: int = int(entry[2])
		var pick: Dictionary = _find_of_kind(depth, kind)
		if pick.is_empty():
			return "Could not find %s at depth %d." % [kind, depth]
		var day: int = int(pick["day"])
		var data: Dictionary = pick["layout"]
		var find: Dictionary = pick["find"]
		var run: String = _at(float(day - 1) + 0.25, func() -> String:
			var gs: GameStateScript = _state()
			_shore_all(gs, depth, day)
			_rover_at(gs, depth, TunnelRock.at_in(data["grid"], find["cell"]))
			var credits_before: int = gs.credits
			var count_key: String = "find:%s:%s" % [ZONE, kind]
			var count_before: int = int(gs.action_counts.get(HOST, {}).get(count_key, {}).get("count", 0))
			var reply: String = gs.take_find(str(find["id"]), day, HOST)
			var err: String = ""
			var shown: String = MineDepth.reward_text(kind, depth)
			if not shown.begins_with("Took %s:" % str(MineDepth.NAMES[kind])) or shown.find("%s CR" % SP811.integer(expected_credits)) < 0:
				err = "reward_text(%s, depth %d) reads '%s'." % [kind, depth, shown]
			elif reply != "":
				err = "take_find(%s, depth %d) failed: '%s'." % [kind, depth, reply]
			elif gs.credits != credits_before + expected_credits:
				err = "take_find(%s, depth %d) paid %d, expected %d." % [kind, depth, gs.credits - credits_before, expected_credits]
			elif int(gs.action_counts.get(HOST, {}).get(count_key, {}).get("count", 0)) != count_before + 1:
				err = "take_find(%s, depth %d) did not increment %s." % [kind, depth, count_key]
			gs.free()
			return err)
		if run != "":
			return run
	return ""


func test_gear_pins_headroom_and_share() -> String:
	if MineDepth.GEAR_TAG + MineDepth.find_count() > MineDepth.GEAR_TAG_LIMIT:
		return "Gear tags %d..%d run past %d." % [MineDepth.GEAR_TAG, MineDepth.GEAR_TAG + MineDepth.find_count() - 1, MineDepth.GEAR_TAG_LIMIT]
	# Literal pins (seed, depth, day -> kinds by slot, scrap slots only) so a changed tag, modulus or
	# roll mapping fails here; computed from the shipped rule.
	for pin: Array in GEAR_PINS:
		var data: Dictionary = MineDepth.layout(int(pin[0]), int(pin[1]), int(pin[2]))
		var kinds: Array[String] = []
		for find: Dictionary in data.get("finds", []):
			kinds.append(str(find["kind"]))
		if str(pin[3]) != ",".join(kinds):
			return "Seed %d depth %d day %d finds are now %s, pinned %s." % [pin[0], pin[1], pin[2], ",".join(kinds), pin[3]]
	# Share: of the slots that are scrap by KINDS, about a quarter each become lost_gear / robot_parts
	# (robot_parts only from depth 2), so a wrong modulus shows.
	var scrap_slots: int = 0
	var gear: int = 0
	var robots: int = 0
	for day: int in range(1, 1001):
		var base: int = ZoneDepth.stream(SEED, ZONE, 3, day)
		for i: int in MineDepth.find_count():
			if MineDepth.KINDS[ZoneDepth.draw(base, 200 + i, MineDepth.KINDS.size())] != "scrap":
				continue
			scrap_slots += 1
			var kind: String = MineDepth.gear_kind(base, i, 3)
			gear += 1 if kind == "lost_gear" else 0
			robots += 1 if kind == "robot_parts" else 0
	if scrap_slots < 1500:
		return "Too few scrap slots (%d) to judge the share." % scrap_slots
	for share: Array in [["lost_gear", gear], ["robot_parts", robots]]:
		var ratio: float = float(int(share[1])) / float(scrap_slots)
		if ratio < 0.21 or ratio > 0.29:
			return "%s is %.2f of scrap slots, expected about 0.25." % [share[0], ratio]
	return ""

