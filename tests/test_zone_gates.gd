extends RefCounted

const Gates := preload("res://scripts/world/zone_gates.gd")
const ZONES: Array[String] = [PolarDepth.ZONE, OlympusDepth.ZONE]
const EXTRA_SEEDS: Array[int] = [
	327, 328, 357, 384, 514, 600, 712, 808, 916, 1210, 1234, 4242,
	12345, 31337, 55555, 90001, 99991, 269269, 373737, 424242,
]


func _xz(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)


## The hubs keep the same floor all day. Check every cell, including the landing,
## camps, survey and quest stops, and every possible route between them. Scatter
## stays inside those cells. The day's trail can jitter, so also check the dashes.
func test_both_hubs_clear_on_twenty_days() -> String:
	var seeds: Array[int] = []
	seeds.assign(range(200))
	seeds.append_array(EXTRA_SEEDS)
	for zone: String in ZONES:
		var plans: Dictionary[int, Array] = {}
		for world_seed: int in seeds:
			var outline := ZoneDepth.hub_variant(zone, world_seed)
			if not plans.has(outline):
				var gate := Gates.new(zone, world_seed)
				var problem := _outline_problem(zone, world_seed, gate)
				plans[outline] = gate.pieces
				gate.free()
				if problem != "":
					return "%s outline %d. %s" % [zone, outline, problem]
			var trouble := _days(zone, world_seed, plans[outline])
			if trouble != "":
				return "%s seed %d. %s" % [zone, world_seed, trouble]
		if plans.size() != ZoneDepth.HUB_PLANS:
			return "Missed an outline of %s." % zone
	return ""


func _outline_problem(zone: String, world_seed: int, gate: Gates) -> String:
	var grid := ZoneDepth.grid_for(0, world_seed, 0, zone)
	var sites := ZoneTrails.avoid_points(zone, 0, world_seed, 0)
	sites.append(TunnelRock.at_in(grid, Camp.CELLS[zone]))
	if zone == PolarDepth.ZONE:
		sites.append_array([PolarCrawl.hub_position(), WarmerQuest.stop(), FlagRopeQuest.post(),
				WhichWinterQuest.stop(world_seed)])
	else:
		sites.append_array([OlympusCrawl.hub_position(), GeraldQuest.stop(), SorryBoltQuest.stop(), PimChalk.board_at()])
		for i: int in 4:
			sites.append(PimMapQuest.stop(i))
	var half := Vector2.ONE * TunnelRock.CELL_M * 0.5
	var floor_boxes: Array[Rect2] = []
	for cell: Vector2i in ZoneScatter.floor_cells(grid):
		floor_boxes.append(Rect2(_xz(TunnelRock.at_in(grid, cell)) - half, half * 2.0))
	var table: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Gates.TABLE))
	if gate.pieces.size() != table.shared.size() + table[zone].verge.size():
		return "The rock check dropped part of the gate."
	for i: int in gate.pieces.size():
		var piece := gate.pieces[i]
		var at := _xz(piece.pose.origin)
		var radius: float = piece.radius
		for box: Rect2 in floor_boxes:
			var closest := at.clamp(box.position, box.end)
			if closest.distance_to(at) < radius + TunnelRock.CELL_M * 0.5:
				return "%s at %s crowds the drive by %s." % [piece.kind, at, box]
		for site: Vector3 in sites:
			if at.distance_to(_xz(site)) < radius + ZoneTrail.CLEAR_M:
				return "%s at %s crowds a stop at %s." % [piece.kind, at, site]
		for j: int in i:
			var other := gate.pieces[j]
			if at.distance_to(_xz(other.pose.origin)) < radius + other.radius:
				return "%s at %s overlaps %s." % [piece.kind, at, other.kind]
	return ""


func _days(zone: String, world_seed: int, pieces: Array) -> String:
	# These are the day-independent inputs of ZoneTrails.markers at depth zero.
	var routes := ZoneTrails.routes(zone, 0, world_seed, 0)
	var avoid := ZoneTrails.avoid_points(zone, 0, world_seed, 0)
	var scatter := ZoneTrails.scatter_points(zone, 0, world_seed, 0, {})
	if routes.is_empty():
		return "No drive lines to check."
	for day: int in range(1, 21):
		if not ZoneTrails.layout_of(zone, 0, world_seed, day).is_empty() \
				or not ZoneHazards.vents_for(world_seed, zone, 0, day).is_empty() \
				or not HandMining.zone_seams(zone, world_seed, 0, day).is_empty():
			return "The hub now deals finds, vents or seams. Check their footprints on day %d." % day
		var stream := ZoneDepth.stream(world_seed, zone, 0, day)
		for dash: Dictionary in ZoneTrail.plan(routes, stream, avoid, ZoneTrail.CLEAR_M, scatter):
			var at := _xz(dash.at)
			var extent := Vector2(dash.length, dash.width).length() * 0.5
			for piece: Dictionary in pieces:
				if at.distance_to(_xz(piece.pose.origin)) < piece.radius + extent:
					return "%s covers the trail on day %d." % [piece.kind, day]
	return ""


func test_shared_gate_and_different_verges_thin_out() -> String:
	for zone: String in ZONES:
		var gate := Gates.new(zone, 7)
		var counts: Dictionary[StringName, int] = {}
		var bands: Array[int] = [0, 0, 0]
		var farthest := 0.0
		var pad := _xz(ZoneDepth.ascent_position())
		for piece: Dictionary in gate.pieces:
			counts[piece.kind] = counts.get(piece.kind, 0) + 1
			var distance := pad.distance_to(_xz(piece.pose.origin))
			farthest = maxf(farthest, distance)
			bands[0 if distance < 12 else 1 if distance < 20 else 2] += 1
		gate.free()
		if counts.get(&"post") != 2 or counts.get(&"pole") != 2 or not counts.has_all([&"sign", &"lamp"]):
			return "%s lost the farm kit." % zone
		if not (bands[0] > bands[1] and bands[1] > bands[2] and farthest > 23 and farthest < 26):
			return "%s does not thin out over the first stretch. Counts %s." % [zone, bands]
		var cold := counts.has_all([&"snowbank", &"windbreak", &"frost_pipe"])
		var hot := counts.has_all([&"cinders", &"steam_pot", &"copper_rail"])
		if cold != (zone == PolarDepth.ZONE) or hot != (zone == OlympusDepth.ZONE):
			return "%s has the wrong roadside kit." % zone
	return ""


func test_live_hub_art_matches_a_fresh_guest_and_leaves_the_deal_alone() -> String:
	for zone: String in ZONES:
		var world_seed := GameState.world_seed
		var before := ZoneScatter.zone_props(zone, 0, world_seed, 0)
		var hub: Node = (load(SceneSwitcher.scene_for_zone(zone)) as PackedScene).instantiate()
		var decor := Node3D.new()
		hub._decor = decor
		hub._build_hub_decor()
		var host := decor.get_node_or_null("ZoneGates") as Gates
		var guest := Gates.new(zone, world_seed)
		var problem := _drawing_problem(zone, host, guest)
		if problem == "":
			var world := hub.get_node("WorldView/WorldViewport/World")
			var pad := world.get_node("ExitPad") as Node3D
			var beacon := world.get_node("Beacon") as Node3D
			for piece: Dictionary in host.pieces:
				var at := _xz(piece.pose.origin)
				if at.distance_to(_xz(pad.position)) < CaveLanding.REACH_M + piece.radius \
						or at.distance_to(_xz(beacon.position)) < ZoneTrail.CLEAR_M + piece.radius:
					problem = "A gate piece crowds the return pad or beacon."
		guest.free()
		decor.free()
		hub.free()
		if problem != "":
			return "%s. %s" % [zone, problem]
		if before != ZoneScatter.zone_props(zone, 0, world_seed, 0):
			return "Adding %s scenery changed the deal." % zone
	return ""


func _drawing_problem(zone: String, host: Gates, guest: Gates) -> String:
	if host == null or host.pieces != guest.pieces:
		return "The hub and the guest drew different gates."
	for forbidden: String in ["CollisionObject3D", "CollisionShape3D", "Light3D", "Label3D"]:
		if not host.find_children("*", forbidden, true, false).is_empty():
			return "A gate contains %s." % forbidden
	var joined := host.get_node_or_null("Gate") as MeshInstance3D
	if joined == null or joined.mesh.get_surface_count() != 1:
		return "The gate and its wires need one surface."
	var glow := joined.material_override as ShaderMaterial
	if glow == null or glow == StreetKit.material() or float(glow.get_shader_parameter("glow")) <= 0.0:
		return "Gate lamps must stay lit independently of the farm."
	var grid := ZoneDepth.grid_for(0, GameState.world_seed, 0, zone)
	var over_pad := false
	for v: Vector3 in joined.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		if TunnelRock.holds_in(grid, v):
			if v.y < 3.5:
				return "Something hangs too low over the drive at %s." % v
			over_pad = true
	if not over_pad:
		return "The gate lost its span."
	var batches := host.find_children("*", "MultiMeshInstance3D", true, false)
	if batches.size() != 3:
		return "Expected three repeated models in batches."
	for batch: MultiMeshInstance3D in batches:
		var multi := batch.multimesh
		var poses: Array = batch.get_meta(ZoneTrail.PLACED_META)
		var peer := guest.get_node(NodePath(batch.name)) as MultiMeshInstance3D
		if multi.instance_count < 3 or poses.size() != multi.instance_count or multi.mesh.get_surface_count() != 1 \
				or poses != peer.get_meta(ZoneTrail.PLACED_META) or batch.material_override != glow:
			return "Bad batch for %s." % batch.name
	var steam := host.find_children("*", "CPUParticles3D", true, false)
	if steam.size() != (2 if zone == OlympusDepth.ZONE else 0) or host.get_child_count() != 1 + batches.size() + steam.size():
		return "The steam is on the wrong track."
	var other_steam := guest.find_children("*", "CPUParticles3D", true, false)
	for i: int in steam.size():
		var puff := steam[i] as CPUParticles3D
		var peer := other_steam[i] as CPUParticles3D
		if not puff.use_fixed_seed or puff.seed != peer.seed or puff.position != peer.position:
			return "The two views disagree on a vent."
	return ""
