class_name HutRoom
extends Node3D
## The first crew's old relay hut, small enough to see whole: soup, fan, dish crank, notebook, door
## and red lever, with Chet to walk about in it. It only shows the shared state; HutUI does the rest.
## All code-made. Sizes and colours are [PLACEHOLDER].

## Chet came near a spot on his own feet.
signal walked_to(id: String)

## Where Chet stands for each spot, and the way he faces there (degrees).
const SPOTS: Dictionary = {
	"book": [Vector2(-2.35, 0.75), 90.0], "soup": [Vector2(-1.5, -0.75), 0.0], "air": [Vector2(-0.1, -0.75), 0.0],
	"dish": [Vector2(1.3, -0.75), 0.0], "door": [Vector2(2.4, 0.3), -90.0],
}
const FLOOR := Rect2(-2.45, -0.8, 4.95, 2.1)
const NEAR_M: float = 0.55
const SPEED_MPS: float = 2.2
const WALL := Color("#7d8f96")
const WALL_LOW := Color("#5d6f78")
const PLANK := Color("#9b7350")
const PLANK_DARK := Color("#7f5c40")
const STEEL := Color("#aab6bd")
const DARK := Color("#2c333a")
const SNOW := Color("#eef5fa")
const RED := Color("#c8372a")
const WARM := Color("#ffcf87")
const TIN := Color("#c3ccd0")
const GREEN := Color("#6fdc74")
const SOCK := Color("#d9705f")

## The way he is steered, set each frame by the screen: x to the right, y towards the camera.
var steer := Vector2.ZERO
var camera := Camera3D.new()
var chet: NpcFigure
var _target: Variant = null
var _face: float = 0.0
var _near: String = "book"
var _tins: Array[MeshInstance3D] = []
var _blades := Node3D.new()
var _needle := Node3D.new()
var _lamps: Array[MeshInstance3D] = []
var _sock: Node3D
var _sock_drying: Node3D
var _snow: Node3D
var _daylight: Node3D
var _bram: NpcFigure
var _spin: float = 0.0


func _ready() -> void:
	_build_shell()
	_build_soup()
	_build_fan()
	_build_dish()
	_build_door()
	_build_book_and_lever()
	chet = NpcFigure.make("chet")
	_bare(chet)
	add_child(chet)
	stand_at("book")


func _bare(figure: NpcFigure) -> void:
	for extra: String in ["NameTag", "MoodIcon"]:
		var node: Node3D = figure.get_node_or_null(extra)
		if node != null:
			node.visible = false


func _add(size: Vector3, at: Vector3, color: Color, parent: Node3D = self, rot := Vector3.ZERO) -> MeshInstance3D:
	var part: MeshInstance3D = TunnelLook.part(TunnelLook.box(size), at, TunnelLook.flat_mat(color), rot)
	parent.add_child(part)
	return part


func _sign(key: String, at: Vector3, color: Color = SNOW, size: int = 40) -> void:
	var label := Label3D.new()
	label.text = PlayerText.glue(HutCase.line("sign_" + key))
	label.font_size = size
	label.pixel_size = 0.005
	label.outline_size = 10
	label.outline_modulate = DARK
	label.modulate = color
	label.position = at
	add_child(label)


func _build_shell() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#1d2731")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#dfe6ea")
	env.ambient_light_energy = 0.62
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -28, 0)
	sun.light_color = WARM
	sun.light_energy = 0.75
	add_child(sun)
	camera.keep_aspect = Camera3D.KEEP_WIDTH  # Both side walls stay in the picture.
	camera.fov = 53.0
	camera.position = Vector3(0, 4.0, 6.1)
	add_child(camera)
	camera.look_at_from_position(camera.position, Vector3(0, 0.95, -0.35), Vector3.UP)
	for i: int in 10:
		_add(Vector3(0.58, 0.1, 3.9), Vector3(-2.7 + i * 0.6, -0.05, 0.05), PLANK if i % 2 == 0 else PLANK_DARK)
	_add(Vector3(6.2, 1.0, 0.16), Vector3(0, 0.5, -1.95), WALL_LOW)
	_add(Vector3(6.2, 1.7, 0.16), Vector3(0, 1.85, -1.95), WALL)
	for side: float in [-1.0, 1.0]:
		_add(Vector3(0.16, 2.7, 3.0), Vector3(side * 3.05, 1.35, -0.5), WALL_LOW)
		_add(Vector3(0.18, 2.8, 0.18), Vector3(side * 2.92, 1.4, -1.82), PLANK_DARK)
	_sign("hut", Vector3(-2.2, 2.4, -1.84))
	# Snow has pushed in along the top of the wall.
	for at: Vector3 in [Vector3(-2.4, 2.75, -1.9), Vector3(-0.6, 2.78, -1.95), Vector3(1.0, 2.74, -1.9), Vector3(2.5, 2.8, -1.8)]:
		var lump: MeshInstance3D = TunnelLook.part(TunnelLook.sphere(0.5), at, TunnelLook.flat_mat(SNOW))
		lump.scale = Vector3(1.9, 0.5, 0.8)
		add_child(lump)
	# His bunk, made up in the way of someone who says it is, with a pillow.
	_add(Vector3(0.95, 0.36, 1.5), Vector3(-2.45, 0.18, -1.0), PLANK_DARK)
	_add(Vector3(0.9, 0.16, 1.15), Vector3(-2.45, 0.43, -0.82), Color("#c65f4a"))
	_add(Vector3(0.7, 0.16, 0.32), Vector3(-2.45, 0.46, -1.55), SNOW)


func _build_soup() -> void:
	_add(Vector3(1.35, 0.1, 0.65), Vector3(-1.2, 0.8, -1.5), PLANK_DARK)
	for x: float in [-1.8, -0.6]:
		_add(Vector3(0.1, 0.8, 0.5), Vector3(x, 0.4, -1.5), PLANK_DARK)
	_add(Vector3(0.44, 0.12, 0.4), Vector3(-1.62, 0.91, -1.45), DARK)
	_add(Vector3(0.36, 0.05, 0.32), Vector3(-1.62, 1.0, -1.45), STEEL)
	for i: int in HutCase.TINS:
		var tin: MeshInstance3D = TunnelLook.part(TunnelLook.cylinder(0.09, 0.2), Vector3(-1.2 + (i % 4) * 0.2, 0.95 + int(i / 4.0) * 0.21, -1.6), TunnelLook.flat_mat(TIN))
		add_child(tin)
		_tins.append(tin)
	_sign("soup", Vector3(-1.2, 1.78, -1.84))


func _build_fan() -> void:
	_add(Vector3(0.95, 0.95, 0.2), Vector3(0.1, 1.45, -1.8), STEEL)
	_add(Vector3(0.78, 0.78, 0.06), Vector3(0.1, 1.45, -1.69), DARK)
	_blades.position = Vector3(0.1, 1.45, -1.64)
	add_child(_blades)
	for i: int in 2:
		_add(Vector3(0.68, 0.15, 0.03), Vector3.ZERO, Color("#d6dee2"), _blades, Vector3(0, 0, i * 90.0))
	add_child(TunnelLook.part(TunnelLook.sphere(0.06), Vector3(0.68, 1.82, -1.72), TunnelLook.glow_mat(GREEN, 1.6)))
	_sign("air", Vector3(0.1, 2.12, -1.72), GREEN)
	# The duct runs along to the wall; the sock's toe hangs out of it.
	_add(Vector3(0.36, 0.7, 0.3), Vector3(0.1, 0.65, -1.74), STEEL)
	_sock = Node3D.new()
	_sock.position = Vector3(0.1, 0.42, -1.55)
	add_child(_sock)
	_add(Vector3(0.14, 0.3, 0.1), Vector3.ZERO, SOCK, _sock)
	_add(Vector3(0.14, 0.12, 0.24), Vector3(0, -0.14, 0.07), SOCK, _sock)
	# The heater, where it dries afterwards.
	_add(Vector3(0.5, 0.42, 0.3), Vector3(2.35, 0.21, -1.6), DARK)
	add_child(TunnelLook.part(TunnelLook.box(Vector3(0.38, 0.16, 0.02)), Vector3(2.35, 0.22, -1.44), TunnelLook.glow_mat(Color("#ff8a3a"), 1.2)))
	_sock_drying = Node3D.new()
	_sock_drying.position = Vector3(2.35, 0.48, -1.5)
	add_child(_sock_drying)
	_add(Vector3(0.14, 0.05, 0.34), Vector3.ZERO, SOCK, _sock_drying)
	_add(Vector3(0.14, 0.2, 0.05), Vector3(0, -0.08, 0.17), SOCK, _sock_drying)


func _build_dish() -> void:
	# A dial with a needle, a crank, and a column of lamps for the signal.
	_add(Vector3(1.15, 1.0, 0.14), Vector3(1.45, 1.4, -1.82), DARK)
	for i: int in 10:
		var turn: float = deg_to_rad(i * 10.0)
		_add(Vector3(0.09, 0.025, 0.02), Vector3(1.05 + 0.6 * cos(turn), 1.05 + 0.6 * sin(turn), -1.73), SNOW, self, Vector3(0, 0, i * 10.0))
	_needle.position = Vector3(1.05, 1.05, -1.7)
	add_child(_needle)
	_add(Vector3(0.52, 0.04, 0.03), Vector3(0.26, 0, 0), RED, _needle)
	for i: int in 5:
		var lamp: MeshInstance3D = TunnelLook.part(TunnelLook.box(Vector3(0.14, 0.12, 0.05)), Vector3(1.88, 1.05 + i * 0.17, -1.72), TunnelLook.flat_mat(WALL_LOW))
		add_child(lamp)
		_lamps.append(lamp)
	_add(Vector3(0.12, 0.8, 0.12), Vector3(1.45, 0.5, -1.72), STEEL)
	_add(Vector3(0.08, 0.36, 0.08), Vector3(1.45, 0.72, -1.58), RED)
	_add(Vector3(0.08, 0.08, 0.24), Vector3(1.45, 0.88, -1.46), RED)
	_sign("dish", Vector3(1.45, 2.12, -1.72))


func _build_door() -> void:
	_add(Vector3(0.1, 2.1, 1.0), Vector3(2.95, 1.05, 0.3), PLANK)
	_add(Vector3(0.06, 0.12, 0.12), Vector3(2.86, 1.0, -0.02), WARM)
	_snow = Node3D.new()
	add_child(_snow)
	for lump_at: Vector3 in [Vector3(2.92, 0.1, 0.0), Vector3(2.9, 0.05, 0.6), Vector3(2.95, 0.3, 0.3)]:
		var lump: MeshInstance3D = TunnelLook.part(TunnelLook.sphere(0.32), lump_at, TunnelLook.flat_mat(SNOW))
		_snow.add_child(lump)
	_daylight = Node3D.new()
	add_child(_daylight)
	_daylight.add_child(TunnelLook.part(TunnelLook.box(Vector3(0.04, 2.0, 0.9)), Vector3(2.88, 1.05, 0.3), TunnelLook.glow_mat(Color("#fff3d0"), 1.3)))
	_bram = NpcFigure.make("bram")
	_bare(_bram)
	_bram.position = Vector3(2.0, 0, 0.3)
	_bram.rotation.y = PI / 2.0
	_bram.scale = Vector3.ONE * 0.85  # He stands nearer than Chet.
	add_child(_bram)


func _build_book_and_lever() -> void:
	_add(Vector3(0.5, 0.6, 0.5), Vector3(-2.75, 0.3, 0.75), PLANK_DARK)
	_add(Vector3(0.34, 0.05, 0.42), Vector3(-2.75, 0.63, 0.75), Color("#fff1d3"))
	_add(Vector3(0.05, 0.06, 0.42), Vector3(-2.75, 0.64, 0.75), RED)
	_add(Vector3(0.3, 0.5, 0.08), Vector3(2.5, 1.45, -1.83), WARM)
	_add(Vector3(0.09, 0.42, 0.09), Vector3(2.5, 1.55, -1.7), RED, self, Vector3(24, 0, 0))
	add_child(TunnelLook.part(TunnelLook.sphere(0.1), Vector3(2.5, 1.76, -1.6), TunnelLook.flat_mat(RED)))
	_sign("lever", Vector3(2.4, 2.02, -1.72), WARM, 28)


# --- Showing the state --------------------------------------------------------------

func show_state(state: Dictionary, stage: String) -> void:
	for i: int in _tins.size():
		_tins[i].visible = true
		_tins[i].material_override = TunnelLook.flat_mat(SOCK if i in state.odd else TIN)
	# He eats one for each shift after the soup.
	var eaten: int = int(state.air) + int(state.locked)
	for i: int in range(_tins.size() - 1, -1, -1):
		if eaten > 0 and i not in state.odd:
			_tins[i].visible = false
			eaten -= 1
	_sock.visible = not state.duct
	_sock_drying.visible = state.duct
	_spin = 9.0 if state.duct else 2.0
	_needle.rotation_degrees.z = float(state.dish) if state.dish >= 0 else 20.0
	for i: int in _lamps.size():
		_lamps[i].material_override = TunnelLook.glow_mat(GREEN, 1.4) if state.signal >= (i + 1) * 20 else TunnelLook.flat_mat(WALL_LOW)
	var dug: bool = stage in ["door", "done"]
	_snow.visible = not dug
	_daylight.visible = dug
	_bram.visible = stage == "done"


# --- Chet's feet --------------------------------------------------------------------

func stand_at(id: String) -> void:
	_target = null
	steer = Vector2.ZERO
	_near = id
	chet.position = Vector3(SPOTS[id][0].x, 0, SPOTS[id][0].y)
	chet.rotation.y = deg_to_rad(SPOTS[id][1])
	chet.speed_mps = 0.0


## Chet walks there, or is there at once with reduced effects.
func go_to(id: String) -> void:
	if GameSettings.reduced_effects():
		stand_at(id)
		return
	_near = id
	_target = SPOTS[id][0]
	_face = deg_to_rad(SPOTS[id][1])


## The spot a click in the picture is meant for, or "".
func spot_at(point: Vector2) -> String:
	var best: String = ""
	var most: float = 95.0
	for id: String in SPOTS:
		var at: Vector2 = SPOTS[id][0]
		var props := Vector3(at.x, 1.1, -1.7) if id in ["soup", "air", "dish"] else Vector3(2.9 if id == "door" else -2.7, 0.9, at.y)
		var off: float = minf(camera.unproject_position(props).distance_to(point), camera.unproject_position(Vector3(at.x, 0.6, at.y)).distance_to(point))
		if off < most:
			most = off
			best = id
	return best


func _process(delta: float) -> void:
	if not GameSettings.reduced_effects():
		_blades.rotation.z -= _spin * delta
	var at := Vector2(chet.position.x, chet.position.z)
	var way := Vector2.ZERO
	if steer.length() > 0.2:
		_target = null
		way = steer.limit_length()
	elif _target is Vector2:
		if at.distance_to(_target) <= SPEED_MPS * delta:
			at = _target
			_target = null
			chet.rotation.y = _face
		else:
			way = at.direction_to(_target)
	chet.speed_mps = way.length() * SPEED_MPS
	if way != Vector2.ZERO:
		at += way * SPEED_MPS * delta
		chet.rotation.y = lerp_angle(chet.rotation.y, atan2(-way.x, -way.y), minf(1.0, delta * 12.0))
	at = at.clamp(FLOOR.position, FLOOR.end)
	chet.position = Vector3(at.x, 0, at.y)
	if steer.length() > 0.2:
		_notice(at)


func _notice(at: Vector2) -> void:
	var id: String = ""
	var most: float = NEAR_M
	for spot: String in SPOTS:
		if at.distance_to(SPOTS[spot][0]) < most:
			most = at.distance_to(SPOTS[spot][0])
			id = spot
	if id != "" and id != _near:
		_near = id
		walked_to.emit(id)
