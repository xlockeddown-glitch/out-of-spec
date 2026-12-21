extends SceneTree
## Slice 365 close-ups: rocks, wilted crops and the script-built lift, gantry and
## beacon rack on a soil plane.
##   APPDATA=<dir> LOCALAPPDATA=<dir> godot --path . --resolution 1600x900 \
##     --script res://tools/cute_props_capture.gd -- cute_look=1 out=<abs dir>
## The command MUST include `cute_look=1`. Needs a window (not headless).

const GROUPS: Array = [
	["A_rocks", 16.0, 4.6, [
		["boulder_a", 0.2], ["boulder_b", 0.2], ["boulder_c", 0.2], ["boulder_d", 0.2],
		["env_lichen_crust_rock", 0.1875], ["env_ventifact_rock", 0.1875], ["env_layered_outcrop", 0.1875]]],
	["B_mossy", 14.0, 6.0, [
		["boulder_a_mossy", 0.2], ["boulder_b_mossy", 0.2], ["boulder_c_mossy", 0.2], ["boulder_d_mossy", 0.2]]],
	["C_wilted", 6.0, 1.7, [
		["crop_stage_wilted", 0.1], ["tuber_stage_wilted", 0.1], ["crop_stage_3", 0.1]]],
	["D_lift", 11.0, 4.6, ["lift_ok", "lift_broken"]],
	["E_rack_gantry", 14.0, 5.0, ["rack", "gantry"]],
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
			if models[i] is String:
				_add_prop(scene, str(models[i]), Vector3(start + spacing * i, 0.0, 0.0))
				continue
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
		cam.position = Vector3(0.0, 1.5 if not (models[0] is String) else 2.0, 0.0) + cam.basis.z * 60.0
		cam.current = true
		cute.call("install", cam)
		for f: int in SETTLE_FRAMES:
			await process_frame
		await RenderingServer.frame_post_draw
		for slot: Node3D in slots:
			if not slot.call("has_model"):
				push_error("model failed to load: %s" % slot.get("model_path"))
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


## A script-built prop, moved so that it stands at `at`.
func _add_prop(scene: Node3D, kind: String, at: Vector3) -> void:
	var holder := Node3D.new()
	scene.add_child(holder)
	var prop: Node3D
	match kind:
		"lift_ok", "lift_broken":
			var props: Node3D = (load("res://scripts/world/zone_depth_props.gd") as GDScript).new() as Node3D
			holder.add_child(props)
			props.call("build_lift", 1, kind == "lift_ok")
			prop = props.get_node("Lift") as Node3D
		"rack":
			var hub: Node3D = (load("res://scripts/world/lava_hub_props.gd") as GDScript).new() as Node3D
			holder.add_child(hub)
			for child: Node in hub.get_children():
				if child.name != &"BeaconRack":
					(child as Node3D).visible = false
			prop = hub.get_node("BeaconRack") as Node3D
		"gantry":
			var landing: Node3D = (load("res://scripts/world/landing_dressing.gd") as GDScript).new() as Node3D
			holder.add_child(landing)
			landing.call("build", {} as Dictionary[Vector2i, int])
			for child: Node in landing.get_children():
				if child.name != &"Gantry":
					(child as Node3D).visible = false
			var gantry: Node3D = landing.get_node("Gantry") as Node3D
			# Posts stand on the hills; level them for the sheet.
			var height: float = landing.get_script().GANTRY_HEIGHT_M
			for part: Node3D in gantry.get_children():
				if part.name != "Beam":
					part.scale.y = 1.0
					part.position.y = height * 0.5
				else:
					part.position.y = height - landing.get_script().GANTRY_BEAM_M * 0.5
			holder.position = at - Vector3(0.0, 0.0, 111.0)
			return
	holder.position = at - prop.position
