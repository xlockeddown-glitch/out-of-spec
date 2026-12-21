extends SceneTree
## Lane 360 close-ups: lines up the nature models on a soil plane and saves PNGs.
##   APPDATA=<dir> LOCALAPPDATA=<dir> godot --path . --resolution 1600x900 \
##     --script res://tools/cute_nature_capture.gd -- cute_look=1 out=<abs dir>
## The command MUST include `cute_look=1`; the script exits 1 if CuteLook is off.
## Needs a window (not headless). Uses the shipped model scales.

const GROUPS: Array = [
	["A_crops", 9.0, 1.65, [
		["crop_stage_0", 0.1], ["crop_stage_1", 0.1], ["crop_stage_2", 0.1],
		["crop_stage_3", 0.1], ["crop_stage_wilted", 0.1],
		["tuber_stage_0", 0.1], ["tuber_stage_1", 0.1], ["tuber_stage_2", 0.1],
		["tuber_stage_3", 0.1], ["tuber_stage_wilted", 0.1]]],
	["B_plants_rocks", 12.0, 2.4, [
		["bitterberry_shrub", 0.1], ["plateau_poppy", 0.1],
		["env_greenhouse_moss_patch", 0.1], ["env_greenhouse_moss_patch_dormant", 0.1],
		["env_hematite_blueberries", 0.1], ["env_ventifact_rock", 0.1],
		["env_lichen_crust_rock", 0.1], ["env_layered_outcrop", 0.1]]],
	["C_ice_crystal_zone", 16.0, 3.2, [
		["polar_ice_spire", 0.1], ["polar_frost_drift", 0.1],
		["env_ice_cliff_chunk", 0.1], ["zone_polar_co2_slab", 0.1],
		["zone_lava_glass_shard", 0.1], ["crystal_ore_fissure", 0.2],
		["ore_fissure", 0.2], ["cavern_crystal_grotto", 0.2]]],
]
const SETTLE_FRAMES: int = 60

var _out: String = ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("needs a window")
		quit(1)
		return
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			_out = arg.substr(4)
	if _out.is_empty():
		printerr("usage: -- out=<abs dir>")
		quit(1)
		return
	if not OS.get_cmdline_user_args().has("cute_look=1"):
		printerr("cute look is off: add `cute_look=1` after `--`")
		push_error("cute look is off")
		quit(1)
		return
	if not (load("res://scripts/world/cute_look.gd") as GDScript).call("enabled"):
		printerr("cute look is off: add `cute_look=1` after `--`")
		push_error("cute look is off")
		quit(1)
		return
	var mk: Error = DirAccess.make_dir_recursive_absolute(_out)
	if mk != OK:
		push_error("cannot create %s (%d)" % [_out, mk])
		quit(1)
		return
	var slot_script: GDScript = load("res://scripts/world/model_slot.gd") as GDScript
	var cute: GDScript = load("res://scripts/world/cute_look.gd") as GDScript
	for group: Array in GROUPS:
		var scene := Node3D.new()
		root.add_child(scene)
		var env := Environment.new()
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color("#8D7A8A")
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.55, 0.55, 0.6)
		var we := WorldEnvironment.new()
		we.environment = env
		scene.add_child(we)
		var sun := DirectionalLight3D.new()
		sun.rotation = Vector3(-0.9, 2.5, 0.0)
		sun.shadow_enabled = true
		scene.add_child(sun)
		var ground := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2(120.0, 60.0)
		ground.mesh = plane
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color("#C99070")
		ground.material_override = mat
		scene.add_child(ground)
		var models: Array = group[3]
		var spacing: float = float(group[2])
		var start: float = -spacing * (models.size() - 1) * 0.5
		var slots: Array[Node3D] = []
		for i: int in models.size():
			var slot := Node3D.new()
			slot.set_script(slot_script)
			slot.set(&"model_path", "res://assets/voxels/%s.glb" % models[i][0])
			slot.set(&"model_scale", float(models[i][1]))
			slot.position = Vector3(start + spacing * i, 0.0, 0.0)
			scene.add_child(slot)
			slots.append(slot)
		var cam := Camera3D.new()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = float(group[1])
		cam.rotation = Vector3(deg_to_rad(-33.0), deg_to_rad(45.0 + 180.0), 0.0)
		scene.add_child(cam)
		cam.position = Vector3(0.0, 1.5, 0.0) + cam.basis.z * 60.0
		cam.current = true
		cute.call("install", cam)
		for f: int in SETTLE_FRAMES:
			await process_frame
		await RenderingServer.frame_post_draw
		for i: int in slots.size():
			if not slots[i].call("has_model"):
				printerr("model failed to load: %s" % models[i][0])
				push_error("model failed to load: %s" % models[i][0])
				quit(1)
				return
		var image: Image = root.get_texture().get_image()
		if image == null:
			printerr("no viewport image for %s" % group[0])
			push_error("no viewport image for %s" % group[0])
			quit(1)
			return
		var saved: Error = image.save_png(_out.path_join(str(group[0]) + ".png"))
		if saved != OK:
			push_error("save_png failed for %s (%d)" % [group[0], saved])
			quit(1)
			return
		print("saved ", group[0])
		root.remove_child(scene)
		scene.free()
		await process_frame
	quit(0)
