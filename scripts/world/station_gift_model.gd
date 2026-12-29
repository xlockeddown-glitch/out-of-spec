class_name StationGiftModel
extends ShowpieceModel
## One part of a gift to the station (StationGifts), or its scaffold, sculpted in RoundKit with
## the warm Mars palette. It stands on y 0 with its front toward +Z, inside its part's size.
## press() shows what a press does. Only a look: nothing here is saved or sent.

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
		if part["kind"] == "bay":
			# The flat inside of the ring rides up on one edge of the hook as it tilts.
			_sway[i].position.y = StationGiftArt.bay_hook_bend(part["size"], part["height"]).y + 0.006 * absf(_sway[i].rotation.z)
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


func _put_mesh(mesh: ArrayMesh, node_name: String, at: Vector3 = Vector3.ZERO, parent: Node3D = null) -> MeshInstance3D:
	var out := MeshInstance3D.new()
	out.name = node_name
	out.mesh = mesh
	out.position = at
	(parent if parent != null else self).add_child(out)
	return out


func _lamp_at(at: Vector3, across: float, reach_m: float, parent: Node3D = null) -> void:
	var radius: float = across * 0.44
	var half_h: float = across * 0.48
	var glass := _put_mesh(StationGiftArt.lamp_glass_mesh(radius, half_h), "LampGlass", at, parent)
	_heads.append(glass)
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
	_put_mesh(StationGiftArt.plate_mesh(wide), "Plaque", at)
	var said := Label3D.new()
	said.name = "Plate"
	said.font = ScopeTheme.display_font()
	said.font_size = 64
	said.outline_size = 0
	said.modulate = INK
	said.double_sided = false
	said.text = farm
	var long_px: float = said.font.get_string_size(farm, HORIZONTAL_ALIGNMENT_CENTER, -1, said.font_size).x
	said.pixel_size = minf(tall * 0.72 / said.font_size, wide * 0.88 / maxf(long_px, 1.0))
	said.position = at + Vector3(0.0, 0.0, 0.022)
	add_child(said)


func _build_scaffold(size: Vector2, tall: float) -> void:
	_put_mesh(StationGiftArt.scaffold_mesh(size, tall), "ScaffoldBody")


func _build_bench(size: Vector2) -> void:
	_put_mesh(StationGiftArt.bench_mesh(size), "BenchBody")
	_plate(Vector3(0.0, 0.86, -size.y * 0.34 + 0.044), size.x * 0.56)


func _build_lamp(tall: float) -> void:
	_put_mesh(StationGiftArt.lamp_body_mesh(tall), "LampBody")
	_lamp_at(Vector3(0.0, tall - 0.25, 0.0), 0.23, 4.5)


## A low stone wall, swelled soil, a bent little tree with leafy clumps, and three kinds of swaying flowers.
func _build_bed(size: Vector2) -> void:
	_put_mesh(StationGiftArt.bed_static_mesh(size), "BedStatic")
	# Small organic groups of 2-4 flowers, including clusters nestled near the tree trunk
	var spots: Array[Array] = [
		# Cluster 1: nestled near the front-left of the tree trunk
		[-0.14, 0.09, 0, 15.0, 1.04],
		[-0.08, 0.16, 1, -22.0, 0.92],
		[-0.19, 0.17, 2, 34.0, 0.96],
		# Cluster 2: nestled near the back-right of the tree trunk
		[0.15, -0.09, 1, 24.0, 1.05],
		[0.10, -0.17, 0, -14.0, 0.90],
		[0.21, -0.15, 2, 42.0, 0.95],
		# Cluster 3: front-right cozy pocket
		[0.24, 0.20, 0, -28.0, 1.02],
		[0.31, 0.14, 1, 18.0, 0.94],
		[0.18, 0.27, 2, -10.0, 0.98],
		# Cluster 4: back-left corner pocket
		[-0.28, -0.22, 2, 38.0, 1.02],
		[-0.20, -0.28, 0, -18.0, 0.92],
		[-0.32, -0.13, 1, 12.0, 0.95],
		# Cluster 5: front-left gentle pair
		[-0.30, 0.26, 1, -24.0, 0.96],
		[-0.24, 0.32, 0, 26.0, 0.90],
		# Cluster 6: front-center and mid-right loose group
		[0.03, 0.27, 0, -16.0, 0.96],
		[0.11, 0.22, 1, 22.0, 0.92],
		[0.30, 0.01, 2, -30.0, 0.94],
	]
	for idx: int in spots.size():
		var s: Array = spots[idx]
		var fx: float = float(s[0]) * size.x
		var fz: float = float(s[1]) * size.y
		var fy: float = StationGiftArt.soil_height_at(fx, fz, size) - 0.015
		var stalk := Node3D.new()
		stalk.name = "Flower%d" % idx
		stalk.position = Vector3(fx, fy, fz)
		stalk.rotation_degrees.y = float(s[3])
		stalk.scale = Vector3.ONE * float(s[4])
		add_child(stalk)
		_sway.append(stalk)
		_put_mesh(StationGiftArt.flower_mesh(int(s[2])), "Bloom", Vector3.ZERO, stalk)
	_plate(Vector3(0.0, 0.18, size.y * 0.5 - 0.01), minf(size.x * 0.42, 1.05))


## The head stands corner on to the plaza, so one of its four faces looks at the camera.
func _build_town_clock(size: Vector2, tall: float) -> void:
	_put_mesh(StationGiftArt.clock_base_mesh(size, tall), "ClockBase")
	_plate(Vector3(0.0, 0.65, size.y * 0.285 + 0.014), minf(size.x * 0.46, 0.74))

	var head := Node3D.new()
	head.name = "ClockHead"
	head.position.y = tall - 1.00
	head.rotation.y = PI * 0.25
	add_child(head)
	_put_mesh(StationGiftArt.clock_head_mesh(), "HeadBody", Vector3.ZERO, head)

	var dial_mesh: ArrayMesh = StationGiftArt.clock_dial_mesh()
	var hour_mesh: ArrayMesh = StationGiftArt.clock_hand_mesh(true)
	var min_mesh: ArrayMesh = StationGiftArt.clock_hand_mesh(false)
	for side: int in 4:
		var face := Node3D.new()
		face.name = "Face%d" % side
		face.rotation.y = side * PI * 0.5
		head.add_child(face)
		var dial := _put_mesh(dial_mesh, "Dial", Vector3(0.0, 0.0, 0.52), face)
		_dials.append(dial)
		for hand: Array in [[12.0, hour_mesh, 0.562], [1.0, min_mesh, 0.578]]:
			var pin := Node3D.new()
			pin.name = "HourHand" if hand[0] == 12.0 else "MinHand"
			pin.position.z = float(hand[2])
			face.add_child(pin)
			_put_mesh(hand[1], "HandMesh", Vector3.ZERO, pin)
			_hands.append({ "node": pin, "hours": hand[0] })


## Four round posts with braces, overlapping curved roof sheets over the bench, workbench with vise and tools, barrel, and swaying lamp.
func _build_bay(size: Vector2, tall: float) -> void:
	_put_mesh(StationGiftArt.bay_static_mesh(size, tall), "BayStatic")
	var hz: float = size.y * 0.5 - 0.14
	_plate(Vector3(0.0, tall - 0.22, hz + 0.055), minf(size.x * 0.38, 1.0))

	var hook := Node3D.new()
	hook.name = "LampHook"
	hook.position = StationGiftArt.bay_hook_bend(size, tall)
	add_child(hook)
	_put_mesh(StationGiftArt.bay_hook_lamp_mesh(), "HookFrame", Vector3.ZERO, hook)
	_lamp_at(Vector3(0.0, -0.43, 0.0), 0.20, 4.5, hook)
	_sway.append(hook)


## Plastered walls with timber trim, curved roof, padded bench, cast-iron stove with kettle. East wall stays low.
func _build_shelter(size: Vector2, tall: float) -> void:
	_put_mesh(StationGiftArt.shelter_static_mesh(size, tall), "ShelterStatic")
	var hz: float = size.y * 0.5
	var side_d: float = size.y * 0.62
	var post_front_z: float = -hz + side_d + 0.02
	_plate(Vector3(0.0, tall - 0.36, post_front_z + 0.055), minf(size.x * 0.38, 0.86))

	var shelf := Vector3(-0.62, 0.0, 0.05)
	var kettle := ModelSlot.new()
	kettle.model_path = KETTLE
	kettle.model_scale = 0.028
	kettle.position = shelf + Vector3(0.0, 0.88, 0.0)
	kettle.rotation.y = -0.6
	add_child(kettle)
	for i: int in 3:
		_steam.append(_ball(shelf + Vector3(0.08 * (i - 1), 1.35, 0.0), 0.07, CREAM))
	_lamp_at(Vector3(0.38, tall - 0.34, -hz + 0.36), 0.16, 4.0)
