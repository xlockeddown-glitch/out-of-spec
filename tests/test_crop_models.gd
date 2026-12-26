extends RefCounted
## Measure the actual imported triangles. A filled cell spans half a voxel.

const STAGES: Array[String] = ["0", "1", "2", "3", "wilted"]
const COLORS: Dictionary[String, Color] = {
	"biscuit_reed": Color("#FFDD8A"), "dust_turnip": Color("#FF8748"),
	"bubble_pods": Color("#75C4EA"), "suncatch_squash": Color("#FFC857"), "lensberry": Color("#F23964")
}


func test_every_crop_has_its_models() -> String:
	var seen: Dictionary[String, bool] = {}
	for crop: Dictionary in DataManager.get_records(&"crops"):
		var kind: String = crop.get("model", "")
		if kind == "" or (crop.id == "dust_turnip" and kind != "tuber_stage"):
			return "Wrong set for %s." % crop.id
		for stage: String in STAGES:
			var path: String = CuteLook.model_path(FarmGrid.CROP_MODEL % [kind, stage])
			if seen.has(path) or not path.begins_with("res://assets/voxels_cute/") or not ResourceLoader.exists(path):
				return "%s shares or lacks %s." % [crop.id, path]
			seen[path] = true
	return "" if seen.size() == 25 else "Missing crops."


func _outline(faces: PackedVector3Array, view: Basis) -> Dictionary[Vector2i, bool]:
	var filled: Dictionary[Vector2i, bool] = {}
	var points: PackedVector2Array = []
	for vertex: Vector3 in faces:
		var v: Vector3 = view * vertex
		points.append(Vector2(v.x, v.y) * 2.0)
	for i: int in range(0, points.size(), 3):
		var a: Vector2 = points[i]
		var b: Vector2 = points[i+1]
		var c: Vector2 = points[i+2]
		var lo: Vector2 = a.min(b).min(c).floor()
		var hi: Vector2 = a.max(b).max(c).ceil()
		for x: int in range(int(lo.x), int(hi.x)):
			for y: int in range(int(lo.y), int(hi.y)):
				if Geometry2D.point_is_inside_triangle(Vector2(x + 0.5, y + 0.5), a, b, c):
					filled[Vector2i(x, y)] = true
	return filled


## Fraction of the union covered by just one of the two plants.
func _difference(a: Dictionary, b: Dictionary) -> float:
	var common: int = 0
	for cell: Vector2i in a:
		common += int(b.has(cell))
	return 1.0 - float(common) / maxf(1.0, a.size() + b.size() - common)


func test_field_stages_and_outlines() -> String:
	var saved: Dictionary = GameState.plantings
	GameState.plantings = {}
	var grid := FarmGrid.new()
	var camera := IsoCamera.new()
	var view := Basis.from_euler(Vector3(deg_to_rad(camera.pitch_deg), deg_to_rad(camera.yaw_deg), 0)).inverse()
	camera.free()
	var young: Dictionary = {}
	var problem: String = ""
	for crop: Dictionary in DataManager.get_records(&"crops"):
		problem = _grow(grid, crop, view, young)
		if problem != "":
			break
	grid.free()
	GameState.plantings = saved
	return problem


func _grow(grid: FarmGrid, crop: Dictionary, view: Basis, young: Dictionary) -> String:
	var cell := Vector3i.ZERO
	var bud: Dictionary = {}
	for stage: String in STAGES:
		var days: int = ceili(float(stage.to_int()) * crop.growth_days / 3.0)
		GameState.plantings[cell] = { "crop_id": crop.id, "days_grown": days,
			"out_of_band_days": int(stage == "wilted") }
		grid.refresh_crops()
		var plant: Node3D = grid._crop_models[cell]
		var path: String = CuteLook.model_path(FarmGrid.CROP_MODEL % [crop.model, stage])
		if plant.scene_file_path != path or not plant.scale.is_equal_approx(Vector3.ONE * 0.1):
			return "%s showed %s instead of %s." % [crop.id, plant.scene_file_path, path]
		var parts: Array[Node] = plant.find_children("*", "MeshInstance3D", true, false)
		if parts.size() != 1:
			return "Expected one crop mesh in %s." % path
		var part := parts[0] as MeshInstance3D
		var faces: PackedVector3Array = part.transform * part.mesh.get_faces()
		var box: AABB = part.transform * part.get_aabb()
		if not AABB(Vector3(-6, 0, -6), Vector3(12, 17.5, 12)).grow(0.01).encloses(box):
			return "%s outgrew the cell %s." % [path, box]
		if faces.is_empty() or faces.size() > 3 * (11000 if stage == "wilted" else 6200):
			return "Triangle budget for %s." % path
		var limit: Array[int] = [7, 7, 9, 9, 14]
		if crop.id == "dust_turnip":
			limit = [8, 8, 9, 9, 14]
		if part.mesh.get_surface_count() > limit[STAGES.find(stage)]:
			return "More surfaces than the old crop at %s." % path
		if stage == "1":
			var masks: Array[Dictionary] = [_outline(faces, Basis.IDENTITY), _outline(faces, view)]
			for other: String in young:
				for angle: int in 2:
					var diff: float = _difference(masks[angle], young[other][angle])
					if diff < 0.35:
						return "%s and %s differ by only %.2f in view %d." % [crop.id, other, diff, angle]
			young[crop.id] = masks
		elif stage == "2":
			bud = _outline(faces, view)
		elif stage == "3":
			var diff: float = _difference(bud, _outline(faces, view))
			if diff < 0.25:
				return "%s barely changes at harvest." % crop.id
			var square: Node3D = grid._make_square_model(path)
			var cube := square.get_node("Cube") as MeshInstance3D
			var color: Color = (cube.material_override as StandardMaterial3D).albedo_color
			square.free()
			if color.to_html(false) != COLORS[crop.id].to_html(false):
				return "Square %s was %s." % [crop.id, color]
	return ""
