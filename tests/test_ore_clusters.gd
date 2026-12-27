extends RefCounted
## Slice 779: distinct ore clusters seated into sloping ground, scaled to the
## adult walker, leaving broken stumps and an empty crack while mined.

const SCENE: String = "res://scenes/main_farm.tscn"
const NEIGHBOUR_MAX_M: float = 17.0
const HIP_MIN_M: float = 0.55
const CHEST_MAX_M: float = 0.98
const FIST_MIN_M: float = 0.08
const FIST_MAX_M: float = 0.16
const STUMP_MIN_TOP_M: float = 0.12


func _live_fissures() -> Array:
	var pattern := RegEx.new()
	pattern.compile(r'\[node name="(Fissure[A-Z])" type="Node3D" parent="[^"]*/Fissures"\]\s*position = Vector3\(([-0-9.]+), ([-0-9.]+), ([-0-9.]+)\)')
	var holder := Node3D.new()
	holder.name = "OreClusterTestHolder"
	(Engine.get_main_loop() as SceneTree).root.add_child(holder)
	var fissures: Array[OreFissure] = []
	for hit: RegExMatch in pattern.search_all(FileAccess.get_file_as_string(SCENE)):
		var fissure := OreFissure.new()
		fissure.name = hit.get_string(1)
		fissure.position = Vector3(float(hit.get_string(2)), float(hit.get_string(3)), float(hit.get_string(4)))
		holder.add_child(fissure)
		fissures.append(fissure)
	return [holder, fissures]


func _cleanup(holder: Node) -> void:
	if holder != null:
		if holder.get_parent() != null:
			holder.get_parent().remove_child(holder)
		holder.free()


## Single cells around the spot that can be dug, so each can be tried alone.
func _dig_cells_near(fissure: OreFissure) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var middle := Vector2i(floori(fissure.position.x / Terrain.CELL_M), floori(fissure.position.z / Terrain.CELL_M))
	for dx: int in range(-1, 2):
		for dz: int in range(-1, 2):
			var cell: Vector2i = middle + Vector2i(dx, dz)
			if Terrain.can_dig(cell) and not Terrain.is_near_water(cell):
				cells.append(cell)
	return cells


## How far the highest stump vertex stands above the ground at the spot's centre.
func _stump_top_above_ground(fissure: OreFissure, dug: Dictionary[Vector2i, int]) -> float:
	var stumps := fissure._visual.find_child("stumps", true, false) as Node3D
	var center := Vector2(fissure.global_position.x, fissure.global_position.z)
	var ground: float = Terrain.height(center, dug)
	var top: float = -INF
	for v: Vector3 in _world_vertices(stumps):
		top = maxf(top, v.y - ground)
	return top


func _ground_normal(center: Vector2, dug: Dictionary[Vector2i, int]) -> Vector3:
	var s: float = 0.75
	var tx := Vector3(2.0 * s, Terrain.height(center + Vector2(s, 0.0), dug) - Terrain.height(center - Vector2(s, 0.0), dug), 0.0)
	var tz := Vector3(0.0, Terrain.height(center + Vector2(0.0, s), dug) - Terrain.height(center - Vector2(0.0, s), dug), 2.0 * s)
	return tz.cross(tx).normalized()


func _world_vertices(root: Node3D) -> PackedVector3Array:
	var out := PackedVector3Array()
	var nodes: Array[Node] = root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		nodes.append(root)
	for node: Node in nodes:
		var mi := node as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var xf: Transform3D = mi.global_transform
		for s: int in mi.mesh.get_surface_count():
			var arrays: Array = mi.mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			for v: Vector3 in verts:
				out.append(xf * v)
	return out


func _stone_components(mi: MeshInstance3D) -> Array[AABB]:
	var boxes: Array[AABB] = []
	if mi == null or mi.mesh == null:
		return boxes
	var xf: Transform3D = mi.global_transform
	for s: int in mi.mesh.get_surface_count():
		var arrays: Array = mi.mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		if verts.is_empty() or indices.is_empty():
			continue
		var parent := PackedInt32Array()
		parent.resize(verts.size())
		for i: int in verts.size():
			parent[i] = i
		for t: int in range(0, indices.size(), 3):
			var a: int = indices[t]
			var b: int = indices[t + 1]
			var c: int = indices[t + 2]
			_union(parent, a, b)
			_union(parent, a, c)
		var groups: Dictionary[int, AABB] = {}
		for i: int in verts.size():
			var r: int = _find(parent, i)
			var w: Vector3 = xf * verts[i]
			if not groups.has(r):
				groups[r] = AABB(w, Vector3.ZERO)
			else:
				groups[r] = groups[r].expand(w)
		for box: AABB in groups.values():
			boxes.append(box)
	return boxes


## The vertices of the mound itself: the largest connected piece of the rock mesh
## (the stones around it are separate pieces).
func _mound_vertices(mi: MeshInstance3D) -> PackedVector3Array:
	var out := PackedVector3Array()
	if mi == null or mi.mesh == null:
		return out
	var xf: Transform3D = mi.global_transform
	for s: int in mi.mesh.get_surface_count():
		var arrays: Array = mi.mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var parent := PackedInt32Array()
		parent.resize(verts.size())
		for i: int in verts.size():
			parent[i] = i
		for tri: int in range(0, indices.size(), 3):
			_union(parent, indices[tri], indices[tri + 1])
			_union(parent, indices[tri], indices[tri + 2])
		var count: Dictionary[int, int] = {}
		for i: int in verts.size():
			var r: int = _find(parent, i)
			count[r] = count.get(r, 0) + 1
		var best: int = -1
		for r: int in count:
			if best == -1 or count[r] > count[best]:
				best = r
		for i: int in verts.size():
			if _find(parent, i) == best:
				out.append(xf * verts[i])
	return out


func _find(parent: PackedInt32Array, x: int) -> int:
	var cur: int = x
	while parent[cur] != cur:
		parent[cur] = parent[parent[cur]]
		cur = parent[cur]
	return cur


func _union(parent: PackedInt32Array, a: int, b: int) -> void:
	var ra: int = _find(parent, a)
	var rb: int = _find(parent, b)
	if ra != rb:
		parent[rb] = ra


func test_at_least_four_distinct_cluster_models_are_in_use_and_differ_in_outline() -> String:
	var live: Array = _live_fissures()
	var holder: Node = live[0]
	var fissures: Array[OreFissure] = live[1]
	var seen_paths: Dictionary[String, bool] = {}
	var outlines: Dictionary[String, Vector3] = {}
	var problem: String = ""
	for fissure: OreFissure in fissures:
		var path: String = fissure._visual.scene_file_path
		if not path.begins_with("res://assets/voxels_cute/"):
			problem = "%s drew '%s' instead of a cute cluster model." % [fissure.name, path]
			break
		seen_paths[path] = true
		if not outlines.has(path):
			var raw: Node3D = (load(path) as PackedScene).instantiate() as Node3D
			var crystals := raw.find_child("emit_crystals", true, false) as MeshInstance3D
			if crystals == null or crystals.mesh == null:
				raw.free()
				problem = "%s has no emit_crystals mesh." % path
				break
			outlines[path] = crystals.mesh.get_aabb().size
			raw.free()
	if problem == "" and seen_paths.size() < 4:
		problem = "Only %d distinct cluster models are in use across the eight spots: %s" % [seen_paths.size(), seen_paths.keys()]
	if problem == "":
		var keys: Array[String] = outlines.keys()
		for i: int in keys.size():
			for j: int in range(i + 1, keys.size()):
				if outlines[keys[i]].distance_to(outlines[keys[j]]) < 0.15:
					problem = "%s and %s have nearly the same crystal outline (%s vs %s)." % [keys[i], keys[j], outlines[keys[i]], outlines[keys[j]]]
	_cleanup(holder)
	return problem


func test_neighbours_differ_and_second_load_matches() -> String:
	var first_live: Array = _live_fissures()
	var first_holder: Node = first_live[0]
	var first: Array[OreFissure] = first_live[1]
	var problem: String = ""
	for i: int in first.size():
		var a: OreFissure = first[i]
		var sz: float = a.spot_size()
		if sz < 0.90 or sz > 1.15:
			problem = "%s size %s is outside 0.90..1.15." % [a.name, sz]
			break
		var pos_a := Vector2(a.global_position.x, a.global_position.z)
		for j: int in range(i + 1, first.size()):
			var b: OreFissure = first[j]
			var pos_b := Vector2(b.global_position.x, b.global_position.z)
			if pos_a.distance_to(pos_b) <= NEIGHBOUR_MAX_M:
				if a._visual.scene_file_path == b._visual.scene_file_path or a.spot_shape() == b.spot_shape():
					problem = "Neighbouring clusters %s and %s (%.1f m apart) share %s." % [a.name, b.name, pos_a.distance_to(pos_b), a._visual.scene_file_path]
					break
		if problem != "":
			break
	var second_live: Array = _live_fissures()
	var second_holder: Node = second_live[0]
	var second: Array[OreFissure] = second_live[1]
	if problem == "" and second.size() != first.size():
		problem = "Second load produced %d fissures, expected %d." % [second.size(), first.size()]
	for i: int in first.size():
		if problem != "":
			break
		var a: OreFissure = first[i]
		var b: OreFissure = second[i]
		if a.name != b.name or a._visual.scene_file_path != b._visual.scene_file_path:
			problem = "Second load changed %s model (%s vs %s)." % [a.name, a._visual.scene_file_path, b._visual.scene_file_path]
		elif not is_equal_approx(a.spot_turn_deg(), b.spot_turn_deg()) or not is_equal_approx(a.spot_size(), b.spot_size()):
			problem = "Second load changed %s turn or size." % a.name
		elif not a._visual.global_transform.is_equal_approx(b._visual.global_transform):
			problem = "Second load changed %s transform." % a.name
	_cleanup(first_holder)
	_cleanup(second_holder)
	return problem


func test_every_clusters_lowest_point_is_in_the_ground_at_all_eight_spots() -> String:
	var saved_dug: Dictionary[Vector2i, int] = GameState.dug.duplicate()
	GameState.dug.clear()
	var live: Array = _live_fissures()
	var holder: Node = live[0]
	var fissures: Array[OreFissure] = live[1]
	var problem: String = ""
	var empty_dug: Dictionary[Vector2i, int] = {}
	var max_slope_deg: float = 0.0
	for fissure: OreFissure in fissures:
		var center := Vector2(fissure.global_position.x, fissure.global_position.z)
		var verts: PackedVector3Array = _world_vertices(fissure._visual)
		if verts.is_empty():
			problem = "%s has no vertices." % fissure.name
			break
		var lowest_rel: float = INF
		var sector_low := PackedFloat32Array()
		sector_low.resize(8)
		sector_low.fill(INF)
		var low_ys: Array[float] = []
		for v: Vector3 in verts:
			var ground: float = Terrain.height(Vector2(v.x, v.z), empty_dug)
			var rel: float = v.y - ground
			lowest_rel = minf(lowest_rel, rel)
			var offset := Vector2(v.x, v.z) - center
			var dist: float = offset.length()
			if dist >= 0.30 and dist <= 0.85:
				var bucket: int = posmod(int(floor((atan2(offset.y, offset.x) + PI) / (TAU / 8.0))), 8)
				sector_low[bucket] = minf(sector_low[bucket], rel)
			if rel < 0.0:
				low_ys.append(rel)
		if lowest_rel > -0.02:
			problem = "%s lowest point is not in the ground (%.3f m relative to terrain)." % [fissure.name, lowest_rel]
			break
		for bucket: int in 8:
			if sector_low[bucket] > 0.0:
				problem = "%s leaves a gap above sloping ground in sector %d (%.3f m)." % [fissure.name, bucket, sector_low[bucket]]
				break
		if problem != "":
			break
		low_ys.sort()
		if low_ys.size() < 8 or low_ys[low_ys.size() - 1] - low_ys[0] < 0.05:
			problem = "%s underside is flat instead of rounded into the soil." % fissure.name
			break
		var normal: Vector3 = _ground_normal(center, empty_dug)
		var up: Vector3 = fissure._visual.global_transform.basis.y.normalized()
		var off_deg: float = rad_to_deg(up.angle_to(normal))
		if off_deg > 4.0:
			problem = "%s leans %.1f degrees off the slope (limit 4)." % [fissure.name, off_deg]
			break
		max_slope_deg = maxf(max_slope_deg, rad_to_deg(Vector3.UP.angle_to(normal)))
		# The widest part of the skirt rim must meet the ground, not float: one
		# vertex in every sector between 0.55 and 1.0 m within 6 cm of it.
		var rim_near := PackedFloat32Array()
		rim_near.resize(8)
		rim_near.fill(INF)
		for v: Vector3 in verts:
			var o := Vector2(v.x, v.z) - center
			if o.length() >= 0.55 and o.length() <= 1.0:
				var b: int = posmod(int(floor((atan2(o.y, o.x) + PI) / (TAU / 8.0))), 8)
				rim_near[b] = minf(rim_near[b], absf(v.y - Terrain.height(Vector2(v.x, v.z), empty_dug)))
		for b: int in 8:
			if rim_near[b] > 0.06:
				problem = "%s rim floats or is buried in sector %d (nearest %.3f m from the ground)." % [fissure.name, b, rim_near[b]]
				break
		if problem != "":
			break
	if problem == "" and max_slope_deg < 3.0:
		problem = "No spot is on a slope of 3 degrees or more (max %.1f), so the tilt is not tested." % max_slope_deg
	_cleanup(holder)
	GameState.dug = saved_dug
	return problem


func test_height_and_stones_match_walker_scale() -> String:
	var walker_hip_m: float = WalkerModel.CUTE_HIP_VOXELS * WalkerModel.VOXEL_M
	var walker_chest_m: float = WalkerModel.COLLAR_M
	if walker_hip_m < 0.40 or walker_chest_m > 1.05:
		return "Walker reference heights shifted (hip %.2f m, collar %.2f m)." % [walker_hip_m, walker_chest_m]
	var saved_dug: Dictionary[Vector2i, int] = GameState.dug.duplicate()
	GameState.dug.clear()
	var empty_dug: Dictionary[Vector2i, int] = {}
	var live: Array = _live_fissures()
	var holder: Node = live[0]
	var fissures: Array[OreFissure] = live[1]
	var problem: String = ""
	for fissure: OreFissure in fissures:
		var center := Vector2(fissure.global_position.x, fissure.global_position.z)
		var center_ground: float = Terrain.height(center, empty_dug)
		var crystals := fissure._visual.find_child("emit_crystals", true, false) as Node3D
		var rock := fissure._visual.find_child("rock", true, false) as MeshInstance3D
		if crystals == null or rock == null:
			problem = "%s is missing emit_crystals or rock." % fissure.name
			break
		var top_rel: float = -INF
		for v: Vector3 in _world_vertices(crystals):
			top_rel = maxf(top_rel, v.y - center_ground)
		if top_rel < HIP_MIN_M or top_rel > CHEST_MAX_M:
			problem = "%s tallest spire is %.2f m above ground (expected %.2f..%.2f m, walker hip-to-chest)." % [fissure.name, top_rel, HIP_MIN_M, CHEST_MAX_M]
			break
		var smallest_stone_m: float = INF
		var farthest_stone_m: float = 0.0
		for box: AABB in _stone_components(rock):
			var width_m: float = maxf(box.size.x, box.size.z)
			var mid: Vector3 = box.position + box.size * 0.5
			var dist_m: float = Vector2(mid.x, mid.z).distance_to(center)
			smallest_stone_m = minf(smallest_stone_m, width_m)
			if width_m < 0.5:
				farthest_stone_m = maxf(farthest_stone_m, dist_m)
		if smallest_stone_m < FIST_MIN_M or smallest_stone_m > FIST_MAX_M:
			problem = "%s smallest stone is %.3f m across (expected fist-sized %.2f..%.2f m)." % [fissure.name, smallest_stone_m, FIST_MIN_M, FIST_MAX_M]
			break
		if farthest_stone_m < 0.72 or farthest_stone_m > 1.20:
			problem = "%s outer stones reach %.2f m from center (expected up to ~1 m)." % [fissure.name, farthest_stone_m]
			break
	_cleanup(holder)
	GameState.dug = saved_dug
	return problem


func test_ore_shows_before_mining_stumps_after_and_ore_again_after_regrowth() -> String:
	var saved_mined: Dictionary = GameState.mined_fissures.duplicate()
	var saved_ore: int = GameState.crystal_ore
	var saved_days: float = GameClock.elapsed_days
	GameState.mined_fissures.clear()
	var live: Array = _live_fissures()
	var holder: Node = live[0]
	var fissures: Array[OreFissure] = live[1]
	var target: OreFissure = null
	for f: OreFissure in fissures:
		if f.fissure_id == &"FissureA":
			target = f
			break
	var problem: String = ""
	if target == null:
		problem = "FissureA not found."
	else:
		var crystals := target._visual.find_child("emit_crystals", true, false) as MeshInstance3D
		var stumps := target._visual.find_child("stumps", true, false) as MeshInstance3D
		var rock := target._visual.find_child("rock", true, false) as MeshInstance3D
		if crystals == null or stumps == null or rock == null:
			problem = "FissureA is missing emit_crystals, stumps or rock."
		elif not target._visual.visible or not rock.visible or not crystals.visible or stumps.visible:
			problem = "Before mining, ore must show and stumps must stay hidden."
		elif not GameState.mine_fissure(&"FissureA") or GameState.crystal_ore != saved_ore + 1:
			problem = "Mining FissureA did not yield +1 crystal_ore."
		elif not target._visual.visible or not rock.visible or crystals.visible or not stumps.visible:
			problem = "After mining, mound and broken stumps must show while ore crystals hide."
		elif stumps.mesh == null or stumps.mesh.get_surface_count() == 0:
			problem = "Mined stumps mesh has no geometry."
		elif _stump_top_above_ground(target, GameState.dug) < STUMP_MIN_TOP_M:
			problem = "Mined stumps rise only %.3f m above the ground (expected %.2f m or more)." % [_stump_top_above_ground(target, GameState.dug), STUMP_MIN_TOP_M]
		else:
			for s: int in stumps.mesh.get_surface_count():
				var mat := stumps.get_active_material(s) as StandardMaterial3D
				if mat != null and mat.emission_enabled:
					problem = "Mined stumps must not glow like uncut ore."
			var regrow: int = int(DataManager.get_number(GameState.ITEMS_TABLE, "crystal_ore/fissure_regrow_days", 1.0))
			GameClock.elapsed_days = float(GameClock.get_day_index() + maxi(regrow, 1)) + 0.3
			GameState._on_day_started_regrow()
			if problem == "" and (not target.is_available() or not crystals.visible or stumps.visible or not rock.visible):
				problem = "After regrowth, ore crystals did not return or stumps stayed visible."
	_cleanup(holder)
	GameClock.elapsed_days = saved_days
	GameState.crystal_ore = saved_ore
	GameState.mined_fissures = saved_mined
	GameState.fissures_changed.emit()
	return problem


## A real load or join, not a hand-fired signal: the fissure nodes hear what the
## game itself emits. `how`: "load" is farm_from_dict (a host or solo load),
## "join" is FarmSync.join and "update" is FarmSync.update, a guest in play
## (which goes through put_farm and shows only what changed).
func _load_case(how: String) -> String:
	var saved_guest: bool = FarmCommands.guest
	var saved_open: bool = SaveGame.farm_open
	var original: Dictionary = bytes_to_var(var_to_bytes(GameState.farm_to_dict()))
	var saved_mined: Dictionary = GameState.mined_fissures.duplicate()
	var saved_dug: Dictionary[Vector2i, int] = GameState.dug.duplicate()
	GameState.mined_fissures.clear()
	GameState.dug.clear()
	var live: Array = _live_fissures()
	var holder: Node = live[0]
	var fissures: Array[OreFissure] = live[1]
	var problem: String = ""
	if fissures.size() < 2:
		problem = "Expected at least two fissures."
	else:
		var uncut: OreFissure = fissures[0]
		var mined: OreFissure = fissures[1]
		var dug_cells: Array[Vector2i] = _dig_cells_near(uncut)
		if dug_cells.is_empty():
			problem = "No diggable cell beside %s." % uncut.name
		else:
			# The save to load: one fissure mined and a cell dug beside the other.
			GameState.mined_fissures[mined.fissure_id] = GameClock.get_day_index()
			GameState.dug = {dug_cells[0]: 1}
			var data: Dictionary = bytes_to_var(var_to_bytes(GameState.farm_to_dict()))
			var bytes: PackedByteArray = FarmSync.capture()
			GameState.mined_fissures.clear()
			GameState.dug.clear()
			# Wreck the views, as if the save came to a world drawn from another farm.
			uncut._visual.visible = false
			uncut._visual.position.y += 1.25
			(uncut._visual.find_child("rock", true, false) as Node3D).visible = false
			(uncut._visual.find_child("emit_crystals", true, false) as Node3D).visible = false
			(uncut._visual.find_child("stumps", true, false) as Node3D).visible = true
			mined._visual.visible = false
			(mined._visual.find_child("emit_crystals", true, false) as Node3D).visible = true
			(mined._visual.find_child("stumps", true, false) as Node3D).visible = false
			match how:
				"join":
					FarmCommands.guest = true
					problem = FarmSync.join(bytes)
				"update":
					FarmCommands.guest = true
					problem = FarmSync.update(bytes)
				_:
					problem = GameState.farm_from_dict(data)
			FarmCommands.guest = saved_guest
			if problem != "":
				problem = "The test save was refused: %s" % problem
			elif not uncut._visual.visible or not (uncut._visual.find_child("rock", true, false) as Node3D).visible:
				problem = "The load did not restore the uncut fissure mound."
			elif not (uncut._visual.find_child("emit_crystals", true, false) as Node3D).visible or (uncut._visual.find_child("stumps", true, false) as Node3D).visible:
				problem = "The load did not restore the uncut fissure crystals and stumps."
			elif GameState.dug.is_empty():
				problem = "The loaded save lost the digging beside the cluster."
			elif absf(uncut._visual.position.y - _expected_visual_y(uncut)) > 0.001:
				problem = "The load left the cluster at %.3f, not seated at %.3f." % [uncut._visual.position.y, _expected_visual_y(uncut)]
			elif not mined._visual.visible or not (mined._visual.find_child("rock", true, false) as Node3D).visible:
				problem = "The load did not keep the mined fissure mound."
			elif (mined._visual.find_child("emit_crystals", true, false) as Node3D).visible or not (mined._visual.find_child("stumps", true, false) as Node3D).visible:
				problem = "The load did not show broken stumps on the mined fissure."
	FarmCommands.guest = saved_guest
	_cleanup(holder)
	GameState.farm_from_dict(original)
	SaveGame.farm_open = saved_open
	GameState.dug = saved_dug
	GameState.mined_fissures = saved_mined
	GameState.fissures_changed.emit()
	GameState.terrain_changed.emit()
	return problem


## What _settle() puts the visual's y at now, worked out again from the ground.
func _expected_visual_y(fissure: OreFissure) -> float:
	var node := OreFissure.new()
	node.name = fissure.name
	node.position = fissure.position
	(Engine.get_main_loop() as SceneTree).root.add_child(node)
	var y: float = node._visual.position.y
	(Engine.get_main_loop() as SceneTree).root.remove_child(node)
	node.free()
	return y


func test_a_host_or_solo_load_resets_every_cluster_view() -> String:
	return _load_case("load")


func test_a_guest_join_resets_every_cluster_view() -> String:
	return _load_case("join")


func test_a_guest_update_resets_every_cluster_view() -> String:
	return _load_case("update")


func test_digging_beside_a_mined_cluster_never_buries_stumps_or_opens_a_gap() -> String:
	var saved_mined: Dictionary = GameState.mined_fissures.duplicate()
	var saved_dug: Dictionary[Vector2i, int] = GameState.dug.duplicate()
	GameState.dug.clear()
	GameState.mined_fissures.clear()
	var live: Array = _live_fissures()
	var holder: Node = live[0]
	var fissures: Array[OreFissure] = live[1]
	var problem: String = ""
	var tried: int = 0
	for fissure: OreFissure in fissures:
		GameState.mined_fissures[fissure.fissure_id] = GameClock.get_day_index()
	GameState.fissures_changed.emit()
	for fissure: OreFissure in fissures:
		var center := Vector2(fissure.global_position.x, fissure.global_position.z)
		for cell: Vector2i in _dig_cells_near(fissure):
			var dug: Dictionary[Vector2i, int] = {cell: 1}
			GameState.dug = dug
			GameState.terrain_changed.emit()
			tried += 1
			var rise: float = _stump_top_above_ground(fissure, dug)
			if rise < STUMP_MIN_TOP_M:
				problem = "%s with cell %s dug: stumps rise only %.3f m (expected %.2f m or more)." % [fissure.name, cell, rise, STUMP_MIN_TOP_M]
				break
			var rock := fissure._visual.find_child("rock", true, false) as Node3D
			# The rim of the mound: in every sector, its outermost vertices. One of
			# them must be below the ground there, or the ground shows under it.
			var far := PackedFloat32Array()
			far.resize(8)
			var sector_low := PackedFloat32Array()
			sector_low.resize(8)
			sector_low.fill(INF)
			var mound: PackedVector3Array = _mound_vertices(rock as MeshInstance3D)
			for v: Vector3 in mound:
				var o := Vector2(v.x, v.z) - center
				var b: int = posmod(int(floor((atan2(o.y, o.x) + PI) / (TAU / 8.0))), 8)
				far[b] = maxf(far[b], o.length())
			for v: Vector3 in mound:
				var o := Vector2(v.x, v.z) - center
				var b: int = posmod(int(floor((atan2(o.y, o.x) + PI) / (TAU / 8.0))), 8)
				if o.length() >= far[b] - 0.06:
					sector_low[b] = minf(sector_low[b], v.y - Terrain.height(Vector2(v.x, v.z), dug))
			for b: int in 8:
				if sector_low[b] > -0.03:
					problem = "%s with cell %s dug: the rim stands clear of the ground in sector %d (lowest outer vertex %.3f m)." % [fissure.name, cell, b, sector_low[b]]
					break
			if problem != "":
				break
		if problem != "":
			break
	if problem == "" and tried < 8:
		problem = "Only %d dig cases ran; the test needs diggable cells next to the spots." % tried
	_cleanup(holder)
	GameState.dug = saved_dug
	GameState.mined_fissures = saved_mined
	GameState.fissures_changed.emit()
	GameState.terrain_changed.emit()
	return problem


func test_footprint_matches_how_far_the_art_reaches() -> String:
	var live: Array = _live_fissures()
	var holder: Node = live[0]
	var fissures: Array[OreFissure] = live[1]
	var problem: String = ""
	var widest: float = 0.0
	for fissure: OreFissure in fissures:
		var center := Vector2(fissure.global_position.x, fissure.global_position.z)
		for v: Vector3 in _world_vertices(fissure._visual):
			var reach: float = absf(v.x - center.x)
			reach = maxf(reach, absf(v.z - center.y))
			widest = maxf(widest, reach)
			if reach > OreFissure.FOOTPRINT_HALF_M + 0.02:
				problem = "%s reaches %.2f m along an axis, past the %.2f m footprint." % [fissure.name, reach, OreFissure.FOOTPRINT_HALF_M]
				break
		if problem != "":
			break
	if problem == "" and widest < OreFissure.FOOTPRINT_HALF_M - 0.25:
		problem = "The widest cluster reaches only %.2f m, so the %.2f m footprint is far too big." % [widest, OreFissure.FOOTPRINT_HALF_M]
	_cleanup(holder)
	return problem
