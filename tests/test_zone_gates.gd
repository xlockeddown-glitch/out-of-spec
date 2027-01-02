extends RefCounted

const Gates := preload("res://scripts/world/zone_gates.gd")
const Caves := preload("res://tests/test_cave_way_out_look.gd")
const ZONES: Array[String] = [PolarDepth.ZONE, OlympusDepth.ZONE, VallesDepth.ZONE, AquiferDepth.ZONE]
const WIRED: Array[String] = [PolarDepth.ZONE, OlympusDepth.ZONE]
const VERGES := {
	PolarDepth.ZONE: [&"snowbank", &"windbreak", &"frost_pipe"],
	OlympusDepth.ZONE: [&"cinders", &"steam_pot", &"copper_rail"],
	VallesDepth.ZONE: [&"canyon_stones", &"rope_rail", &"zone_valles_windsock", &"bench"],
	AquiferDepth.ZONE: [&"water_pipe", &"drip_barrel", &"glowcaps", &"zone_aquifer_pool", &"zone_aquifer_pump"],
}
const EXTRA_SEEDS: Array[int] = [
	327, 328, 357, 384, 514, 600, 712, 777, 808, 916, 1000, 1210, 1234, 4242,
	12345, 31337, 55555, 65535, 90001, 99001, 99991, 269269, 373737, 424242,
	999999, 1234567, 7654321,
]


func _xz(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)


## The hubs keep the same floor all day. Check every cell, including the landing,
## camps, survey and quest stops, and every possible route between them. Scatter
## stays inside those cells. The day's trail can jitter, so also check the dashes.
func test_all_four_hubs_clear_on_twenty_days() -> String:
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
		if plans.size() != (ZoneDepth.HUB_PLANS if ZoneDepth.has_hub_plans(zone) else 1):
			return "Missed an outline of %s." % zone
	return ""


func _outline_problem(zone: String, world_seed: int, gate: Gates) -> String:
	var grid := ZoneDepth.grid_for(0, world_seed, 0, zone)
	var sites := ZoneTrails.avoid_points(zone, 0, world_seed, 0)
	sites.append(TunnelRock.at_in(grid, Camp.CELLS[zone]))
	sites.append(ZoneDepth.start_transform().origin)
	var floor_boxes: Array[Rect2] = []
	if zone == PolarDepth.ZONE:
		sites.append_array([PolarCrawl.hub_position(), WarmerQuest.stop(), FlagRopeQuest.post(),
				WhichWinterQuest.stop(world_seed)])
	elif zone == OlympusDepth.ZONE:
		sites.append_array([OlympusCrawl.hub_position(), GeraldQuest.stop(), SorryBoltQuest.stop(), PimChalk.board_at()])
		for i: int in 4:
			sites.append(PimMapQuest.stop(i))
	elif zone == VallesDepth.ZONE:
		var plan := VallesDepth.plan_for(world_seed)
		sites.append(TunnelRock.at_in(grid, VallesCrawl.HUB_HATCH_CELL))
		sites.append(TunnelRock.at_in(grid, ElevatorDoor.cell_for(plan)))
		var picnic := TunnelRock.at_in(grid, plan.picnic)
		sites.append(picnic)
		for peg: Vector2 in StationProjects.peg_spots():
			sites.append(picnic + Vector3(peg.x, 0, peg.y))
	else:
		sites.append(AquiferCrawl.hub_position())
		sites.append(TunnelRock.at_in(grid, AquiferDepth.PUMP_HOUSE_CELL))
		floor_boxes.append(AquiferDepth.pool_metres({"rect": AquiferDepth.HUB_POOL}))
	var half := Vector2.ONE * TunnelRock.CELL_M * 0.5
	for cell: Vector2i in ZoneScatter.floor_cells(grid):
		floor_boxes.append(Rect2(_xz(TunnelRock.at_in(grid, cell)) - half, half * 2.0))
	var table: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Gates.TABLE))
	var expected: int = table.shared.size() + table[zone].verge.size()
	if zone in WIRED:
		expected += table.wired.size()
	if gate.pieces.size() != expected:
		return "The rock check dropped part of the gate."
	if gate._pools.size() > Gates.MAX_POOLS:
		return "Too many lamp pools for the rock shader."
	for pool: Vector4 in gate._pools:
		if pool.w <= 0.0 or not Gates._on_rock(grid, Vector3(pool.x, pool.y, pool.z), pool.w):
			return "A pool reaches the drive or water at %s." % pool
	for i: int in gate.pieces.size():
		var piece := gate.pieces[i]
		var at := _xz(piece.pose.origin)
		var radius: float = piece.radius
		if piece.kind in [&"lamp", &"post"]:
			var over_rock := false
			for pool: Vector4 in gate._pools:
				if Vector3(pool.x, pool.y, pool.z) == piece.pose.origin and pool.w > radius:
					over_rock = true
			if not over_rock:
				return "No pool beyond the foot at %s." % at
		if at.distance_to(_xz(GameState.TUNNEL_EXIT)) < GameState.TUNNEL_PAD_REACH_M + radius:
			return "%s reaches inside the return pad." % piece.kind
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
	var scatter: Array[Vector3] = []
	for prop: Dictionary in ZoneScatter.zone_props(zone, 0, world_seed, 0):
		var spot := ZoneScatter.world_position(prop)
		scatter.append(spot)
		var reach := float(ZoneScatter.half_ticks(prop.kind, prop.scale_parts)) / ZoneScatter.PARTS
		for piece: Dictionary in pieces:
			if _xz(spot).distance_to(_xz(piece.pose.origin)) < piece.radius + reach:
				return "%s covers a dealt %s." % [piece.kind, prop.kind]
	if routes.is_empty():
		return "No drive lines to check."
	for route: Array in routes:
		for i: int in range(1, route.size()):
			for piece: Dictionary in pieces:
				var at := _xz(piece.pose.origin)
				var closest := Geometry2D.get_closest_point_to_segment(at, _xz(route[i - 1]), _xz(route[i]))
				if at.distance_to(closest) < piece.radius + TunnelRock.CELL_M:
					return "%s narrows a drive line." % piece.kind
	for day: int in range(1, 21):
		if not ZoneTrails.layout_of(zone, 0, world_seed, day).is_empty() \
				or not ZoneHazards.vents_for(world_seed, zone, 0, day).is_empty() \
				or not HandMining.zone_seams(zone, world_seed, 0, day).is_empty():
			return "The hub now deals finds, vents or seams. Check their footprints on day %d." % day
		if zone == VallesDepth.ZONE:
			var ledge := WobbleStack.place(world_seed, day, WobbleStack.ZONES.find(zone))
			if not ledge.is_finite():
				return "No stacking spot to check on day %d." % day
			for piece: Dictionary in pieces:
				if _xz(ledge).distance_to(_xz(piece.pose.origin)) < piece.radius + WobbleStack.REACH:
					return "%s covers the stacking spot on day %d." % [piece.kind, day]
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
		if counts.get(&"post") != 2 or counts.get(&"pole", 0) != (2 if zone in WIRED else 0) \
				or not counts.has_all([&"sign", &"lamp"]):
			return "%s lost the farm kit." % zone
		if not (bands[0] > bands[1] and bands[1] > bands[2] and farthest > 23 and farthest < 26):
			return "%s does not thin out over the first stretch. Counts %s." % [zone, bands]
		for owner: String in VERGES:
			for kind: StringName in VERGES[owner]:
				if counts.has(kind) != (zone == owner):
					return "%s has the wrong roadside kit for %s." % [zone, kind]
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
	if host == null or host.pieces != guest.pieces or host._pools != guest._pools or host._pool_color != guest._pool_color:
		return "The hub and the guest drew different gates."
	for forbidden: String in ["CollisionObject3D", "CollisionShape3D", "Label3D"]:
		if not host.find_children("*", forbidden, true, false).is_empty():
			return "A gate contains %s." % forbidden
	var joined := host.get_node_or_null("Gate") as MeshInstance3D
	if joined == null or joined.mesh.get_surface_count() != 1:
		return "The gate and its wires need one surface."
	var glow := joined.material_override as ShaderMaterial
	if glow == null or glow == StreetKit.material() or (float(glow.get_shader_parameter("glow")) > 0.0) != RoadLamps.glow_now():
		return "Gate lamps need their own material following the street clock."
	var table: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Gates.TABLE))
	var trim: Dictionary = table[zone].light
	var repeated := host.get_node_or_null(NodePath(trim.trim)) as MultiMeshInstance3D
	var mesh := repeated.multimesh.mesh if repeated != null else joined.mesh
	var lit_trim := 0
	for color: Color in mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]:
		if absf(color.a - trim.trim_glow) < 0.01:
			lit_trim += 1
	if lit_trim == 0:
		return "Missing the low glowing details on %s." % trim.trim
	var grid := ZoneDepth.grid_for(0, GameState.world_seed, 0, zone)
	var over_pad := false
	for v: Vector3 in joined.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		if TunnelRock.holds_in(grid, v):
			if v.y < 3.5:
				return "Something hangs too low over the drive at %s." % v
			over_pad = true
	if over_pad != (zone in WIRED):
		return "The gate span disagrees with the farm track."
	var batches := host.find_children("*", "MultiMeshInstance3D", true, false)
	if batches.size() != 3:
		return "Expected three repeated models in batches."
	for batch: MultiMeshInstance3D in batches:
		var multi := batch.multimesh
		var poses: Array = batch.get_meta(ZoneTrail.PLACED_META)
		var peer := guest.get_node(NodePath(batch.name)) as MultiMeshInstance3D
		var expected: Array = []
		for piece: Dictionary in host.pieces:
			if piece.kind == batch.name:
				expected.append(piece.pose)
		if multi.instance_count < 3 or poses.size() != multi.instance_count or multi.mesh.get_surface_count() != 1 \
				or poses != expected or poses != peer.get_meta(ZoneTrail.PLACED_META) or batch.material_override != glow:
			return "Bad batch for %s." % batch.name
	var lights := host.find_children("*", "Light3D", true, false)
	if not lights.is_empty():
		return "The gate added a real light to the hub."
	var steam := host.find_children("*", "CPUParticles3D", true, false)
	if steam.size() != (2 if zone == OlympusDepth.ZONE else 0) \
			or host.get_child_count() != 1 + batches.size() + steam.size():
		return "The steam is on the wrong track."
	var other_steam := guest.find_children("*", "CPUParticles3D", true, false)
	for i: int in steam.size():
		var puff := steam[i] as CPUParticles3D
		var peer := other_steam[i] as CPUParticles3D
		if not puff.use_fixed_seed or puff.seed != peer.seed or puff.position != peer.position:
			return "The two views disagree on a vent."
	return ""


func test_gate_lights_follow_guest_time_and_leave_the_farm_alone() -> String:
	var elapsed := GameClock.elapsed_days
	var host_days := GameClock._host_days
	var host_limit := GameClock._host_limit
	var was_guest := FarmCommands.guest
	var farm_glow: Variant = StreetKit.material().get_shader_parameter("glow")
	var problem := ""
	var day := 1
	while Weather.storm_on(GameState.world_seed, day) or Weather.storm_on(GameState.world_seed, day + 1):
		day += 1
	FarmCommands.guest = true
	for zone: String in ZONES:
		GameClock.follow(GameClock.elapsed_at_hour(day, 12.0), GameClock.seconds_per_day, true)
		var gate := Gates.new(zone, GameState.world_seed)
		problem = _light_problem(zone, gate, day)
		gate.free()
		if problem != "":
			break
	GameClock.elapsed_days = elapsed
	GameClock._host_days = host_days
	GameClock._host_limit = host_limit
	FarmCommands.guest = was_guest
	if StreetKit.material().get_shader_parameter("glow") != farm_glow:
		return "A zone gate switched the farm lamps."
	return problem


func _light_problem(zone: String, gate: Gates, day: int) -> String:
	var skin := (gate.get_node("Gate") as MeshInstance3D).material_override as ShaderMaterial
	var dim := float(skin.get_shader_parameter("glow"))
	var tint: Vector3 = skin.get_shader_parameter("glow_tint")
	if dim != 0.0:
		return "%s glows at noon." % zone
	if (tint.x > tint.z) == (zone == AquiferDepth.ZONE):
		return "The lamp colors belong to the other gate."
	var lamps := gate.get_node("lamp") as MultiMeshInstance3D
	var glass := 0
	for color: Color in lamps.multimesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]:
		glass += int(color.a > 0.0)
	if glass == 0 or lamps.material_override != skin:
		return "%s has lamps without glowing glass." % zone
	GameClock.follow(GameClock.elapsed_at_hour(day, 22.0), GameClock.seconds_per_day, true)
	gate._process(0.0)
	if float(skin.get_shader_parameter("glow")) <= dim:
		return "%s never brightened at dusk." % zone
	var guest := Gates.new(zone, GameState.world_seed)
	var late := (guest.get_node("Gate") as MeshInstance3D).material_override as ShaderMaterial
	var problem := ""
	for what: String in ["glow", "glow_tint"]:
		if late.get_shader_parameter(what) != skin.get_shader_parameter(what):
			problem = "A late guest sees different lighting."
	guest.free()
	# A guest receives the next morning in a snapshot, without day_started.
	GameClock.follow(GameClock.elapsed_at_hour(day + 1, 6.0), GameClock.seconds_per_day, true)
	gate._process(0.0)
	if float(skin.get_shader_parameter("glow")) != dim:
		return "The gate stayed bright after the guest crossed dawn."
	return problem


func test_the_live_rock_receives_each_pool_only_in_the_four_hubs() -> String:
	var caves := Caves.new()
	return caves._each_cave(func(scene: Node, key: String) -> String:
		var rock := RockLook.skin(caves._rock(scene))
		var gate := scene.find_child("ZoneGates", true, false) as Gates
		var expected := key.get_slice(":", 0) in ZONES and key.ends_with(":0")
		if rock == null or (gate != null) != expected:
			return "Missing rock or wrong gate at %s." % key
		if gate == null:
			return "" if rock.get_shader_parameter("gate_count") in [null, 0] else "Light leaked into %s." % key
		var day := 1
		while Weather.storm_on(GameState.world_seed, day) or Weather.storm_on(GameState.world_seed, day + 1):
			day += 1
		var elapsed := GameClock.elapsed_days
		var problem := ""
		for hour: float in [12.0, 22.0, 6.0]:
			GameClock.elapsed_days = GameClock.elapsed_at_hour(day + int(hour == 6.0), hour)
			gate._process(0.0 if hour == 6.0 else RoadLamps.POLL_S)
			var count: int = rock.get_shader_parameter("gate_count")
			if count != (gate._pools.size() if hour == 22.0 else 0):
				problem = "%s has %d active pools at %s." % [key, count, GameClock.format_now()]
			if count > 0:
				var pools: PackedVector4Array = rock.get_shader_parameter("gate_pools")
				var tint: Color = rock.get_shader_parameter("gate_color")
				if pools.slice(0, count) != gate._pools or tint != gate._pool_color or tint.a <= 0.0:
					problem = "The rock lost the positions or tint at %s." % key
				var stain: float = rock.get_shader_parameter("gate_stain")
				if not is_equal_approx(stain, gate._stain) or (stain > 0.0) != key.begins_with("polar_caps"):
					problem = "Only the white snow should be tinted, not %s (%.2f)." % [key, stain]
		GameClock.elapsed_days = elapsed
		return problem)
