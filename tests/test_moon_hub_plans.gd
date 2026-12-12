extends RefCounted
## Slice 306: Phobos, Deimos and the Belt deck each have three outlines (crater pits, and Deimos's
## dust drifts), picked by the world seed alone. Every outline keeps the pits and drifts off the
## pad, the sites, the camp, the station and each other, inside the deck, and the built deck's trail
## still reaches every site.

const ZONES: Array[String] = [Shuttle.PHOBOS, Shuttle.DEIMOS, BeltHub.BELT]
const SEEDS: int = 120
const SCENES: Dictionary[String, String] = {
	"phobos": "res://scenes/phobos_hub.tscn",
	"deimos": "res://scenes/deimos_hub.tscn",
	"asteroid_belt": "res://scenes/belt_hub.tscn",
}
const PAD := Vector2(-14.0, 1.0)
## The pad, shuttle and apron on Phobos and Deimos (the keep-clear circle's radius).
const PAD_R: float = 10.2
## The pit's rim and a footpath beyond it [PLACEHOLDER].
const RIM_M: float = 0.8
## The belt rim wall's inner face.
const BELT_EDGE_M: float = 22.9
## The Belt hab's footprint (roof 7.4 by 5.4 at (10, -12)) and the walkway left round it [PLACEHOLDER].
const BELT_HAB := Rect2(6.3, -14.7, 7.4, 5.4)
const HAB_WALK_M: float = 1.0
## Slack between two pits' rim spokes [PLACEHOLDER].
const PIT_GAP_M: float = 0.3


func _sites(zone: String) -> Dictionary:
	var sites: Dictionary = ZoneTrailsOpen.sites(zone)
	if zone == BeltHub.BELT:
		sites["Dock"] = BeltHub.BELT_SPOTS["Dock"]
	if zone == Shuttle.PHOBOS:
		sites["Arrive"] = PhobosHub.ARRIVE_AT
		sites["HatchArrive"] = PhobosHub.SPOTS["Hatch"] + PhobosHub.HATCH_ARRIVE_OFFSET
	if zone == Shuttle.DEIMOS:
		sites["Arrive"] = PhobosHub.ARRIVE_AT
		sites["HatchArrive"] = DeimosHub.DEEP_HATCH_AT + DeimosHub.DEEP_HATCH_ARRIVE_OFFSET
	if zone == BeltHub.BELT:
		sites["Arrive"] = BeltHub.DOCK_ARRIVE_AT
	return sites


## The first thing a disc (x, z, r) lands on, or "".
func _disc_problem(zone: String, disc: Vector3, grow: float, pit: bool = true) -> String:
	var at := Vector2(disc.x, disc.y)
	var r: float = disc.z + grow
	var half: float = BELT_EDGE_M if zone == BeltHub.BELT else ZoneTrailsOpen.HALF_M
	if absf(at.x) + disc.z > half + 0.01 or absf(at.y) + disc.z > half + 0.01:
		return "is off the deck"
	if pit and zone != BeltHub.BELT and at.length() + disc.z > ZoneTrailsOpen.HALF_M:
		return "is past the walk edge"
	if zone == BeltHub.BELT:
		for prop: Array in BeltHub.DRESS_PROPS:
			if at.distance_to(Vector2(float(prop[1]), float(prop[2]))) < disc.z + (MoonPlans.RIM_REACH_M if pit and str(prop[0]) == "env_old_lander_debris" else 0.0) + 0.5:
				return "covers a dressing prop"
	var sites: Dictionary = _sites(zone)
	for site: String in sites:
		var spot: Vector3 = sites[site]
		var reach: float = ZoneTrailsOpen.CAMP_SIZE.x * 0.5 if site == "Camp" else 1.0
		if at.distance_to(Vector2(spot.x, spot.z)) < r + reach + 1.0:
			return "covers the %s" % site
	if pit and zone == BeltHub.BELT and BELT_HAB.grow(disc.z + MoonPlans.RIM_REACH_M + HAB_WALK_M).has_point(at):
		return "covers the hab"
	var pad_r: float = PAD_R if zone != BeltHub.BELT else 6.0
	if at.distance_to(PAD) < r + pad_r:
		return "covers the pad"
	if zone == Shuttle.PHOBOS:
		# The station module (2, -14), 22 by 7 m.
		var station := Rect2(-9.0, -17.5, 22.0, 7.0).grow(r)
		if station.has_point(at):
			return "covers the station"
	if zone == Shuttle.DEIMOS and at.distance_to(Vector2(4.0, -15.0)) < r + 5.0:
		return "covers the hab"
	return ""


func test_every_seed_gets_one_of_three_outlines_and_all_three_turn_up() -> String:
	for zone: String in ZONES:
		var seen: Dictionary = {}
		for world_seed: int in SEEDS:
			var variant: int = MoonPlans.variant(zone, world_seed)
			if variant < 0 or variant >= MoonPlans.PLANS:
				return "%s seed %d got outline %d." % [zone, world_seed, variant]
			seen[variant] = true
		if seen.size() != MoonPlans.PLANS:
			return "%s only produced outlines %s over %d seeds." % [zone, seen.keys(), SEEDS]
	return ""


func test_the_outline_is_the_same_for_the_same_seed_and_other_zones_have_none() -> String:
	for world_seed: int in 40:
		for zone: String in ZONES:
			if MoonPlans.craters(zone, world_seed) != MoonPlans.craters(zone, world_seed):
				return "%s seed %d differs between two calls." % [zone, world_seed]
	for zone: String in [Shuttle.OUTER_MOONS, ZoneDepth.ZONE, "nowhere"]:
		if MoonPlans.has_plans(zone) or MoonPlans.variant(zone, 5) != 0 or not MoonPlans.craters(zone, 5).is_empty():
			return "%s should have no outlines." % zone
	return ""


func test_seed_picks_are_pinned() -> String:
	# Pinned so a change to the hash or the tag is noticed (a call compared with itself never fails).
	if MoonPlans.variant(Shuttle.PHOBOS, 0) != 0 or MoonPlans.variant(Shuttle.PHOBOS, 2) != 2 or MoonPlans.variant(Shuttle.PHOBOS, 14) != 1:
		return "Phobos seed picks moved."
	if MoonPlans.variant(Shuttle.DEIMOS, 0) != 1 or MoonPlans.variant(Shuttle.DEIMOS, 1) != 2 or MoonPlans.variant(Shuttle.DEIMOS, 3) != 0:
		return "Deimos seed picks moved."
	if MoonPlans.variant(BeltHub.BELT, 0) != 1 or MoonPlans.variant(BeltHub.BELT, 2) != 2 or MoonPlans.variant(BeltHub.BELT, 4) != 0:
		return "Belt seed picks moved."
	return ""


func test_every_pit_keeps_off_the_sites_the_pad_the_station_and_the_deck_edge() -> String:
	var tables: Dictionary = {
		Shuttle.PHOBOS: MoonPlans.PHOBOS_CRATERS, Shuttle.DEIMOS: MoonPlans.DEIMOS_CRATERS, BeltHub.BELT: MoonPlans.BELT_CRATERS,
	}
	for zone: String in tables:
		var plans: Array = tables[zone]
		for p: int in plans.size():
			var pits: Array = plans[p]
			for i: int in pits.size():
				var bad: String = _disc_problem(zone, pits[i], RIM_M)
				if bad != "":
					return "%s outline %d pit %d %s." % [zone, p, i, bad]
				for j: int in range(i + 1, pits.size()):
					var a: Vector3 = pits[i]
					var b: Vector3 = pits[j]
					if Vector2(a.x, a.y).distance_to(Vector2(b.x, b.y)) < a.z + b.z + 2.0 * MoonPlans.RIM_REACH_M + PIT_GAP_M:
						return "%s outline %d pits %d and %d overlap." % [zone, p, i, j]
	return ""


func test_every_dust_drift_keeps_off_the_sites_the_pad_the_pits_and_the_deck_edge() -> String:
	for p: int in MoonPlans.DEIMOS_DUST.size():
		var drifts: Array = MoonPlans.DEIMOS_DUST[p]
		var pits: Array = MoonPlans.DEIMOS_CRATERS[p]
		for i: int in drifts.size():
			var bad: String = _disc_problem(Shuttle.DEIMOS, drifts[i], 0.0, false)
			if bad != "":
				return "Deimos outline %d drift %d %s." % [p, i, bad]
			var d: Vector3 = drifts[i]
			for pit: Vector3 in pits:
				if Vector2(d.x, d.y).distance_to(Vector2(pit.x, pit.y)) < d.z + pit.z:
					return "Deimos outline %d drift %d overlaps a pit." % [p, i]
			for j: int in range(i + 1, drifts.size()):
				var e: Vector3 = drifts[j]
				if Vector2(d.x, d.y).distance_to(Vector2(e.x, e.y)) < d.z + e.z:
					return "Deimos outline %d drifts %d and %d overlap." % [p, i, j]
	return ""


func test_the_scatter_keep_clear_covers_each_outlines_pits() -> String:
	for zone: String in [Shuttle.PHOBOS, Shuttle.DEIMOS]:
		for world_seed: int in 30:
			var keep: Dictionary[Vector2i, bool] = ZoneScatter.zone_keep_clear(zone, 0, {}, world_seed, 0)
			for pit: Vector3 in MoonPlans.craters(zone, world_seed):
				if not keep.has(ZoneScatter.moon_cell_of(Vector3(pit.x, 0.0, pit.y))):
					return "%s seed %d: scatter may land in the pit at (%s, %s)." % [zone, world_seed, pit.x, pit.y]
				if ZoneScatter.MOON_CRATER_CLEAR_M[zone] < pit.z + 0.4:
					return "%s pit radius %s is wider than its scatter clearance." % [zone, pit.z]
	return ""


func test_the_trail_reaches_every_site_on_each_built_outline() -> String:
	var held: int = GameState.world_seed
	var err: String = ""
	for zone: String in ZONES:
		var picked: Dictionary = {}
		var world_seed: int = 0
		while picked.size() < MoonPlans.PLANS and world_seed < 400:
			var variant: int = MoonPlans.variant(zone, world_seed)
			if not picked.has(variant):
				picked[variant] = world_seed
			world_seed += 1
		if picked.size() != MoonPlans.PLANS:
			return "%s: no seeds found for every outline." % zone
		for variant: int in picked:
			GameState.world_seed = picked[variant]
			var hub: Node3D = (load(SCENES[zone]) as PackedScene).instantiate() as Node3D
			(Engine.get_main_loop() as SceneTree).root.add_child(hub)
			var found: Dictionary = ZoneTrailsOpen.survey(hub, zone, picked[variant])
			var routes: Dictionary = ZoneTrailsOpen.routes(found, zone)
			var sites: Dictionary = ZoneTrailsOpen.sites(zone)
			hub.free()
			for site: String in sites:
				if not routes.has(site) or (routes[site] as Array).is_empty():
					err = "%s outline %d (seed %d): no trail to the %s." % [zone, variant, picked[variant], site]
					break
			if err != "":
				break
		if err != "":
			break
	GameState.world_seed = held
	return err


func test_the_built_deck_draws_the_picked_pits() -> String:
	var held: int = GameState.world_seed
	var err: String = ""
	for zone: String in ZONES:
		for world_seed: int in [0, 1, 2, 3]:
			GameState.world_seed = world_seed
			var hub: Node3D = (load(SCENES[zone]) as PackedScene).instantiate() as Node3D
			(Engine.get_main_loop() as SceneTree).root.add_child(hub)
			var pits: Array[Vector3] = MoonPlans.craters(zone, world_seed)
			var want: int = pits.size()
			var rims: int = 0
			for pit: Vector3 in pits:
				for node: Node in hub.find_children("*", "MeshInstance3D", true, false):
					var drawn := node as MeshInstance3D
					if drawn.global_position.y < 0.2 and Vector2(drawn.global_position.x, drawn.global_position.z).distance_to(Vector2(pit.x, pit.y)) < 0.01:
						rims += 1
						break
			var drifts: int = 0
			if zone == Shuttle.DEIMOS:
				for dust: Vector3 in MoonPlans.dust(world_seed):
					for node: Node in hub.find_children("*", "MeshInstance3D", true, false):
						var drawn := node as MeshInstance3D
						var drum := drawn.mesh as CylinderMesh
						if drum != null and absf(drum.top_radius - dust.z) < 0.01 and Vector2(drawn.global_position.x, drawn.global_position.z).distance_to(Vector2(dust.x, dust.y)) < 0.01:
							drifts += 1
							break
				if drifts < MoonPlans.dust(world_seed).size():
					hub.free()
					err = "deimos seed %d drew %d dust drifts for %d." % [world_seed, drifts, MoonPlans.dust(world_seed).size()]
					break
			hub.free()
			if want == 0 or rims < want:
				err = "%s seed %d drew %d crater nodes for %d pits." % [zone, world_seed, rims, want]
				break
		if err != "":
			break
	GameState.world_seed = held
	return err


func test_no_regolith_drift_lies_under_a_trail_dash() -> String:
	var held: int = GameState.world_seed
	var err: String = ""
	for zone: String in [Shuttle.PHOBOS, Shuttle.DEIMOS]:
		for world_seed: int in [0, 1, 2, 3, 4, 5, 77, 1210]:
			GameState.world_seed = world_seed
			var hub: Node3D = (load(SCENES[zone]) as PackedScene).instantiate() as Node3D
			(Engine.get_main_loop() as SceneTree).root.add_child(hub)
			var dashes: Array[Dictionary] = ZoneTrailsOpen.markers(ZoneTrailsOpen.survey(hub, zone, world_seed), zone, world_seed)
			var seen: int = 0
			for scatter: Node in hub.find_children("RegolithScatter", "Node3D", true, false):
				for drift: Node in scatter.get_children():
					if not drift.name.begins_with("Drift"):
						continue
					seen += 1
					var rect: Rect2 = ZoneTrailsOpen.drift_rect(drift as Node3D)
					for dash: Dictionary in dashes:
						if rect.intersects(ZoneTrailsOpen.dash_rect(dash)):
							err = "%s seed %d: a drift lies under a trail dash." % [zone, world_seed]
							break
					if err != "":
						break
				if err != "":
					break
			hub.free()
			if err == "" and seen < 4:
				err = "%s seed %d: only %d drifts were found to check (names collide?)." % [zone, world_seed, seen]
			if err != "":
				break
		if err != "":
			break
	GameState.world_seed = held
	return err
