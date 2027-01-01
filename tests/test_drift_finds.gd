extends RefCounted
## The dusty lumps that float around the belt outpost (DriftFinds, DriftField): what a day deals and where, what the
## host says to a grab, and the grab and the rack as they are played with the key, the pad, the mouse and a finger.

const StateHelper: GDScript = preload("res://tests/test_planboard_kestrel_ui.gd")
const State := preload("res://scripts/autoload/GameState.gd")
const Art := preload("res://scripts/world/drift_find_models.gd")
const ME: String = "player_1"
const PAL: String = "player_2"
const BELT: String = Shuttle.BELT
const DAY: int = 65


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


# --- What a day deals -------------------------------------------------------------

func test_a_day_deals_a_few_of_each_and_every_kind_comes_up() -> String:
	var counts: Dictionary = {}
	var days: Dictionary = {}
	for world_seed: int in [1, 77, 40312, 9000001]:
		for day: int in 60:
			var deal := DriftFinds.deal(world_seed, BELT, day)
			if deal != DriftFinds.deal(world_seed, BELT, day) or deal.size() != DriftFinds.per_day(BELT):
				return "A day is dealt two ways."
			days[deal] = true
			for kind: String in deal:
				counts[kind] = counts.get(kind, 0) + 1
				if deal.count(kind) > 2:
					return "%d of %s in one day." % [deal.count(kind), kind]
	var kinds := DriftFinds.kinds(BELT)
	if counts.size() != kinds.size() or days.size() < 230:
		return "%d kinds on %d different days." % [counts.size(), days.size()]
	# The duck stays a surprise, and nobody waits for it all year: 240 days deal 30 to 140 of them.
	if counts.rubber_duck < 30 or counts.rubber_duck > 140 or counts.gray_stone < counts.rubber_duck * 2:
		return "The duck came %d times, the gray stone %d." % [counts.rubber_duck, counts.gray_stone]
	return ""


func test_every_kind_has_its_words_its_good_and_its_look() -> String:
	var shelf := Node3D.new()
	for kind: String in DriftFinds.kinds(BELT):
		var spec := DriftFinds.spec(kind)
		var line := DriftFinds.line(kind, true)
		if line.length() > 200 or spec.line.length() > 110 or "{" in line or "—" in line:
			return "%s: %d letters: %s" % [kind, line.length(), line]
		if TradeRules.good_name(spec.good) in ["", spec.good]:
			return "%s gives nothing that has a name." % kind
		var source: Dictionary = DataManager.get_record(&"skills", DriftFinds.SOURCE + kind, "xp_sources")
		if source.get("skill") != "scavenging" or source.xp < 4:
			return "%s teaches nothing." % kind
		var look := Art.find(shelf, kind) as MeshInstance3D
		var box := look.mesh.get_aabb()
		if box.size.length() < 0.8 or box.size.length() > 1.9 or absf(box.position.x + box.size.x * 0.5) > 0.16:
			return "%s is %s at %s." % [kind, box.size, box.position]
	shelf.free()
	for key: String in DataManager.get_value(DriftFinds.TABLE, "words"):
		var say := DriftFinds.word(key)
		if "—" in say or say.length() > 160 or (key.ends_with("verb") and say.length() > 24):
			return "Too long or odd: %s" % say
	return ""


# --- The host ---------------------------------------------------------------------

func _trip() -> Dictionary:
	return { "moon": BELT, "ends_at": DAY + 3.0, "expedition": true }


func _farm() -> State:
	var farm := State.new()
	farm.world_seed = 77
	farm.local_player_id = ME
	for who: String in [ME, PAL]:
		farm.player_places[who] = [BELT, 0]
		farm.shuttle_trips[who] = _trip()
	return farm


func _with_day(body: Callable) -> String:
	var was: float = GameClock.elapsed_days
	GameClock.elapsed_days = DAY - 0.8
	var said: String = body.call()
	GameClock.elapsed_days = was
	return said


func test_the_host_gives_each_lump_once() -> String:
	return _with_day(func() -> String:
		var farm := _farm()
		var deal := DriftFinds.deal(77, BELT, DAY)
		var words: Dictionary = DataManager.get_value(DriftFinds.TABLE, "words")
		for bad: Array in [["asteroid_belt:0", DAY - 1], ["asteroid_belt:0", DAY + 1], ["asteroid_belt:8", DAY], ["asteroid_belt:-1", DAY],
				["asteroid_belt", DAY], ["phobos:0", DAY], ["", DAY], ["asteroid_belt:0:1", DAY]]:
			if farm.grab_drifter(bad[0], bad[1], ME) != words.moved:
				return "%s was there to grab." % [bad]
		for away: Callable in [func() -> void: farm.player_places[ME] = ["farm", 0], func() -> void: farm.player_places[ME] = [BELT, 1],
				func() -> void: farm.shuttle_trips.erase(ME)]:
			away.call()
			if farm.grab_drifter("asteroid_belt:0", DAY, ME) != words.closer:
				return "Grabbed from somewhere else."
			farm.player_places[ME] = [BELT, 0]
			farm.shuttle_trips[ME] = _trip()
		if not farm.belt_finds_taken.is_empty() or farm.skill_xp("scavenging", ME) != 0:
			return "A refusal left something behind."
		var xp: int = 0
		for i: int in deal.size():
			var good: String = DriftFinds.spec(deal[i]).good
			var stock := TradeRules.stock(farm, good)
			var who: String = ME if i % 2 == 0 else PAL
			if farm.grab_drifter("asteroid_belt:%d" % i, DAY, who) != "" or TradeRules.stock(farm, good) != stock + 1:
				return "Lump %d was not given." % i
			if who == ME:
				xp += int(DataManager.get_record(&"skills", DriftFinds.SOURCE + deal[i], "xp_sources").xp)
			for other: String in [ME, PAL]:
				if farm.grab_drifter("asteroid_belt:%d" % i, DAY, other) != words.gone:
					return "Lump %d was given twice." % i
			if DriftFinds.left(farm, BELT) != deal.size() - 1 - i or not deal[i] in DriftFinds.found(farm, BELT, who):
				return "Lump %d is not written down." % i
		if farm.skill_xp("scavenging", ME) != xp:
			return "%d XP, not %d." % [farm.skill_xp("scavenging", ME), xp]
		farm.free()
		return "")


func test_a_full_store_leaves_the_lump_where_it_is() -> String:
	return _with_day(func() -> String:
		var farm := _farm()
		var deal := DriftFinds.deal(77, BELT, DAY)
		var i: int = 0
		while DriftFinds.spec(deal[i]).good != "stone":
			i += 1
		farm.stone = 999999
		var said := farm.grab_drifter("asteroid_belt:%d" % i, DAY, ME)
		if said == "" or said != TradeRules.room_problem(farm, "stone", 1) or not farm.belt_finds_taken.is_empty() or farm.skill_xp("scavenging", ME) != 0:
			return "A full store: %s" % said
		farm.free()
		return "")


func test_it_saves_and_old_or_broken_saves_are_told_apart() -> String:
	return _with_day(func() -> String:
		var farm := _farm()
		# The lumps share the day's list with what is picked up in the claims.
		farm.belt_finds_taken = { "day": DAY, "ids": ["d1_f0"] }
		farm.grab_drifter("asteroid_belt:3", DAY, ME)
		var book := farm.farm_to_dict()
		if DriftFinds.left(farm, BELT) != 7:
			return "%d lumps are left, not seven." % DriftFinds.left(farm, BELT)
		if book.belt_finds_taken != { "day": DAY, "ids": ["d1_f0", "asteroid_belt:3"] } or farm.farm_from_dict(book) != "" or farm.belt_finds_taken != book.belt_finds_taken:
			return "It does not come back: %s" % [farm.belt_finds_taken]
		var old := book.duplicate(true)
		old.erase("belt_finds_taken")
		if farm.farm_from_dict(old) != "" or not farm.belt_finds_taken.is_empty():
			return "An old save does not load."
		for bad: Variant in [[], { "day": DAY }, { "day": -1, "ids": [] }, { "day": "1", "ids": [] }, { "day": DAY, "ids": ["asteroid_belt:8"] },
				{ "day": DAY, "ids": ["asteroid_belt:1", "asteroid_belt:1"] }, { "day": DAY, "ids": [3] }, { "day": DAY, "ids": [], "more": 1 }]:
			old.belt_finds_taken = bad
			if not farm.farm_from_dict(old).contains("belt_finds_taken"):
				return "Loaded %s." % [bad]
		if farm.farm_from_dict(book) != "":
			return "The good save no longer loads."
		GameClock.elapsed_days = DAY + 0.2
		if not farm.farm_to_dict().belt_finds_taken.is_empty() or DriftFinds.left(farm, BELT) != 8 or farm.grab_drifter("asteroid_belt:3", DAY + 1, ME) != "":
			return "Yesterday's lumps are in the way."
		farm.free()
		return "")


# --- At the outpost ---------------------------------------------------------------

## Runs `body(hub)` with this player at the belt outpost, and puts everything back.
func _on(body: Callable) -> String:
	var picking: bool = _tree().root.physics_object_picking
	var trips: Dictionary = GameState.shuttle_trips.duplicate(true)
	var taken: Dictionary = GameState.belt_finds_taken.duplicate(true)
	var counts: Dictionary = GameState.action_counts.duplicate(true)
	var calm: bool = GameSettings.reduced_effects()
	var problem: String = await StateHelper.new()._with_state(func() -> String:
		GameState.local_player_id = ME
		GameState.belt_finds_taken = {}
		GameState.action_counts = {}
		GameClock.elapsed_days = DAY - 0.8
		GameState.shuttle_trips = { ME: _trip() }
		GameState.player_places[ME] = [BELT, 0]
		var hub := (load(SceneSwitcher.BELT_SCENE) as PackedScene).instantiate() as BeltHub
		hub.change_scene = func(_path: String) -> void: pass
		_tree().root.add_child(hub)
		hub.drift.set_process(false)
		var said: String = await body.call(hub)
		hub.free()
		return said)
	GameState.shuttle_trips = trips
	GameState.belt_finds_taken = taken
	GameState.action_counts = counts
	CoopWalkers.out.erase(ME)
	GameSettings.set_reduced_effects(calm)
	_tree().root.physics_object_picking = picking
	return problem


func _press(pad: bool = false) -> void:
	var event: InputEvent
	if pad:
		event = InputEventJoypadButton.new()
		event.button_index = JOY_BUTTON_A
	else:
		event = InputEventKey.new()
		event.physical_keycode = KEY_E
		event.keycode = KEY_E
	for down: bool in [true, false]:
		event = event.duplicate()
		event.pressed = down
		_tree().root.push_input(event)


func _stand_by(hub: BeltHub, at: Vector3, off: Vector3) -> void:
	hub.walker.global_position = at + off
	hub.walker.velocity = Vector3.ZERO


func _run(drift: DriftField, seconds: float) -> void:
	for i: int in roundi(seconds / 0.05):
		drift._process(0.05)


func test_lumps_float_where_one_can_walk() -> String:
	return await _on(func(hub: BeltHub) -> String:
		await _tree().physics_frame
		await _tree().physics_frame
		var space := hub.get_world_3d().direct_space_state
		var to_camera := hub.get_viewport().get_camera_3d().global_basis.z
		# Every spot a lump could ever take is clear of solid things and in sight of the camera.
		var bad: Array[String] = []
		var open: int = 0
		var here := hub.free_ground()
		for x: int in range(-38, 39):
			for z: int in range(-38, 39):
				var at := Vector2(x, z) * 0.5
				if not here.call(at):
					continue
				open += 1
				var ask := PhysicsShapeQueryParameters3D.new()
				ask.shape = SphereShape3D.new()
				ask.shape.radius = 0.9
				ask.transform.origin = Vector3(at.x, 1.0, at.y)
				ask.collision_mask = 1
				ask.exclude = [hub.walker.get_rid()]
				var hit := space.intersect_shape(ask, 1)
				var cover := space.intersect_ray(PhysicsRayQueryParameters3D.create(ask.transform.origin, ask.transform.origin + to_camera * 40.0, 1, [hub.walker.get_rid()]))
				if not hit.is_empty():
					bad.append("%s is inside %s" % [at, hub.get_path_to(hit[0].collider)])
				elif not cover.is_empty():
					bad.append("%s is behind %s" % [at, hub.get_path_to(cover.collider)])
		if not bad.is_empty():
			return "%d of %d spots: %s" % [bad.size(), open, "; ".join(bad.slice(0, 40))]
		for world_seed: int in [1, 77, 40312, 9000001]:
			GameState.world_seed = world_seed
			var free := hub.free_ground()
			for day: int in 25:
				var spots := DriftFinds.spots(world_seed, BELT, day, DriftField.FIELD_M, DriftField.APART_M, free)
				if spots.size() != 8 or spots != DriftFinds.spots(world_seed, BELT, day, DriftField.FIELD_M, DriftField.APART_M, free):
					return "Farm %d, day %d has %d places." % [world_seed, day, spots.size()]
				for at: Vector2 in spots:
					for other: Vector2 in spots:
						if other != at and other.distance_to(at) < 2.6:
							return "Two lumps in one place, farm %d day %d: %s." % [world_seed, day, at.distance_to(other)]
		return "")


func test_a_lump_is_grabbed_with_the_key_the_pad_and_a_finger() -> String:
	return await _on(func(hub: BeltHub) -> String:
		var drift := hub.drift
		_stand_by(hub, drift.lumps[0].home, Vector3(2.6, 0.1, 0))
		if hub._nearby_pick() == drift.lumps[0].click:
			return "The key works from far away."
		drift.grab(drift.lumps[0])
		if not GameState.belt_finds_taken.is_empty():
			return "A click from far away was enough."
		var n: int = 0
		for way: String in ["key", "pad", "finger", "mouse"]:
			var lump := drift.lumps[n]
			var good: String = DriftFinds.spec(lump.kind).good
			var stock := TradeRules.stock(GameState, good)
			var is_new: bool = not lump.kind in DriftFinds.found(GameState, BELT, ME)
			_stand_by(hub, lump.home, Vector3(1.2, 0.1, 0.9))
			if hub._nearby_pick() != lump.click or lump.click.verb != "Grab it" or lump.find.visible or not lump.dust.visible:
				return "The key does not find lump %d." % n
			if way in ["key", "pad"]:
				_press(way == "pad")
			else:
				lump.click.clicked.emit()
			if lump.show_s < 0.0 or GameState.belt_finds_taken.ids.size() != n + 1 or TradeRules.stock(GameState, good) != stock + 1:
				return "The %s does not grab it." % way
			drift.grab(lump)
			_run(drift, 0.9)
			if not lump.root.visible or lump.find.visible:
				return "The dust came off too soon."
			_run(drift, 0.3)
			if lump.dust.visible or not lump.find.visible or hub._hint.text != DriftFinds.line(lump.kind, is_new):
				return "Nothing to see with the %s: %s" % [way, hub._hint.text]
			_run(drift, 2.3)
			if lump.root.visible or lump.click.enabled or hub._nearby_pick() == lump.click:
				return "It is still there after the %s." % way
			n += 1
		return "")


func test_a_grab_while_the_hands_are_full_or_too_late_says_so() -> String:
	return await _on(func(hub: BeltHub) -> String:
		var drift := hub.drift
		var i: int = 0
		while DriftFinds.spec(drift.lumps[i].kind).good != "stone":
			i += 1
		var lump := drift.lumps[i]
		_stand_by(hub, lump.home, Vector3(1.2, 0.1, 0))
		var stone: int = GameState.stone
		GameState.stone = 999999
		drift.grab(lump)
		GameState.stone = stone
		if lump.mine or lump.show_s >= 0.0 or not lump.root.visible or not lump.click.enabled or hub._busy:
			return "A full store took the lump away."
		# Somebody else has it: it goes up in dust here.
		GameState.belt_finds_taken = { "day": DAY, "ids": [lump.id] }
		GameState.belt_finds_changed.emit()
		if lump.root.visible or lump.click.enabled or hub._nearby_pick() == lump.click or hub.drift.find_children("DustPuff*", "", false, false).is_empty():
			return "Somebody else's lump stays."
		return "")


func test_a_new_day_brings_new_lumps_even_during_the_show() -> String:
	return await _on(func(hub: BeltHub) -> String:
		var drift := hub.drift
		var lump := drift.lumps[2]
		var before := lump.home
		_stand_by(hub, lump.home, Vector3(1.2, 0.1, 0))
		drift.grab(lump)
		_run(drift, 1.2)
		GameClock.elapsed_days = DAY + 0.2
		drift._process(0.05)
		for other: DriftField.Lump in drift.lumps:
			if not other.root.visible or not other.click.enabled or other.find.visible or not other.dust.visible or not other.body.scale.is_equal_approx(Vector3.ONE):
				return "%s is not back." % other.id
		var deal := DriftFinds.deal(GameState.world_seed, BELT, DAY + 1)
		if lump.home == before or drift.lumps.map(func(l: DriftField.Lump) -> String: return l.kind) != Array(deal):
			return "Yesterday's lumps again."
		drift.grab(lump)
		return "")


func test_the_rack_fills_up_and_counts() -> String:
	return await _on(func(hub: BeltHub) -> String:
		var drift := hub.drift
		var rack: Node3D = drift.get_node("FindsRack")
		_stand_by(hub, rack.position, Vector3(0.4, 0.1, 1.6))
		if hub._nearby_pick() != drift.rack_click:
			return "The key does not find the rack."
		_press()
		if not hub._hint.text.begins_with(DriftFinds.word("rack_none")) or not "8 lumps" in hub._hint.text:
			return "An empty rack says: %s" % hub._hint.text
		GameState.action_counts[ME] = { "drift_rubber_duck": 1, "drift_gray_stone": 4, "forage_stone": 2 }
		GameState.action_counts[PAL] = { "drift_lost_glove": 1 }
		_run(drift, 0.6)
		var kept := rack.get_children().filter(func(node: Node) -> bool: return String(node.name).begins_with("Kept_")).map(func(node: Node) -> String: return String(node.name))
		kept.sort()
		if kept != ["Kept_gray_stone", "Kept_rubber_duck"]:
			return "On the rack: %s" % [kept]
		GameState.belt_finds_taken = { "day": DAY, "ids": ["asteroid_belt:0", "asteroid_belt:1", "asteroid_belt:2", "asteroid_belt:3", "asteroid_belt:4", "asteroid_belt:5", "asteroid_belt:6"] }
		if DriftFinds.rack_text(GameState, BELT, ME) != "You've found 2 of the 10 kinds of things that float around here. There's one lump left to grab today.":
			return DriftFinds.rack_text(GameState, BELT, ME)
		for kind: String in DriftFinds.kinds(BELT):
			GameState.action_counts[ME]["drift_" + kind] = 1
		if not DriftFinds.rack_text(GameState, BELT, ME).begins_with("You've found all 10"):
			return "A full rack says: %s" % DriftFinds.rack_text(GameState, BELT, ME)
		return "")
