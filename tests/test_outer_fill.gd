extends RefCounted


const FillSites: GDScript = preload("res://tests/helpers/fill_sites.gd")
# Re-pinned in slice 761: the new foot trails and the turned bay drive keep pieces off more ground, and every blocked piece shifts the rolls after it.
const PINNED: Array = [[1, 349, 1019976882], [2, 360, 1585758324], [4, 374, 3446394867], [357, 352, 2401392827]]  # seeds 4 and 357 recorded again when the Badlands sign moved past the drive to Bram's bay (before: 372 and 348 pieces); [seed, pieces, hash]; recorded again when the ground round the Zero Stone was kept clear (the fill lays itself round it), as was done for the Quiet House and the landing ground (before: 380, 324, 373, 349 pieces)

func test_seeded_clearance_and_spaced_clumps() -> String:
	var fill := OuterFill.new()
	var first: Array[Dictionary] = []
	var problem := ""
	for world_seed: int in [357, 357, 7, 424242, 99]:
		fill.layout(world_seed)
		if first.is_empty():
			first = fill.pieces
		elif (first == fill.pieces) != (world_seed == 357):
			problem = "Unexpected repeatability for seed %d" % world_seed
			break
		problem = _check_layout(fill.pieces, world_seed)
		if problem != "":
			problem = "%d: %s" % [world_seed, problem]
			break
	fill.free()
	return problem


func _check_layout(list: Array[Dictionary], world_seed: int, clumps_needed: bool = true) -> String:
	var blocked := SurfaceScatter.keep_clear(world_seed, true)
	blocked.merge(BigScatter.keep_clear(world_seed, true, true))
	for rock: Dictionary in BigScatter.props(world_seed):
		for cell: Vector2i in rock.cells:
			blocked[cell] = true
	var clumps := {}
	var attached := {}
	var counts := {}
	var shoulders := 0
	var checked := {}
	var lamps: Array[Vector2] = []
	for id: StringName in RoadLamps.lamp_ids():
		lamps.append_array(RoadLamps.spots(id))
	for p: Dictionary in list:
		var at: Vector2 = p.at
		var r: float = p.radius
		if not checked.has(p.model):
			if not ResourceLoader.exists(OuterFill.ROOT + p.model + ".glb"):
				return "Missing cute model " + p.model
			checked[p.model] = true
		if not OuterFill.SITES.has(p.biome) or BiomeData.biome_at(at) != p.biome:
			return "Wrong biome at %s" % at
		for i: int in 24:
			if BiomeData.biome_at(at + Vector2.from_angle(i * TAU / 24) * r) != p.biome:
				return "Footprint crosses a biome boundary at %s" % at
		if OuterFill.on_drawn_path(at, r):
			return "Drawn road or pad under %s" % at
		var site: String = FillSites.problem(at, r)
		if not site.is_empty():
			return "Piece at %s stands on %s" % [at, site]
		if p.site == "" and OuterFill.on_drawn_path(at, r + 5.3):
			shoulders += 1
		for id: StringName in RoadLamps.lamp_ids():
			for post: Vector2 in DrawnPosts.lamps(id):
				if at.distance_to(post) < r + 0.5:
					return "Drawn lamp inside a piece at %s" % at
		for entry: Dictionary in ExitSignposts.signs():
			if at.distance_to(DrawnPosts.exit_sign(entry)) < r + 1.0:
				return "Drawn exit sign inside a piece at %s" % at
		for plaza: Dictionary in StationLayout.plazas():
			if at.distance_to(StationLayout.point(plaza.at)) < StationLayout.plaza_radius(plaza) + 5.0 + r:
				return "Plaza encroachment at %s" % at
		for point: Vector2 in [LarderWing.PAD_CRATE_AT, Shuttle.TERMINAL_AT]:
			if at.distance_to(point) < r + Shuttle.REACH_M:
				return "Shuttle or harvest interaction at %s" % at
		if at.distance_to(Vector2(GameState.SENTINEL_AT.x, GameState.SENTINEL_AT.z)) < r + GameState.SENTINEL_REACH_M:
			return "Sentinel interaction at %s" % at
		if not FrostDressing.pool_near(at, r, world_seed).is_empty():
			return "Fishing pool under %s" % at
		for door: Vector3 in BigScatter.surface_ways_in():
			if at.distance_to(Vector2(door.x, door.z)) < r + SurfaceScatter.ENTRANCE_CLEAR_M:
				return "Entrance at %s" % at
		for sign: Dictionary in ExitSignposts.signs():
			if at.distance_to(sign.at) < r + BigScatter.SIGN_CLEAR_M:
				return "Sign at %s" % at
		for lamp: Vector2 in lamps:
			if at.distance_to(lamp) < r + RoadLamps.HEAD_SIZE_M * 0.5:
				return "Lamp at %s" % at
		for i: int in p.cluster:
			var other := list[i]
			if at.distance_to(other.at) < r + float(other.radius) + 4.0:
				return "Driving gap under four metres at %s" % at
		var cells: Dictionary[Vector2i, bool] = {}
		SurfaceScatter._mark_circle(cells, at, r)
		for cell: Vector2i in cells:
			if blocked.has(cell) or BiomeMarkers.is_blocked_cell(cell) or not cell in p.cells:
				return "Reserved or untracked cell %s at %s" % [cell, at]
		if p.site == "downlink" and at.y - r <= LandingDressing.SLAB_AT.y + LandingDressing.SLAB_HALF_M + 1.0:
			return "Downlink must be beyond the shuttle's slab at %s" % at
		if p.site != "":
			counts[p.site] = int(counts.get(p.site, 0)) + 1
		elif list[p.cluster].site != "":
			attached[list[p.cluster].site] = true
		else:
			clumps.get_or_add(p.cluster, []).append(p)
	if shoulders < 5:
		return "Too few shoulder pieces"
	for biome: StringName in OuterFill.SITES:
		for site: String in OuterFill.SITES[biome]:
			if counts.get(site, 0) != OuterFill.RECIPES[site].size():
				return "Missing or incomplete " + site
			if not attached.has(site):
				return "No shoulder filler at " + site
		var groups := 0
		for start: int in clumps:
			if list[start].biome == biome:
				groups += 1
		# The landing field keeps one: the shuttle and market trails, the slab and the gantry groups leave room for about two.
		if clumps_needed and groups < (6 if biome == OuterFill.L else 1 if biome == OuterFill.P else 2):
			return "Too few clumps in %s: %d" % [biome, groups]
	for start: int in clumps:
		var centre: Vector2 = list[start].at
		for other: int in clumps:
			if other < start and centre.distance_to(list[other].at) < 12.0:
				return "Clump centres too close at %s" % centre
		var group: Array = clumps[start]
		if group.size() < 7 or group.size() > 16:
			return "Unexpected clump size %d at %s" % [group.size(), centre]
		var models := {}
		var small := 0
		for i: int in group.size():
			var p: Dictionary = group[i]
			models[p.model] = true
			# Each piece should touch the growing clump, allowing a small seam.
			var joined := i == 0
			for j: int in i:
				var gap: float = p.at.distance_to(group[j].at) - p.radius - group[j].radius
				if gap < 0.0:
					return "Overlapping filler at %s" % p.at
				if gap < 0.2:
					joined = true
			if not joined:
				return "Detached filler at %s" % p.at
			if centre.distance_to(p.at) > 4.5:
				return "Stray piece outside clump at %s" % p.at
			if p.radius < list[start].radius * 0.5:
				small += 1
		if small < 2 or models.size() > 2:
			return "Expected a large centre and related small pieces at %s" % centre
	return ""


func test_live_seed_and_stale_masks() -> String:
	var saved := GameState.world_seed
	var fill := OuterFill.new()
	GameState.world_seed = 357
	fill.layout(357)
	var clean := fill.pieces
	# Fill the shared masks as another farm would, then come back.
	GameState.world_seed = 999
	SurfaceScatter.reset()
	SurfaceScatter.keep_clear(999, true)
	GameState.world_seed = 357
	fill.layout(357)
	var problem := "" if fill.pieces == clean else "An earlier farm's masks moved the layout"
	GameState.world_seed = saved
	SurfaceScatter.reset()
	EnvScatter.reset()
	fill.free()
	# On the capture seed both full-size silhouettes should fit near their targets.
	for site: String in OuterFill.RIDGE_INFILL:
		var target: Vector2 = OuterFill.SITES[OuterFill.B][site]
		var found := false
		for p: Dictionary in clean:
			if p.site == site:
				found = p.at.distance_to(target) <= 2.0 and p.radius >= OuterFill.RECIPES[site][0][1]
				break
		if not found:
			return "Missing full-size ridge landmark near %s" % target
	# A site beside the windsock leaves the far side of the slab looking empty.
	var downlink: Vector2 = OuterFill.SITES[OuterFill.P]["downlink"]
	for p: Dictionary in clean:
		if p.site == "downlink" and p.model == "relay_mast" and p.at.distance_to(downlink) <= 2.0:
			return problem
	return "Missing relay mast near %s" % downlink


func test_drawn_size_matches_reserved_footprint() -> String:
	var saved := GameState.world_seed
	GameState.world_seed = 357
	var fill := OuterFill.new()
	fill.build(357)
	var reach := {}
	var problem := ""
	for p: Dictionary in fill.pieces:
		if not reach.has(p.model):
			var info: Dictionary = fill._model_info(p.model)
			var furthest := 0.0
			if info.has("mesh"):
				for v: Vector3 in info.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
					furthest = maxf(furthest, Vector2(v.x, v.z).length())
			reach[p.model] = furthest
		if reach[p.model] <= 0.0:
			problem = "No mesh for %s" % p.model
			break
		var pose: Transform3D = p.pose
		var drawn: float = reach[p.model] * Vector2(pose.basis.x.x, pose.basis.x.z).length()
		var corner: Vector2 = (p.at / OuterFill.CHUNK).floor() * OuterFill.CHUNK
		var off: float = (Vector2(pose.origin.x, pose.origin.z) + corner).distance_to(p.at)
		if off + drawn > p.radius + 0.01:
			problem = "%s draws outside its footprint at %s" % [p.model, p.at]
			break
	GameState.world_seed = saved
	SurfaceScatter.reset()
	EnvScatter.reset()
	fill.free()
	return problem


func test_drawn_path_points() -> String:
	var pad := BiomeData.marker(BiomeMarkers.spoke_ids()[0])
	if not OuterFill.on_drawn_path(pad, 0.0):
		return "Pad centre %s not on a drawn path" % pad
	var far := Vector2.ONE * (Terrain.HALF_M - 2.0)
	for line: Array in PathNetwork.lines():
		for i: int in line.size() - 1:
			if BiomeData.segment_gap(far, line[i], line[i + 1]) < 20.0:
				return "Test point %s is near a path" % far
	return "Open ground %s counted as a drawn path" % far if OuterFill.on_drawn_path(far, 0.0) else ""


## The farm gets one fill with every piece drawn once at its place. Another farm lays its own in place of it, a
## second visit gives the same again, and nothing outlives its world.
func test_install_gives_one_fill() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var saved := GameState.world_seed
	# What earlier tests put away has to be gone before anything is counted.
	await tree.process_frame
	await tree.process_frame
	var heard := _listeners()
	var at_root := tree.root.get_child_count()
	var orphans := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	var problem := ""
	for visit: int in 2:
		GameState.world_seed = 357
		var world := Node3D.new()
		tree.root.add_child(world)
		OuterFill.install(world)
		var fill := world.get_child(0) as OuterFill if world.get_child_count() == 1 else null
		if fill == null or fill.name != &"OuterFill":
			problem = "Installing gave %s" % [world.get_children()]
		for world_seed: int in [357, 7, 357]:
			if problem != "":
				break
			GameState.world_seed = world_seed
			GameState.world_seed_changed.emit()
			await tree.process_frame
			await tree.process_frame
			problem = _drawn_problem(fill, world_seed)
		world.free()
		if problem == "" and (_listeners() != heard or tree.root.get_child_count() != at_root or Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) > orphans):
			problem = "The fill left something behind on visit %d" % visit
	GameState.world_seed = saved
	SurfaceScatter.reset()
	EnvScatter.reset()
	return problem


func _listeners() -> Array[int]:
	var out: Array[int] = []
	for change: Signal in [GameState.terrain_changed, GameState.stone_changed, GameState.structures_changed, GameState.world_seed_changed]:
		out.append(change.get_connections().size())
	return out


## Every piece of a fresh layout has one copy of its own model, at its own place, and there is nothing else.
func _drawn_problem(fill: OuterFill, world_seed: int) -> String:
	var plan := OuterFill.new()
	plan.layout(world_seed)
	var places := plan.pieces
	plan.free()
	var steam := places.filter(func(p: Dictionary) -> bool: return p.model == "steam_vent").size()
	if fill.find_children("*", "CPUParticles3D", true, false).size() != steam or fill.get_child_count() != fill._groups.size() + steam:
		return "Seed %d has %d outer nodes for %d groups and %d vents" % [world_seed, fill.get_child_count(), fill._groups.size(), steam]
	var over := {}
	for cells: Dictionary in [UmbraCamp.cells(), CupboardCrack.cells(), SnowBank.cells(), SnowPlay.cells(), GameState.dug, GameState.stone_pieces, Structures.Lots.cells()]:
		over.merge(cells)
	# The sand castle bucket: a 6 m square and 2 m around it, at (-44, -22), worked out by hand.
	for x: int in range(-25, -19):
		for z: int in range(-14, -8):
			over[Vector2i(x, z)] = true
	for origin: Vector2i in GameState.structures:
		for cell: Vector2i in Structures.footprint(origin, str(GameState.structures[origin].kind), int(GameState.structures[origin].get("rot", 0))):
			over[cell] = true
	var drawn := {}
	for drawing: MultiMeshInstance3D in fill.find_children("*", "MultiMeshInstance3D", true, false):
		var group: Dictionary = {}
		for one: Dictionary in fill._groups.values():
			if one.multi == drawing.multimesh:
				group = one
		if group.is_empty():
			return "Seed %d keeps an old drawing" % world_seed
		var slot := 0
		for i: int in group.ids:
			if drawn.has(i) or i >= places.size() or drawing.multimesh.mesh != fill._model_info(places[i].model).mesh:
				return "Seed %d draws piece %d twice or with another model" % [world_seed, i]
			drawn[i] = true
			# Only what something covers, or what would lie on a country trail, may be hidden.
			var covered: bool = places[i].cells.any(func(cell: Vector2i) -> bool: return over.has(cell)) or fill.on_trail(places[i])
			if fill._hidden.has(i) != covered:
				return "Seed %d has the %s of %s %s" % [world_seed, places[i].model, places[i].at, "drawn on covered ground" if covered else "hidden"]
			var pose: Transform3D = fill.pieces[i].pose
			var at := drawing.position + pose.origin
			# The foot is sunk a little into the ground: 0.012 m, and up to 0.13 m more where the ground is uneven.
			var foot: float = at.y + drawing.multimesh.mesh.get_aabb().position.y * pose.basis.y.length()
			if places[i].has("support"):
				# A crate stands on its pallet, a wreck lies a quarter up its crater.
				var under: Dictionary = fill.pieces[places[i].support]
				var tall: float = fill._model_info(under.model).mesh.get_aabb().size.y * under.pose.basis.y.length()
				foot -= tall if places[i].model == "harvest_crate" else tall * 0.25
			var sunk: float = Terrain.height(places[i].at, {}, true) - foot
			if sunk < 0.011 or sunk > 0.143:
				return "Seed %d has the %s of %s sunk by %.3f m" % [world_seed, places[i].model, places[i].at, sunk]
			if covered:
				continue
			if Vector2(at.x, at.z).distance_to(places[i].at) > 0.01:
				return "Seed %d has the %s of %s at %s" % [world_seed, places[i].model, places[i].at, at]
			# Without a display the engine keeps no drawn places to read.
			if DisplayServer.get_name() != "headless" and not drawing.multimesh.get_instance_transform(slot).is_equal_approx(pose):
				return "Seed %d draws the %s of %s elsewhere" % [world_seed, places[i].model, places[i].at]
			slot += 1
		if drawing.multimesh.visible_instance_count != slot:
			return "Seed %d shows %d of %d pieces" % [world_seed, drawing.multimesh.visible_instance_count, slot]
	return "" if drawn.size() == places.size() else "Seed %d draws %d of %d pieces" % [world_seed, drawn.size(), places.size()]


func test_render_only_and_edits() -> String:
	var fill := OuterFill.new()
	fill.build(357)
	var problem := ""
	for child: Node in fill.get_children():
		if not (child is MultiMeshInstance3D or child is CPUParticles3D):
			problem = "Unexpected outer node " + child.get_class()
			break
	if problem == "" and not fill.find_children("*", "CollisionObject3D", true, false).is_empty():
		problem = "Decoration introduced collisions"
	var saved_dug := GameState.dug
	var saved_stone := GameState.stone_pieces
	var saved_structures := GameState.structures
	GameState.dug = {}
	GameState.stone_pieces = {}
	GameState.structures = {}
	fill._refresh()
	var before := _visible(fill)
	var cell: Vector2i = fill.pieces[0].cells.back()
	for edits: Dictionary in [GameState.dug, GameState.stone_pieces, GameState.structures]:
		if is_same(edits, GameState.structures):
			edits[cell] = {"kind": Structures.kinds()[0], "rot": 0}
		else:
			edits[cell] = 1
		fill._refresh()
		if problem == "" and _visible(fill) >= before:
			problem = "An edit left a covered piece visible"
		edits.clear()
		fill._refresh()
		if problem == "" and _visible(fill) != before:
			problem = "Cleared edit left a piece hidden"
	GameState.dug = saved_dug
	GameState.stone_pieces = saved_stone
	GameState.structures = saved_structures
	fill.free()
	return problem


func _visible(fill: OuterFill) -> int:
	var count := 0
	for node: MultiMeshInstance3D in fill.find_children("*", "MultiMeshInstance3D", true, false):
		count += node.multimesh.visible_instance_count
	return count

## Seeds that once gave up on a landmark (salvage 3, 9, 23; pond 20, 122; pond 42) and a few more.
func test_every_landmark_finds_a_site_on_every_seed() -> String:
	var fill := OuterFill.new()
	var problem := ""
	for world_seed: int in [3, 9, 20, 23, 42, 122, 5, 11, 77, 2025]:
		fill.layout(world_seed)
		problem = _check_layout(fill.pieces, world_seed, false)  # a seed that needed the sweep may be short of clumps
		if problem != "":
			problem = "%d: %s" % [world_seed, problem]
			break
	fill.free()
	return problem


## Seeds that always worked are laid out exactly as before: saved worlds depend on it.
func test_seeds_that_worked_are_unchanged() -> String:
	var fill := OuterFill.new()
	var problem := ""
	for pin: Array in PINNED:
		fill.layout(pin[0])
		# Not the exact positions: the last decimals of a sine differ between Windows and Linux.
		var kept: Array = []
		for piece: Dictionary in fill.pieces:
			kept.append([str(piece.model), str(piece.site), piece.cells])
		if fill.pieces.size() != pin[1] or str(kept).hash() != pin[2]:
			problem = "Seed %d was laid out differently: %d pieces, hash %d" % [pin[0], fill.pieces.size(), str(kept).hash()]
			break
	fill.free()
	return problem
