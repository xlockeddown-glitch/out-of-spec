extends RefCounted
## Relay mast, arch hill and ArchClutter_N footprints belong in the shared keep-clear
## so both BigScatter and small SurfaceScatter avoid them.


func test_relay_arch_footprints_are_in_keep_clear() -> String:
	SurfaceScatter.reset()
	var big_keep: Dictionary[Vector2i, bool] = BigScatter.keep_clear(0)
	var shared_keep: Dictionary[Vector2i, bool] = SurfaceScatter.shared_keep_clear(0, false)
	var feet: Dictionary[String, Rect2] = RelayArchLandmarks.landmark_footprints()
	if feet.is_empty():
		return "RelayArchLandmarks.landmark_footprints() is empty"
	for label: String in feet:
		var foot: Rect2 = feet[label]
		var sample_points: Array[Vector2] = [
			foot.get_center(),
			foot.position,
			foot.end,
			Vector2(foot.end.x, foot.position.y),
			Vector2(foot.position.x, foot.end.y),
		]
		for pt: Vector2 in sample_points:
			var cell: Vector2i = Terrain.cell_at(pt)
			if not big_keep.has(cell):
				return "BigScatter.keep_clear(0) omits %s cell %s" % [label, cell]
			if not shared_keep.has(cell):
				return "SurfaceScatter.shared_keep_clear(0, false) omits %s cell %s" % [label, cell]
		var first: Vector2i = Terrain.cell_at(foot.position)
		var last: Vector2i = Terrain.cell_at(foot.end)
		for z: int in range(first.y, last.y + 1):
			for x: int in range(first.x, last.x + 1):
				var cell := Vector2i(x, z)
				if not big_keep.has(cell):
					return "BigScatter.keep_clear(0) omits %s cell %s" % [label, cell]
				if not shared_keep.has(cell):
					return "SurfaceScatter.shared_keep_clear(0, false) omits %s cell %s" % [label, cell]
	return ""


func test_footprints_include_mast_and_arch() -> String:
	var feet: Dictionary[String, Rect2] = RelayArchLandmarks.landmark_footprints()
	for key: String in ["RelayMast", "ArchHill"]:
		if not feet.has(key):
			return "landmark_footprints() omits %s" % key
	for i: int in RelayArchLandmarks.CLUTTER.size():
		if not feet.has(RelayArchLandmarks.clutter_label(i)):
			return "landmark_footprints() omits %s" % RelayArchLandmarks.clutter_label(i)
	return ""


func _landmark_cells() -> Dictionary[Vector2i, String]:
	var out: Dictionary[Vector2i, String] = {}
	var feet: Dictionary[String, Rect2] = RelayArchLandmarks.landmark_footprints()
	for label: String in feet:
		var foot: Rect2 = feet[label].abs()
		var first: Vector2i = Terrain.cell_at(foot.position)
		var last: Vector2i = Terrain.cell_at(foot.end)
		for z: int in range(first.y, last.y + 1):
			for x: int in range(first.x, last.x + 1):
				out[Vector2i(x, z)] = label
	return out


func test_drive_keep_clear_has_landmarks() -> String:
	SurfaceScatter.reset()
	var shared: Dictionary[Vector2i, bool] = SurfaceScatter.shared_keep_clear(0, true)
	for cell: Vector2i in _landmark_cells():
		if not shared.has(cell):
			return "shared_keep_clear(0, true) omits %s" % cell
	return ""


func test_no_scatter_prop_lands_on_relay_arch_landmarks() -> String:
	var cells: Dictionary[Vector2i, String] = _landmark_cells()
	for world_seed: int in [0, 7, 99, 424242]:
		SurfaceScatter.reset()
		for prop: Dictionary in BigScatter.props(world_seed):
			for cell: Vector2i in prop["cells"]:
				if cells.has(cell):
					return "BigScatter prop %s cell %s overlaps %s (seed %d)" % [prop["kind"], cell, cells[cell], world_seed]
		SurfaceScatter.reset()
		for prop: Dictionary in SurfaceScatter.props(world_seed):
			for cell: Vector2i in prop["cells"]:
				if cells.has(cell):
					return "Small scatter cell %s overlaps %s (seed %d)" % [cell, cells[cell], world_seed]
	return ""
