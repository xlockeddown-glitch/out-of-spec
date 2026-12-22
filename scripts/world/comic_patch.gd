class_name ComicPatch
extends Node3D
## A small walkable test patch for the inked comic look (slice 426). Not part of the game: no
## travel, no quests, no farm, and nothing is saved but the player's own "Brochure Style" pick.
## F1 changes the level, F2 compares with and without, F3 swaps the cute look, F4 shows GPU time.

const HALF_M: float = 20.0
const STEP_UP_M: float = 1.2
## The raised ground runs from the back edge to here.
const STEP_EDGE_Z: float = -8.0
const WALK_MPS: float = 4.0
const FALL_MPS2: float = 9.8
const START := Vector3(0.0, 0.1, 5.0)
const SUN_DEG := Vector3(-48.0, 108.0, 0.0)
const SUN_ENERGY: float = 1.25
## The camera stands 40 m back, so this reaches past the patch. With the default 4000 m the sun's
## shadows come out as faint smudges in the wrong place under this kind of camera.
const VIEW_M: float = 75.0

const GROUND := Color("#D98F80")
const GROUND_HIGH := Color("#E6AC94")
const TEAL := Color("#22A79C")
const MAGENTA := Color("#E0307C")
const MUSTARD := Color("#F5B921")
const CREAM := Color("#FFE9C4")
const PLUM := Color("#8E4A8C")
## The game's status colors.
const GOOD := Color("#3AD6C5")
const WARN := Color("#FFB13B")
const BAD := Color("#F0483E")

## Seen only by the main view, and only by the plain half of the comparison.
const MAIN_LAYER: int = 1 << 18
const PLAIN_LAYER: int = 1 << 17

var walker := CharacterBody3D.new()
var camera: IsoCamera
var look: ComicLook
var _model: WalkerModel
var _stage: Node3D
var _hud := CanvasLayer.new()
var _keys: Label
var _split: Control
var _plain_view: SubViewport
var _plain_camera: Camera3D
var _gpu_shown: bool = false
var _forced_before: int = -1


func _ready() -> void:
	# After the look has lined the camera up with whole pixels.
	process_priority = 200
	_forced_before = CuteLook._forced
	_model = WalkerModel.new(GameState.local_player_id)
	var shape := CollisionShape3D.new()
	shape.shape = Walker.capsule()
	shape.position.y = Walker.TALL_M / 2.0
	walker.name = "Walker"
	walker.add_child(shape)
	walker.add_child(_model)
	walker.position = START
	walker.floor_max_angle = deg_to_rad(Walker.CLIMB_DEG)
	walker.floor_snap_length = Walker.SNAP_M
	add_child(walker)
	_build_hud()
	_build_stage()
	GameSettings.bus().comic_look_changed.connect(_show_keys.unbind(1))


func _exit_tree() -> void:
	CuteLook._forced = _forced_before


func _build_stage() -> void:
	_stage = Node3D.new()
	_stage.name = "Stage"
	add_child(_stage)
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = ProceduralSkyMaterial.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#C9BEDD")
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world := WorldEnvironment.new()
	world.environment = env
	_stage.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = SUN_DEG
	sun.light_energy = SUN_ENERGY
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	# One map over everything the camera sees, at one strength: the default fades with distance.
	sun.directional_shadow_max_distance = VIEW_M
	sun.directional_shadow_fade_start = 1.0
	_stage.add_child(sun)
	_add_ground()
	_add_things()
	_add_risks()
	camera = IsoCamera.new()
	camera.name = "IsoCamera"
	camera.target = walker
	camera.far = VIEW_M
	_stage.add_child(camera)
	camera.make_current()
	look = ComicLook.enter(camera, _stage)
	look.show_on(MAIN_LAYER)
	var cute := camera.get_node_or_null(^"CutePost") as VisualInstance3D
	if cute != null:
		cute.layers = MAIN_LAYER
	_show_keys()


func _add_ground() -> void:
	var side: float = HALF_M * 2.0
	var deep: float = STEP_EDGE_Z + HALF_M
	_box("Ground", Vector3(0, -0.5, 0), Vector3(side, 1.0, side), GROUND, true, false)
	_box("HighGround", Vector3(0, STEP_UP_M / 2.0, -HALF_M + deep / 2.0), Vector3(side, STEP_UP_M, deep), GROUND_HIGH, true, false)
	var run_m: float = 4.0
	var ramp: Node3D = _box("Ramp", Vector3.ZERO, Vector3(3.0, 0.3, Vector2(run_m, STEP_UP_M).length()), CREAM, true, false)
	ramp.rotation.x = atan2(STEP_UP_M, run_m)
	ramp.position = Vector3(-3.0, STEP_UP_M / 2.0, STEP_EDGE_Z + run_m / 2.0) - ramp.basis.y * 0.15


func _add_things() -> void:
	var crates: Array = [
		[Vector3(5.0, 0.6, 0.0), 1.2, TEAL], [Vector3(6.6, 0.6, 0.3), 1.2, MAGENTA], [Vector3(5.7, 1.7, 0.1), 1.0, MUSTARD],
		[Vector3(-6.5, 0.5, 4.5), 1.0, MAGENTA], [Vector3(-7.9, 0.7, 3.6), 1.4, TEAL], [Vector3(2.2, 0.45, 9.0), 0.9, PLUM],
	]
	for crate: Array in crates:
		_box("Crate", crate[0], Vector3.ONE * float(crate[1]), crate[2], true)
	# Its near face is turned from the sun, for the hatching.
	_box("Wall", Vector3(0.5, 1.5, -4.0), Vector3(5.0, 3.0, 0.5), CREAM, true)
	_box("CodeBox", Vector3(8.0, 0.75, 5.0), Vector3(2.4, 1.5, 0.8), TEAL, true)
	var at: Array[Vector3] = [Vector3(-2.6, 0, 2.6), Vector3(2.8, 0, 3.4), Vector3(-0.5, STEP_UP_M, -10.0)]
	var who: Array[String] = ["bram", "lin", "tibby"]
	for i: int in who.size():
		var figure: NpcFigure = NpcFigure.make(who[i])
		figure.position = at[i]
		figure.rotation.y = PI + 0.7
		_stage.add_child(figure)
	for row: Array in [["dome_goat", Vector3(-4.2, 0, 7.0), 0.09], ["boulder_a", Vector3(10.5, 0, 0.5), 0.12], ["cal_station", Vector3(4.5, STEP_UP_M, -11.0), 0.1]]:
		var slot := ModelSlot.new()
		slot.name = "Model"
		slot.model_path = "res://assets/voxels/%s.glb" % row[0]
		slot.position = row[1]
		slot.model_scale = row[2]
		slot.rotation.y = 0.5
		_stage.add_child(slot)
	# The sign and its reading.
	_box("SignPost", Vector3(-0.6, 0.5, 8.2), Vector3(0.12, 1.0, 0.12), PLUM, false)
	_box("SignBoard", Vector3(-0.6, 1.35, 8.2), Vector3(1.9, 0.7, 0.12), CREAM, false)
	var reading := Label3D.new()
	reading.name = "Reading"
	reading.text = SP811.number(20.4, 1) + " °C"
	reading.font_size = 96
	reading.pixel_size = 0.0048
	reading.modulate = Color("#1A1226")
	reading.outline_size = 0
	reading.position = Vector3(-0.6, 1.35, 8.27)
	_stage.add_child(reading)
	# Lit status plates, as a readout would be, and the same three painted on.
	var status: Array[Color] = [GOOD, WARN, BAD]
	for i: int in status.size():
		_box("Status", Vector3(3.6 + 0.9 * i, 0.4, 6.6), Vector3(0.7, 0.8, 0.2), status[i], false)
		var lamp: MeshInstance3D = _box("StatusLamp", Vector3(3.6 + 0.9 * i, 0.95, 6.6), Vector3(0.7, 0.2, 0.2), status[i], false)
		(lamp.material_override as StandardMaterial3D).shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED


## One of each thing the depth picture misses, to judge by eye. Dust gets no outline.
func _add_risks() -> void:
	var water: MeshInstance3D = _box("Water", Vector3(-9.0, 0.06, 9.0), Vector3(3.0, 0.1, 3.0), Color(0.15, 0.55, 0.85, 0.7), false, false)
	var glass: MeshInstance3D = _box("Glass", Vector3(9.5, 1.0, 8.5), Vector3(2.2, 2.0, 0.1), Color(0.75, 0.95, 1.0, 0.35), false, false)
	for clear: MeshInstance3D in [water, glass]:
		(clear.material_override as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ComicLook.outline(clear)
	var dust := CPUParticles3D.new()
	dust.name = "Dust"
	var puff := SphereMesh.new()
	puff.radius = 0.16
	puff.height = 0.32
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(CREAM, 0.6)
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	puff.material = paint
	dust.mesh = puff
	dust.amount = 14
	dust.lifetime = 1.6
	dust.direction = Vector3.UP
	dust.spread = 35.0
	dust.initial_velocity_min = 0.6
	dust.initial_velocity_max = 1.2
	dust.gravity = Vector3.ZERO
	dust.position = Vector3(-9.0, 0.2, -1.0)
	_stage.add_child(dust)
	var star := Sprite3D.new()
	star.name = "Billboard"
	star.texture = _star()
	star.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	star.pixel_size = 0.02
	star.position = Vector3(-5.5, 1.4, -1.5)
	ComicLook.outline(star)
	_stage.add_child(star)


static func _star() -> ImageTexture:
	var image := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y: int in 64:
		for x: int in 64:
			var off := Vector2(x - 31.5, y - 31.5)
			var reach: float = 20.0 + 9.0 * cos(off.angle() * 8.0)
			if off.length() < reach:
				image.set_pixel(x, y, CREAM if off.length() < reach - 9.0 else MAGENTA)
	return ImageTexture.create_from_image(image)


## A painted box; `solid` stops the walker. Rounded in the cute look, as the game's own boxes are.
func _box(title: String, at: Vector3, size: Vector3, color: Color, solid: bool, rounded: bool = true) -> MeshInstance3D:
	var made := MeshInstance3D.new()
	made.name = title
	if rounded and CuteLook.enabled():
		made.mesh = CuteLook.box_mesh(size)
	else:
		var plain := BoxMesh.new()
		plain.size = size
		made.mesh = plain
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	paint.roughness = 1.0
	paint.metallic_specular = 0.0
	made.material_override = paint
	made.position = at
	_stage.add_child(made, true)
	if solid:
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var block := BoxShape3D.new()
		block.size = size
		shape.shape = block
		body.add_child(shape)
		made.add_child(body)
	return made


func _physics_process(delta: float) -> void:
	var held := Vector2(Input.get_axis(&"rover_steer_left", &"rover_steer_right"),
		Input.get_axis(&"rover_forward", &"rover_reverse"))
	var to: Vector3 = Walker.heading(held, camera.global_basis)
	var fall: float = 0.0 if walker.is_on_floor() else walker.velocity.y - FALL_MPS2 * delta
	walker.velocity = to * WALK_MPS + Vector3.UP * fall
	if to != Vector3.ZERO:
		walker.rotation.y = atan2(-to.x, -to.z)
	walker.move_and_slide()
	var edge_m: float = HALF_M - Walker.RADIUS_M
	walker.position.x = clampf(walker.position.x, -edge_m, edge_m)
	walker.position.z = clampf(walker.position.z, -edge_m, edge_m)
	_model.speed_mps = Vector2(walker.velocity.x, walker.velocity.z).length()


func _process(_delta: float) -> void:
	if _split != null:
		_line_up_plain_view()
	if _gpu_shown:
		_show_keys()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_F1:
			GameSettings.set_comic_look((GameSettings.comic_look() + 1) % ComicLook.NAMES.size())
		KEY_F2:
			set_split(_split == null)
		KEY_F3:
			set_cute(not CuteLook.enabled())
		KEY_F4:
			show_gpu(not _gpu_shown)
		_:
			return
	get_viewport().set_input_as_handled()
	_show_keys()


## Builds the patch again in the other look. Only this scene does that: the game waits for a restart.
func set_cute(cute: bool) -> void:
	var split: bool = _split != null
	set_split(false)
	ComicLook.leave(camera)
	remove_child(_stage)
	_stage.queue_free()
	CuteLook._forced = int(cute)
	_build_stage()
	set_split(split)


# --- The comparison ---------------------------------------------------------

## The right half of the screen shows the same place without the comic look, from a second camera
## in the same world. The sun is shared, so its shadow edges are the comic ones on both sides.
func set_split(on: bool) -> void:
	if on == (_split != null):
		return
	if not on:
		_split.queue_free()
		_split = null
		_show_keys()
		return
	_split = Control.new()
	_split.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_split.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(_split)
	_hud.move_child(_split, 0)
	var half := SubViewportContainer.new()
	half.stretch = true
	half.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	half.anchor_left = 0.5
	half.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_split.add_child(half)
	_plain_view = SubViewport.new()
	_plain_view.msaa_3d = get_viewport().msaa_3d
	half.add_child(_plain_view)
	_plain_camera = Camera3D.new()
	_plain_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_plain_camera.far = VIEW_M
	_plain_camera.cull_mask = camera.cull_mask & ~MAIN_LAYER
	camera.cull_mask &= ~PLAIN_LAYER
	var cute := camera.get_node_or_null(^"CutePost") as MeshInstance3D
	if cute != null:
		var copy := cute.duplicate() as MeshInstance3D
		copy.visible = true
		copy.layers = PLAIN_LAYER
		_plain_camera.add_child(copy)
	_plain_view.add_child(_plain_camera)
	_plain_camera.make_current()
	RenderingServer.viewport_set_measure_render_time(_plain_view.get_viewport_rid(), _gpu_shown)
	var divider := ColorRect.new()
	divider.color = Color("#1A1226")
	divider.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	divider.anchor_left = 0.5
	divider.anchor_right = 0.5
	divider.offset_left = -2.0
	divider.offset_right = 2.0
	_split.add_child(divider)
	for side: Array in [["With the look", 0.25], ["Without it", 0.75]]:
		var caption: PanelContainer = ScopeTheme.chip(side[0], ScopeTheme.TEAL, ScopeTheme.INK, 22)
		caption.anchor_left = side[1]
		caption.anchor_right = side[1]
		caption.offset_top = 16.0
		caption.grow_horizontal = Control.GROW_DIRECTION_BOTH
		_split.add_child(caption)
	_line_up_plain_view()
	_show_keys()


func _line_up_plain_view() -> void:
	var view: Vector2 = get_viewport().get_visible_rect().size
	_plain_camera.global_transform = camera.global_transform
	_plain_camera.size = camera.size
	_plain_camera.h_offset = camera.h_offset + camera.size * view.aspect() / 4.0
	_plain_camera.v_offset = camera.v_offset


# --- The keys and the GPU time ----------------------------------------------

func _build_hud() -> void:
	add_child(_hud)
	var panel := PanelContainer.new()
	panel.theme = ScopeTheme.theme()
	panel.theme_type_variation = ScopeTheme.GLASS
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.offset_left = 20.0
	panel.offset_bottom = -20.0
	panel.offset_top = -20.0
	_hud.add_child(panel)
	_keys = ScopeTheme.label("", ScopeTheme.INK, 20)
	_keys.autowrap_mode = TextServer.AUTOWRAP_OFF
	panel.add_child(_keys)


func show_gpu(on: bool) -> void:
	_gpu_shown = on
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), on)
	if _plain_view != null and _split != null:
		RenderingServer.viewport_set_measure_render_time(_plain_view.get_viewport_rid(), on)
	_show_keys()


## This frame's GPU time for the main view, in milliseconds.
func gpu_ms() -> float:
	return RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())


func _show_keys() -> void:
	var picked: int = GameSettings.comic_look()
	var drawn: int = ComicLook.level()
	var held: String = "" if picked == drawn else " (%s while effects are reduced)" % ComicLook.NAMES[drawn]
	var lines: Array[String] = [
		"WASD  Walk",
		"F1  Brochure Style: %s%s" % [ComicLook.NAMES[picked], held],
		"F2  Compare with and without: %s" % ("On" if _split != null else "Off"),
		"F3  Look underneath: %s" % ("Cute" if CuteLook.enabled() else "Classic"),
		"F4  GPU time: %s" % (SP811.number(gpu_ms(), 2) + " ms" if _gpu_shown else "Off"),
	]
	_keys.text = "\n".join(lines)
