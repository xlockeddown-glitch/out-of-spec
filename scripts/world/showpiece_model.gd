class_name ShowpieceModel
extends Node3D
## One showpiece of Kestrel's Long List (Showpieces), built from plain shapes until it has a model
## of its own. It stands on y 0, faces +Z, and moves by itself: the fountain runs, the moon clock
## keeps the shuttle's timetable, the sign has a lamp after dark. press() shows what pressing it does.
## Only a look: nothing here is saved or sent. Every size, colour and time is a [PLACEHOLDER].
## No teal, amber or red: those three mean a reading (README, Palette).

const CREAM: Color = ScopeTheme.ENAMEL_TOP
const STONE: Color = ScopeTheme.ENAMEL_LIP
const CLAY: Color = ScopeTheme.TERRA
const CLAY_DARK: Color = ScopeTheme.TERRA_DARK
const DARK: Color = ScopeTheme.GLASS_LINE
const BRASS: Color = ScopeTheme.GOLD
const INK: Color = ScopeTheme.CARD_INK
const STEEL := Color(0.68, 0.72, 0.77)
const BRONZE := Color(0.70, 0.46, 0.24)
const WATER := Color(0.50, 0.74, 0.88)
const LAMP_LIGHT := Color(1.0, 0.85, 0.55)

## The fountain: drops, how long each is in the air, how high it goes and how far out it lands.
const DROPS: int = 28
const DROP_S: float = 1.1
const DROP_UP_M: float = 0.75
const DROP_OUT_M: float = 0.95
const WISH_S: float = 4.0
const WISH_UP: float = 2.2
## The Click: how far the handle swings, and how long that takes.
const SWING_DEG: float = 13.0
const SWING_S: float = 0.9
const CLICK_AT: float = 0.35
const CLICK_SOUND: AudioStream = preload("res://assets/sounds/farm_stamp.wav")
## The moon clock's arms, from the middle, in meters.
const ARMS_M: Dictionary[String, float] = { "phobos": 0.58, "deimos": 0.92 }
## The bronze spider is this wide from foot to foot: a third of her plinth (TankRoom.SPANS).
const SPIDER_SPAN_M: float = 1.75

var id: String = ""
## How far the ground falls away under it, m: its feet go down that much further.
var sink_m: float = 0.0
var _clock_s: float = 0.0
## Seconds since it was last pressed.
var _pressed_s: float = INF
var _drops: MultiMeshInstance3D
var _swing: Node3D
var _arms: Dictionary[String, Node3D] = {}
var _lamp: OmniLight3D
var _name: Label3D
var _bronze: Node3D
var _voice: AudioStreamPlayer
var _clicked: bool = true


static func make(piece_id: String) -> ShowpieceModel:
	var made := ShowpieceModel.new()
	made.id = piece_id
	made.name = "Showpiece"
	return made


func _ready() -> void:
	match id:
		"farm_sign":
			_build_sign()
		"fountain":
			_build_fountain()
		"tall_stack":
			_build_stack()
		"the_click":
			_build_click()
		"bronze_spider":
			_build_spider()
		"moon_clock":
			_build_clock()
	if sink_m > 0.01:
		_build_footing()
	set_process(id in ["farm_sign", "fountain", "the_click", "moon_clock"])
	_move(0.0)


func _process(delta: float) -> void:
	_move(delta)


## What a press shows. What it says is Showpieces.press_text().
func press() -> void:
	_pressed_s = 0.0
	_clicked = false


## Whether it is still showing the last press.
func is_busy() -> bool:
	return _pressed_s < (WISH_S if id == "fountain" else SWING_S)


func _move(delta: float) -> void:
	_clock_s = fmod(_clock_s + delta, 3600.0)
	_pressed_s += delta
	if _drops != null:
		_move_water()
	if _swing != null:
		_move_wrench()
	for moon: String in _arms:
		# The mark is at the front, and the arms go round the way the hands of a clock do.
		_arms[moon].rotation.y = -Showpieces.moon_turn(moon, GameClock.elapsed_days) * TAU
	if _lamp != null:
		var hour: float = GameClock.get_hour()
		_lamp.visible = hour >= StructuresView.NIGHT_FROM or hour < StructuresView.NIGHT_UNTIL


## Stone under the foot, down to the lowest ground, so nothing hangs over a slope.
func _build_footing() -> void:
	var down := Vector3(0.0, -sink_m / 2.0, 0.0)
	match id:
		"fountain":
			_drum(down, 1.6, sink_m, STONE)
		"bronze_spider":
			_drum(down, 2.62, sink_m, STONE, 24)
		"moon_clock":
			_drum(down, 1.15, sink_m, STONE, 20)
		"tall_stack":
			_box(down, Vector3(1.2, sink_m, 0.6), STONE)
		"farm_sign":
			for side: float in [-2.35, 2.35]:
				_box(down + Vector3(side, 0.0, 0.0), Vector3(0.6, sink_m, 0.6), STONE)
		"the_click":
			for x: float in [-1.75, 1.2]:
				_box(down + Vector3(x, 0.0, 0.0), Vector3(0.8, sink_m, 1.1), STONE)


# --- The six -------------------------------------------------------------------

func _build_sign() -> void:
	for side: float in [-1.0, 1.0]:
		_box(Vector3(side * 2.35, 1.2, 0.0), Vector3(0.28, 2.4, 0.28), CLAY_DARK)
		_box(Vector3(side * 2.35, 0.12, 0.0), Vector3(0.6, 0.24, 0.6), STONE)
		_box(Vector3(side * 2.35, 2.48, 0.0), Vector3(0.4, 0.16, 0.4), BRASS)
	_box(Vector3(0.0, 1.55, 0.0), Vector3(5.2, 1.25, 0.2), CLAY)
	_box(Vector3(0.0, 1.55, 0.08), Vector3(4.9, 0.98, 0.14), CREAM)
	_name = Label3D.new()
	_name.name = "FarmName"
	_name.font = ScopeTheme.display_font()
	_name.font_size = 96
	_name.modulate = INK
	_name.outline_size = 0
	_name.position = Vector3(0.0, 1.55, 0.17)
	_name.double_sided = false
	add_child(_name)
	refresh_name()
	GameState.structures_changed.connect(refresh_name)
	_lamp = OmniLight3D.new()
	_lamp.name = "SignLamp"
	_lamp.light_color = LAMP_LIGHT
	_lamp.light_energy = 1.2
	_lamp.omni_range = 5.0
	_lamp.shadow_enabled = false
	# It stands on the ground in front: hung over the board it would hide the name from above.
	_lamp.position = Vector3(0.0, 0.5, 0.85)
	add_child(_lamp)
	_box(Vector3(0.0, 0.14, 0.8), Vector3(0.8, 0.28, 0.24), DARK)


## The letters as large as the board takes them.
func refresh_name() -> void:
	_name.text = Showpieces.sign_text(GameState)
	_name.pixel_size = 0.01
	var wide: float = _name.font.get_string_size(_name.text, HORIZONTAL_ALIGNMENT_CENTER, -1, _name.font_size).x * _name.pixel_size
	_name.pixel_size *= minf(0.72, 4.5 / maxf(wide, 0.01))


func _build_fountain() -> void:
	_drum(Vector3(0.0, 0.2, 0.0), 1.6, 0.4, STONE)
	_drum(Vector3(0.0, 0.42, 0.0), 1.45, 0.06, WATER)
	_drum(Vector3(0.0, 0.7, 0.0), 0.22, 0.7, CREAM)
	_drum(Vector3(0.0, 1.05, 0.0), 0.62, 0.14, CREAM)
	_drum(Vector3(0.0, 1.13, 0.0), 0.52, 0.05, WATER)
	_ball(Vector3(0.0, 1.3, 0.0), 0.16, BRASS)
	_drops = MultiMeshInstance3D.new()
	_drops.name = "Water"
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = TunnelLook.box(Vector3.ONE * 0.09)
	many.instance_count = DROPS
	_drops.multimesh = many
	_drops.material_override = TunnelLook.flat_mat(WATER.lightened(0.25))
	add_child(_drops)


func _move_water() -> void:
	var up: float = WISH_UP if id == "fountain" and _pressed_s < WISH_S else 1.0
	for i: int in DROPS:
		var t: float = fposmod(_clock_s / DROP_S + float(i) * 0.618, 1.0)
		var way: float = float(i) * 2.399963  # the golden angle, so they never line up
		var out: float = DROP_OUT_M * t
		var height: float = 1.3 + 4.0 * DROP_UP_M * up * t * (1.0 - t) - 0.85 * t * t
		_drops.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(cos(way) * out, height, sin(way) * out)))


## Seven blocks, thickest at the foot. Their lengths make the 3 m of data/showpieces.json.
const BLOCKS_MM: Array[int] = [900, 700, 500, 400, 300, 150, 50]


func _build_stack() -> void:
	var y: float = 0.0
	for i: int in BLOCKS_MM.size():
		var tall: float = BLOCKS_MM[i] / 1000.0
		# Wrung blocks sit a hair off each other's edge, as real ones do.
		var off := Vector3(0.02 if i % 2 == 0 else -0.02, 0.0, 0.0)
		_box(Vector3(0.0, y + tall / 2.0, 0.0) + off, Vector3(1.05, tall - 0.012, 0.42), STEEL if i % 2 == 0 else STEEL.darkened(0.1), 0.65)
		if tall >= 0.15:
			var size := Label3D.new()
			size.text = str(BLOCKS_MM[i])
			size.font_size = 64
			size.outline_size = 0
			size.modulate = INK
			size.pixel_size = 0.0032
			size.position = Vector3(0.0, y + tall / 2.0, 0.215) + off
			size.double_sided = false
			add_child(size)
		y += tall


func _build_click() -> void:
	for x: float in [-1.75, 1.2]:
		_box(Vector3(x, 0.55, 0.0), Vector3(0.34, 1.1, 0.7), CLAY_DARK)
		_box(Vector3(x, 0.08, 0.0), Vector3(0.8, 0.16, 1.1), STONE)
	# The nut it is on, and the wrench round it.
	var nut := _drum(Vector3(-1.75, 1.35, 0.0), 0.42, 1.0, BRASS, 6)
	nut.rotation_degrees.x = 90.0
	_swing = Node3D.new()
	_swing.name = "Wrench"
	_swing.position = Vector3(-1.75, 1.35, 0.0)
	add_child(_swing)
	var head := _drum(Vector3.ZERO, 0.62, 0.42, STEEL, 16, _swing)
	head.rotation_degrees.x = 90.0
	_box(Vector3(1.75, 0.0, 0.0), Vector3(2.6, 0.26, 0.26), STEEL, 0.5, _swing)
	_box(Vector3(2.35, 0.0, 0.0), Vector3(0.12, 0.36, 0.36), BRASS, 0.5, _swing)
	_box(Vector3(3.45, 0.0, 0.0), Vector3(1.5, 0.4, 0.4), DARK, 0.0, _swing)
	for i: int in 4:
		_box(Vector3(2.95 + i * 0.33, 0.0, 0.0), Vector3(0.1, 0.44, 0.44), CLAY, 0.0, _swing)
	_voice = AudioStreamPlayer.new()
	_voice.stream = CLICK_SOUND
	_voice.pitch_scale = 1.7
	_voice.volume_db = -5.0
	add_child(_voice)


## Up, down to the click, and the little give after it.
func _move_wrench() -> void:
	var t: float = clampf(_pressed_s / SWING_S, 0.0, 1.0)
	var turn: float = 0.0
	if t < CLICK_AT:
		turn = sin(t / CLICK_AT * PI * 0.5)
	elif t < 1.0:
		turn = (1.0 - (t - CLICK_AT) / (1.0 - CLICK_AT)) * (1.0 + 0.25 * sin((t - CLICK_AT) * 40.0) * (1.0 - t))
	_swing.rotation_degrees.z = 9.0 - SWING_DEG * turn
	if not _clicked and t >= CLICK_AT:
		_clicked = true
		if _voice.is_inside_tree():
			_voice.play()


func _build_spider() -> void:
	_drum(Vector3(0.0, 0.14, 0.0), 2.62, 0.28, STONE, 24)
	_drum(Vector3(0.0, 0.42, 0.0), 1.25, 0.3, CREAM, 24)
	_box(Vector3(0.0, 0.44, 1.24), Vector3(0.9, 0.2, 0.08), BRASS, 0.5)
	_bronze = Node3D.new()
	_bronze.name = "Bronze"
	add_child(_bronze)
	var spider := ModelSlot.new()
	spider.model_path = "res://assets/voxels/curlyhair.glb"
	spider.model_scale = 0.05
	_bronze.add_child(spider)  # it loads as it enters the tree
	var metal := _metal(BRONZE, 0.75)
	for part: Node in _bronze.find_children("*", "MeshInstance3D", true, false):
		(part as MeshInstance3D).material_override = metal
	var span: float = TankRoom.leg_span(_bronze)
	if span > 0.0:
		_bronze.scale = Vector3.ONE * SPIDER_SPAN_M / span
	# Her feet on the plinth, wherever the model has its middle.
	var feet: float = INF
	for part: Node in _bronze.find_children("*", "MeshInstance3D", true, false):
		var box: AABB = _bronze.global_transform.affine_inverse() * (part as MeshInstance3D).global_transform * (part as MeshInstance3D).get_aabb()
		feet = minf(feet, box.position.y)
	_bronze.position.y = 0.57 - (feet * _bronze.scale.y if is_finite(feet) else 0.0)
	_bronze.rotation.y = PI + 0.35


func _build_clock() -> void:
	_drum(Vector3(0.0, 0.16, 0.0), 1.15, 0.32, STONE, 20)
	_drum(Vector3(0.0, 0.85, 0.0), 0.2, 1.2, BRASS, 12)
	_drum(Vector3(0.0, 1.42, 0.0), 1.2, 0.08, DARK, 32)
	_drum(Vector3(0.0, 1.47, 0.0), 1.1, 0.04, CREAM, 32)
	# The mark: while a moon is over it, she can be flown to.
	_box(Vector3(0.0, 1.5, 0.75), Vector3(0.1, 0.06, 0.7), CLAY_DARK)
	_ball(Vector3(0.0, 1.85, 0.0), 0.32, CLAY)
	_drum(Vector3(0.0, 1.6, 0.0), 0.05, 0.3, BRASS, 8)
	for moon: String in ARMS_M:
		var arm := Node3D.new()
		arm.name = moon.capitalize()
		arm.position.y = 1.62 if moon == Shuttle.PHOBOS else 1.74
		add_child(arm)
		var reach: float = ARMS_M[moon]
		_box(Vector3(0.0, 0.0, reach / 2.0), Vector3(0.05, 0.05, reach), BRASS, 0.5, arm)
		_ball(Vector3(0.0, 0.1, reach), 0.13 if moon == Shuttle.PHOBOS else 0.1, STONE if moon == Shuttle.PHOBOS else CREAM, arm)
		_arms[moon] = arm


# --- Shapes --------------------------------------------------------------------

func _box(at: Vector3, size: Vector3, color: Color, metal: float = 0.0, parent: Node3D = null) -> MeshInstance3D:
	var mesh: Mesh = CuteLook.box_mesh(size, 0.2) if CuteLook.enabled() else TunnelLook.box(size)
	return _part(mesh, at, color, metal, parent)


func _drum(at: Vector3, radius: float, height: float, color: Color, sides: int = 20, parent: Node3D = null) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = sides
	mesh.rings = 1
	return _part(mesh, at, color, 0.5 if color in [BRASS, STEEL] else 0.0, parent)


func _ball(at: Vector3, radius: float, color: Color, parent: Node3D = null) -> MeshInstance3D:
	var mesh: Mesh = TunnelLook.sphere(radius) if CuteLook.enabled() else VoxelShapes.ball(radius * 2.0, 7)
	return _part(mesh, at, color, 0.5 if color == BRASS else 0.0, parent)


func _part(mesh: Mesh, at: Vector3, color: Color, metal: float, parent: Node3D) -> MeshInstance3D:
	var made: MeshInstance3D = TunnelLook.part(mesh, at, TunnelLook.flat_mat(color) if metal <= 0.0 else _metal(color, metal))
	(parent if parent != null else self).add_child(made)
	return made


static var _metals: Dictionary[String, StandardMaterial3D] = {}


static func _metal(color: Color, share: float) -> StandardMaterial3D:
	var key: String = "%s:%.2f" % [color.to_html(), share]
	if not _metals.has(key):
		var made := StandardMaterial3D.new()
		made.albedo_color = color
		made.metallic = share * 0.6  # there is no sky to mirror here, so a full metal would be black
		made.roughness = 0.4
		_metals[key] = made
	return _metals[key]
