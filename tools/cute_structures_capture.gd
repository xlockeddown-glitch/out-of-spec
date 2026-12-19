extends SceneTree
## Lane 359 close-ups: lines up the structure models on a soil plane and saves PNGs.
##   APPDATA=<dir> LOCALAPPDATA=<dir> godot --path . --resolution 1600x900 \
##     --script res://tools/cute_structures_capture.gd -- cute_look=1 out=<abs dir>
## The command MUST include `cute_look=1`; the script exits 1 if CuteLook is off.
## Needs a window (not headless). Uses the shipped model scales.

const GROUPS: Array = [
	["A_buildings", 24.0, 14.0, [
		["bram_bay", 0.2], ["drop_pod", 0.2], ["geodesic_lab", 0.2], ["relay_mast", 0.5]]],
	["B_machines", 9.0, 3.2, [
		["tractor", 0.1], ["water_cistern", 0.1], ["portable_core_drill", 0.1],
		["twin_column_air_dryer", 0.1], ["solar_array_skid", 0.1], ["dome_hvac_chiller", 0.2]]],
	["C_small", 9.0, 3.0, [
		["ore_sorting_skip", 0.1], ["seismic_thumper", 0.1], ["plateau_weather_mast", 0.1],
		["cal_pad_sign", 0.2], ["irrigation_junction", 0.1], ["harvest_crate", 0.1]]],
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
		for i: int in models.size():
			var slot := Node3D.new()
			slot.set_script(slot_script)
			slot.set(&"model_path", "res://assets/voxels/%s.glb" % models[i][0])
			slot.set(&"model_scale", float(models[i][1]))
			slot.position = Vector3(start + spacing * i, 0.0, 0.0)
			scene.add_child(slot)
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
		var saved: Error = root.get_texture().get_image().save_png(_out.path_join(str(group[0]) + ".png"))
		if saved != OK:
			push_error("save_png failed for %s (%d)" % [group[0], saved])
			quit(1)
			return
		print("saved ", group[0])
		root.remove_child(scene)
		scene.free()
		await process_frame
	quit(0)
