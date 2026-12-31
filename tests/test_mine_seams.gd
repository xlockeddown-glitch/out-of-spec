extends RefCounted

const RARE: Array[String] = ["", "ironstone_vein", "quartz_seam", "quartz_seam", "banded_quartz", "citrine_pocket", "prismatic_vein"]
const DAYS: Array[int] = [0, 1, 2]


# Pre-change tube draw, three xxyy pairs per seed. Cycle the six levels and five days.
const TUBES: Array[String] = [
	"111611111104", "120511071116", "110511041108", "101611051106", "110910161107", "131412111317",
	"101112111105", "131512041208", "120710091208", "130113111105", "121013181306", "111013181212",
	"110813021208", "131612161314", "121011041206", "120111161001", "110911051007", "111511071108",
	"100511071105", "120912041303", "120911091110", "120713151216", "100810071314", "131612151314",
	"100112031304", "120912061111", "111112161105", "111013091002", "101610041108", "131711031204",
	"120713101216", "110612161208", "110812061208", "120912161318", "100412101209", "121312071314",
	"110610051004", "130412091305", "111012071111", "120912071208", "131313151207", "120311081318",
	"121012091211", "131611161204", "130712041104", "131010161004", "110712071105", "110312091206",
	"131511061208", "110412161109", "131713081111", "100413141002", "120713071208", "101113181211",
	"100313031005", "120811051108", "131711161007", "120913031109", "130713151107", "110512061208",
]


func test_tube_seams_match_the_old_draw() -> String:
	for seed_id: int in TUBES.size():
		var depth: int = 1 + seed_id % 6
		var drawn: String = ""
		for seam: Dictionary in HandMining.zone_seams(ZoneDepth.ZONE, seed_id, depth, 1 + seed_id % 5):
			var index: int = drawn.length() >> 2
			if seam.id != "d%d_seam%d" % [depth, index] or seam.node.id != ("stone_seam" if index < 2 else "smoky_quartz"):
				return "Wrong tube deposit at seed %d" % seed_id
			drawn += "%02d%02d" % [seam.cell.x, seam.cell.y]
		if drawn != TUBES[seed_id]:
			return "Tube draw at seed %d was %s, expected %s" % [seed_id, drawn, TUBES[seed_id]]
	return ""


func test_mine_seams_keep_the_passage_rules() -> String:
	var seen_plan: Dictionary = {}
	for seed_id: int in 200:
		for depth: int in range(1, MineDepth.MAX_DEPTH + 1):
			for day: int in DAYS:
				var base: int = ZoneDepth.stream(seed_id, MineDepth.ZONE, depth, day)
				var layout: Dictionary = MineDepth.layout(seed_id, depth, day)
				if layout.has("plan"):
					seen_plan[layout.plan] = true
				var seams: Array[Dictionary] = HandMining.zone_seams(MineDepth.ZONE, seed_id, depth, day)
				var why: String = _seams_ok(seed_id, depth, day, layout, seams)
				if why != "":
					return why
				if depth > 1:
					var fallback: Dictionary = MineDepth.layout_on(MineDepth.old_floor(base), base, depth, day)
					var old: Array[Dictionary] = HandMining._mine_seams(fallback, base)
					why = _seams_ok(seed_id, depth, day, fallback, old)
					if why != "":
						return "Fallback " + why
	if seen_plan.size() != MinePlans.PLANS.size():
		return "Saw %d plans" % seen_plan.size()
	return ""


func test_seam_search_cost_on_crowded_and_large_floors() -> String:
	# Reachable cells are unique. In each of the four (x, y) parity groups
	# all cells are mutually legal, so at most eight cells can yield only two.
	var cluster: Array[Vector2i] = []
	for x: int in 4:
		for y: int in 2:
			cluster.append(Vector2i(x, y))
	var large: Array[Vector2i] = []
	for x: int in 32:
		for y: int in 32:
			large.append(Vector2i(x, y))
	for base: int in 256:
		var visits: Array[int] = [0, 0, 0]
		if HandMining._pick_seams(cluster.duplicate(), base, 0, visits).size() != 2:
			return "The crowded floor must yield exactly two seams."
		# Eight first picks and twelve legal pairs (three pairs of columns, four ways each).
		if visits != [8, 12, 0]:
			return "Crowded floor at seed %d visited %s candidates by depth." % [base, visits]
		# Each pick rules out at most nine cells. Above 18 the first branch must finish.
		visits.fill(0)
		if HandMining._pick_seams(large.duplicate(), base, 0, visits).size() != 3 or visits != [1, 1, 1]:
			return "Large floor at seed %d visited %s candidates by depth." % [base, visits]
	return ""


func test_shoring_does_not_move_a_seam() -> String:
	var base: int = ZoneDepth.stream(4, MineDepth.ZONE, 3, 1)
	var before: Array[Dictionary] = HandMining.zone_seams(MineDepth.ZONE, 4, 3, 1)
	var safe: Dictionary = MineDepth.layout(4, 3, 1, MineDepth.ROCKFALL_IDS, MineDepth.BAD_AIR_IDS, MineDepth.CHARGE_IDS)
	return "" if before == HandMining._mine_seams(safe, base) else "Making the mine safe moved a seam"


func _seams_ok(seed_id: int, depth: int, day: int, layout: Dictionary, seams: Array[Dictionary]) -> String:
	var where: String = "%d/%d/%d" % [seed_id, depth, day]
	if seams.size() != 3 and not (depth == MineDepth.MAX_DEPTH and not layout.has("plan") and seams.size() == 2):
		return "%d seams at %s" % [seams.size(), where]
	var grid: PackedStringArray = layout.grid
	var walls: Array[Vector2i] = []
	for fall: Dictionary in layout.rockfalls:
		walls.append(fall.cell)
		walls.append(fall.cell + MineDepth.across_of(layout, fall.room))
	var open: Dictionary = preload("res://tests/test_mine_plans.gd").new()._reach(grid, walls)
	var ban: Dictionary = ZoneDepth.ring_cells(depth, 1)
	if layout.has("plan"):
		for cell: Vector2i in MinePlans.decor_cells(MinePlans.plan_of(layout)):
			ban[cell] = true
	else:
		for cell: Vector2i in ZoneScatter.MINE_DEPTH_DECOR:
			ban[cell] = true
	ban[Vector2i(14, 15)] = true
	var keep_clear: Array[Vector2i] = []
	for item: Dictionary in layout.finds + layout.charges:
		keep_clear.append(item.cell)
	for index: int in layout.rooms.size():
		keep_clear.append(layout.mouths[index])
		keep_clear.append(layout.mouths[index] + MineDepth.across_of(layout, index))
	# On a short floor check every possible triple, including placements that move both picks.
	if seams.size() < 3:
		var options: Array[Vector2i] = []
		for cell: Vector2i in open:
			if _fits(layout, cell, ban, keep_clear):
				for a: Vector2i in options:
					for b: Vector2i in options:
						if a.distance_squared_to(b) > 2 and a.distance_squared_to(cell) > 2 and b.distance_squared_to(cell) > 2:
							return "Three seams fit at %s: %s, %s, %s" % [where, a, b, cell]
				options.append(cell)
	for index: int in seams.size():
		var seam: Dictionary = seams[index]
		var cell: Vector2i = seam.cell
		if seam.kind != "seam" or seam.id != "d%d_seam%d" % [depth, index]:
			return "Id at %s" % where
		var want: String = "stone_seam" if index < 2 else RARE[depth]
		if seam.node.id != want:
			return "Expected %s at %s" % [want, where]
		if not open.has(cell) or not _fits(layout, cell, ban, keep_clear):
			return "Bad cell %s at %s" % [cell, where]
		keep_clear.append(cell)
	return ""


func _fits(layout: Dictionary, cell: Vector2i, ban: Dictionary, keep_clear: Array[Vector2i]) -> bool:
	var grid: PackedStringArray = layout.grid
	if ban.has(cell) or MineDepth.pocket_in_reach(layout, TunnelRock.at_in(grid, cell)):
		return false
	for room: Rect2i in layout.rooms:
		if room.has_point(cell):
			return false
	for other: Vector2i in keep_clear:
		if cell.distance_squared_to(other) <= 2:
			return false
	var horizontal: String = grid[cell.y][cell.x - 1] + grid[cell.y][cell.x + 1]
	var vertical: String = grid[cell.y - 1][cell.x] + grid[cell.y + 1][cell.x]
	return horizontal != "##" and vertical != "##" and horizontal + vertical != "...."


func _toward_camera() -> Vector3:
	var camera := IsoCamera.new()
	camera.rotation_degrees = Vector3(camera.pitch_deg, camera.yaw_deg, 0)
	var toward := camera.basis.z
	camera.free()
	return toward


func _blocked(blocks: MultiMeshInstance3D, from: Vector3, toward: Vector3) -> bool:
	# Blocks are axis-aligned boxes. Use the poses sent to the renderer.
	var box := blocks.multimesh.mesh.get_aabb()
	for pose: Transform3D in blocks.get_meta(&"blocks"):
		if (pose * box).intersects_ray(from, toward) != null:
			return true
	return false


func test_south_wall_at_the_landing_leaves_the_quartz_visible() -> String:
	var zone := ZoneDepth.local_zone
	var depth := ZoneDepth.local_depth
	var layout := ZoneDepth.local_layout
	ZoneDepth.set_local(2, MinePlans.build(MinePlans.PLANS[4], 0, 2), MineDepth.ZONE)
	var rock := MineRock.new()
	rock._build_blocks()
	var marker := Node3D.new()
	var cell := Vector2i(15, 14)
	marker.position = TunnelRock.at(cell)
	ColonyMine._set_against_rock(marker, cell)
	var toward := _toward_camera()
	rock.show_seam(marker, toward)
	var blocks := rock.get_node("Blocks") as MultiMeshInstance3D
	var poses: Array[Transform3D] = blocks.get_meta(&"blocks")
	var seen := false
	var problem := ""
	if _blocked(blocks, marker.position + Vector3.UP * 0.3, toward):
		problem = "The landing wall covers the quartz."
	for pose: Transform3D in poses:
		if TunnelRock.cell_of(pose.origin) != Vector2i(15, 15):
			continue
		seen = true
		if pose.origin.y + pose.basis.y.y * 0.5 <= 0.25:
			problem = "The solid wall lost its rock crown."
	if not seen or not marker.position.is_equal_approx(Vector3(10.5, 0, 11.05)):
		problem = "Missing the south wall or its seam."
	rock.free()
	marker.free()
	ZoneDepth.set_local(depth, layout, zone)
	return problem


# The shader pushes the drawn rock up to warp_m past its box, which no headless test can
# see. A seam behind a wall has to stand at least that far in front of the face.
func test_a_seam_behind_a_wall_stands_clear_of_the_drawn_rock() -> String:
	var zone := ZoneDepth.local_zone
	var depth := ZoneDepth.local_depth
	var layout := ZoneDepth.local_layout
	var toward := _toward_camera()
	var rock := MineRock.new()
	rock._build_blocks()
	rock._apply_mine_rock_look()
	var shader := (rock.get_node("Blocks") as MultiMeshInstance3D).multimesh.mesh.surface_get_material(0) as ShaderMaterial
	var reach: float = 0.45
	if shader != null and shader.get_shader_parameter(&"warp_m") != null:
		reach = shader.get_shader_parameter(&"warp_m")
	var problem := ""
	var tried := 0
	for world: int in [0, 357]:
		for level: int in [1, 2, 3, 4]:
			ZoneDepth.set_local(level, MineDepth.layout(world, level, 12), MineDepth.ZONE)
			var seams := HandMining.zone_seams(MineDepth.ZONE, world, level, 12)
			var finds := ZoneDepthProps.new()
			finds.build_finds({"finds": seams}, [])
			for seam: Dictionary in seams:
				var marker := finds.find_node(seam.id)
				ColonyMine._set_against_rock(marker, seam.cell)
				var out := marker.basis.z.normalized()
				if out.dot(toward) >= 0.0:
					continue
				tried += 1
				var face := TunnelRock.at(seam.cell) - out * TunnelRock.CELL_M * 0.5
				rock.show_seam(marker, toward)
				var specimen := marker.get_node("Specimen") as MeshInstance3D
				var back := (marker.position - face).dot(out) + (specimen.transform * specimen.mesh.get_aabb()).position.z
				if back < reach or TunnelRock.cell_of(marker.position) != seam.cell:
					problem = "seed %d depth %d %s: the back is %.2f m from a wall drawn %.2f m out" % [world, level, seam.id, back, reach]
			finds.free()
	if tried == 0:
		problem = "no seam stood behind a wall"
	rock.free()
	ZoneDepth.set_local(depth, layout, zone)
	return problem


func test_the_fixed_camera_sees_through_scatter() -> String:
	var zone := ZoneDepth.local_zone
	var depth := ZoneDepth.local_depth
	var layout := ZoneDepth.local_layout
	var toward := _toward_camera()
	for place: String in [MineDepth.ZONE, ZoneDepth.ZONE]:
		for world: int in 20:
			for level: int in range(1, ZoneDepth.max_depth_of(place) + 1):
				var why := _sightline(place, world, level, 1 + world % 5, toward)
				if why != "":
					ZoneDepth.set_local(depth, layout, zone)
					return "%s %d/%d: %s" % [place, world, level, why]
	ZoneDepth.set_local(depth, layout, zone)
	return ""


func _sightline(zone: String, world: int, depth: int, day: int, toward: Vector3) -> String:
	var layout := ZoneScatter._plain_layout(zone, depth, world, day)
	ZoneDepth.set_local(depth, layout, zone)
	var seams := HandMining.zone_seams(zone, world, depth, day)
	var before := seams.duplicate(true)
	var list := ZoneScatter.zone_props(zone, depth, world, day, layout)
	var kept := ColonyMine.scatter_by_seams(list, seams, toward)
	var drawing := ZoneScatter.build_scatter(null, kept)
	var finds := ZoneDepthProps.new()
	finds.build_finds({"finds": seams}, [])
	var rock: TunnelRock = MineRock.new() if zone == MineDepth.ZONE else TunnelRock.new()
	rock._build_blocks()
	var blocks := rock.get_node("Blocks") as MultiMeshInstance3D
	if rock is MineRock:
		for seam: Dictionary in seams:
			var marker := finds.find_node(seam.id)
			ColonyMine._set_against_rock(marker, seam.cell)
			rock.show_seam(marker, toward)
	var problem := ""
	for seam: Dictionary in seams:
		var marker := finds.find_node(seam.id)
		var specimen := marker.get_node("Specimen") as MeshInstance3D
		var middle := marker.transform * specimen.transform * specimen.mesh.get_aabb().get_center()
		if _blocked(blocks, middle, toward):
			problem = "Rock covers " + str(seam.id)
		for prop: Dictionary in kept:
			if Rect2i(seam.cell, Vector2i(2, 2)).has_point(prop.cell):
				problem = "Scatter in front of " + str(seam.id)
			var part := drawing.get_node(NodePath(str(prop.kind))) as MultiMeshInstance3D
			# Use the pose sent to the renderer. Headless readback loses it.
			var pose := ZoneScatter.transform_of(prop) * ZoneScatter.model_fit(prop.kind)
			var box: AABB = pose * part.multimesh.mesh.get_aabb()
			if box.grow(0.25).intersects_ray(middle, toward) == null:
				continue
			for surface: int in part.multimesh.mesh.get_surface_count():
				for vertex: Vector3 in part.multimesh.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
					var delta: Vector3 = pose * vertex - middle
					if delta.dot(toward) > 0 and delta.cross(toward).length() < 0.25:
						problem = "%s covers %s" % [prop.kind, seam.id]
	finds.free()
	rock.free()
	drawing.free()
	return problem if seams == before else "Drawing changed the seam picks or ids."
