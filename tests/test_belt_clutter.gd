extends RefCounted
## The Belt outpost deck's small clutter (ZoneScatter's asteroid_belt): seeded, the same for every
## player, clear of everything a player walks to, and with nothing to bump into.

## Seeds 4, 0 and 2 have the deck's outlines 0, 1 and 2 (test_moon_hub_plans pins them).
const SEEDS: Array[int] = [4, 0, 2, 7, 99, 424242]
const BELT: String = "asteroid_belt"
const MOST: int = 110
const FEWEST: int = 25


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		ZoneScatter.reset()


func _props(world_seed: int) -> Array[Dictionary]:
	return ZoneScatter.zone_props(BELT, 0, world_seed, 0)


func _at(prop: Dictionary) -> Vector2:
	var at: Vector3 = ZoneScatter.world_position(prop, ZoneScatter.MOON_GRID_SIZE)
	return Vector2(at.x, at.z)


## The widest a prop reaches from its middle, at any turn (m).
func _reach(prop: Dictionary) -> float:
	return float(ZoneScatter.half_ticks(prop["kind"], prop["scale_parts"])) / ZoneScatter.PARTS


func _hub(world_seed: int) -> BeltHub:
	GameState.world_seed = world_seed
	var hub := (load(SceneSwitcher.BELT_SCENE) as PackedScene).instantiate() as BeltHub
	(Engine.get_main_loop() as SceneTree).root.add_child(hub)
	return hub


func test_clutter_is_seeded_and_the_same_for_a_guest() -> String:
	var seen: Dictionary = {}
	for world_seed: int in SEEDS:
		var host: Array[Dictionary] = _props(world_seed)
		ZoneScatter.reset()  # a guest rebuilds the weight table from nothing
		if ZoneScatter.zone_props(BELT, 0, world_seed, 9) != host:
			return "Seed %d differs for a guest or on another day" % world_seed
		seen[ZoneScatter.signature(host)] = true
	if seen.size() != SEEDS.size():
		return "Two seeds gave the same clutter"
	return ""


func test_no_farm_has_a_bare_or_a_crowded_deck() -> String:
	for world_seed: int in 300:
		var count: int = _props(world_seed).size()
		if count < FEWEST or count > MOST:
			return "Seed %d has %d props, want %d to %d" % [world_seed, count, FEWEST, MOST]
	return ""


func test_only_the_outpost_deck_gets_clutter() -> String:
	for depth: int in range(1, BeltDepth.MAX_DEPTH + 1):
		if not ZoneScatter.zone_props(BELT, depth, 7, 0).is_empty():
			return "Claim %d got deck clutter" % depth
	if not ZoneScatter.zone_props(Shuttle.OUTER_MOONS, 0, 7, 0).is_empty():
		return "The Outer Moons deck got the Belt's clutter"
	return ""


func test_clutter_keeps_off_everything_a_player_goes_to() -> String:
	var held: int = GameState.world_seed
	var problem: String = ""
	for world_seed: int in SEEDS:
		var hub: BeltHub = _hub(world_seed)
		var routes: Dictionary = ZoneTrailsOpen.routes(ZoneTrailsOpen.survey(hub, BELT, world_seed), BELT)
		var solids: Array[Rect2] = _solids(hub)
		hub.free()
		if solids.size() < 8 or routes.size() != ZoneTrailsOpen.sites(BELT).size():
			problem = "The test found %d solid bodies and %d routes" % [solids.size(), routes.size()]
		for prop: Dictionary in _props(world_seed):
			var why: String = _in_the_way(prop, world_seed, routes, solids)
			if why != "" and problem == "":
				problem = "Seed %d: %s at %s %s" % [world_seed, prop["kind"], _at(prop), why]
	GameState.world_seed = held
	return problem


func _in_the_way(prop: Dictionary, world_seed: int, routes: Dictionary, solids: Array[Rect2]) -> String:
	var at: Vector2 = _at(prop)
	var reach: float = _reach(prop)
	if maxf(absf(at.x), absf(at.y)) + reach > ZoneTrailsOpen.BELT_HALF_M:
		return "is off the walkable deck"
	var spots: Dictionary = ZoneTrailsOpen.sites(BELT)
	spots["Way in"] = BeltHub.DOCK_ARRIVE_AT
	spots["Way up"] = BeltHub.BELT_SPOTS["Hatch"] + PhobosHub.HATCH_ARRIVE_OFFSET
	for spot: String in spots:
		if at.distance_to(Vector2(spots[spot].x, spots[spot].z)) < 3.0 + reach:
			return "crowds the %s" % spot
	var dock: Vector3 = BeltHub.BELT_SPOTS["Dock"]
	if at.distance_to(Vector2(dock.x, dock.z)) < 8.6 + reach:
		return "is on the dock's pad"
	for site: String in routes:
		var route: Array = routes[site]
		for i: int in route.size() - 1:
			var a := Vector2(route[i].x, route[i].z)
			var b := Vector2(route[i + 1].x, route[i + 1].z)
			if at.distance_to(Geometry2D.get_closest_point_to_segment(at, a, b)) < ZoneTrail.SMALL_CLEAR_M + reach:
				return "lies on the path to the %s" % site
	for solid: Rect2 in solids:
		if solid.grow(reach).has_point(at):
			return "is in something solid"
	var pits: Array[Vector3] = MoonPlans.craters(BELT, world_seed)
	for pit: Vector3 in pits:
		if at.distance_to(Vector2(pit.x, pit.y)) < pit.z + MoonPlans.RIM_REACH_M + reach:
			return "is in a pit or on its rim"
	for rock: Dictionary in BeltHub.deck_rocks(pits):
		if at.distance_to(Vector2(rock["at"].x, rock["at"].z)) < float(rock["wide"]) * 0.5 + reach:
			return "is in a loose rock"
	return ""


## The flat footprints of the solid bodies on the deck (the deck itself left out).
func _solids(hub: Node3D) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for node: Node in hub.find_children("*", "CollisionShape3D", true, false):
		var box := (node as CollisionShape3D).shape as BoxShape3D
		if box == null or not node.get_parent() is StaticBody3D or node.get_parent().name == &"Deck":
			continue
		var bounds: AABB = (node as Node3D).global_transform * AABB(-box.size * 0.5, box.size)
		out.append(Rect2(bounds.position.x, bounds.position.z, bounds.size.x, bounds.size.z))
	return out


func test_the_deck_draws_its_clutter_without_collision() -> String:
	var held: int = GameState.world_seed
	var hub: BeltHub = _hub(7)
	var scatter: Node = hub.get_node_or_null("ZoneScatter")
	var drawn: int = 0
	var problem: String = ""
	if scatter == null:
		problem = "The deck drew no clutter"
	else:
		for node: Node in scatter.get_children():
			drawn += (node as MultiMeshInstance3D).multimesh.instance_count
		if drawn != _props(7).size():
			problem = "The deck drew %d props of %d" % [drawn, _props(7).size()]
		elif scatter.get_child_count() > ZoneEnvDressing.extra(BELT).size():
			problem = "The clutter takes %d draws, want one a kind" % scatter.get_child_count()
		elif not scatter.find_children("*", "CollisionObject3D", true, false).is_empty() \
				or not scatter.find_children("*", "CollisionShape3D", true, false).is_empty():
			problem = "The clutter has collision"
	hub.free()
	GameState.world_seed = held
	return problem
