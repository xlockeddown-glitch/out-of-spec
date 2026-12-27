extends "res://tests/coop_net.gd"
## The drill rig on the ground (slice 384): the 3D site, its pad, and what the pad refuses.

const WalkersScript: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const SEED: int = 384
const SWEEP_SEEDS: int = 40  # [PLACEHOLDER] how many fresh worlds the pad sweep tries


func _with_farm(body: Callable, seed_value: int = SEED) -> String:
	var elapsed: float = GameClock.elapsed_days
	var waits: bool = GameClock.morning_waits
	var guest: bool = FarmCommands.guest
	var was_open: bool = SaveGame.farm_open
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 8.0)
	GameClock.morning_waits = false
	FarmCommands.guest = false
	var farm: GameStateScript = GameStateScript.new()
	farm.build_registry()
	farm.set_world_seed(seed_value)
	farm.reset_credibility()
	var walkers: WalkersScript = WalkersScript.new()
	walkers.farm = farm
	walkers.session = CoopSession
	farm.walkers_node = walkers
	var result: Variant = body.call(farm, walkers)
	walkers.free()
	farm.free()
	GameClock.elapsed_days = elapsed
	GameClock.morning_waits = waits
	FarmCommands.guest = guest
	SaveGame.farm_open = was_open
	return result if result is String else "The test stopped early."


func _stake(farm: GameStateScript) -> Vector2:
	# The seed's own draw, not a salted one, so each run tries the same ground.
	farm.claim_secret = ClaimCase.draw_secret(farm.world_seed)
	var seams: Array = farm.claim_secret.seams
	var seam := Vector2(seams[0][0], seams[0][1])
	farm.claim_state.stake = { "good": true, "seam": [seam.x, seam.y] }
	return seam


static func _state(stage: String, pipes: int = 0, depth: int = 0, dial: float = 0.0) -> Dictionary:
	var cell0 := Vector2i(9, 9)
	var site: Vector2 = WellRig.site_of(cell0)
	return { "stage": stage, "site": [site.x, site.y], "cell0": [cell0.x, cell0.y], "valve": 0, "pipes": pipes,
		"depth": depth, "mud": WellRig.whole("MUD_MAX"), "tries": 0, "burps": 0, "cracks": 0, "trim": 0.0, "dial": dial,
		"ref": -1.0, "last": "", "hours": 0.0 }


func _has_fallback(node: Node) -> bool:
	return node.find_child("Fallback", false, false) != null


# --- The scene ------------------------------------------------------------------

func test_the_site_builds_headless_and_hides_until_set_up() -> String:
	var site: WellSite = WellSite.build()
	var problem: String = ""
	site.refresh({}, {})
	if site.visible:
		problem = "Nothing should show before the rig is set up."
	if problem == "" and site.find_child("RigSolid", true, false) != null:
		problem = "No rig, no solid."
	site.refresh(_state("set"))
	if problem == "" and not site.visible:
		problem = "A set-up rig should show."
	var at: Vector2 = WellRig.site_of(Vector2i(9, 9))
	if problem == "" and (absf(site.position.x - at.x) > 1e-4 or absf(site.position.z - at.y) > 1e-4):
		problem = "The site should stand at the pad's middle."
	site.refresh({})
	if problem == "" and site.visible:
		problem = "Taking the rig away should hide it again."
	site.free()
	return problem


func test_the_art_loads_and_not_the_fallback_boxes() -> String:
	var site: WellSite = WellSite.build()
	var problem: String = ""
	var derrick: Node = site.find_child("Derrick", true, false)
	var gauge: Node = site.find_child("WellGauge", true, false)
	if derrick == null or gauge == null:
		problem = "The rig or the gauge is missing."
	elif _has_fallback(derrick) or _has_fallback(gauge):
		problem = "well_rig.glb or well_gauge.glb didn't load (a fallback box stands in)."
	for i: int in 3:
		var pipe: Node = site.find_child("Pipe%d" % i, true, false)
		if problem == "" and (pipe == null or _has_fallback(pipe)):
			problem = "well_pipe.glb didn't load for pipe %d." % i
	site.free()
	return problem


func test_each_stage_shows_its_parts() -> String:
	var site: WellSite = WellSite.build()
	var bolts: Node3D = site.find_child("Bolts", true, false)
	var derrick: Node3D = site.find_child("Derrick", true, false)
	var rod: Node3D = site.find_child("BitRod", true, false)
	var still: Node3D = derrick.find_child("rod", true, false)
	var cap: Node3D = site.find_child("Wellhead", true, false)
	var problem: String = ""
	site.refresh(_state("set"))
	if not still.visible:
		problem = "The derrick keeps its own rod until it is bolted."
	if bolts.visible or is_zero_approx(derrick.rotation.x) or rod.visible or cap.visible:
		problem = "A rig only set up stands unbolted, leaning, with no rod down."
	site.refresh(_state("bolted"))
	if problem == "" and (not bolts.visible or not is_zero_approx(derrick.rotation.x) or not rod.visible):
		problem = "A bolted rig stands upright on its bolts."
	if problem == "" and still.visible:
		problem = "The working rod takes the place of the derrick's own."
	var raised: float = rod.position.y
	site.refresh(_state("drilling", 0, 1))
	if problem == "" and rod.position.y >= raised:
		problem = "A section drilled but not piped shows the bit rod lowered."
	site.refresh(_state("drilling", 1, 1))
	var pipe0: Node3D = site.find_child("Pipe0", true, false)
	var pipe1: Node3D = site.find_child("Pipe1", true, false)
	if problem == "" and (not pipe0.visible or pipe1.visible or rod.position.y != raised):
		problem = "One piped section shows one pipe, the rod raised."
	var solid: StaticBody3D = site.find_child("RigSolid", true, false)
	if problem == "" and solid == null:
		problem = "The rig should have a solid."
	elif problem == "":
		var box: BoxShape3D = (solid.get_child(0) as CollisionShape3D).shape
		if box.size.x > 2.0 or box.size.z > 2.0:
			problem = "The solid should be the rig's, not the whole pad: %s." % box.size
	site.refresh(_state("done", 3, 3))
	if problem == "" and (not cap.visible or derrick.visible):
		problem = "A done well shows its capped wellhead."
	if problem == "" and (is_instance_valid(solid) or site.find_child("RigSolid", true, false) != null):
		problem = "A done well has no derrick, so no solid."
	site.refresh(_state("bolted"))
	if problem == "" and site.find_child("RigSolid", true, false) == null:
		problem = "A rig back at an earlier stage has its solid again."
	site.free()
	return problem


func test_the_needle_sits_on_the_dial_face_and_follows_the_dial() -> String:
	var site: WellSite = WellSite.build()
	var gauge: Node3D = site.find_child("WellGauge", true, false)
	var needle: Node3D = site.find_child("Needle", true, false)
	var problem: String = ""
	if needle == null or needle.get_parent() != gauge:
		problem = "The needle should hang on the gauge."
	elif needle.position.distance_to(WellSite.DIAL_AT) > 0.05 or needle.position.z > WellSite.DIAL_AT.z:
		problem = "The needle should pivot on the dial face's centre, just in front of it: %s." % needle.position
	var stick: MeshInstance3D = needle.find_child("NeedleStick", true, false) if needle != null else null
	if problem == "" and stick == null:
		problem = "The needle has no stick."
	for kpa: float in [0.0, 60.0, 125.0, 200.0, GaugeRules.FULL_SCALE_KPA]:
		if problem != "":
			break
		site.refresh(_state("bolted", 0, 0, kpa))
		if absf(needle.rotation.z - WellSite.needle_roll(kpa)) > 1e-5:
			problem = "The needle should follow the dial at %s kPa." % kpa
			break
		var tip: Vector3 = needle.transform * (stick.position + Vector3(WellSite.NEEDLE_SIZE.x * 0.5, 0, 0))
		var off: Vector2 = Vector2(tip.x - WellSite.DIAL_AT.x, tip.y - WellSite.DIAL_AT.y)
		if off.length() > 0.25 or absf(tip.z - WellSite.DIAL_AT.z) > 0.06:
			problem = "The needle tip at %s kPa leaves the 0.5 m dial face: %s." % [kpa, tip]
	# The face is seen from -Z, so as the pressure rises the tip should swing clockwise to the viewer.
	if problem == "":
		var low: Vector3 = Basis.from_euler(Vector3(0, PI, WellSite.needle_roll(0.0))) * Vector3.RIGHT
		var high: Vector3 = Basis.from_euler(Vector3(0, PI, WellSite.needle_roll(GaugeRules.FULL_SCALE_KPA))) * Vector3.RIGHT
		# Seen from -Z the viewer's right is -X: zero at the lower left, full scale at the lower right.
		if not (low.y < 0.0 and -low.x < 0.0 and high.y < 0.0 and -high.x > 0.0):
			problem = "Zero should be lower left and full scale lower right as seen from the front: %s %s." % [low, high]
	site.free()
	return problem


func test_a_burp_sprays_and_a_crack_rings_with_mud() -> String:
	var site: WellSite = WellSite.build()
	var state: Dictionary = _state("bolted")
	site.refresh(state)
	state.tries = 1
	state.burps = 1
	state.last = "burp"
	site.refresh(state)
	var problem: String = ""
	if site.find_child("Burp", true, false) == null:
		problem = "A burp should spray."
	state.tries = 2
	state.cracks = 1
	state.last = "crack"
	site.refresh(state)
	if problem == "" and site.find_child("MudRing", true, false) == null:
		problem = "A crack should leave a mud ring."
	site.free()
	return problem


func test_e_use_by_the_seam_then_by_the_rig() -> String:
	var seam := Vector2(30, -20)
	var claim: Dictionary = { "stake": { "good": true, "seam": [seam.x, seam.y] } }
	if not WellSite.use_at({}, seam, {}).is_empty():
		return "No stake, no rig: nothing to use."
	var use: Dictionary = WellSite.use_at({}, seam + Vector2(1, 0), claim)
	if use.get("well") != "setup" or use.get("verb", "") == "":
		return "By a good stake's seam, E sets up the rig: %s" % [use]
	if not WellSite.use_at({}, seam + Vector2(WellRig.REACH_M + 1.0, 0), claim).is_empty():
		return "Too far from the seam to set up."
	var state: Dictionary = _state("bolted")
	var site := Vector2(state.site[0], state.site[1])
	use = WellSite.use_at(state, site + Vector2(0, 2), claim)
	if use.get("well") != "rig" or use.get("verb", "") == "":
		return "By the rig, E works it: %s" % [use]
	if not WellSite.use_at(state, site + Vector2(0, WellRig.REACH_M + 1.0), claim).is_empty():
		return "Too far from the rig."
	if not WellSite.use_at(_state("done", 3, 3), site, claim).is_empty():
		return "A done well has nothing to work."
	return ""


# --- The pad ------------------------------------------------------------------

func test_free_ground_puts_the_pad_on_the_seam() -> String:
	var ring_zero: Array[int] = []
	var ring_off: Array[int] = []
	for seed_value: int in range(1, SWEEP_SEEDS + 1):
		var check := func(farm: GameStateScript, _walkers: Node) -> String:
			var seam: Vector2 = _stake(farm)
			var pad: Dictionary = WellRig.pad_for(farm)
			if pad.is_empty():
				return ""
			if int(pad.ring) != 0:
				ring_off.append(seed_value)
				return _nearest_in_ring(farm, seam, pad, seed_value)
			ring_zero.append(seed_value)
			if pad.cell0 != Terrain.cell_at(seam) - Vector2i.ONE * WellRig.PAD_HALF:
				return "Seed %d: clear ground should centre the pad on the seam's cell." % seed_value
			if not WellRig.on_pad({ "cell0": [pad.cell0.x, pad.cell0.y] }, Terrain.cell_at(seam)):
				return "Seed %d: the seam should be on the pad." % seed_value
			return ""
		var why: String = _with_farm(check, seed_value)
		if why != "":
			return why
	if ring_zero.is_empty():
		return "No seed had clear ground at its seam; the centring check never ran."
	if ring_off.is_empty():
		return "No seed's pad went off the seam; the ring ordering check never ran."
	return ""


## "" when no other clear pad in the same ring has its middle nearer the seam than `pad`'s.
func _nearest_in_ring(farm: GameStateScript, seam: Vector2, pad: Dictionary, seed_value: int) -> String:
	var ring: int = int(pad.ring)
	var chosen: float = WellRig.site_of(pad.cell0).distance_to(seam)
	var middle: Vector2i = Terrain.cell_at(seam)
	for dz: int in range(-ring, ring + 1):
		for dx: int in range(-ring, ring + 1):
			if maxi(absi(dx), absi(dz)) != ring:
				continue
			var cell0: Vector2i = middle + Vector2i(dx, dz) - Vector2i.ONE * WellRig.PAD_HALF
			var clear: bool = true
			for cell: Vector2i in WellRig.pad_cells(cell0):
				if WellRig.cell_problem(farm, cell, [], []) != "":
					clear = false
					break
			if clear and WellRig.site_of(cell0).distance_to(seam) < chosen - 0.001:
				return "Seed %d: ring %d has a clear pad nearer the seam than the one chosen." % [seed_value, ring]
	return ""


func test_a_pad_is_found_for_every_fresh_seed() -> String:
	for seed_value: int in range(1, SWEEP_SEEDS + 1):
		var check := func(farm: GameStateScript, _walkers: Node) -> String:
			var seams: Array = ClaimCase.draw_secret(seed_value).seams
			for pair: Array in seams:
				var seam := Vector2(pair[0], pair[1])
				farm.claim_state.stake = { "good": true, "seam": [seam.x, seam.y] }
				var pad: Dictionary = WellRig.pad_for(farm)
				if pad.is_empty():
					return "Seed %d: no pad within %d cells of the seam %s." % [seed_value, WellRig.PAD_SEARCH, seam]
				for cell: Vector2i in WellRig.pad_cells(pad.cell0):
					var ground: String = Structures.bare_ground_problem(cell, seed_value)
					if ground != "":
						return "Seed %d: the pad is on bad ground at %s: %s" % [seed_value, cell, ground]
					if Terrain.is_near_water(cell):
						return "Seed %d: the pad is near the water at %s." % [seed_value, cell]
					if ClaimPatch.on_footprint(cell):
						return "Seed %d: the pad is on Roz's claim at %s." % [seed_value, cell]
				if int(pad.ring) > 0:
					var why: String = _nearest_in_ring(farm, seam, pad, seed_value)
					if why != "":
						return why
			return ""
		var why: String = _with_farm(check, seed_value)
		if why != "":
			return why
	return ""


## Puts `block` on the middle of the first pad and checks the pad moves off it.
func _shifts(name: String, block: Callable) -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		_stake(farm)
		var first: Dictionary = WellRig.pad_for(farm)
		if first.is_empty():
			return "No first pad."
		var middle: Vector2i = first.cell0 + Vector2i.ONE * WellRig.PAD_HALF
		var skip: String = block.call(farm, walkers, middle)
		if skip != "":
			return skip
		var moved: Dictionary = WellRig.pad_for(farm)
		if moved.is_empty():
			return "%s on the pad left nowhere for the rig." % name
		if WellRig.on_pad({ "cell0": [moved.cell0.x, moved.cell0.y] }, middle):
			return "%s on the pad should move the rig off it." % name
		return "")


func test_a_structure_dug_ground_stone_or_a_rover_moves_the_pad() -> String:
	var why: String = _shifts("A structure", func(farm: GameStateScript, _w: Node, cell: Vector2i) -> String:
		farm.structures[cell] = { "kind": "fence", "rot": 0 }
		return "" if Structures.covers_cell(cell, farm.structures) else "The test fence doesn't cover its cell.")
	if why == "":
		why = _shifts("Dug ground", func(farm: GameStateScript, _w: Node, cell: Vector2i) -> String:
			farm.dug[cell] = 1
			return "")
	if why == "":
		why = _shifts("Stone", func(farm: GameStateScript, _w: Node, cell: Vector2i) -> String:
			farm.stone_pieces[cell] = 0
			return "")
	if why == "":
		why = _shifts("A rover", func(farm: GameStateScript, _w: Node, cell: Vector2i) -> String:
			var at: Vector2 = (Vector2(cell) + Vector2.ONE * 0.5) * Terrain.CELL_M
			farm.rover_transforms["rover_test"] = Transform3D(Basis.IDENTITY, Vector3(at.x, 0, at.y))
			return "" if not farm.rover_is_away("rover_test") else "The test rover counts as away.")
	if why == "":
		why = _shifts("Another player", func(farm: GameStateScript, walkers: Node, cell: Vector2i) -> String:
			var at: Vector2 = (Vector2(cell) + Vector2.ONE * 0.5) * Terrain.CELL_M
			walkers.stand("guest_b", Vector3(at.x, 0, at.y))
			return "")
	return why


## The seams a save from before slice 385 holds: drawn with no look at the water.
static func _older_seams(seed_value: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:seam" % seed_value)
	var seams: Array = []
	for _try: int in 20000:
		var at: Vector2 = ClaimCase.CENTER + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(ClaimCase.SEAM_MIN, ClaimCase.SEAM_MAX)
		if ClaimCase._seam_ok(at, seams):
			seams.append([at.x, at.y])
		if seams.size() == ClaimCase.SEAM_COUNT:
			break
	return seams


## Seeds 1..40 as an older save drew them: a seam in the river's near-water band still gets a pad.
func test_a_seam_in_the_rivers_band_still_gets_a_pad() -> String:
	return _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		var found: int = 0
		for seed_value: int in range(1, SWEEP_SEEDS + 1):
			for pair: Array in _older_seams(seed_value):
				var seam := Vector2(pair[0], pair[1])
				if not Terrain.is_near_water(Terrain.cell_at(seam)):
					continue
				found += 1
				farm.claim_state.stake = { "good": true, "seam": [seam.x, seam.y] }
				var pad: Dictionary = WellRig.pad_for(farm)
				if pad.is_empty() or int(pad.ring) <= 0:
					return "Seed %d: a seam near the water should still get a pad, off the seam: %s" % [seed_value, pad]
		return "" if found > 0 else "No older seam in seeds 1-%d was near the water; the check never ran." % SWEEP_SEEDS)


func test_roz_s_footprint_is_never_a_pad_cell() -> String:
	return _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		var rect: Rect2 = ClaimPatch.footprint()
		var cell: Vector2i = Terrain.cell_at(rect.get_center())
		if not ClaimPatch.on_footprint(cell) or WellRig.cell_problem(farm, cell, [], []) == "":
			return "A cell on the claim's footprint should be refused: '%s'." % WellRig.cell_problem(farm, cell, [], [])
		# A stake beside the claim must move the pad off the footprint.
		farm.claim_state.stake = { "good": true, "seam": [rect.get_center().x, rect.get_center().y] }
		var pad: Dictionary = WellRig.pad_for(farm)
		if not pad.is_empty():
			for pad_cell: Vector2i in WellRig.pad_cells(pad.cell0):
				if ClaimPatch.on_footprint(pad_cell):
					return "The pad %s lies on Roz's footprint." % [pad]
		return "")


func test_nothing_clear_refuses_setup_with_a_line() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var seam: Vector2 = _stake(farm)
		var middle: Vector2i = Terrain.cell_at(seam)
		var reach: int = WellRig.PAD_SEARCH + WellRig.PAD_CELLS
		for dz: int in range(-reach, reach + 1):
			for dx: int in range(-reach, reach + 1):
				farm.dug[middle + Vector2i(dx, dz)] = 1
		walkers.stand(HOST, Vector3(seam.x, 0, seam.y))
		var answer: Dictionary = farm.well_setup(HOST)
		if answer.ok or str(answer.line) != WellRig.line("no_pad") or str(answer.line) == "":
			return "With no clear ground, setup should refuse with the no_pad line: %s" % [answer]
		if WellRig.has_rig(farm.well_state):
			return "A refused setup left a rig."
		farm.dug.clear()
		answer = farm.well_setup(HOST)
		return "" if answer.ok else "Clearing the ground should let the rig stand: %s" % answer.line)


func test_after_setup_the_pad_refuses_digging_stone_and_building() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var seam: Vector2 = _stake(farm)
		for cell: Vector2i in WellRig.pad_cells(WellRig.pad_for(farm).cell0):
			if WellRig.on_pad(farm.well_state, cell):
				return "Nothing is reserved before the rig is set up (that would give the seam away)."
		walkers.stand(HOST, Vector3(seam.x, 0, seam.y))
		var answer: Dictionary = farm.well_setup(HOST)
		if not answer.ok:
			return "Setup failed: %s" % answer.line
		var cell0 := Vector2i(int(farm.well_state.cell0[0]), int(farm.well_state.cell0[1]))
		walkers.stand(HOST, Vector3(seam.x + 40.0, 0, seam.y + 40.0))
		farm.stone = 100
		for cell: Vector2i in WellRig.pad_cells(cell0):
			if farm.dig_problem(cell) != WellRig.PAD_REFUSAL:
				return "Digging on the pad at %s: '%s'" % [cell, farm.dig_problem(cell)]
			var stone: String = farm.place_stone(Vector3i(cell.x, 0, cell.y), 0, HOST)
			if stone != WellRig.PAD_REFUSAL:
				return "Stone on the pad at %s: '%s'" % [cell, stone]
			var build: String = farm._structure_problem(cell, "fence", 0, HOST)
			if build != WellRig.PAD_REFUSAL:
				return "Building on the pad at %s: '%s'" % [cell, build]
		var outside: Vector2i = cell0 + Vector2i(WellRig.PAD_CELLS, 0)
		if farm.dig_problem(outside) == WellRig.PAD_REFUSAL or WellRig.on_pad(farm.well_state, outside):
			return "The cell beside the pad is not the pad's."
		return "")
