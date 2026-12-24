extends RefCounted
## The modelled props of caves, mines and moon holds (CaveProps): each stands in the space of its old
## box and shows its state by its shape, on a guest's screen too. Without a whole model
## a rounded stand-in of the box's size is drawn.

const DecksTest: GDScript = preload("res://tests/test_phobos_decks_look.gd")
const DEIMOS_HUB: String = "res://scenes/deimos_hub.tscn"
const DEIMOS_DEEP: String = "res://scenes/deimos_deep.tscn"
const SCENE: String = "res://scenes/walk_area.tscn"
const MOST_TRIANGLES: int = 6000
const MOST_BYTES: int = 250 * 1024
const ALL_BYTES: int = 5 * 1024 * 1024
const FLOOR_M: float = 0.03
## No model is read from here.
const NOWHERE: String = "res://nowhere/"
## A handle or a wheel may reach this much past the old box.
const SIZE_SLACK_M: float = 0.10
## Id -> the old box it stands in for, as wide and as deep.
const BOXES: Dictionary[String, Vector2] = {
	"cache_a": Vector2(0.9, 0.6), "cache_b": Vector2(0.9, 0.6), "cache_c": Vector2(0.9, 0.6),
	"lever": Vector2(0.3, 0.3), "valve": Vector2(0.5, 0.5), "plate": Vector2(1.4, 1.4),
	"switch": Vector2(0.3, 0.3), "keypad": Vector2(0.4, 0.2), "jack": Vector2(0.3, 0.3),
	"ladder": Vector2(0.7, 0.15), "air_tank": Vector2(0.6, 0.6), "door": Vector2(2.0, 0.8),
}
const OTHERS: Array[String] = [
	"fan_badge", "breaker", "log", "map_terminal", "heater", "beam_lamp", "mirror", "receiver",
	"drop_ladder", "rungs", "winch", "bridge", "sled", "sled_pad", "crate_a", "crate_b", "crate_c",
	"console", "rubble", "bunk", "bench", "planter", "prop_crate", "dead_lamp", "pump_crate",
	"seal_valve", "heater_crate", "moon_crate", "moon_stock", "moon_cache",
]
## Id -> the states it is shown in. No two of them may look alike.
const STATES: Dictionary[String, Array] = {
	"lever": [0.0, 1.0], "valve": [0.0, 0.25, 0.5, 0.75], "plate": [0.0, 1.0], "switch": [0.0, 1.0],
	"breaker": [0.0, 1.0], "keypad": [0.0, 1.0], "jack": [0.0, 0.2, 0.6, 1.0], "log": [0.0, 1.0],
	"mirror": [0.0, 1.0, 2.0, 3.0], "receiver": [0.0, 1.0], "drop_ladder": [0.0, 1.0],
	"winch": [0.0, 1.0, 2.0], "door": [0.0, 1.0], "moon_crate": [0.0, 1.0],
	"moon_stock": [0.0, 1.0], "moon_cache": [0.0, 1.0],
}
## The bolts on a bulkhead of the deep decks stand this high over its top.
const BOLT_M: float = 0.068
const AREAS: Array[String] = [
	MineCrawl.ID, OlympusCrawl.ID, PolarCrawl.ID, ColonyRuin.ID, "lava_crawl", "ice_crawl",
	"valles_crawl", "aquifer_crawl", "vent_maze",
]


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


## Runs `check` and puts back the models' folder, what was read of them, the saved areas and the player's settings file.
func _with_props(check: Callable) -> String:
	var held: Array = [CaveProps.folder, CaveProps._read.duplicate(), GameSettings.path, GameState.walk_areas,
		WalkAreaScene.area_id, WalkAreaScene.arrive_cell, SceneSwitcher._airlock_pending, FastTravel.pending, _tree().current_scene]
	GameSettings.path = "user://test_cave_props.cfg"
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.reset()
	GameState.walk_areas = {}
	var problem: String = await check.call()
	DirAccess.remove_absolute(GameSettings.path)
	CaveProps.folder = held[0]
	CaveProps._read = held[1]
	GameSettings.path = held[2]
	GameState.walk_areas = held[3]
	WalkAreaScene.area_id = held[4]
	WalkAreaScene.arrive_cell = held[5]
	SceneSwitcher._airlock_pending = held[6]
	FastTravel.pending = held[7]
	_tree().current_scene = held[8]
	Clickable.hovered = null
	GameSettings.reset()
	return problem


## The same with no model to be found, so every prop is a stand-in.
func _without_models(check: Callable) -> String:
	return await _with_props(func() -> String:
		CaveProps.folder = NOWHERE
		return await check.call())


## Model `id` is read as one that lacks its `part`.
func _damage(id: String, part: String) -> void:
	CaveProps.model(id).free()
	var path: String = CaveProps.folder + "cave_%s.glb" % id
	var parts: Dictionary = CaveProps._read[path].duplicate()
	parts.erase(part)
	CaveProps._read[path] = parts


## Runs `check` with the scene of area `id`.
func _in_area(id: String, check: Callable) -> String:
	WalkAreaScene.area_id = id
	WalkAreaScene.arrive_cell = Vector2i(-1, -1)
	var scene: WalkAreaScene = (load(SCENE) as PackedScene).instantiate() as WalkAreaScene
	_tree().root.add_child(scene)
	var problem: String = await check.call(scene)
	scene.free()
	return problem


func _every() -> Array[String]:
	return BOXES.keys() + OTHERS


func _bytes(id: String) -> int:
	return FileAccess.get_file_as_bytes(CaveProps.folder + "cave_%s.glb" % id).size()


## Everything that can be seen of a prop's stance, colors left out.
func _stance(prop: Node3D) -> String:
	var out: String = ""
	for part: Node3D in prop.find_children("*", "Node3D", true, false):
		out += "%s %s %s;" % [part.name, part.visible, part.transform if part.visible else Transform3D()]
	return out


func _art(node: Node3D) -> Node3D:
	return node if CaveProps.is_model(node) else node.get_node_or_null(^"Art") as Node3D


## The area's saved state with every lever pulled.
func _all_pulled(area: WalkArea) -> Dictionary:
	var state := WalkAreaState.new(area)
	var saved: Dictionary = state.to_dict()
	saved["levers"] = area.levers.map(func(one: Dictionary) -> String: return str(one["id"]))
	return saved


func test_every_model_reads_and_keeps_to_its_budget() -> String:
	return await _with_props(func() -> String:
		var bytes: int = 0
		for id: String in _every():
			var prop: Node3D = CaveProps.model(id)
			if prop == null:
				return "cave_%s.glb can't be read, or lacks a part." % id
			var triangles: int = 0
			var problem: String = ""
			for piece: MeshInstance3D in prop.find_children("*", "MeshInstance3D", true, false):
				triangles += piece.mesh.get_faces().size() / 3
				for surface: int in piece.mesh.get_surface_count():
					var paint := piece.mesh.surface_get_material(surface) as StandardMaterial3D
					if paint == null or not paint.vertex_color_use_as_albedo:
						problem = "cave_%s's %s is not painted by its vertices." % [id, piece.name]
			var box: AABB = (prop.get_node(^"Body") as MeshInstance3D).get_aabb()
			prop.free()
			if problem != "":
				return problem
			if triangles > MOST_TRIANGLES or _bytes(id) > MOST_BYTES:
				return "cave_%s has %d triangles in %d bytes." % [id, triangles, _bytes(id)]
			if id != "dead_lamp" and absf(box.position.y) > FLOOR_M:
				return "cave_%s's lowest point is %.3f m off its floor." % [id, box.position.y]
			if BOXES.has(id) and (box.size.x > BOXES[id].x + SIZE_SLACK_M or box.size.z > BOXES[id].y + SIZE_SLACK_M):
				return "cave_%s is %s wide, its old box %s." % [id, Vector2(box.size.x, box.size.z), BOXES[id]]
			bytes += _bytes(id)
		return "" if bytes < ALL_BYTES else "The cave props take %d bytes together." % bytes)


func test_each_state_has_a_shape_of_its_own() -> String:
	return await _with_props(func() -> String:
		for id: String in STATES:
			var seen: Dictionary[String, float] = {}
			for state: float in STATES[id]:
				var prop: Node3D = CaveProps.model(id)
				CaveProps.set_state(prop, state)
				var stance: String = _stance(prop)
				prop.free()
				if seen.has(stance):
					return "%s looks the same in states %s and %s." % [id, seen[stance], state]
				seen[stance] = state
		return "")


func test_one_kind_shares_its_meshes_and_a_place_keeps_its_variant() -> String:
	return await _with_props(func() -> String:
		var one: Node3D = CaveProps.model("lever")
		var two: Node3D = CaveProps.model("lever")
		var shared: bool = (one.get_node(^"Handle") as MeshInstance3D).mesh == (two.get_node(^"Handle") as MeshInstance3D).mesh
		one.free()
		two.free()
		if not shared:
			return "Two levers hold two meshes."
		var kinds: Dictionary[String, bool] = {}
		for x: int in 6:
			kinds[CaveProps.variant("cache", Vector2i(x, 2))] = true
			if CaveProps.variant("cache", Vector2i(x, 2)) != CaveProps.variant("cache", Vector2i(x, 2)):
				return "A cache changed its look where it stands."
		return "" if kinds.size() == 3 else "Six caches in a row show %d looks." % kinds.size())


func test_a_model_that_lacks_a_part_leaves_the_box() -> String:
	return await _with_props(func() -> String:
		_damage("lever", "handle")
		var lever: Node3D = CaveProps.build("lever", Vector3.ZERO, Vector3(0.3, 1.0, 0.3), Color.RED)
		var boxed: bool = not CaveProps.is_model(lever) and lever.get_child_count() == 1
		CaveProps.set_state(lever, 0.0)
		var up: Transform3D = lever.transform
		CaveProps.set_state(lever, 1.0)
		var leans: bool = not lever.transform.is_equal_approx(up)
		lever.free()
		if not boxed:
			return "A lever without its handle is drawn as half a model."
		if not leans:
			return "A pulled lever's box stands as it did."
		CaveProps.folder = NOWHERE
		var old := MeshInstance3D.new()
		var covered: bool = CaveProps.cover(old, "breaker", Vector3.ZERO)
		var drawn: bool = old.layers != 0 and old.get_child_count() == 0
		old.free()
		if covered or not drawn:
			return "An old box went undrawn with no model over it."
		return await _in_area(ColonyRuin.ID, func(scene: WalkAreaScene) -> String:
			for id: String in scene.breaker_nodes:
				if (scene.breaker_nodes[id] as MeshInstance3D).layers == 0:
					return "Breaker %s is not drawn when there are no models." % id
			return ""))


func test_without_models_every_place_draws_stand_ins() -> String:
	return await _without_models(func() -> String:
		for id: String in _every():
			if CaveProps.model(id) != null:
				return "%s has a model from nowhere." % id
			var size := Vector3(0.9, 0.6, 0.4)
			var prop: Node3D = CaveProps.build(id, Vector3(3.0, 0.0, 2.0), size, Color.RED, 1.1)
			var piece := prop.get_child(0) as MeshInstance3D
			var stands: AABB = piece.transform * piece.mesh.get_aabb()
			var rounded: bool = not piece.mesh is BoxMesh
			var at: Vector3 = prop.position
			prop.free()
			if at != Vector3(3.0, 0.0, 2.0) or not stands.is_equal_approx(AABB(Vector3.UP * 1.1 - size / 2.0, size)):
				return "%s's stand-in fills %s at %s." % [id, stands, at]
			if not rounded:
				return "%s's stand-in has hard edges." % id
		for area_id: String in AREAS:
			var problem: String = await _in_area(area_id, func(scene: WalkAreaScene) -> String:
				var found: Array[Node] = scene.find_children("Art", "Node3D", true, false)
				if not found.is_empty():
					return "%s draws %s without models." % [area_id, found[0].get_path()]
				var held: Dictionary = {}
				for shown: Dictionary in [scene.lever_nodes, scene.valve_nodes, scene.bulkhead_nodes, scene.cache_nodes, scene.breaker_nodes, scene.log_nodes]:
					held.merge(shown)
				for puzzle: Dictionary in scene.puzzle_nodes:
					held[puzzle["node"]] = puzzle["node"]
				for id: Variant in held:
					if _drawn(held[id]).is_empty():
						return "%s's %s is not drawn without models." % [area_id, id]
				return "")
			if problem != "":
				return problem
		return "")


func test_every_area_draws_its_things_with_models() -> String:
	return await _with_props(func() -> String:
		for area_id: String in AREAS:
			var problem: String = await _in_area(area_id, func(scene: WalkAreaScene) -> String:
				var held: Dictionary = {}
				for shown: Dictionary in [scene.lever_nodes, scene.valve_nodes, scene.bulkhead_nodes, scene.cache_nodes, scene.breaker_nodes, scene.log_nodes]:
					held.merge(shown)
				for id: String in held:
					if _art(held[id]) == null:
						return "%s's %s is still a box." % [area_id, id]
				for puzzle: Dictionary in scene.puzzle_nodes:
					if _art(puzzle["node"]) == null or not scene.area.doors.any(func(door: Dictionary) -> bool: return door["id"] == puzzle["door"]):
						return "%s has a plate, switch or keypad with no model or no door (%s)." % [area_id, puzzle["door"]]
				for id: String in scene.breaker_nodes:
					var old: MeshInstance3D = scene.breaker_nodes[id]
					if old.layers != 0 or old.material_override == null and old.mesh.surface_get_material(0) == null:
						return "%s's breaker %s is drawn twice, or lost its material." % [area_id, id]
				return "")
			if problem != "":
				return problem
		return "")


## The host sends one area's state; the guest's scene takes it the way the game does.
func test_a_guest_sees_a_lever_pulled_by_another() -> String:
	for whole: bool in [true, false]:
		var problem: String = await (_with_props if whole else _without_models).call(func() -> String:
			return await _in_area(MineCrawl.ID, func(scene: WalkAreaScene) -> String:
				GameSettings.set_reduced_effects(true)
				var sync: Node = (load("res://scripts/autoload/CoopSync.gd") as GDScript).new()
				sync.farm = GameState
				sync._has_farm = true
				var before: Dictionary[String, String] = {}
				for id: String in scene.lever_nodes:
					before[id] = str(scene.lever_nodes[id].transform) + _stance(scene.lever_nodes[id])
				var refused: String = sync._take_walk_area({"id": MineCrawl.ID, "state": _all_pulled(scene.area)})
				sync.free()
				if refused != "" or before.is_empty():
					return "The guest took no lever: " + refused
				for id: String in before:
					if str(scene.lever_nodes[id].transform) + _stance(scene.lever_nodes[id]) == before[id]:
						return "Lever %s stands as it did after the host's word (models %s)." % [id, whole]
				return ""))
		if problem != "":
			return problem
	return ""


func test_a_lever_found_pulled_is_down_at_once_and_a_new_pull_moves() -> String:
	return await _with_props(func() -> String:
		var lever: Node3D = CaveProps.model("lever")
		_tree().root.add_child(lever)
		var handle: Node3D = lever.get_node(^"Handle")
		CaveProps.set_state(lever, 1.0)
		var down: float = handle.rotation.x
		CaveProps.set_state(lever, 0.0)
		var moving: float = handle.rotation.x
		await _tree().create_timer(0.35).timeout
		var up: float = handle.rotation.x
		GameSettings.set_reduced_effects(true)
		CaveProps.set_state(lever, 1.0)
		var snapped_down: float = handle.rotation.x
		lever.free()
		if is_equal_approx(down, up):
			return "The handle never moved."
		if not is_equal_approx(moving, down):
			return "A new pull should turn, not jump."
		return "" if is_equal_approx(snapped_down, down) else "Reduced effects should snap the handle down.")


## The same for a cache that is emptied, a valve that is turned and a pair of switches that is held.
func test_a_guest_sees_a_cache_a_valve_and_a_switch_change() -> String:
	return await _with_props(func() -> String:
		return await _in_area(OlympusCrawl.ID, func(scene: WalkAreaScene) -> String:
			GameSettings.set_reduced_effects(true)
			var switches: Array[Node3D] = []
			for puzzle: Dictionary in scene.puzzle_nodes:
				if _art(puzzle["node"]).get_meta(CaveProps.KIND) == "switch":
					switches.append(puzzle["node"])
			if scene.cache_nodes.is_empty() or scene.valve_nodes.is_empty() or switches.is_empty():
				return "The area lacks a cache, a valve or a switch."
			var before: Dictionary[Node3D, String] = {}
			for prop: Node3D in switches + scene.valve_nodes.values():
				before[prop] = _stance(prop)
			for id: String in scene.cache_nodes:
				if not (scene.cache_nodes[id] as Node3D).visible:
					return "Cache %s is gone before anyone took it." % id
			var saved: Dictionary = WalkAreaState.new(scene.area).to_dict()
			saved["looted"] = scene.cache_nodes.keys()
			saved["solved"] = scene.area.pair_switches.map(func(one: Dictionary) -> String: return str(one["door"]))
			var turned: Dictionary = {}
			for id: String in scene.valve_nodes:
				turned[id] = 1
			saved["valves"] = turned
			var sync: Node = (load("res://scripts/autoload/CoopSync.gd") as GDScript).new()
			sync.farm = GameState
			sync._has_farm = true
			var refused: String = sync._take_walk_area({"id": OlympusCrawl.ID, "state": saved})
			sync.free()
			if refused != "":
				return "The guest took nothing: " + refused
			for id: String in scene.cache_nodes:
				if (scene.cache_nodes[id] as Node3D).visible:
					return "Cache %s still stands after the host's word." % id
			for prop: Node3D in before:
				if _stance(prop) == before[prop]:
					return "A %s stands as it did after the host's word." % _art(prop).get_meta(CaveProps.KIND)
			return ""))


## Runs `check` with a scene of Deimos, its cache opened today or not.
func _on_deimos(path: String, opened: bool, check: Callable) -> String:
	var held: Dictionary = GameState.deimos_cache
	GameState.deimos_cache = {"day": GameClock.get_day_index(), "opened": true} if opened else {}
	var place: Node = (load(path) as PackedScene).instantiate()
	_tree().root.add_child(place)
	var problem: String = await check.call(place)
	place.free()
	GameState.deimos_cache = held
	return problem


## The names of what is drawn of `node` and all below it.
func _drawn(node: Node) -> Array[String]:
	var out: Array[String] = []
	for one: Node in [node] + node.find_children("*", "", true, false):
		var seen := one as MeshInstance3D
		if seen != null and seen.mesh != null and seen.layers != 0 and seen.is_visible_in_tree():
			out.append(str(seen.name))
	return out


func test_the_deimos_cache_is_drawn_once_and_opens() -> String:
	return await _with_props(func() -> String:
		for opened: bool in [false, true]:
			var problem: String = await _on_deimos(DEIMOS_HUB, opened, func(hub: Node) -> String:
				var art := hub.get_node_or_null(^"CacheArt") as Node3D
				if art == null or _drawn(art).is_empty():
					return "The cache has no model."
				if absf(art.get_node(^"Lid").rotation.x - (-1.75 if opened else 0.0)) > 0.01 or art.get_node(^"Inside").visible != opened:
					return "The lid is wrong for a cache with opened %s." % opened
				for old: String in ["CrateA", "CrateB", "CrateC", "CachePadlock", "CacheLidShut", "CacheOpened", "CacheTrim"]:
					if not _drawn(hub.get_node(old)).is_empty():
						return "%s is drawn with the model: %s." % [old, _drawn(hub.get_node(old))]
				if "CacheDress" in _drawn(hub):
					return "The old crates' straps are drawn over the model."
				var shadows: int = 0
				for holder: Node in hub.find_children("CuteBlobShadow", "", true, false):
					if (holder as Node3D).global_position.distance_to(art.global_position) < 2.0:
						shadows += _drawn(holder).size()
				return "" if shadows == 1 else "The cache has %d soft shadows." % shadows)
			if problem != "":
				return problem
		return "")


func test_a_deimos_crate_shows_its_padlock_only_when_locked() -> String:
	return await _with_props(func() -> String:
		return await _on_deimos(DEIMOS_DEEP, false, func(deep: DeimosDeep) -> String:
			if not (true in deep.crate_locked and false in deep.crate_locked):
				return "The deck needs a locked and an unlocked crate."
			for i: int in deep.crate_nodes.size():
				var art: Node3D = _art(deep.crate_nodes[i])
				if art == null:
					return "%s has no model." % deep.crate_nodes[i].name
				if art.get_node(^"Lock").visible != deep.crate_locked[i]:
					return "%s has the wrong padlock (locked %s)." % [deep.crate_nodes[i].name, deep.crate_locked[i]]
			return ""))


func test_without_models_deimos_draws_its_stand_ins() -> String:
	return await _without_models(func() -> String:
		for path: String in [DEIMOS_HUB, DEIMOS_DEEP]:
			var problem: String = await _on_deimos(path, false, func(place: Node) -> String:
				for node: Node in place.find_children("*", "Node3D", true, false):
					if node.has_meta(CaveProps.KIND):
						return "%s is a model." % node.name
				var boxes: Array = (place as DeimosDeep).crate_nodes if place is DeimosDeep \
					else ["CrateA", "CrateB", "CrateC", "CachePadlock", "CacheLidShut"].map(place.get_node)
				for box: Node in boxes:
					if _drawn(box).is_empty():
						return "%s is not drawn." % box.name
				return "" if not boxes.is_empty() else "No boxes.")
			if problem != "":
				return problem
		return "")


## A crate deck of its own, for `world_seed` and `day`, outside the tree.
func _deck(deck: Node3D, world_seed: int, day: int) -> Node3D:
	var held: int = GameState.world_seed
	GameState.world_seed = world_seed
	deck.call(&"_build_deck", day)
	GameState.world_seed = held
	return deck


## Every crate of ten days, `standard` and `stock` telling which kinds should be stand-ins. The lock,
## the size and the click are the crate's own either way.
func _crates_problem(standard: bool, stock: bool) -> String:
	var seen: Dictionary[String, bool] = {}
	for day: int in range(1, 11):
		var deep := _deck(DeimosDeep.new(), 7, day) as DeimosDeep
		var problem: String = ""
		for i: int in deep.crate_nodes.size():
			var kind: String = deep.crate_kinds[i]
			var locked: bool = deep.crate_locked[i]
			seen["%s %s" % [kind == "lost_standard", locked]] = true
			problem = _crate_problem(deep, i, standard if kind == "lost_standard" else stock)
			if problem != "":
				problem = "Day %d, %s (%s, locked %s): %s" % [day, deep.crate_ids[i], kind, locked, problem]
				break
		deep.free()
		if problem != "":
			return problem
	return "" if seen.size() == 4 else "Ten days showed only %s." % [seen.keys()]


func _crate_problem(deep: DeimosDeep, i: int, stand_in: bool) -> String:
	var crate: Node3D = deep.crate_nodes[i]
	var locked: bool = deep.crate_locked[i]
	var art: Node3D = _art(crate)
	if (art == null) != stand_in:
		return "a stand-in is drawn: %s." % (art == null)
	var lock: Node3D = (crate if stand_in else art).get_node_or_null(^"Lock") as Node3D
	if (lock != null and lock.visible) != locked:
		return "the wrong lock is drawn."
	if stand_in:
		var pieces: Array[Node] = crate.find_children("*", "MeshInstance3D", true, false)
		if pieces.size() != (4 if locked else 2):
			return "%d pieces." % pieces.size()
		var fills: AABB = pieces[0].transform * pieces[0].mesh.get_aabb()
		for piece: MeshInstance3D in pieces.slice(0, 2):
			fills = fills.merge(piece.transform * piece.mesh.get_aabb())
			if piece.mesh is BoxMesh:
				return "it has hard edges."
		var standard: bool = deep.crate_kinds[i] == "lost_standard"
		var should := AABB(Vector3(-0.55, 0.0, -0.45), Vector3(1.10, 0.79, 0.90)) if standard \
			else AABB(Vector3(-0.475, 0.0, -0.45), Vector3(1.395, 0.78, 0.90))
		if not fills.is_equal_approx(should):
			return "it fills %s, not %s." % [fills, should]
	var click: Clickable = deep.crate_clicks[i]
	var shape := click.get_child(0) as CollisionShape3D
	if not (shape.shape as BoxShape3D).size.is_equal_approx(Vector3(1.4, 1.1, 1.3)) or shape.disabled \
			or not (click.position + shape.position).is_equal_approx(crate.position + Vector3.UP * 0.55):
		return "its click is %s at %s." % [(shape.shape as BoxShape3D).size, click.position + shape.position]
	return "" if click.hint == DeimosDepth.crate_hint(deep.crate_kinds[i], locked) else "its hint says '%s'." % click.hint


func test_a_deimos_crate_without_a_whole_model_keeps_its_lock_and_size() -> String:
	return await _with_props(func() -> String:
		var problem: String = _crates_problem(false, false)
		if problem != "":
			return "Whole models. " + problem
		_damage("moon_stock", "lock")
		problem = _crates_problem(false, true)
		if problem != "":
			return "Damaged stock. " + problem
		CaveProps._read[CaveProps.folder + "cave_moon_crate.glb"] = {}
		problem = _crates_problem(true, true)
		if problem != "":
			return "Lost standard too. " + problem
		CaveProps.folder = NOWHERE
		problem = _crates_problem(true, true)
		return "" if problem == "" else "No models. " + problem)


## Each deep deck is one shell. Its bulkheads stand their full height, the southern row is cut low,
## and each one stops a walker.
func test_both_deep_decks_keep_their_walls_and_solids() -> String:
	for day: int in [1, 4, 19]:
		for phobos: bool in [true, false]:
			var deck: Node3D = _deck(PhobosDeep.new() if phobos else DeimosDeep.new(), 73, day)
			var problem: String = _deck_problem(deck, PhobosDepth.WALL_HEIGHT_M if phobos else DeimosDepth.WALL_HEIGHT_M, 0.75 if phobos else 0.70)
			deck.free()
			if problem != "":
				return "%s, day %d: %s" % ["Phobos" if phobos else "Deimos", day, problem]
	return ""


func _deck_problem(deck: Node3D, high: float, low: float) -> String:
	var grid: PackedStringArray = deck.get(&"layout_data")["grid"]
	var cell_m: float = PhobosDepth.CELL_M if deck is PhobosDeep else DeimosDepth.CELL_M
	var shells: Array[Node] = deck.find_children("DeckShell*", "MeshInstance3D", true, false)
	if shells.size() != 1 or not shells[0].visible:
		return "%d shells are drawn." % shells.size()
	var middle := Vector2(grid[0].length() - 1, grid.size() - 1) * 0.5
	var tops: Dictionary[Vector2i, float] = {}
	var faces: PackedVector3Array = (shells[0] as MeshInstance3D).mesh.get_faces()
	for i: int in range(0, faces.size(), 3):
		var at: Vector3 = (faces[i] + faces[i + 1] + faces[i + 2]) / 3.0
		var spot := Vector2(at.x, at.z) / cell_m + middle
		var cell := Vector2i(spot.round())
		# The trim of a bulkhead leans a little over the cell beside it.
		if maxf(absf(spot.x - cell.x), absf(spot.y - cell.y)) > 0.4:
			continue
		tops[cell] = maxf(tops.get(cell, 0.0), maxf(faces[i].y, maxf(faces[i + 1].y, faces[i + 2].y)))
	var wide := Vector3(grid[0].length() * cell_m + 2.0, 1.0, grid.size() * cell_m + 2.0)
	var solid: Array[AABB] = [AABB(Vector3(-wide.x / 2.0, -1.0, -wide.z / 2.0), wide)]
	if deck is PhobosDeep:
		# The closed door of the larder is solid too.
		var door := Vector3(0.45, high, cell_m)
		solid.append(AABB(PhobosDepth.cell_to_world(LarderWing.BULKHEAD) - Vector3(door.x, 0.0, door.z) / 2.0, door))
	var drums: int = 0
	for y: int in grid.size():
		for x: int in grid[y].length():
			var cell := Vector2i(x, y)
			var open: bool = grid[y][x] == "."
			if open and tops.get(cell, INF) > 0.1:
				return "The floor of %s is %s m high." % [cell, tops.get(cell, INF)]
			if open or not deck.call(&"_touches_floor", grid, cell):
				continue
			var should: float = (high if y < grid.size() - 1 else low) + BOLT_M
			if absf(tops.get(cell, 0.0) - should) > 0.01:
				return "Bulkhead %s is %s m high, not %s." % [cell, tops.get(cell, 0.0), should]
			var at := Vector3((x - middle.x) * cell_m, 0.0, (y - middle.y) * cell_m)
			solid.append(AABB(at - Vector3(cell_m, 0.0, cell_m) / 2.0, Vector3(cell_m, high, cell_m)))
			drums += int(deck is DeimosDeep and y < grid.size() - 1 and (x + y) % 5 == 0)
	var stored: int = 0
	for piece: MeshInstance3D in deck.find_children("*", "MeshInstance3D", true, false):
		var drum := piece.mesh as CylinderMesh
		stored += int(drum != null and is_equal_approx(drum.height, 0.90) and is_equal_approx(piece.position.y, high + 0.45))
	if stored != drums:
		return "%d drums stand on the bulkheads, not %d." % [stored, drums]
	return DecksTest.new()._colliders(deck, solid)


## A cache or a lever carries a bright mark; what only stands about carries none.
func test_only_things_to_use_are_marked() -> String:
	return await _with_props(func() -> String:
		for id: String in ["cache_a", "cache_b", "cache_c", "lever", "crate_a", "crate_b", "crate_c", "rubble", "bunk", "bench", "planter"]:
			var prop: Node3D = CaveProps.model(id)
			var bright: bool = false
			for piece: MeshInstance3D in prop.find_children("*", "MeshInstance3D", true, false):
				for surface: int in piece.mesh.get_surface_count():
					var paint := piece.mesh.surface_get_material(surface) as BaseMaterial3D
					bright = bright or paint.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED
			prop.free()
			if bright != (id.begins_with("cache") or id == "lever"):
				return "%s is %s." % [id, "marked as a thing to use" if bright else "not marked"]
		return "")
