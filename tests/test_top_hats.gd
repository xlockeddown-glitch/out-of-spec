extends RefCounted
## Hullabaloo's top hats (TopHatField): the belt's daily finds in another coat, so what is the same there is checked in
## test_drift_finds.gd, and here what is their own: the kinds, the ground they stand on, the hat and the shelf.

const Belt: GDScript = preload("res://tests/test_drift_finds.gd")
const Town: GDScript = preload("res://tests/test_hullabaloo_town.gd")
const State := preload("res://scripts/autoload/GameState.gd")
const Look: GDScript = preload("res://scripts/world/top_hat_models.gd")
const ME: String = "player_1"
const PAL: String = "player_2"
const TOWN: String = Shuttle.HULLABALOO
const DAY: int = 65

var _belt: RefCounted = Belt.new()


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _on(body: Callable, world_seed: int = GameState.world_seed) -> String:
	return await _belt._on(body, world_seed, TOWN)


func _solid(lump: DriftField.Lump) -> bool:
	return not lump.solid.disabled


func test_every_kind_has_its_words_its_good_and_its_look() -> String:
	var said: String = _belt._check_kinds(TOWN, Look.find)
	if said != "":
		return said
	for kind: String in DriftFinds.kinds(TOWN):
		if kind in DriftFinds.kinds(Shuttle.BELT) or kind in DriftFinds.kinds(Shuttle.OUTER_MOONS):
			return "%s is found somewhere else already." % kind
	return ""


func test_a_day_deals_six_different_ones_and_every_kind_comes_up() -> String:
	var seen: Dictionary = {}
	for day: int in 60:
		var deal := DriftFinds.deal(77, TOWN, day)
		if deal.size() != 6 or deal != DriftFinds.deal(77, TOWN, day):
			return "Day %d deals %s." % [day, deal]
		for kind: String in deal:
			seen[kind] = true
			if deal.count(kind) > 1:
				return "Day %d has two of %s." % [day, kind]
	return "" if seen.size() == DriftFinds.kinds(TOWN).size() else "In sixty days only %s come up." % [seen.keys()]


func test_the_host_gives_each_hat_once_and_saves_it() -> String:
	return _belt._with_day(func() -> String:
		var farm: State = _belt._farm(TOWN)
		var say := func(key: String) -> String: return DriftFinds.word(key, TOWN)
		if farm.grab_drifter("hullabaloo:0", DAY - 1, ME) != say.call("moved") or farm.grab_drifter("hullabaloo:6", DAY, ME) != say.call("moved"):
			return "A hat that is not there was lifted."
		if farm.grab_drifter("outer_moons:0", DAY, ME) != DriftFinds.word("closer", Shuttle.OUTER_MOONS):
			return "A bubble at Frostline was popped from Hullabaloo."
		var deal := DriftFinds.deal(77, TOWN, DAY)
		for i: int in 6:
			var good: String = DriftFinds.spec(deal[i]).good
			var stock := TradeRules.stock(farm, good)
			var who: String = ME if i % 2 == 0 else PAL
			if farm.grab_drifter("hullabaloo:%d" % i, DAY, who) != "" or TradeRules.stock(farm, good) != stock + 1 or not deal[i] in DriftFinds.found(farm, TOWN, who):
				return "Hat %d gave nothing." % i
			for other: String in [ME, PAL]:
				if farm.grab_drifter("hullabaloo:%d" % i, DAY, other) != say.call("gone"):
					return "Hat %d was lifted twice." % i
		if DriftFinds.left(farm, TOWN) != 0 or DriftFinds.left(farm, Shuttle.BELT) != 8 or DriftFinds.left(farm, Shuttle.OUTER_MOONS) != 6:
			return "The three places are mixed up."
		var book: Dictionary = farm.farm_to_dict()
		farm.belt_finds_taken = {}
		if farm.farm_from_dict(book) != "" or DriftFinds.left(farm, TOWN) != 0:
			return "A save does not bring it back."
		farm.free()
		return "")


## Every spot a hat could ever take is clear of solid things and in sight, one can walk there, and nothing else with a
## key is so near that a hat is in its way.
func test_hats_stand_where_one_can_walk_and_see_them() -> String:
	return await _on(func(hub: HullabalooHub) -> String:
		var said: String = await _belt._check_spots(hub, 6)
		if said != "":
			return said
		var town: RefCounted = Town.new()
		var cells: Dictionary[Vector2, bool] = await town._walkable(hub)
		var own: Array = hub.drift.lumps.map(func(lump: DriftField.Lump) -> Clickable: return lump.click)
		var others: Array[Node] = hub.find_children("*", "Area3D", true, false).filter(func(area: Node) -> bool: return area is Clickable and not area in own)
		var routes: Array[PackedVector2Array] = []
		for who: String in DataManager.get_raw(&"town_rounds"):
			var line := PackedVector2Array()
			for stop: Dictionary in TownRounds.stops(who):
				line.append_array(stop.get("via", []).map(TownRounds.point))
				line.append(TownRounds.point(stop.at))
			routes.append(line)
		if routes.size() != 4 or others.size() < 20:
			return "%d people walk about, %d things have a key." % [routes.size(), others.size()]
		var free := hub.drift.free_ground()
		for world_seed: int in [1, 77, 40312, 9000001]:
			for day: int in 60:
				for at: Vector2 in DriftFinds.spots(world_seed, TOWN, day, TopHatField.HAT_FIELD_M, DriftField.APART_M, free):
					var here := TopHatField.flat(at)
					var cell := (here * 2.0).round() * 0.5
					for off: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
						if not cells.has(cell + off):
							return "One can't walk round a hat at %s." % here
					for other: Node3D in others:
						if at.distance_to(Vector2(other.global_position.x, other.global_position.z)) < DriftField.REACH_M + 0.5:
							return "A hat at %s is next to %s." % [here, other.name]
					for line: PackedVector2Array in routes:
						for i: int in range(1, line.size()):
							if here.distance_to(Geometry2D.get_closest_point_to_segment(here, line[i - 1], line[i])) < 1.5:
								return "Somebody walks into a hat at %s." % here
		return "")


## Billboards, arches and signs are not solid, so a hat behind one is only found by looking at the models themselves.
func test_no_hat_is_hidden_behind_a_sign() -> String:
	return await _on(func(hub: HullabalooHub) -> String:
		var faces := PackedVector3Array()
		for mesh: MeshInstance3D in hub.find_children("*", "MeshInstance3D", true, false):
			var box := mesh.global_transform * mesh.get_aabb()
			if hub.drift.is_ancestor_of(mesh) or hub.walker.is_ancestor_of(mesh) or not mesh.is_visible_in_tree() \
					or box.end.y < 1.3 or box.size.x > 50.0 or box.position.length() > 70.0:
				continue
			faces.append_array(mesh.global_transform * mesh.mesh.get_faces())
		if faces.size() < 30000:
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
		var free := hub.drift.free_ground()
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
					bad.append("%.1f, %.1f" % [TopHatField.flat(at).x, TopHatField.flat(at).y])
		return "" if bad.is_empty() and looked > 300 else "%d of %d are hidden: %s" % [bad.size(), looked, "; ".join(bad.slice(0, 200))])


func test_a_hat_is_lifted_with_the_key_the_pad_and_a_finger() -> String:
	return await _on(func(hub: HullabalooHub) -> String:
		var drift := hub.drift
		_belt._run(drift, 0.1)
		await _tree().process_frame
		var n: int = 0
		for way: String in ["key", "pad", "finger", "mouse"]:
			var lump := drift.lumps[n]
			var good: String = DriftFinds.spec(lump.kind).good
			var stock := TradeRules.stock(GameState, good)
			_belt._stand_by(hub, lump.home, Vector3(1.2, 0.1, 0.9))
			if hub._nearby_pick() != lump.click or lump.click.verb != "Lift the hat" or lump.find.visible or not lump.dust.visible or not _solid(lump):
				return "The key does not find hat %d, or one can see what is under it." % n
			if way in ["key", "pad"]:
				_belt._press(way == "pad")
			else:
				lump.click.clicked.emit()
			if lump.show_s < 0.0 or GameState.belt_finds_taken.ids.size() != n + 1 or TradeRules.stock(GameState, good) != stock + 1:
				return "The %s does not lift it." % way
			_belt._run(drift, 0.25)
			if lump.find.visible:
				return "It is off before it wiggled."
			_belt._run(drift, 0.25)
			await _tree().process_frame
			if not lump.dust.visible or not lump.find.visible or hub._hint.text != DriftFinds.line(lump.kind, true, TOWN) or _solid(lump):
				return "Nothing to see with the %s: %s" % [way, hub._hint.text]
			_belt._run(drift, 0.8)
			if lump.dust.visible:
				return "The hat never lands anywhere."
			if lump.body.global_position.distance_to(hub.walker.global_position + Vector3.UP * DriftField.OVER_M) > 0.1:
				return "The find does not come to the walker."
			_belt._run(drift, 2.2)
			if lump.root.visible or lump.click.enabled or hub._nearby_pick() == lump.click:
				return "It is still there after the %s." % way
			n += 1
		return "")


## The board keeps the key from a hat that is further away, and nobody lifts a hat from the zip line.
func test_a_nearer_thing_keeps_the_key() -> String:
	return await _on(func(hub: HullabalooHub) -> String:
		var lump := hub.drift.lumps[0]
		_belt._run(hub.drift, 0.1)
		await _tree().process_frame
		_belt._stand_by(hub, hub.board_click.global_position * Vector3(1, 0, 1), Vector3(0.8, 0.1, 0))
		if hub._keyboard_pick() != hub.board_click:
			return "The key does not find the board."
		lump.home = hub.walker.global_position + Vector3(1.9, 0, 0)
		lump.click.global_position = lump.home
		if hub.drift.pick() != lump.click or hub._keyboard_pick() != hub.board_click or hub._nearby_pick() == lump.click:
			return "The hat takes the key from what is nearer."
		lump.home = hub.walker.global_position + Vector3(0.3, 0, 0)
		lump.click.global_position = lump.home
		if hub._nearby_pick() != lump.click:
			return "The key does not find the hat, which is nearer."
		hub.zip_line.riding = true
		var riding := hub.drift.pick()
		hub.zip_line.riding = false
		return "" if riding == null else "A hat is lifted from the zip line.")


func test_reduced_effects_shows_the_find_without_the_flying_hat() -> String:
	return await _on(func(hub: HullabalooHub) -> String:
		GameSettings.set_reduced_effects(true)
		var drift := hub.drift
		var lump := drift.lumps[0]
		for i: int in 100:
			_belt._run(drift, 0.05)
			if lump.dust.position != Vector3.ZERO or lump.dust.rotation != Vector3.ZERO:
				return "It hops."
		_belt._stand_by(hub, lump.home, Vector3(1.2, 0.1, 0.9))
		drift.grab(lump)
		_belt._run(drift, 0.3)
		if lump.dust.position != Vector3.ZERO:
			return "The hat wiggles."
		_belt._run(drift, 0.3)
		if lump.dust.visible or lump.body.global_position.distance_to(hub.walker.global_position + Vector3.UP * DriftField.OVER_M) > 0.1 or hub._hint.text != DriftFinds.line(lump.kind, true, TOWN):
			return "The find is not over the walker."
		_belt._run(drift, 3.0)
		return "" if not lump.root.visible else "It stays.")


func test_nobody_gets_stuck_in_a_tub_that_was_put_out_overnight() -> String:
	return await _on(func(hub: HullabalooHub) -> String:
		var drift := hub.drift
		var at := drift.spots_on(DAY + 1, drift.free_ground())[2]
		_belt._run(drift, 0.1)
		await _tree().process_frame
		_belt._stand_by(hub, Vector3(at.x, 0, at.y), Vector3(0.2, 0.1, 0))
		GameClock.elapsed_days = DAY + 0.2
		for i: int in 3:
			_belt._run(drift, 0.1)
			await _tree().process_frame
		var lump := drift.lumps[2]
		if lump.home != Vector3(at.x, 0, at.y) or not lump.root.visible:
			return "There is no new hat."
		if _solid(lump) or drift.lumps.filter(_solid).size() != 5:
			return "The walker stands inside a solid tub, or the others are not solid."
		_belt._stand_by(hub, lump.home, Vector3(1.3, 0.1, 0))
		_belt._run(drift, 0.1)
		await _tree().process_frame
		return "" if _solid(lump) else "It never gets solid.")


func test_the_shelf_stands_clear_and_fills_up() -> String:
	return await _on(func(hub: HullabalooHub) -> String:
		var drift := hub.drift
		var said: String = _belt._stands_in_rack(hub)
		if said != "":
			return said
		_belt._stand_by(hub, HullabalooTown.spot(TopHatField.SHELF_AT + Vector2(0.3, -1.5)), Vector3.UP * 0.1)
		if hub._nearby_pick() != drift.rack_click:
			return "The key does not find the shelf."
		_belt._press()
		if not hub._hint.text.begins_with(DriftFinds.word("rack_none", TOWN)) or not "6 hats" in hub._hint.text:
			return "An empty shelf says: %s" % hub._hint.text
		GameState.action_counts[ME] = { "drift_clown_nose": 1, "drift_gray_stone": 4 }
		GameState.action_counts[PAL] = { "drift_pretzel": 1 }
		_belt._run(drift, 0.6)
		var kept: Array = drift._rack.find_children("Kept_*", "", false, false).map(func(node: Node) -> String: return String(node.name))
		if kept != ["Kept_clown_nose"]:
			return "On the shelf: %s" % [kept]
		for kind: String in DriftFinds.kinds(TOWN):
			GameState.action_counts[ME]["drift_" + kind] = 1
		GameState.belt_finds_taken = { "day": DAY, "ids": range(6).map(func(i: int) -> String: return "hullabaloo:%d" % i) }
		var full := DriftFinds.rack_text(GameState, TOWN, ME)
		return "" if full == "%s %s" % [DriftFinds.word("rack_all", TOWN).format({"all": 10}), DriftFinds.word("left_none", TOWN)] else "A full shelf says: %s" % full)


func test_a_guests_screen_follows_the_hosts_hats() -> String:
	return await _belt._as_guest(func(hub: HullabalooHub, host: RefCounted) -> String:
		var drift := hub.drift
		_belt._run(drift, 0.1)
		await _tree().process_frame
		var theirs := drift.lumps[3]
		GameState.belt_finds_taken = { "day": DAY, "ids": [theirs.id] }
		GameState.belt_finds_changed.emit()
		_belt._run(drift, 0.1)
		await _tree().process_frame
		if theirs.root.visible or theirs.click.enabled or _solid(theirs):
			return "The host's hat stays on the guest's screen."
		var own := drift.lumps[1]
		_belt._stand_by(hub, own.home, Vector3(1.2, 0.1, 0))
		_belt._press()
		if host.asked != [[own.id, DAY]] or not own.mine or own.show_s >= 0.0:
			return "The guest does not wait for the host: %s" % [host.asked]
		host.reply.emit(DriftFinds.word("gone", TOWN))
		if own.show_s >= 0.0 or hub._busy or hub._hint.text != DriftFinds.word("gone", TOWN):
			return "The host's no: %s" % hub._hint.text
		_belt._press()
		host.reply.emit("")
		if own.show_s < 0.0:
			return "The host's yes shows nothing."
		_belt._run(drift, 4.0)
		return "" if not own.root.visible and hub._hint.text == DriftFinds.line(own.kind, true, TOWN) else "After the show: %s" % hub._hint.text, TOWN)
