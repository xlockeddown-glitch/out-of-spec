extends RefCounted
## Slice 552. Measure the mounted drawings, including their transforms and packed instances.

const BridgeTests = preload("res://tests/test_bridge_ui.gd")
const World = preload("res://tests/test_claim_world.gd")
const Pool = preload("res://tests/test_cute_near_look.gd")


func _mount(node: Node) -> void:
	(Engine.get_main_loop() as SceneTree).root.add_child(node)


func _mesh(node: MeshInstance3D, opaque: bool) -> String:
	if node == null or node.mesh == null or node.mesh.get_surface_count() != 1:
		return "Missing single surface"
	var mat := node.get_active_material(0) as StandardMaterial3D
	if not mat or not mat.vertex_color_use_as_albedo or not mat.vertex_color_is_srgb or node.cast_shadow != 0:
		return "%s hides the vertex colors or casts shadows" % node.name
	if (mat.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED) != opaque:
		return "%s has the wrong coverage" % node.name
	var a: Array = node.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	if indices.is_empty() or indices.size() % 3 or v.size() != a[Mesh.ARRAY_COLOR].size() or v.size() != a[Mesh.ARRAY_NORMAL].size():
		return "Incomplete triangles on %s" % node.name
	for i: int in indices:
		if i < 0 or i >= v.size() or not v[i].is_finite() or not (a[Mesh.ARRAY_NORMAL][i] as Vector3).is_normalized():
			return "Bad vertex or normal %d on %s" % [i, node.name]
	for i: int in range(0, indices.size(), 3):
		var p: Vector3 = v[indices[i]]
		var q: Vector3 = v[indices[i + 1]]
		var r: Vector3 = v[indices[i + 2]]
		if (r - p).cross(q - p).dot(a[Mesh.ARRAY_NORMAL][indices[i]]) <= -0.0001:
			return "Inward face on %s at %s" % [node.name, p]
	return ""


func _flat(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


# Intersect a vertical line with the actual bank faces.
func _support(p: Vector3, faces: PackedVector3Array) -> float:
	for i: int in range(0, faces.size(), 3):
		var a: Vector3 = faces[i]
		if absf(a.x - p.x) > 1.0 or absf(a.z - p.z) > 1.0:
			continue
		var b: Vector3 = faces[i + 1]
		var c: Vector3 = faces[i + 2]
		var ab := _flat(b - a)
		var ac := _flat(c - a)
		var area := ab.cross(ac)
		if absf(area) < 0.000001:
			continue
		var u := _flat(p - a).cross(ac) / area
		var w := ab.cross(_flat(p - a)) / area
		if minf(u, w) >= -0.00001 and u + w <= 1.00001:
			return a.y + u * (b.y - a.y) + w * (c.y - a.y)
	return -INF


func _feet(node: MeshInstance3D, faces: PackedVector3Array, lake: bool) -> String:
	var why: String = _mesh(node, true)
	if why != "":
		return "Shore stones: " + why
	var a: Array = node.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = node.global_transform * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	var colors: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var wet: int = 0
	var sheet_faces := PackedVector3Array()
	for sheet: MeshInstance3D in node.get_parent().find_children("SoftWater*" if lake else "Water", "MeshInstance3D", false, false):
		if not lake or sheet.mesh.get_aabb().end.z >= 53.0:
			sheet_faces.append_array(sheet.global_transform * sheet.mesh.get_faces())
	# The open edge under each stone: its sides are the ones only one triangle has.
	var once: Dictionary[Vector2i, bool] = {}
	var indices: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for i: int in indices.size():
		var p: int = indices[i]
		var q: int = indices[i + 1 if i % 3 < 2 else i - 2]
		var side := Vector2i(mini(p, q), maxi(p, q))
		if not once.erase(side):
			once[side] = true
	if once.size() * 28 != v.size() * 9:
		return "Unburied or torn stones at %s" % node.get_path()
	for side: Vector2i in once:
		for foot: Vector3 in [v[side.x], (v[side.x] + v[side.y]) * 0.5]:
			if foot.y > _support(foot, faces) - 0.019:
				return "%s foot contact lost at %s" % [node.name, foot]
	# Three rings of nine points each. The crown comes last.
	if v.size() < 9 * 28 or v.size() % 28:
		return "Incomplete stone groups at %s" % node.get_path()
	for first: int in range(0, v.size(), 28):
		var top: Vector3 = v[first + 27]
		var sheet_y := _support(top, sheet_faces)
		var under: bool = false
		for j: int in 28:
			var p: Vector3 = v[first + j]
			var here: Vector2 = _flat(p)
			if lake:
				if WestRiver.cap(Terrain.cell_at(here)) != 0 or here.distance_to(Vector2(-64, 57)) < 0.8:
					return "Lake stone on editable ground or fishing approach at %s" % p
			elif not Terrain.is_near_water(Terrain.cell_at(here)):
				return "Editable ground under pond stone at %s" % p
			elif absf(p.z - 9.8) < 0.9:
				return "Ford blocked at %s" % p
			under = under or p.y < sheet_y - 0.02
		if top.y < _support(top, faces) + 0.045:
			return "%s buried in the bank at %s" % [node.name, top]
		if top.y > _support(top, faces) + 0.301 or colors[first].get_luminance() >= colors[first + 27].get_luminance():
			return "High or dark shoulder at %s" % top
		if under and top.y > sheet_y + 0.02:
			wet += 1
	return "" if wet >= 3 else "Only %d stones cross the sheet at %s" % [wet, node.name]


func _sections(banks: Array[Node], lake: bool) -> String:
	var low: float = INF
	var high: float = -INF
	if banks.is_empty():
		return "Missing bank mesh"
	var sections: Dictionary = {}
	var faces := PackedVector3Array()
	for bank: MeshInstance3D in banks:
		var why: String = _mesh(bank, false)
		if why != "":
			return why
		if lake and bank.mesh.get_aabb().end.z < 53:
			continue
		var a: Array = bank.mesh.surface_get_arrays(0)
		var v: PackedVector3Array = bank.global_transform * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		var colors: PackedColorArray = a[Mesh.ARRAY_COLOR]
		var f: PackedVector3Array = bank.global_transform * bank.mesh.get_faces()
		faces.append_array(f)
		for i: int in range(0, f.size(), 3):
			var mid: Vector3 = (f[i] + f[i + 1] + f[i + 2]) / 3.0
			if (not lake or mid.z > 56) and mid.y < CuteNearLook._ground_m(_flat(mid)) - 0.002:
				return "%s ground through face at %s" % [bank.name, mid]
		for i: int in v.size():
			var p: Vector3 = v[i]
			var at := _flat(p)
			var lift: float = p.y - CuteNearLook._ground_m(at)
			if not lake and lift < 0.029:
				return "Pond bank buried at %s" % p
			if lake and p.z < 56:
				continue
			var sheet: float = WestRiver.level_m(at) + 0.03 if lake else 1.73
			var section: int = floori(p.z) if lake else i % 96
			var mask: int = sections.get(section, 0)
			if p.y < sheet - 0.02 and colors[i].get_luminance() < 0.49:
				mask |= 1
			if p.y > sheet + 0.04 and colors[i].get_luminance() > 0.54 and a[Mesh.ARRAY_NORMAL][i].y < 0.997:
				mask |= 2
			sections[section] = mask
			if absf(p.y - sheet) < 0.24 and colors[i].a > 0.9:
				low = minf(low, lift)
				high = maxf(high, lift)
	if sections.values().count(3) < 4 or high - low < 0.05:
		return "Wet toes, dry slopes or varying crests missing at %s" % banks[-1].get_path()
	var rocks: String = "LakeStones" if lake else "PondStones"
	return _feet(banks[0].get_parent().get_node_or_null(rocks), faces, lake)


func test_pond_sections_and_foot_contact() -> String:
	var ford := Ford.new()
	_mount(ford)
	var why := _sections(ford.find_children("Bank", "MeshInstance3D", false, false), false)
	var water: MeshInstance3D = ford.get_node("Water")
	var v: PackedVector3Array = water.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var shore := CuteNearLook.shoreline()
	if v.size() != 1056 or shore.size() != 96 or not water.get_active_material(0) is ShaderMaterial:
		why = "Missing smooth ford sheet"
	for i: int in shore.size():
		if absf(shore[i] - shore[i - 1]) > 0.0301 or absf(v[960 + i].y - 1.73) > 0.001:
			why = "Pond wrap or water level at turn %d" % i
	var blocks: int = 0
	for body: StaticBody3D in ford.find_children("*", "StaticBody3D", true, false):
		var box := (body.get_child(0) as CollisionShape3D).shape as BoxShape3D
		if body.collision_layer != 1 or body.collision_mask or absf(body.position.y - 2.7) > 0.001 or absf(box.size.y - 4) > 0.001:
			why = "Deep strip changed at %s" % body.position
		for j: int in roundi(box.size.x * 2):
			var at := _flat(body.position) + Vector2.RIGHT * (j * 0.5 - box.size.x * 0.5 + 0.25)
			if Ford.gap_m(at) > 0.001:
				why = "Unexpected deep block at %s" % at
			blocks += 1
	ford.free()
	if blocks == 0 or blocks != Ford.blocks().size():
		return "Missing ford blocks"
	return why


func test_pond_edit_and_late_load() -> String:
	var pool := Pool.new()
	var why := pool.test_digging_by_the_pool_reaches_the_bank()
	return why if why != "" else pool.test_no_sand_hangs_over_a_dug_hole()


func _seam(banks: Array[Node]) -> String:
	var first: Dictionary = {}
	var pairs: int = 0
	var upstream: int = 0
	for bank: MeshInstance3D in banks:
		var a: Array = bank.mesh.surface_get_arrays(0)
		var v: PackedVector3Array = bank.global_transform * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		for i: int in v.size():
			var p: Vector3 = v[i]
			var n: Vector3 = a[Mesh.ARRAY_NORMAL][i]
			var tint: Color = a[Mesh.ARRAY_COLOR][i]
			if p.z > 41 and p.z < 53:
				upstream += 1
				if absf(p.y - Terrain.height(_flat(p), {}, true) - 0.06) > 0.001 or n.y < 0.999:
					return "Upstream bank changed at %s" % p
			if absf(p.z - 61) > 0.001:
				continue
			var x: int = roundi(p.x * 2)
			if first.has(x):
				var other: Array = first[x]
				if absf(p.y - other[0]) > 0.001 or n.distance_to(other[1]) > 0.001 or not tint.is_equal_approx(other[2]):
					return "Lake seam mismatch at %s" % p
				other[3] += 1
				pairs += 1
			else:
				first[x] = [p.y, n, tint, 1]
	# A point only one tile draws has to be clear, out where the bank has faded.
	var lone: int = 0
	for x: int in first:
		lone += int(first[x][3] == 1 and (first[x][2] as Color).a > 0.01)
	return "" if pairs >= 6 and lone == 0 and upstream > 0 else "Missing lake seam or upstream samples: %d pairs, %d alone, %d upstream" % [pairs, lone, upstream]


func test_lake_seam_shore_and_fishing() -> String:
	var river := WestRiver.new()
	_mount(river)
	var banks := river.find_children("Bank*", "MeshInstance3D", false, false)
	var why := _seam(banks)
	if why == "":
		why = _sections(banks, true)
	var other := Node3D.new()
	RiverLook.add_water(other, true)
	var stones := other.get_node_or_null("LakeStones") as MeshInstance3D
	if why == "" and (not stones or stones.mesh != river.get_node("LakeStones").mesh):
		why = "Lake stones rebuilt on second open"
	var drawn: int = 0
	for part: MeshInstance3D in river.find_children("SoftWater*", "MeshInstance3D", false, false):
		drawn += part.mesh.get_faces().size()
	other.free()
	river.free()
	var was: bool = Terrain.river_cut
	Terrain.river_cut = false
	river = WestRiver.new()
	_mount(river)
	var off: int = river.get_child_count()
	river.free()
	Terrain.river_cut = was
	if off or drawn < 10000:
		return "River guard or smooth sheet missing"
	for at: Vector2 in [Vector2(-40, 20), Vector2(-64, 57)]:
		if not Fishing.by_river(at) or WestRiver.is_lake(at) != (at.y > 53) or WestRiver.shore_m(at) <= 0.0:
			return "Wrong fishing reach or bank at %s" % at
		for i: int in 12:
			if Terrain.water_depth_m(at + Vector2.from_angle(i * TAU / 12) * 0.8) > 0.001:
				return "Wet fishing approach at %s" % at
	return why


func test_frost_relief_and_channels() -> String:
	var site := SticksBridge.build()
	_mount(site)
	var frost: MeshInstance3D = site.get_node("Called/Frost")
	var why := _mesh(frost, true)
	var a: Array = frost.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = frost.global_transform * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	var deck := SticksBridge.deck_top()
	site.free()
	# Every slope runs out thin: no frost stands like a wall where the ledge ends, or lies under the hut.
	var order: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var hut := Rect2(SticksBridge.HUT_AT - Vector2(SticksBridge.HUT_SIZE.x, SticksBridge.HUT_SIZE.z) * 0.5, Vector2(SticksBridge.HUT_SIZE.x, SticksBridge.HUT_SIZE.z))
	for i: int in range(0, order.size(), 3):
		var icy: bool = true
		for k: int in 3:
			var shade: Color = a[Mesh.ARRAY_COLOR][order[i + k]]
			icy = icy and shade.r - shade.b < 0.05
		if not icy:
			continue
		var corner: Vector3 = v[order[i]]
		if (v[order[i + 2]] - corner).cross(v[order[i + 1]] - corner).normalized().y < 0.15:
			return "Frost stands like a wall at %s" % corner
		if hut.has_point(_flat(corner)):
			return "Frost under the warm hut at %s" % corner
	var sides: Dictionary[int, Vector2] = {}
	var peaks := Vector2(INF, -INF)
	var tones := Vector2(INF, -INF)
	for i: int in v.size():
		var p: Vector3 = v[i]
		var at := _flat(p)
		var h: float = p.y - ClaimPatch.ground(at).y
		if h > 0.19 or p.y >= deck or not Rect2(78, -60, 8, 22).grow(0.001).has_point(at):
			return "Frost beyond soil or through deck at %s" % p
		if h <= 0.0:
			continue
		if (a[Mesh.ARRAY_NORMAL][i] as Vector3).y < 0.0:
			why = "Frost turned from the camera at %s" % p
		if (p.x >= 79 and p.x <= 83 or p.z > -40) and h > 0.041:
			why = "Frost on foot route at %s" % p
		var row := floori(p.z)
		var edge: Vector2 = sides.get(row, Vector2(INF, -INF))
		sides[row] = Vector2(minf(edge.x, p.x), maxf(edge.y, p.x))
		var color: Color = a[Mesh.ARRAY_COLOR][i]
		# Only the frost: the rocks between the heaps are red and would hide flat frost.
		if color.r - color.b < 0.05:
			peaks = Vector2(minf(peaks.x, h), maxf(peaks.y, h))
		var light: float = color.get_luminance()
		tones = Vector2(minf(tones.x, light), maxf(tones.y, light))
	if peaks.y - peaks.x < 0.08:
		return "Frost relief lost at (82, -49)"
	if why != "":
		return why
	if tones.y - tones.x < 0.38 or sides.size() < 15:
		return "Missing rock or ice at the gap"
	for side: int in 2:
		var outline: Array = sides.values().map(func(row: Vector2) -> float: return row[side])
		if outline.max() - outline.min() < 0.5:
			return "Straight frost side %d" % side
	return ""


func test_gap_walk_work_and_overlay() -> String:
	var ui := BridgeTests.new()
	return await ui._on_the_farm(func(world: World, farm: Node) -> String:
		var borders: FarmBorders = farm.get_node("WorldView/WorldViewport/World/FarmBorders")
		var key := world._press(KEY_F8)
		farm._unhandled_input(key)
		var hidden: bool = not (borders.get_node("Drifts").is_visible_in_tree() or borders.get_node("Pebbles").is_visible_in_tree())
		farm._unhandled_input(key)
		if not hidden or not borders.visible or borders.get_node("Drifts").material_override != borders._ground.material:
			return "F8 or ground material missed frost drifts"
		var site: SticksBridge = farm._sticks_bridge
		var walker: Walker = ui._own(farm)
		ui._show_stage("misfit")
		await ui._settle(world)
		if farm._bridge_target().get("verb") != "Work at the long table":
			return "No table work at %s" % walker.position
		await ui._put(world, walker, Vector2(86.7, -36.3))
		if await ui._go(world, walker, Vector2(86.7, -40.7), 4) > 0.2:
			return "Blocked beside WarmHut at %s" % walker.position
		for stage: Array in [["misfit", "", 3], ["bridged", "", 11], ["chosen", "bar", 13], ["chosen", "cards", 11]]:
			ui._show_stage(stage[0], stage[1])
			await ui._settle(world)
			var active: int = 0
			for body: StaticBody3D in site._solids:
				active += int(body.collision_layer == 1)
			if active != stage[2] or site._solids.size() != 14 or not site.get_node("Called/Frost").is_visible_in_tree():
				return "Wrong solids or frost at %s (%d active)" % [stage, active]
			if stage[0] == "bridged":
				await ui._put(world, walker, BridgeCase.MIDDLE_AT)
				if farm._bridge_target().get("verb") != "Talk on the bridge":
					return "No bridge talk at %s" % walker.position
		return "")


func test_border_layout_and_extra_cells() -> String:
	var borders := FarmBorders.new()
	_mount(borders)
	var why: String = ""
	for world_seed: int in [0, 7, 357, 424242]:
		borders.build(world_seed)
		why = _border(borders, world_seed)
		if why != "":
			break
	borders.free()
	return why


func _border(b: FarmBorders, world_seed: int) -> String:
	var base := b._work_out(world_seed)
	var large: Array[Vector3] = []
	var placed: Array = []
	for big: bool in [true, false]:
		for rock: Dictionary in base.stones:
			if (rock["size"].x > FarmBorders.SMALL_M) != big:
				continue
			placed.append(rock)
			if rock["size"].x >= 0.5:
				large.append(Vector3(rock.at.x, rock.at.y, rock["size"].x))
	if b.big_ones() != large or placed.size() != b.stones.size() or b.drifts.size() != base.drifts.size():
		return "Changed obstacles or layout on seed %d" % world_seed
	var drawn: Array = b.stones + b.drifts
	placed.append_array(base.drifts)
	for i: int in placed.size():
		for field: String in placed[i]:
			if drawn[i][field] != placed[i][field]:
				return "Changed %s at %s" % [field, placed[i].at]
	var extra: Array[Dictionary] = b._fingers
	var sides: Dictionary = {}
	var outer := Vector2i.MAX
	for piece: Dictionary in extra:
		var pose: Transform3D = piece.pose
		var at := _flat(pose.origin)
		var cold: bool = BiomeData.biome_at(at) == &"frost_flats"
		sides[cold] = true
		for stone: Dictionary in b.stones:
			# Its middle and eight places near its rim: a finger ends beside a stone, not inside it.
			for turn: int in 9:
				var rim := Vector3.ZERO if turn == 8 else Vector3(0.9, 0, 0).rotated(Vector3.UP, turn * TAU / 8.0)
				if _flat(pose.affine_inverse() * ((stone.pose as Transform3D) * rim)).length() < 1.0:
					return "Frost or grit lies over a stone at %s on seed %d" % [at, world_seed]
		if pose.basis.y.y < 0.06 or pose.basis.y.y > 0.2 or not Rect2(-25, -72, 38, 20).has_point(at):
			return "Low or off-site frost at %s" % at
		for cell: Vector2i in piece.cells:
			if cell != Terrain.cell_at(at) and b.shown_on(cell) > 0 and not GameState.dug.has(cell):
				outer = cell
	# They lie in the small stones' batch, behind them, and hide under numbers past every older piece.
	var batch := b._pebbles_drawn
	if sides.size() < 2 or extra.size() > 24 or batch.instance_count != b.stones.size() - b._large + extra.size() or b._drifts_drawn.instance_count != b.drifts.size() or outer == Vector2i.MAX:
		return "Missing border fingers or outer cells on seed %d" % world_seed
	var before := batch.visible_instance_count
	GameState.dug[outer] = 1
	b._refresh()
	var gone: bool = batch.visible_instance_count < before and b.shown_on(outer) == 0
	GameState.dug.erase(outer)
	b._refresh()
	if not gone or batch.visible_instance_count != before:
		return "Drift edit or undo failed at %s" % outer
	# The first and last piece of every kind, hidden together: each batch loses its own and no other.
	var small_from: int = b._large
	var drifts_from: int = b.stones.size()
	var fingers_from: int = drifts_from + b.drifts.size()
	var full := Vector3i(b._stones_drawn.visible_instance_count, before, b._drifts_drawn.visible_instance_count)
	for i: int in [small_from - 1, small_from, drifts_from - 1, drifts_from, fingers_from - 1, fingers_from, fingers_from + extra.size() - 1]:
		b._hidden[i] = true
	b._pack()
	var left := Vector3i(b._stones_drawn.visible_instance_count, batch.visible_instance_count, b._drifts_drawn.visible_instance_count)
	b._refresh()
	if full - left != Vector3i(1, 4, 2):
		return "Hid %s boulders, small pieces and drifts together on seed %d" % [full - left, world_seed]
	b.build(world_seed)
	return "" if b._pebbles_drawn.visible_instance_count == before else "Drifts changed on rebuild"
