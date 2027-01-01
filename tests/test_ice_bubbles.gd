extends RefCounted
## Frostline's ice bubbles (IceBubbleField, slice 1052): what the day deals, what the host says, and a bubble popped
## with the key, the pad, the mouse and a finger. What it shares with the belt's lumps is in test_drift_finds.

const Belt: GDScript = preload("res://tests/test_drift_finds.gd")
const State := preload("res://scripts/autoload/GameState.gd")
const Look: GDScript = preload("res://scripts/world/ice_bubble_models.gd")
const ME: String = "player_1"
const PAL: String = "player_2"
const ICE: String = Shuttle.OUTER_MOONS
const DAY: int = 65

var _belt: RefCounted = Belt.new()


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _on(body: Callable, world_seed: int = GameState.world_seed) -> String:
	return await _belt._on(body, world_seed, ICE)


func _solid(lump: DriftField.Lump) -> bool:
	return not (lump.root.get_node("Solid/Shape") as CollisionShape3D).disabled


func test_every_kind_has_its_words_its_good_and_its_look() -> String:
	var said: String = _belt._check_kinds(ICE, Look.find)
	if said != "":
		return said
	for kind: String in DriftFinds.kinds(ICE):
		if kind in DriftFinds.kinds(Shuttle.BELT):
			return "%s is found at the belt already." % kind
	return ""


func test_a_day_deals_six_different_ones_and_every_kind_comes_up() -> String:
	var seen: Dictionary = {}
	for day: int in 60:
		var deal := DriftFinds.deal(77, ICE, day)
		if deal.size() != 6 or deal != DriftFinds.deal(77, ICE, day):
			return "Day %d deals %s." % [day, deal]
		for kind: String in deal:
			seen[kind] = true
			if deal.count(kind) > 1:
				return "Day %d has two of %s." % [day, kind]
	return "" if seen.size() == DriftFinds.kinds(ICE).size() else "In sixty days only %s come up." % [seen.keys()]


func test_the_host_gives_each_bubble_once_and_saves_it() -> String:
	return _belt._with_day(func() -> String:
		var farm: State = _belt._farm(ICE)
		var say := func(key: String) -> String: return DriftFinds.word(key, ICE)
		if farm.grab_drifter("outer_moons:0", DAY - 1, ME) != say.call("moved") or farm.grab_drifter("outer_moons:6", DAY, ME) != say.call("moved"):
			return "A bubble that is not there was popped."
		if farm.grab_drifter("asteroid_belt:0", DAY, ME) != DriftFinds.word("closer"):
			return "A lump at the belt was grabbed from Frostline."
		farm.player_places[ME] = [ICE, 1]
		if farm.grab_drifter("outer_moons:0", DAY, ME) != say.call("closer"):
			return "Popped from down in the cave."
		farm.player_places[ME] = [ICE, 0]
		var deal := DriftFinds.deal(77, ICE, DAY)
		for i: int in 6:
			var good: String = DriftFinds.spec(deal[i]).good
			var stock := TradeRules.stock(farm, good)
			var who: String = ME if i % 2 == 0 else PAL
			if farm.grab_drifter("outer_moons:%d" % i, DAY, who) != "" or TradeRules.stock(farm, good) != stock + 1 or not deal[i] in DriftFinds.found(farm, ICE, who):
				return "Bubble %d was not given." % i
			for other: String in [ME, PAL]:
				if farm.grab_drifter("outer_moons:%d" % i, DAY, other) != say.call("gone"):
					return "Bubble %d was given twice." % i
		if DriftFinds.left(farm, ICE) != 0 or DriftFinds.left(farm, Shuttle.BELT) != 8:
			return "The belt's lumps and the bubbles are mixed up."
		var book: Dictionary = farm.farm_to_dict()
		farm.belt_finds_taken = {}
		if farm.farm_from_dict(book) != "" or DriftFinds.left(farm, ICE) != 0:
			return "A save does not bring it back."
		farm.free()
		return "")


func test_bubbles_grow_where_one_can_walk_and_see_them() -> String:
	return await _on(func(hub: MoonHub) -> String:
		return await _belt._check_spots(hub, 6))


func test_the_trail_is_the_same_on_every_day_and_no_bubble_is_on_it() -> String:
	var problem: String = await _belt._check_trail(ICE)
	if problem != "":
		return problem
	for world_seed: int in [1, 77, 4242]:
		problem = await _on(func(hub: MoonHub) -> String:
			var dashes: Array = hub.get_node("ZoneTrail").get_meta(ZoneTrail.PLACED_META)
			var free := hub.free_ground()
			for day: int in 120:
				for at: Vector2 in DriftFinds.spots(world_seed, ICE, day, DriftField.FIELD_M, DriftField.APART_M, free):
					if ZoneTrailsOpen.away_from_trail(hub, at) < 1.2:
						return "Day %d has a bubble on the trail, at %s." % [day, at]
					for dash: Transform3D in dashes:
						if at.distance_to(Vector2(dash.origin.x, dash.origin.z)) < 1.2:
							return "Day %d has a bubble on a dash of the trail, at %s." % [day, at]
			return "", world_seed)
		if problem != "":
			return problem
	return ""


func test_the_next_day_s_bubble_has_its_shadow_again() -> String:
	return await _on(func(hub: MoonHub) -> String:
		return _belt._check_shadow(hub))


func test_one_can_walk_to_every_bubble_of_every_day() -> String:
	return await _on(func(hub: MoonHub) -> String:
		return await _belt._check_walk(hub))


func test_a_bubble_keeps_away_from_everything_else_with_a_key() -> String:
	return await _on(func(hub: MoonHub) -> String:
		var here := hub.free_ground()
		var own: Array = hub.drift.lumps.map(func(lump: DriftField.Lump) -> Clickable: return lump.click)
		var others: Array[Clickable] = []
		for area: Node in hub.find_children("*", "Area3D", true, false):
			if area is Clickable and not area in own:
				others.append(area)
		var near: Dictionary = {}
		# What has a reach of its own: its name, where, how far.
		var reach: Array[Array] = [
			["ice map", IceEchoQuest.flag(), float(IceEchoQuest.tune().reach_m)],
			["ice bucket", IceEchoQuest.bucket(), float(IceEchoQuest.tune().reach_m)],
			["lamp box", GlowQuest.AT, float(GlowQuest.tune().reach_m)],
			["pea lamp", PeaLampQuest.stop(), float(PeaLampQuest.tune().reach_m)],
			["suits", SuitPatches.AT, SuitPatches.REACH],
			["weasel", hub.weasel.position, hub.weasel.near_m],
			["shelf", MoonHub.SHELF_AT, DriftField.RACK_REACH_M],
		]
		for x: int in range(-38, 39):
			for z: int in range(-38, 39):
				var at := Vector2(x, z) * 0.5
				if not here.call(at):
					continue
				for start: Vector3 in [BeltHub.DOCK_ARRIVE_AT, BeltHub.BELT_SPOTS.Hatch + PhobosHub.HATCH_ARRIVE_OFFSET]:
					var passed := Geometry3D.get_closest_point_to_segment(FrostlineClock.AT, start, Vector3(at.x, 0, at.y))
					if passed.distance_to(FrostlineClock.AT) <= PhobosHub.REACH_M:
						return "The clock takes the key on the way to a bubble at %s." % at
				for thing: Array in reach:
					if at.distance_to(Vector2(thing[1].x, thing[1].z)) < thing[2] + DriftField.REACH_M:
						return "From one spot the key could mean a bubble at %s or the %s." % [at, thing[0]]
				# The console, the board and the like take the key from REACH_M away, all over the deck. Near a bubble it is
				# the bubble's, so there has to be room to stand by each of them outside a bubble's reach.
				for other: Clickable in others:
					var away := at.distance_to(Vector2(other.global_position.x, other.global_position.z))
					if away < DriftField.REACH_M + 0.4:
						near["%s '%s'" % [other.name, other.verb]] = minf(near.get("%s '%s'" % [other.name, other.verb], 99.0), away)
		return "" if near.is_empty() and others.size() > 8 else "Too near: %s" % near)


func test_a_bubble_pops_with_the_key_the_pad_and_a_finger() -> String:
	return await _on(func(hub: MoonHub) -> String:
		var drift := hub.drift
		_belt._run(drift, 0.1)
		await _tree().process_frame
		var n: int = 0
		for way: String in ["key", "pad", "finger", "mouse"]:
			var lump := drift.lumps[n]
			var good: String = DriftFinds.spec(lump.kind).good
			var stock := TradeRules.stock(GameState, good)
			_belt._stand_by(hub, lump.home, Vector3(1.2, 0.1, 0.9))
			if hub._nearby_pick() != lump.click or lump.click.verb != "Pop it" or not lump.find.visible or not lump.dust.visible or not _solid(lump):
				return "The key does not find bubble %d, or one cannot see into it." % n
			if way in ["key", "pad"]:
				_belt._press(way == "pad")
			else:
				lump.click.clicked.emit()
			if lump.show_s < 0.0 or GameState.belt_finds_taken.ids.size() != n + 1 or TradeRules.stock(GameState, good) != stock + 1:
				return "The %s does not pop it." % way
			_belt._run(drift, 0.3)
			if not lump.dust.visible:
				return "It popped before it swelled."
			_belt._run(drift, 0.2)
			await _tree().process_frame
			if lump.dust.visible or not lump.find.visible or hub._hint.text != DriftFinds.line(lump.kind, true, ICE) or _solid(lump):
				return "Nothing to see with the %s: %s" % [way, hub._hint.text]
			_belt._run(drift, 0.8)
			if lump.body.global_position.distance_to(hub.walker.global_position + Vector3.UP * DriftField.OVER_M) > 0.1:
				return "The find does not come to the walker."
			_belt._run(drift, 2.2)
			if lump.root.visible or lump.click.enabled or hub._nearby_pick() == lump.click:
				return "It is still there after the %s." % way
			n += 1
		return "")


func test_reduced_effects_shows_the_find_without_the_wobble() -> String:
	return await _on(func(hub: MoonHub) -> String:
		GameSettings.set_reduced_effects(true)
		var drift := hub.drift
		var lump := drift.lumps[0]
		_belt._run(drift, 0.5)
		var turned := lump.find.rotation
		_belt._run(drift, 1.5)
		if lump.find.rotation != turned:
			return "It turns in the bubble."
		_belt._stand_by(hub, lump.home, Vector3(1.2, 0.1, 0.9))
		drift.grab(lump)
		_belt._run(drift, 0.3)
		if lump.dust.scale != Vector3.ONE:
			return "The bubble wobbles."
		_belt._run(drift, 0.3)
		if lump.body.global_position.distance_to(hub.walker.global_position + Vector3.UP * DriftField.OVER_M) > 0.1 or hub._hint.text != DriftFinds.line(lump.kind, true, ICE):
			return "The find is not over the walker."
		_belt._run(drift, 3.0)
		return "" if not lump.root.visible else "It stays.")


func test_nobody_gets_stuck_in_a_bubble_that_grew_overnight() -> String:
	return await _on(func(hub: MoonHub) -> String:
		var drift := hub.drift
		var at := DriftFinds.spots(GameState.world_seed, ICE, DAY + 1, DriftField.FIELD_M, DriftField.APART_M, hub.free_ground())[2]
		_belt._run(drift, 0.1)
		await _tree().process_frame
		_belt._stand_by(hub, Vector3(at.x, 0, at.y), Vector3(0.2, 0.1, 0))
		GameClock.elapsed_days = DAY + 0.2
		for i: int in 3:
			_belt._run(drift, 0.1)
			await _tree().process_frame
		var lump := drift.lumps[2]
		if lump.home != Vector3(at.x, 0, at.y) or not lump.root.visible:
			return "There is no new bubble."
		if _solid(lump):
			return "The walker stands inside a solid bubble."
		if drift.lumps.filter(_solid).size() != 5:
			return "The others are not solid."
		_belt._stand_by(hub, lump.home, Vector3(1.3, 0.1, 0))
		_belt._run(drift, 0.1)
		await _tree().process_frame
		if not _solid(lump):
			return "It never gets solid."
		_belt._stand_by(hub, lump.home, Vector3(0.9, 0.1, 0))
		_belt._run(drift, 0.1)
		await _tree().process_frame
		return "" if _solid(lump) else "One can walk through it by leaning on it.")


func test_the_shelf_stands_clear_and_fills_up() -> String:
	return await _on(func(hub: MoonHub) -> String:
		var drift := hub.drift
		var said: String = _belt._stands_in_rack(hub)
		if said != "":
			return said
		_belt._stand_by(hub, MoonHub.SHELF_AT, Vector3(0.4, 0.1, 1.6))
		if hub._nearby_pick() != drift.rack_click:
			return "The key does not find the shelf."
		_belt._press()
		if not hub._hint.text.begins_with(DriftFinds.word("rack_none", ICE)) or not "6 bubbles" in hub._hint.text:
			return "An empty shelf says: %s" % hub._hint.text
		GameState.action_counts[ME] = { "drift_snow_globe": 1, "drift_gray_stone": 4 }
		GameState.action_counts[PAL] = { "drift_soup_tin": 1 }
		_belt._run(drift, 0.6)
		var kept: Array = drift._rack.find_children("Kept_*", "", false, false).map(func(node: Node) -> String: return String(node.name))
		if kept != ["Kept_snow_globe"]:
			return "On the shelf: %s" % [kept]
		for kind: String in DriftFinds.kinds(ICE):
			GameState.action_counts[ME]["drift_" + kind] = 1
		GameState.belt_finds_taken = { "day": DAY, "ids": range(6).map(func(i: int) -> String: return "outer_moons:%d" % i) }
		var full := DriftFinds.rack_text(GameState, ICE, ME)
		return "" if full == "%s %s" % [DriftFinds.word("rack_all", ICE).format({"all": 10}), DriftFinds.word("left_none", ICE)] else "A full shelf says: %s" % full)


func test_a_guests_screen_follows_the_hosts_bubbles() -> String:
	return await _belt._as_guest(func(hub: MoonHub, host: RefCounted) -> String:
		var drift := hub.drift
		_belt._run(drift, 0.1)
		await _tree().process_frame
		var theirs := drift.lumps[3]
		GameState.belt_finds_taken = { "day": DAY, "ids": [theirs.id] }
		GameState.belt_finds_changed.emit()
		_belt._run(drift, 0.1)
		await _tree().process_frame
		if theirs.root.visible or theirs.click.enabled or _solid(theirs):
			return "The host's bubble stays on the guest's screen."
		var own := drift.lumps[1]
		_belt._stand_by(hub, own.home, Vector3(1.2, 0.1, 0))
		_belt._press()
		if host.asked != [[own.id, DAY]] or not own.mine or own.show_s >= 0.0:
			return "The guest does not wait for the host: %s" % [host.asked]
		host.reply.emit(DriftFinds.word("gone", ICE))
		if own.show_s >= 0.0 or hub._busy or hub._hint.text != DriftFinds.word("gone", ICE):
			return "The host's no: %s" % hub._hint.text
		_belt._press()
		host.reply.emit("")
		if own.show_s < 0.0:
			return "The host's yes shows nothing."
		_belt._run(drift, 4.0)
		return "" if not own.root.visible and hub._hint.text == DriftFinds.line(own.kind, true, ICE) else "After the show: %s" % hub._hint.text, ICE)
