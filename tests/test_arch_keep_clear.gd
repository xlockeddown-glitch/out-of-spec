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


func test_no_big_scatter_prop_lands_in_arch_clutter_footprint() -> String:
	SurfaceScatter.reset()
	var feet: Dictionary[String, Rect2] = RelayArchLandmarks.landmark_footprints()
	var clutter_feet: Dictionary[String, Rect2] = {}
	var clutter_cells: Dictionary[Vector2i, String] = {}
	for label: String in feet:
		if not label.begins_with("ArchClutter_"):
			continue
		var foot: Rect2 = feet[label]
		clutter_feet[label] = foot
		var first: Vector2i = Terrain.cell_at(foot.position)
		var last: Vector2i = Terrain.cell_at(foot.end)
		for z: int in range(first.y, last.y + 1):
			for x: int in range(first.x, last.x + 1):
				clutter_cells[Vector2i(x, z)] = label
	if clutter_feet.is_empty():
		return "No ArchClutter footprints found"
	for prop: Dictionary in BigScatter.props(0):
		var at: Vector2 = prop["at"]
		var size: Vector3 = prop["size"]
		var prop_rect := Rect2(at - Vector2(size.x, size.z) * 0.5, Vector2(size.x, size.z))
		for label: String in clutter_feet:
			if clutter_feet[label].has_point(at) or clutter_feet[label].intersects(prop_rect):
				return "BigScatter prop %s at %s overlaps %s" % [prop["kind"], at, label]
		for cell: Vector2i in prop["cells"]:
			if clutter_cells.has(cell):
				return "BigScatter prop %s cell %s overlaps %s" % [prop["kind"], cell, clutter_cells[cell]]
	return ""
