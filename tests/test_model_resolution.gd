extends RefCounted
## A model that is asked for by its old path is drawn from the file that path stands for. Only that file has to
## exist. These tests use the shipped files and write none.

## In both folders, in the drawn one only, in the old one only, and in neither.
const BOTH := "res://assets/voxels/boulder_a.glb"
const DRAWN_ONLY := "res://assets/voxels/colony_hab.glb"
const OLD_ONLY := "res://assets/voxels/basalt_column_cluster_snow.glb"
const NONE := "res://assets/voxels/no_such_model.glb"
const SEASONS: Array[StringName] = [&"spring", &"summer", &"autumn", &"winter"]
const VARIANTS: Array[String] = ["_mossy", "_overrun", "_rain", "_snow"]
const CROP_STAGES: Array[String] = ["0", "1", "2", "3", "wilted"]
const SCENES := "res://scenes"
const LEAST_SCENES: int = 10
const LEAST_SLOTS: int = 116


## What is drawn for each path that is asked for; empty for nothing.
func _cases() -> Dictionary[String, String]:
	return {
		BOTH: "res://assets/voxels_cute/boulder_a.glb",
		DRAWN_ONLY: "res://assets/voxels_cute/colony_hab.glb",
		OLD_ONLY: OLD_ONLY,
		NONE: "",
	}


func test_the_example_files_are_where_the_tests_need_them() -> String:
	CuteLook._forced = 1 # The runner sets the look again before each test.
	for asked: String in _cases():
		var old: bool = ResourceLoader.exists(asked)
		var drawn: bool = ResourceLoader.exists("res://assets/voxels_cute/" + asked.get_file())
		if old != (asked in [BOTH, OLD_ONLY]) or drawn != (asked in [BOTH, DRAWN_ONLY]):
			return "%s is in the old folder: %s, in the drawn one: %s." % [asked.get_file(), old, drawn]
	return ""


func test_a_path_stands_for_the_file_that_is_drawn() -> String:
	CuteLook._forced = 1 # The runner sets the look again before each test.
	var cases: Dictionary[String, String] = _cases()
	for asked: String in cases:
		var want: String = cases[asked] if cases[asked] != "" else asked
		if CuteLook.model_path(asked) != want:
			return "%s stands for %s." % [asked, CuteLook.model_path(asked)]
	return "" if CuteLook.model_path("") == "" else "No path must stay no path."


func test_a_slot_draws_the_file_and_remembers_what_was_asked() -> String:
	CuteLook._forced = 1 # The runner sets the look again before each test.
	var cases: Dictionary[String, String] = _cases()
	for asked: String in cases:
		var slot := ModelSlot.new()
		slot.model_path = "res://assets/voxels/before.glb"
		var box := MeshInstance3D.new()
		box.mesh = BoxMesh.new()
		slot.add_child(box)
		var is_drawn: bool = slot.swap_model(asked)
		var problem: String = ""
		if is_drawn != (cases[asked] != "") or slot.has_model() != is_drawn or box.visible == is_drawn:
			problem = "%s is drawn: %s, and its stand-in shows: %s." % [asked, is_drawn, box.visible]
		elif not is_drawn:
			if slot.model_path != "res://assets/voxels/before.glb" or slot.get_child_count() != 1:
				problem = "A missing model changed the slot."
		elif slot._model.scene_file_path != cases[asked] or slot._model.get_parent() != slot:
			problem = "%s is drawn from %s." % [asked, slot._model.scene_file_path]
		elif slot.model_path != asked:
			problem = "The slot remembers %s, not what was asked for." % slot.model_path
		slot.free()
		if problem != "":
			return problem
	return ""


func test_an_ore_fissure_draws_the_file_or_its_stand_in() -> String:
	CuteLook._forced = 1 # The runner sets the look again before each test.
	var held: String = OreFissure.model_path
	if held != "res://assets/voxels/crystal_ore_fissure.glb":
		return "The fissures ask for %s." % held
	var cases: Dictionary[String, String] = _cases()
	cases[held] = "res://assets/voxels_cute/crystal_ore_fissure.glb"
	cases["res://assets/voxels_gone/crystal_ore_fissure.glb"] = "res://assets/voxels_cute/crystal_ore_fissure.glb"
	var problem: String = ""
	for asked: String in cases:
		OreFissure.model_path = asked
		var fissure := OreFissure.new()
		var visual: Node3D = fissure._build_visual()
		fissure.free()
		if visual.scene_file_path != cases[asked]:
			problem = "%s is drawn from '%s'." % [asked, visual.scene_file_path]
		elif cases[asked] != "":
			if not visual.scale.is_equal_approx(Vector3.ONE * 0.16) or visual.position != Vector3.ZERO:
				problem = "The model of %s is at %s, %s big." % [asked, visual.position, visual.scale]
		elif visual.get_child_count() != 1 or not (visual.get_child(0) as Node3D).position.is_equal_approx(Vector3(0.0, 0.45, 0.0)):
			problem = "The crystals that stand in are missing or moved."
		visual.free()
	OreFissure.model_path = held
	return problem


func test_a_maybe_shed_part_needs_only_the_drawn_file() -> String:
	CuteLook._forced = 1 # The runner sets the look again before each test.
	var cases: Dictionary[String, String] = _cases()
	for asked: String in cases:
		var parent := Node3D.new()
		var model: Node3D = MaybeShed.model(parent, asked.get_file().get_basename(), 0.05)
		var drawn: String = "" if model == null else model.scene_file_path
		var is_right: bool = drawn == cases[asked] and parent.get_child_count() == int(drawn != "")
		if model != null and (model.get_parent() != parent or not model.scale.is_equal_approx(Vector3.ONE * 0.05) or model.position != Vector3.ZERO):
			is_right = false
		parent.free()
		if not is_right:
			return "%s is drawn from '%s', or is not in its place." % [asked, drawn]
	return ""


## "" when the file drawn for `asked` exists and is a scene with a mesh.
func _draws(asked: String, seen: Dictionary[String, bool]) -> String:
	if seen.has(asked):
		return ""
	seen[asked] = true
	var path: String = CuteLook.model_path(asked)
	if not ResourceLoader.exists(path):
		return "Nothing is drawn for %s." % asked
	var scene := load(path) as PackedScene
	if scene == null:
		return "%s is not a scene." % path
	var root: Node = scene.instantiate()
	var is_drawn: bool = root is Node3D and (root is MeshInstance3D or not root.find_children("*", "MeshInstance3D", true, false).is_empty())
	root.free()
	return "" if is_drawn else "%s has no mesh." % path


## Every path that is put together while the game runs.
func _built_paths() -> Array[String]:
	var asked: Array[String] = [OreFissure.MODEL_PATH, HillDressing.LOOSE_SHRUB_MODEL]
	for model: StringName in EnvScatter.ALLOWED_MODELS:
		asked.append(EnvScatter.model_path(model))
	asked.append_array(HillDressing.ROCK_MODELS.values())
	asked.append_array(HillDressing.PLANT_MODELS.values())
	for base: String in EnvScatter.VARIANT_BASES:
		for variant: String in VARIANTS:
			asked.append(EnvScatter.model_path(StringName(base.get_basename() + variant)))
	var sets: Dictionary[String, bool] = {FarmGrid.DEFAULT_CROP_MODEL_SET: true}
	for crop: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://data/crops.json")):
		sets[str(crop.get("model", FarmGrid.DEFAULT_CROP_MODEL_SET))] = true
	for one: String in sets:
		for stage: String in CROP_STAGES:
			asked.append(FarmGrid.CROP_MODEL % [one, stage])
	return asked


func test_something_is_drawn_for_every_path_the_game_puts_together() -> String:
	CuteLook._forced = 1 # The runner sets the look again before each test.
	var asked: Array[String] = _built_paths()
	if EnvScatter.VARIANT_BASES.size() != 6 or not asked.has("res://assets/voxels/tuber_stage_wilted.glb"):
		return "The list of paths is not whole."
	var seen: Dictionary[String, bool] = {}
	for path: String in asked:
		var problem: String = _draws(path, seen)
		if problem != "":
			return problem
		for season: StringName in SEASONS:
			for drift: bool in [false, true]:
				problem = _draws(EnvScatter.variant_path(path, season, drift), seen)
				if problem != "":
					return "%s, drift %s: %s" % [season, drift, problem]
	return ""


func _scene_files(folder: String) -> Array[String]:
	var found: Array[String] = []
	for file: String in DirAccess.get_files_at(folder):
		if file.ends_with(".tscn") and FileAccess.get_file_as_string(folder.path_join(file)).contains("model_slot.gd"):
			found.append(folder.path_join(file))
	for inner: String in DirAccess.get_directories_at(folder):
		found.append_array(_scene_files(folder.path_join(inner)))
	return found


func test_something_is_drawn_for_every_slot_in_the_scenes() -> String:
	CuteLook._forced = 1 # The runner sets the look again before each test.
	var files: Array[String] = _scene_files(SCENES)
	var seen: Dictionary[String, bool] = {}
	var slots: int = 0
	for file: String in files:
		var scene: Node = (load(file) as PackedScene).instantiate()
		var nodes: Array[Node] = scene.find_children("*", "", true, false)
		nodes.append(scene)
		var problem: String = ""
		for node: Node in nodes:
			if node is ModelSlot and (node as ModelSlot).model_path != "" and problem == "":
				slots += 1
				problem = _draws((node as ModelSlot).model_path, seen)
				if problem != "":
					problem = "%s, %s: %s" % [file, scene.get_path_to(node), problem]
		scene.free()
		if problem != "":
			return problem
	return "" if files.size() >= LEAST_SCENES and slots >= LEAST_SLOTS else "Only %d scenes and %d slots were looked at." % [files.size(), slots]
