class_name StationGiftModel
extends ShowpieceModel
## One part of a gift to the station (StationGifts), or its scaffold, in the shapes and colors of
## ShowpieceModel. It stands on y 0 with its front toward +Z, inside its part's size. press() shows
## what a press does. Only a look: nothing here is saved or sent. Sizes and times are [PLACEHOLDER].

const LEAF := Color(0.36, 0.56, 0.32)
const BLOOMS: Array[Color] = [Color("#f3e3c3"), Color("#d98cb3"), Color("#8f7bc4")]
const PRESS_S: float = 2.5
const KETTLE: String = "res://assets/voxels/maybe_kettle.glb"

var part: Dictionary = {}
var scaffold: bool = false
## The name on the plate; "" leaves the plate out.
var farm: String = ""
var _hands: Array[Dictionary] = []
var _heads: Array[MeshInstance3D] = []
var _dials: Array[MeshInstance3D] = []
var _glow: OmniLight3D
var _glowing: bool = false
var _sway: Array[Node3D] = []
var _steam: Array[MeshInstance3D] = []


static func of(from: Dictionary, as_scaffold: bool = false, farm_name: String = "") -> StationGiftModel:
	var made := StationGiftModel.new()
	made.part = from
	made.scaffold = as_scaffold
	made.farm = farm_name
	made.name = "Gift"
	return made


func _ready() -> void:
	var size: Vector2 = part["size"]
	var tall: float = part["height"]
	if scaffold:
		_build_scaffold(size, tall)
	else:
		match part["kind"]:
			"bench":
				_build_bench(size)
			"lamp":
				_build_lamp(tall)
			"bed":
				_build_bed(size)
			"clock":
				_build_town_clock(size, tall)
			"bay":
				_build_bay(size, tall)
			"shelter":
				_build_shelter(size, tall)
	if sink_m > 0.01:
		_box(Vector3(0.0, -sink_m / 2.0, 0.0), Vector3(size.x * 0.96, sink_m, size.y * 0.96), STONE)
	set_process(not (_hands.is_empty() and _heads.is_empty() and _sway.is_empty() and _steam.is_empty()))
	_light(RoadLamps.glow_now())
	_move(0.0)


func is_busy() -> bool:
	return _pressed_s < PRESS_S


func _move(delta: float) -> void:
	_pressed_s += delta
	var glow: bool = RoadLamps.glow_now()
	if glow != _glowing:
		_light(glow)
	var hour: float = GameClock.get_hour()
	for hand: Dictionary in _hands:
		(hand["node"] as Node3D).rotation.z = -fposmod(hour / float(hand["hours"]), 1.0) * TAU
	var since: float = minf(_pressed_s, PRESS_S)  # INF until the first press
	var left: float = 1.0 - since / PRESS_S
	for i: int in _sway.size():
		_sway[i].rotation.z = 0.22 * left * sin(since * 7.0 + float(i) * 0.4)
	for i: int in _steam.size():
		var up: float = fposmod(since * 0.6 + float(i) / _steam.size(), 1.0)
		_steam[i].visible = is_busy()
		_steam[i].position.y = 1.3 + 0.6 * up
		_steam[i].scale = Vector3.ONE * (0.5 + up)


## The station's own lamps' light, at the station's own hours.
func _light(on: bool) -> void:
	_glowing = on
	for head: MeshInstance3D in _heads:
		head.material_override = RoadLamps.head_material(on)
	for dial: MeshInstance3D in _dials:  # lit from inside, or nobody could read it after dark
		dial.material_override = TunnelLook.glow_mat(LAMP_LIGHT, 0.7) if on else TunnelLook.flat_mat(CREAM)
	if _glow != null:
		_glow.visible = on


func _lamp_at(at: Vector3, across: float, reach_m: float, parent: Node3D = null) -> void:
	_heads.append(_box(at, Vector3.ONE * across, CREAM, 0.0, parent))
	_glow = OmniLight3D.new()
	_glow.light_color = LAMP_LIGHT
	_glow.light_energy = 1.0
	_glow.omni_range = reach_m
	_glow.shadow_enabled = false
	_glow.position = at
	(parent if parent != null else self).add_child(_glow)


## The brass plate, `wide` meters, its face toward +Z, with the farm's name cut to fit.
func _plate(at: Vector3, wide: float) -> void:
	if farm == "":
		return
	var tall: float = wide * 0.24
	_box(at, Vector3(wide, tall, 0.04), BRASS, 0.5)
	var said := Label3D.new()
	said.name = "Plate"
	said.font = ScopeTheme.display_font()
	said.font_size = 64
	said.outline_size = 0
	said.modulate = INK
	said.double_sided = false
	said.text = farm
	var long_px: float = said.font.get_string_size(farm, HORIZONTAL_ALIGNMENT_CENTER, -1, said.font_size).x
	said.pixel_size = minf(tall * 0.75 / said.font_size, wide * 0.92 / maxf(long_px, 1.0))
	said.position = at + Vector3(0.0, 0.0, 0.03)
	add_child(said)


func _build_scaffold(size: Vector2, tall: float) -> void:
	var half: Vector2 = size * 0.5 - Vector2.ONE * 0.06
	for x: float in [-half.x, half.x]:
		for z: float in [-half.y, half.y]:
			_box(Vector3(x, tall / 2.0, z), Vector3(0.08, tall, 0.08), DARK)
	for y: float in [tall * 0.5, tall * 0.94]:
		for z: float in [-half.y, half.y]:
			_box(Vector3(0.0, y, z), Vector3(size.x - 0.06, 0.06, 0.06), DARK)
		for x: float in [-half.x, half.x]:
			_box(Vector3(x, y, 0.0), Vector3(0.06, 0.06, size.y - 0.06), DARK)
	_box(Vector3(0.0, tall * 0.5 + 0.05, 0.0), Vector3(size.x * 0.9, 0.05, size.y * 0.8), CLAY)
	# What it will be, still under its sheet.
	_box(Vector3(0.0, tall * 0.22, 0.0), Vector3(size.x * 0.7, tall * 0.44, size.y * 0.7), CREAM)


func _build_bench(size: Vector2) -> void:
	var wide: float = size.x
	for x: float in [-0.4, 0.4]:
		_box(Vector3(x * wide, 0.22, 0.02), Vector3(0.14, 0.44, size.y * 0.8), STONE)
	for i: int in 3:
		_box(Vector3(0.0, 0.48, -0.14 + i * 0.19), Vector3(wide, 0.08, 0.16), CLAY)
	for x: float in [-0.4, 0.4]:
		_box(Vector3(x * wide, 0.7, -0.27), Vector3(0.1, 0.5, 0.08), CLAY_DARK)
	_box(Vector3(0.0, 0.84, -0.24), Vector3(wide, 0.28, 0.08), CLAY)
	_plate(Vector3(0.0, 0.84, -0.18), wide * 0.62)


func _build_lamp(tall: float) -> void:
	_drum(Vector3(0.0, 0.06, 0.0), 0.14, 0.12, STONE, 12)
	_drum(Vector3(0.0, tall * 0.42, 0.0), 0.05, tall * 0.84, DARK, 10)
	_lamp_at(Vector3(0.0, tall - 0.22, 0.0), 0.24, 4.5)
	_box(Vector3(0.0, tall - 0.05, 0.0), Vector3(0.3, 0.08, 0.3), BRASS)


## Four rows of flowers round a small tree, all of it in one stone edge.
func _build_bed(size: Vector2) -> void:
	_box(Vector3(0.0, 0.16, 0.0), Vector3(size.x, 0.32, size.y), STONE)
	_box(Vector3(0.0, 0.33, 0.0), Vector3(size.x - 0.3, 0.06, size.y - 0.3), CLAY_DARK)
	_drum(Vector3(0.0, 0.7, 0.0), 0.07, 0.7, CLAY_DARK, 8)
	_ball(Vector3(0.0, 1.15, 0.0), 0.36, LEAF)
	for r: int in 4:
		var z: float = (float(r) - 1.5) * size.y * 0.235
		for i: int in 5:
			var x: float = (float(i) - 2.0) * size.x * 0.19
			if Vector2(x, z).length() < 0.42:
				continue
			var stalk := Node3D.new()
			stalk.position = Vector3(x, 0.34, z)
			add_child(stalk)
			_sway.append(stalk)
			_box(Vector3(0.0, 0.12, 0.0), Vector3(0.05, 0.24, 0.05), LEAF, 0.0, stalk)
			_ball(Vector3(0.0, 0.3, 0.0), 0.11, BLOOMS[r % BLOOMS.size()], stalk)
	_plate(Vector3(0.0, 0.17, size.y * 0.5 + 0.0), 1.1)


## The head stands corner on to the plaza, so one of its four faces looks at the camera.
func _build_town_clock(size: Vector2, tall: float) -> void:
	_box(Vector3(0.0, 0.2, 0.0), Vector3(size.x, 0.4, size.y), STONE)
	_box(Vector3(0.0, 0.62, 0.0), Vector3(size.x * 0.62, 0.46, size.y * 0.62), CLAY)
	_plate(Vector3(0.0, 0.64, size.y * 0.31 + 0.02), 0.94)
	_box(Vector3(0.0, tall * 0.42, 0.0), Vector3(0.34, tall * 0.5, 0.34), CLAY_DARK)
	var head := Node3D.new()
	head.position.y = tall - 0.92
	head.rotation.y = PI * 0.25
	add_child(head)
	_box(Vector3.ZERO, Vector3(1.02, 1.02, 1.02), CLAY, 0.0, head)
	_box(Vector3(0.0, 0.56, 0.0), Vector3(1.12, 0.12, 1.12), BRASS, 0.5, head)
	_ball(Vector3(0.0, 0.76, 0.0), 0.14, BRASS, head)
	for side: int in 4:
		var face := Node3D.new()
		face.rotation.y = side * PI * 0.5
		head.add_child(face)
		var dial := _drum(Vector3(0.0, 0.0, 0.52), 0.44, 0.04, CREAM, 28, face)
		dial.rotation_degrees.x = 90.0
		_dials.append(dial)
		for i: int in 12:
			var way := Vector2.from_angle(TAU * i / 12.0)
			_box(Vector3(way.x * 0.37, way.y * 0.37, 0.545), Vector3.ONE * (0.07 if i % 3 == 0 else 0.035) * Vector3(1.0, 1.0, 0.3), INK, 0.0, face)
		for hand: Array in [[12.0, 0.22, 0.075], [1.0, 0.34, 0.045]]:
			var pin := Node3D.new()
			pin.position.z = 0.56 if hand[0] == 12.0 else 0.575
			face.add_child(pin)
			_box(Vector3(0.0, float(hand[1]) * 0.45, 0.0), Vector3(hand[2], hand[1], 0.015), INK, 0.0, pin)
			_hands.append({ "node": pin, "hours": hand[0] })


## A roof on four posts, a bench with a vise at the back, and his lamp on its hook.
func _build_bay(size: Vector2, tall: float) -> void:
	var half: Vector2 = size * 0.5 - Vector2.ONE * 0.14
	for x: float in [-half.x, half.x]:
		for z: float in [-half.y, half.y]:
			_box(Vector3(x, tall * 0.45, z), Vector3(0.16, tall * 0.9, 0.16), CLAY_DARK)
	# The roof covers the bench only, so the bench can be seen from the road.
	_box(Vector3(0.0, tall - 0.12, -size.y * 0.22), Vector3(size.x, 0.12, size.y * 0.56), CLAY)
	for x: float in [-half.x, half.x]:
		_box(Vector3(x, tall - 0.2, 0.0), Vector3(0.12, 0.1, size.y - 0.1), CLAY_DARK)
	_box(Vector3(0.0, tall - 0.2, half.y), Vector3(size.x, 0.26, 0.1), CLAY)
	_plate(Vector3(0.0, tall - 0.2, half.y + 0.07), 1.0)
	_box(Vector3(0.0, 0.03, 0.0), Vector3(size.x, 0.06, size.y), STONE)
	_box(Vector3(0.0, 0.82, -half.y + 0.3), Vector3(size.x * 0.84, 0.1, 0.7), CREAM)
	for x: float in [-0.36, 0.36]:
		_box(Vector3(x * size.x, 0.4, -half.y + 0.3), Vector3(0.12, 0.78, 0.6), CLAY_DARK)
	_box(Vector3(-0.65, 0.98, -half.y + 0.42), Vector3(0.26, 0.22, 0.3), STEEL, 0.5)
	_box(Vector3(0.35, 0.92, -half.y + 0.3), Vector3(0.5, 0.1, 0.12), STEEL, 0.5)
	_drum(Vector3(0.85, 0.25, 0.55), 0.3, 0.38, DARK, 14)
	var hook := Node3D.new()
	hook.position = Vector3(0.0, tall - 0.24, 0.35)
	add_child(hook)
	_box(Vector3(0.0, -0.18, 0.0), Vector3(0.04, 0.36, 0.04), DARK, 0.0, hook)
	_lamp_at(Vector3(0.0, -0.46, 0.0), 0.22, 4.5, hook)
	_sway.append(hook)


## Three walls, a roof, a bench and the kettle on its shelf. The east wall is low, or it would hide
## all of it from the camera.
func _build_shelter(size: Vector2, tall: float) -> void:
	var half: Vector2 = size * 0.5
	_box(Vector3(0.0, 0.05, 0.0), Vector3(size.x, 0.1, size.y), STONE)
	_box(Vector3(0.0, tall * 0.46, -half.y + 0.06), Vector3(size.x, tall * 0.88, 0.1), CREAM)
	_box(Vector3(-half.x + 0.06, tall * 0.46, -0.28), Vector3(0.1, tall * 0.88, size.y * 0.62), CLAY)
	_box(Vector3(half.x - 0.06, 0.4, -0.28), Vector3(0.1, 0.7, size.y * 0.62), CLAY)
	_box(Vector3(half.x - 0.08, tall * 0.46, half.y * 0.25), Vector3(0.1, tall * 0.88, 0.1), CLAY_DARK)
	_box(Vector3(0.0, tall - 0.08, -0.22), Vector3(size.x, 0.14, size.y * 0.72), CLAY_DARK)
	_box(Vector3(0.0, tall - 0.2, half.y * 0.33 - 0.02), Vector3(size.x, 0.24, 0.08), CLAY)
	_plate(Vector3(0.0, tall - 0.2, half.y * 0.33 + 0.05), 0.9)
	_box(Vector3(0.38, 0.46, -half.y + 0.4), Vector3(1.2, 0.1, 0.5), CLAY)
	_box(Vector3(0.38, 0.24, -half.y + 0.4), Vector3(1.0, 0.36, 0.36), CLAY_DARK)
	var shelf := Vector3(-0.62, 0.0, 0.05)
	_box(shelf + Vector3(0.0, 0.45, 0.0), Vector3(0.62, 0.72, 0.62), DARK)
	_box(shelf + Vector3(0.0, 0.84, 0.0), Vector3(0.7, 0.08, 0.7), CREAM)
	var kettle := ModelSlot.new()
	kettle.model_path = KETTLE
	kettle.model_scale = 0.028
	kettle.position = shelf + Vector3(0.0, 0.88, 0.0)
	kettle.rotation.y = -0.6
	add_child(kettle)
	for i: int in 3:
		_steam.append(_ball(shelf + Vector3(0.08 * (i - 1), 1.35, 0.0), 0.07, CREAM))
	_lamp_at(Vector3(0.38, tall - 0.34, -half.y + 0.3), 0.18, 4.0)
