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
	return _check_kinds(BELT, Art.find)


func _check_kinds(place: String, find: Callable) -> String:
	var shelf := Node3D.new()
	for kind: String in DriftFinds.kinds(place):
		var spec := DriftFinds.spec(kind)
		var line := DriftFinds.line(kind, true, place)
		if line.length() > 200 or spec.line.length() > 110 or "{" in line or "—" in line:
			return "%s: %d letters: %s" % [kind, line.length(), line]
		if TradeRules.good_name(spec.good) in ["", spec.good]:
			return "%s gives nothing that has a name." % kind
		var source: Dictionary = DataManager.get_record(&"skills", DriftFinds.SOURCE + kind, "xp_sources")
		if source.get("skill") != "scavenging" or source.xp < 4:
			return "%s teaches nothing." % kind
		var look: MeshInstance3D = find.call(shelf, kind)
		var box := look.mesh.get_aabb()
		if box.size.length() < 0.8 or box.size.length() > 1.9 or absf(box.position.x + box.size.x * 0.5) > 0.16:
			return "%s is %s at %s." % [kind, box.size, box.position]
	shelf.free()
	for key: String in DataManager.get_value(DriftFinds.TABLE, "words"):
		var say := DriftFinds.word(key, place)
		if "—" in say or say.length() > 160 or (key.ends_with("verb") and say.length() > 24):
			return "Too long or odd: %s" % say
	return ""


# --- The host ---------------------------------------------------------------------

func _trip(place: String = BELT) -> Dictionary:
	var trip: Dictionary = { "moon": place, "ends_at": DAY + 3.0 }
	# Hullabaloo is a day trip.
	return trip.merged({ "expedition": true }) if Shuttle.is_long_haul(place) else trip


func _farm(place: String = BELT) -> State:
	var farm := State.new()
	farm.world_seed = 77
	farm.local_player_id = ME
	for who: String in [ME, PAL]:
		farm.player_places[who] = [place, 0]
		farm.shuttle_trips[who] = _trip(place)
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
				["asteroid_belt", DAY], ["ceres:0", DAY], ["", DAY], ["asteroid_belt:0:1", DAY]]:
			if farm.grab_drifter(bad[0], bad[1], ME) != words.moved:
				return "%s was there to grab." % [bad]
		for away: Callable in [func() -> void: farm.player_places[ME] = ["farm", 0], func() -> void: farm.player_places[ME] = [BELT, 1],
				func() -> void: farm.shuttle_trips.erase(ME)]:
			away.call()
			if farm.grab_drifter("asteroid_belt:0", DAY, ME) != words.closer:
				return "Grabbed from somewhere else."
			farm.player_places[ME] = [BELT, 0]
			farm.shuttle_trips[ME] = _trip()
		if farm.grab_drifter("phobos:0", DAY, ME) != words.closer:
			return "Grabbed from the next station."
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
		for bad: Variant in [[], { "day": DAY }, { "day": -1, "ids": [] }, { "day": "1", "ids": [] }, { "day": DAY, "ids": ["asteroid_belt:40"] },
				{ "day": DAY, "ids": ["asteroid_belt:1", "asteroid_belt:1"] }, { "day": DAY, "ids": [3] }, { "day": DAY, "ids": [], "more": 1 }]:
			old.belt_finds_taken = bad
			if not farm.farm_from_dict(old).contains("belt_finds_taken"):
				return "Loaded %s." % [bad]
		# A save from a time when a day had more lumps.
		old.belt_finds_taken = { "day": DAY, "ids": ["asteroid_belt:39", "asteroid_belt:2"] }
		if DriftFinds.per_day(BELT) > DriftFinds.MOST_A_DAY or farm.farm_from_dict(old) != "" or DriftFinds.left(farm, BELT) != 7:
			return "With fewer lumps a day, an older save no longer loads."
		if farm.farm_from_dict(book) != "":
			return "The good save no longer loads."
		GameClock.elapsed_days = DAY + 0.2
		if not farm.farm_to_dict().belt_finds_taken.is_empty() or DriftFinds.left(farm, BELT) != 8 or farm.grab_drifter("asteroid_belt:3", DAY + 1, ME) != "":
			return "Yesterday's lumps are in the way."
		farm.free()
		return "")


# --- At the outpost ---------------------------------------------------------------

## Where each place with small finds is.
const SCENES: Dictionary[String, String] = {
	BELT: SceneSwitcher.BELT_SCENE, Shuttle.OUTER_MOONS: SceneSwitcher.MOON_HUB_SCENE, Shuttle.HULLABALOO: SceneSwitcher.HULLABALOO_SCENE,
	Shuttle.PHOBOS: SceneSwitcher.PHOBOS_SCENE, Shuttle.DEIMOS: SceneSwitcher.DEIMOS_SCENE,
}


## The finds of a hub. Those of the two moons of Mars have another name, for a claim at the belt is built on the same class.
func _field(hub: PhobosHub) -> DriftField:
	return hub.finds if hub.finds != null else hub.get("drift")


## Runs `body(hub)` with this player at the belt outpost, Frostline or Hullabaloo, and puts everything back.
func _on(body: Callable, world_seed: int = GameState.world_seed, place: String = BELT, day: int = DAY) -> String:
	var picking: bool = _tree().root.physics_object_picking
	var trips: Dictionary = GameState.shuttle_trips.duplicate(true)
	var taken: Dictionary = GameState.belt_finds_taken.duplicate(true)
	var counts: Dictionary = GameState.action_counts.duplicate(true)
	var calm: bool = GameSettings.reduced_effects()
	var problem: String = await StateHelper.new()._with_state(func() -> String:
		GameState.local_player_id = ME
		GameState.belt_finds_taken = {}
		GameState.action_counts = {}
		GameState.world_seed = world_seed
		GameClock.elapsed_days = day - 0.8
		GameState.shuttle_trips = { ME: _trip(place) }
		GameState.player_places[ME] = [place, 0]
		var hub := (load(SCENES[place]) as PackedScene).instantiate() as PhobosHub
		hub.change_scene = func(_path: String) -> void: pass
		_tree().root.add_child(hub)
		if _field(hub) != null:
			_field(hub).set_process(false)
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


func _stand_by(hub: PhobosHub, at: Vector3, off: Vector3) -> void:
	hub.walker.global_position = at + off
	hub.walker.velocity = Vector3.ZERO
	# The mouse lies in a corner of the window, and something there may be one to click on.
	Clickable.hovered = null


func _run(drift: DriftField, seconds: float) -> void:
	for i: int in roundi(seconds / 0.05):
		drift._process(0.05)


## A day with room for only two of them.
class Crowded extends DriftField:
	func spots_on(on_day: int, free: Callable) -> Array[Vector2]:
		return super(on_day, free).slice(0, 2)


func test_fewer_places_than_finds_leaves_the_rest_away() -> String:
	return await _on(func(hub: PhobosHub) -> String:
		var drift := Crowded.new(hub, BELT, Vector3(0, 0, 0))
		drift.settle()
		drift.scatter()
		drift.set_process(false)
		var said: String = ""
		for i: int in drift.lumps.size():
			var lump := drift.lumps[i]
			var here: bool = i < 2
			if lump.root.visible != here or lump.click.enabled != here:
				said = "Lump %d is %s." % [i, "shown" if lump.root.visible else "away"]
		drift.refresh()
		if said == "" and drift.lumps.size() > 2 and drift.lumps[2].root.visible:
			said = "A refresh brought back a lump that has no place."
		GameState.belt_finds_changed.disconnect(drift.refresh)
		GameState.farm_loaded.disconnect(drift.lay_out)
		return said)


func test_lumps_float_where_one_can_walk() -> String:
	return await _on(func(hub: BeltHub) -> String:
		return await _check_spots(hub, 8))


func _check_spots(hub: PhobosHub, many: int) -> String:
	var drift := _field(hub)
	var place := drift.place
	await _tree().physics_frame
	await _tree().physics_frame
	var space := hub.get_world_3d().direct_space_state
	var to_camera := hub.get_viewport().get_camera_3d().global_basis.z
	# Every spot a lump could ever take is clear of solid things and in sight of the camera.
	var bad: Array[String] = []
	var open: int = 0
	var here := drift.free_ground()
	var reach := ceili(drift._field_m() * 2.0)
	for x: int in range(-reach, reach + 1):
		for z: int in range(-reach, reach + 1):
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
		var free := drift.free_ground()
		for day: int in 25:
			var spots := drift.spots_on(day, free)
			if spots.size() != many or spots != drift.spots_on(day, free):
				return "Farm %d, day %d has %d places." % [world_seed, day, spots.size()]
			for at: Vector2 in spots:
				for other: Vector2 in spots:
					if other != at and other.distance_to(at) < 2.6:
						return "Two lumps in one place, farm %d day %d: %s." % [world_seed, day, at.distance_to(other)]
	return ""


## The trail goes round what always stands here. The day's finds are somewhere else tomorrow, so it does not see them.
func test_the_trail_is_the_same_on_every_day() -> String:
	return await _check_trail(BELT)


func _check_trail(place: String) -> String:
	var trails: Array[Array] = []
	var homes: Dictionary = {}
	for day: int in [DAY, DAY + 1, DAY + 9]:
		var problem: String = await _on(func(hub: PhobosHub) -> String:
			trails.append(hub.get_node("ZoneTrail").get_meta(ZoneTrail.PLACED_META))
			homes[_field(hub).lumps[0].home] = true
			return "", 4242, place, day)
		if problem != "":
			return problem
	if homes.size() != 3 or trails[0].is_empty():
		return "The days are all the same, or there is no trail."
	return "" if trails[0] == trails[1] and trails[0] == trails[2] else "The trail depends on the day the hub was built."


func test_the_next_day_s_lump_has_its_shadow_again() -> String:
	return await _on(func(hub: BeltHub) -> String:
		return _check_shadow(hub))


func _check_shadow(hub: BeltHub) -> String:
	var lump := hub.drift.lumps[0]
	_stand_by(hub, lump.home, Vector3(1.2, 0.1, 0.9))
	hub.drift.grab(lump)
	if lump.show_s < 0.0 or lump.shadow.visible:
		return "It is not picked up, or its shadow stayed."
	_run(hub.drift, 6.0)
	GameClock.elapsed_days += 1.0
	hub.drift.lay_out()
	return "" if lump.root.visible and lump.shadow.visible else "The next day's find has no shadow."


## Every place of many days, for a few farms, is on the deck, and one can walk from the dock to within reach of it.
func test_one_can_walk_to_every_lump_of_every_day() -> String:
	return await _on(func(hub: BeltHub) -> String:
		return await _check_walk(hub))


func _check_walk(hub: PhobosHub, from: Vector3 = BeltHub.DOCK_ARRIVE_AT) -> String:
	var drift := _field(hub)
	await _tree().physics_frame
	await _tree().physics_frame
	var space := hub.get_world_3d().direct_space_state
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = SphereShape3D.new()
	ask.shape.radius = 0.4
	ask.collision_mask = 1
	ask.exclude = [hub.walker.get_rid()]
	for lump: DriftField.Lump in drift.lumps: # today's own solid ones are not in the way of another day's
		var solid := lump.root.get_node_or_null("Solid") as CollisionObject3D
		if solid != null:
			ask.exclude = ask.exclude + [solid.get_rid()]
	var start := Vector2i(roundi(from.x * 2.0), roundi(from.z * 2.0))
	var seen: Dictionary[Vector2i, bool] = { start: true }
	var open: Array[Vector2i] = [start]
	while not open.is_empty():
		var cell: Vector2i = open.pop_back()
		for way: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]:
			var next := cell + way
			if seen.has(next) or maxi(absi(next.x), absi(next.y)) > 60:
				continue
			ask.transform.origin = Vector3(next.x * 0.5, 0.7, next.y * 0.5)
			if not space.intersect_shape(ask, 1).is_empty():
				continue
			var down := PhysicsRayQueryParameters3D.create(ask.transform.origin, ask.transform.origin + Vector3.DOWN * 1.2, 1, ask.exclude)
			if space.intersect_ray(down).is_empty():
				continue
			seen[next] = true
			open.append(next)
	if seen.size() < 2000:
		return "There is too little room to walk: %d cells." % seen.size()
	var free := drift.free_ground()
	var bad: Dictionary = {}
	for world_seed: int in [1, 77, 40312, 9000001]:
		for day: int in 120:
			for at: Vector2 in DriftFinds.spots(world_seed, drift.place, day, drift._field_m(), DriftField.APART_M, free):
				var middle := Vector2i(roundi(at.x * 2.0), roundi(at.y * 2.0))
				# Room all round it: the cell it is on, and the ones a meter off on every side.
				for off: Vector2i in [Vector2i.ZERO, Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2)]:
					if not seen.has(middle + off):
						bad[at] = true
	return "" if bad.is_empty() else "%d places can't be walked to, or stand in a wall or over the edge: %s" % [bad.size(), str(bad.keys().slice(0, 12))]


## Billboards, arches and signs are not solid, so what one of them hides is only found by looking at the models themselves.
func _check_seen(hub: PhobosHub, least: int) -> String:
	var drift := _field(hub)
	var faces := PackedVector3Array()
	for mesh: MeshInstance3D in hub.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null:
			continue
		var box := mesh.global_transform * mesh.get_aabb()
		if (drift.is_ancestor_of(mesh) and not drift._rack.is_ancestor_of(mesh)) or hub.walker.is_ancestor_of(mesh) or not mesh.is_visible_in_tree() \
				or box.end.y < 1.3 or box.size.x > 50.0 or box.position.length() > 70.0:
			continue
		faces.append_array(mesh.global_transform * mesh.mesh.get_faces())
	if faces.size() < 10000:
		return "Only %d corners were looked at." % faces.size()
	var body := StaticBody3D.new()
	body.collision_layer = 1 << 20
	var solid := CollisionShape3D.new()
	solid.shape = ConcavePolygonShape3D.new()
	solid.shape.backface_collision = true
	solid.shape.set_faces(faces)
	body.add_child(solid)
	hub.add_child(body)
	await _tree().physics_frame
	await _tree().physics_frame
	var space := hub.get_world_3d().direct_space_state
	var camera := hub.get_viewport().get_camera_3d().global_basis
	var free := drift.free_ground()
	var bad: Array[String] = []
	var looked: int = 0
	for x: int in range(-56, 57):
		for z: int in range(-56, 57):
			var at := Vector2(x, z) * 0.5
			if not free.call(at):
				continue
			looked += 1
			var hidden: int = 0
			for off: float in [-0.4, 0.0, 0.4]:
				var from := Vector3(at.x, 1.1, at.y) + camera.x * off
				hidden += int(not space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + camera.z * 60.0, 1 << 20)).is_empty())
			if hidden > 1:
				bad.append("%.1f, %.1f" % [at.x, at.y])
	return "" if bad.is_empty() and looked > least else "%d of %d are hidden: %s" % [bad.size(), looked, "; ".join(bad.slice(0, 200))]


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


## The belt has three outlines of pits. With each, nothing stands in the rack.
func test_the_rack_stands_clear_of_pits_rocks_and_props() -> String:
	var seeds: Dictionary = {}
	for world_seed: int in range(1, 60):
		seeds[MoonPlans.variant(BELT, world_seed)] = world_seed
	if seeds.size() != MoonPlans.PLANS:
		return "Not every outline is looked at."
	for world_seed: int in seeds.values():
		var said: String = await _on(func(hub: BeltHub) -> String:
			var at := BeltHub.RACK_AT
			for pit: Vector3 in MoonPlans.craters(BELT, world_seed):
				if Vector2(pit.x - at.x, pit.y - at.z).length() < pit.z + MoonPlans.RIM_REACH_M + 2.0:
					return "A pit at %s." % pit
			for rock: Dictionary in BeltHub.deck_rocks(MoonPlans.craters(BELT, world_seed)):
				if Vector2(rock.at.x - at.x, rock.at.z - at.z).length() < rock.wide * 0.5 + 2.0:
					return "A rock at %s." % rock.at
			return _stands_in_rack(hub), world_seed)
		if said != "":
			return "Farm %d: %s" % [world_seed, said]
	return ""


## What stands in the rack or right against it, or "" for nothing.
func _stands_in_rack(hub: PhobosHub) -> String:
	var rack: Node3D = _field(hub)._rack
	var frame: MeshInstance3D = rack.get_node("Frame")
	var box := (frame.global_transform * frame.get_aabb()).grow(0.2)
	var looked: int = 0
	for mesh: MeshInstance3D in hub.find_children("*", "MeshInstance3D", true, false):
		var other := mesh.global_transform * mesh.get_aabb()
		# The ground reaches under everything, and the sky is round everything.
		if rack.is_ancestor_of(mesh) or mesh.get_viewport() != hub.get_viewport() or hub.camera.is_ancestor_of(mesh) or hub.walker.is_ancestor_of(mesh) or other.end.y < 0.25 or other.size.x > 20.0:
			continue
		looked += 1
		if not box.intersects(other):
			continue
		var corners := mesh.mesh.get_faces()
		for i: int in range(0, corners.size(), 3):
			var face := AABB(mesh.global_transform * corners[i], Vector3.ZERO)
			face = face.expand(mesh.global_transform * corners[i + 1]).expand(mesh.global_transform * corners[i + 2])
			if box.intersects(face):
				return "%s stands in the rack." % hub.get_path_to(mesh)
	return "" if looked > 30 else "Only %d things were looked at." % looked


# --- A guest's screen --------------------------------------------------------------

## Runs `body` (hub, the host) as a guest of a host who answers when the test says so: `host.asked` holds the grabs
## that went out, and `host.reply` gives an answer, null for one that got lost.
func _as_guest(body: Callable, place: String = BELT) -> String:
	var guest: bool = FarmCommands.guest
	var remote: Callable = FarmCommands.remote
	var host := Host.new()
	var said: String = await _on(func(hub: PhobosHub) -> String:
		FarmCommands.guest = true
		FarmCommands.remote = host.answer
		var told: String = await body.call(hub, host)
		host.reply.emit(null)
		FarmCommands.guest = guest
		FarmCommands.remote = remote
		return told, GameState.world_seed, place)
	return said


class Host extends RefCounted:
	signal reply(said: Variant)
	var asked: Array = []

	func answer(action: StringName, arguments: Array) -> Variant:
		if action != &"grab_drifter":
			return ""
		asked.append(arguments)
		return await reply


func test_a_guests_screen_follows_the_hosts_lumps() -> String:
	return await _as_guest(func(hub: BeltHub, host: Host) -> String:
		var drift := hub.drift
		var lump := drift.lumps[3]
		GameState.belt_finds_taken = { "day": DAY, "ids": [lump.id] }
		GameState.belt_finds_changed.emit()
		if lump.root.visible or lump.click.enabled or hub.drift.find_children("DustPuff*", "", false, false).is_empty():
			return "The host's lump stays on the guest's screen."
		if drift.lumps.filter(func(l: DriftField.Lump) -> bool: return l.root.visible and l.click.enabled).size() != 7:
			return "More than one is gone."
		var own := drift.lumps[1]
		_stand_by(hub, own.home, Vector3(1.2, 0.1, 0))
		_press()
		if host.asked != [[own.id, DAY]] or not own.mine or own.show_s >= 0.0 or hub._hint.text == DriftFinds.line(own.kind, true):
			return "The guest does not wait for the host: %s" % [host.asked]
		host.reply.emit("")
		if own.show_s < 0.0 or hub._busy:
			return "The host's yes shows nothing."
		_run(drift, 4.0)
		if own.root.visible or hub._hint.text != DriftFinds.line(own.kind, true):
			return "After the show: %s" % hub._hint.text
		GameClock.elapsed_days = DAY + 0.2
		drift._process(0.05)
		var deal := DriftFinds.deal(GameState.world_seed, BELT, DAY + 1)
		for i: int in drift.lumps.size():
			var other := drift.lumps[i]
			if not other.root.visible or not other.click.enabled or other.kind != deal[i]:
				return "In the morning %s is not there." % other.id
		return "")


func test_a_guest_hears_the_answer_when_the_day_ends_first() -> String:
	return await _as_guest(func(hub: BeltHub, host: Host) -> String:
		var drift := hub.drift
		# What the host answers on the new day, and what the guest then reads. A lost answer is null.
		for answer: Variant in ["", DriftFinds.word("gone"), null]:
			GameClock.elapsed_days = DAY - 0.8
			drift.lay_out()
			var at: int = 0
			while drift.lumps[at].kind == DriftFinds.deal(GameState.world_seed, BELT, DAY + 1)[at]:
				at += 1
			var lump := drift.lumps[at]
			var read := DriftFinds.line(lump.kind, true) if answer == "" else str(answer) if answer != null else FarmCommands.MAYBE_DONE_TEXT
			_stand_by(hub, lump.home, Vector3(1.2, 0.1, 0))
			drift.grab(lump)
			GameClock.elapsed_days = DAY + 0.2
			drift._process(0.05)
			hub._hint.text = ""
			host.reply.emit(answer)
			if hub._hint.text != read:
				return "After %s they read: %s" % [answer, hub._hint.text]
			if hub._busy or lump.mine or lump.show_s >= 0.0 or not lump.root.visible or not lump.click.enabled:
				return "After %s the new day's lump is not to be had." % [answer]
		return "")


func test_a_lost_answer_gives_the_guest_the_lump_back() -> String:
	return await _as_guest(func(hub: BeltHub, host: Host) -> String:
		var lump := hub.drift.lumps[0]
		_stand_by(hub, lump.home, Vector3(1.2, 0.1, 0))
		hub.drift.grab(lump)
		host.reply.emit(null)
		if hub._busy or lump.mine or not lump.click.enabled or hub._hint.text != FarmCommands.MAYBE_DONE_TEXT:
			return "It hangs: %s" % hub._hint.text
		# The host had done it after all, and the news comes late.
		GameState.belt_finds_taken = { "day": DAY, "ids": [lump.id] }
		GameState.belt_finds_changed.emit()
		return "It is still there." if lump.root.visible or lump.click.enabled else "")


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
