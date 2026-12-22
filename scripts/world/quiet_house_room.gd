class_name QuietHouseRoom
extends Node3D
## What stands in the Quiet House's lounge (slice 422): soft chairs, green displays, a voice in
## a lamp, and one honest-looking meter. Positions, sizes and colours are [PLACEHOLDER].

const PLASTER := Color("#f3dccb")
const PANEL := Color("#e3b9a6")
const ROSE := Color("#d98f86")
const SAGE := Color("#8fae93")
const RUG := Color("#e9c8a8")
const CREAM := Color("#fff0ce")
const WOOD := Color("#935435")
const HONEY := Color("#e4a761")
const STEEL := Color("#9fb0b4")
const BRASS := Color("#d8a540")
const DARK := Color("#3a2a33")
const INK := Color("#453443")
const YELLOW := Color("#e6b34a")
const LAMP := Color("#ffca81")
const GREEN := Color("#86e0a0")
const HUSH := Color("#ffe0b0")
const ROOM := Vector2(18.0, 8.0)  # The floor, m.
const WALL_M: float = 3.2
const RIM_M: float = 0.2
const BACK_Z: float = -4.0
const LEFT_X: float = -9.0
## The counter's stand, m to the right of where a player reads it. The tape is laid to its left.
const METER_DX: float = 2.3
const TURN_RATE: float = 5.0
const BREATH_S: float = 4.0  # Hush's lamp swells and fades once in this time.

var _scene: WalkAreaScene
var _people: Dictionary[String, NpcFigure] = {}
var _hush: MeshInstance3D
var _dial: Label3D
var _bell: MeshInstance3D
var _bell_ready: MeshInstance3D
var _time_s: float = 0.0


func build(scene: WalkAreaScene) -> void:
	name = "QuietHouseRoom"
	_scene = scene
	# The whole room fits. Keep it still as the player walks.
	scene.camera.target = self
	scene.camera.follow_smoothing = 0.0
	scene.camera.v_offset = 1.4
	scene.camera.size = 15.0
	_walls()
	_board(_spot("board").x)
	_hush_lamp(_spot("hush").x)
	_post_room(_spot("post").x)
	_shelter_sign(_spot("sign").z)
	_armchair(_spot("philippa") + Vector3(-1.3, 0, -0.2))
	_counter(_spot("bertram") + Vector3(1.2, 0, 0.9))
	_meter(_spot("meter") + Vector3(METER_DX, 0, 0))
	_logbook(_spot("log") + Vector3(0.6, 0, 0.55))
	_door(scene.area.cell_to_world(scene.area.hatch_cell))
	_lamps()
	for who: String in QuietCase.PEOPLE:
		_person(who)
	GameState.quiet_changed.connect(_refresh)
	_refresh()


func _spot(station: String) -> Vector3:
	return _scene.area.cell_to_world(QuietHouse.CELLS[station])


func _refresh() -> void:
	_dial.text = PlayerText.glue(QuietCase.say(QuietCase.num("ROOM_RATE")))
	_bell_ready.visible = GameState.quiet_stage == "alarm_set"


func _person(who: String) -> void:
	var figure: NpcFigure = NpcFigure.make(who)
	figure.position = _spot(who)
	figure.rotation.y = PI
	add_child(figure)
	_people[who] = figure
	var tag := figure.get_node("NameTag") as Label3D
	tag.pixel_size = 0.01
	tag.position.y = 1.94
	(figure.get_node("MoodIcon") as Node3D).visible = false


## Both of them look at whoever is nearest, and Hush's lamp breathes.
func _process(delta: float) -> void:
	_time_s += delta
	_hush.scale = Vector3.ONE * (1.0 + 0.05 * sin(TAU * _time_s / BREATH_S))
	for figure: NpcFigure in _people.values():
		var nearest: Vector3 = _scene.walker.position - figure.position
		for friend: Node3D in _scene.friends.values():
			var offset: Vector3 = friend.position - figure.position
			if offset.length_squared() < nearest.length_squared():
				nearest = offset
		if nearest.length_squared() > 0.01:
			figure.rotation.y = lerp_angle(figure.rotation.y, atan2(-nearest.x, -nearest.z), 1.0 - exp(-TURN_RATE * delta))


func _part(mesh: Mesh, at: Vector3, tint: Color, turn_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var part: MeshInstance3D = TunnelLook.part(mesh, at, TunnelLook.flat_mat(tint), turn_deg)
	add_child(part)
	return part


func _box(at: Vector3, size: Vector3, tint: Color) -> MeshInstance3D:
	return _part(TunnelLook.box(size), at, tint)


func _glow(mesh: Mesh, at: Vector3, tint: Color, energy: float, turn_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var part: MeshInstance3D = TunnelLook.part(mesh, at, TunnelLook.glow_mat(tint, energy), turn_deg)
	add_child(part)
	return part


## Lettering that lies on a wall: `yaw_deg` 0 faces +Z. `pitch_deg` -90 lays it on the floor.
func _sign(text: String, at: Vector3, pixel: float, tint: Color, yaw_deg: float = 0.0, pitch_deg: float = 0.0) -> Label3D:
	var label := Label3D.new()
	label.text = PlayerText.glue(text)
	label.font_size = 64
	label.pixel_size = pixel
	label.outline_size = 0
	label.modulate = tint
	label.position = at
	label.rotation_degrees = Vector3(pitch_deg, yaw_deg, 0)
	add_child(label)
	return label


## A cute-look model in metres, or `size` as a plain box where there is none.
func _model(file: String, at: Vector3, size: Vector3, tint: Color) -> void:
	var path: String = "res://assets/voxels_cute/" + file + ".glb"
	if CuteLook.enabled() and ResourceLoader.exists(path):
		var model := (load(path) as PackedScene).instantiate() as Node3D
		model.position = at
		add_child(model)
	else:
		_box(at + Vector3.UP * size.y * 0.5, size, tint)


## Two tall walls at the back, two low rims toward the camera, and a big soft rug.
func _walls() -> void:
	_box(Vector3(0, -0.21, 0), Vector3(ROOM.x + 0.4, 0.32, ROOM.y + 0.4), DARK)
	_box(Vector3(0, WALL_M * 0.5, BACK_Z - 0.1), Vector3(ROOM.x + 0.4, WALL_M, 0.2), PLASTER)
	_box(Vector3(LEFT_X - 0.1, WALL_M * 0.5, 0), Vector3(0.2, WALL_M, ROOM.y), PLASTER)
	_box(Vector3(0, 0.45, BACK_Z + 0.02), Vector3(ROOM.x, 0.9, 0.04), PANEL)
	_box(Vector3(LEFT_X + 0.02, 0.45, 0), Vector3(0.04, 0.9, ROOM.y), PANEL)
	_box(Vector3(0, 0.94, BACK_Z + 0.03), Vector3(ROOM.x, 0.08, 0.06), CREAM)
	_box(Vector3(LEFT_X + 0.03, 0.94, 0), Vector3(0.06, 0.08, ROOM.y), CREAM)
	_box(Vector3(0, WALL_M, BACK_Z - 0.1), Vector3(ROOM.x + 0.5, 0.15, 0.3), ROSE)
	_box(Vector3(LEFT_X - 0.1, WALL_M, 0), Vector3(0.3, 0.15, ROOM.y + 0.1), ROSE)
	_box(Vector3(0, RIM_M * 0.5, -BACK_Z + 0.1), Vector3(ROOM.x + 0.4, RIM_M, 0.2), ROSE)
	_box(Vector3(-LEFT_X + 0.1, RIM_M * 0.5, 0), Vector3(0.2, RIM_M, ROOM.y), ROSE)
	_box(Vector3(-2.2, 0.01, 1.1), Vector3(7.0, 0.02, 4.0), ROSE)
	_box(Vector3(-2.2, 0.02, 1.1), Vector3(6.5, 0.02, 3.5), RUG)


## Rows of little green lamps with a title over them.
func _board(x: float) -> void:
	_box(Vector3(x, 1.85, BACK_Z + 0.06), Vector3(2.8, 1.7, 0.1), DARK)
	_sign(QuietCase.line("sign_wall"), Vector3(x, 2.48, BACK_Z + 0.13), 0.0032, CREAM)
	for row: int in 4:
		var y: float = 2.16 - row * 0.3
		_glow(TunnelLook.sphere(0.07), Vector3(x - 1.15, y, BACK_Z + 0.14), GREEN, 1.3)
		_glow(TunnelLook.box(Vector3(1.9 - 0.25 * (row % 2), 0.09, 0.02)), Vector3(x + 0.1 - 0.125 * (row % 2), y, BACK_Z + 0.13), GREEN, 0.5)


## Hush is a round, warm lamp in the wall, with a small speaker under it.
func _hush_lamp(x: float) -> void:
	const LYING := Vector3(90, 0, 0)
	_part(TunnelLook.cylinder(0.62, 0.08), Vector3(x, 1.95, BACK_Z + 0.06), WOOD, LYING)
	_hush = _glow(TunnelLook.cylinder(0.5, 0.1), Vector3(x, 1.95, BACK_Z + 0.1), HUSH, 1.0, LYING)
	for i: int in 5:
		_box(Vector3(x - 0.24 + i * 0.12, 1.12, BACK_Z + 0.07), Vector3(0.05, 0.2, 0.06), WOOD)


func _post_room(x: float) -> void:
	_box(Vector3(x, 1.05, BACK_Z + 0.05), Vector3(1.6, 2.1, 0.08), WOOD)
	_box(Vector3(x, 1.02, BACK_Z + 0.1), Vector3(1.36, 1.96, 0.06), SAGE)
	_box(Vector3(x, 1.12, BACK_Z + 0.15), Vector3(0.6, 0.14, 0.04), BRASS)
	_box(Vector3(x, 1.12, BACK_Z + 0.17), Vector3(0.48, 0.05, 0.03), DARK)
	_part(TunnelLook.sphere(0.06), Vector3(x + 0.54, 0.95, BACK_Z + 0.17), BRASS)
	_box(Vector3(x, 2.5, BACK_Z + 0.06), Vector3(2.3, 0.62, 0.08), CREAM)
	_sign(QuietCase.line("sign_post"), Vector3(x, 2.6, BACK_Z + 0.12), 0.0046, INK)
	_sign(QuietCase.line("sign_post_small"), Vector3(x, 2.33, BACK_Z + 0.12), 0.0022, INK)


func _shelter_sign(z: float) -> void:
	_box(Vector3(LEFT_X + 0.06, 1.95, z), Vector3(0.08, 1.0, 2.0), YELLOW)
	_sign(QuietCase.line("sign_shelter"), Vector3(LEFT_X + 0.12, 2.16, z), 0.0036, INK, 90.0)
	_sign(QuietCase.line("sign_places") % QuietCase.say(QuietCase.num("PLACES")), Vector3(LEFT_X + 0.12, 1.78, z), 0.0044, INK, 90.0)


## Philippa's chair, and the small table with everything she's tired of on it.
func _armchair(at: Vector3) -> void:
	_box(at + Vector3(0, 0.26, 0), Vector3(1.0, 0.4, 0.9), SAGE)
	_box(at + Vector3(0, 0.75, -0.42), Vector3(1.0, 0.9, 0.22), SAGE)
	for side: int in [-1, 1]:
		_box(at + Vector3(side * 0.52, 0.5, 0), Vector3(0.18, 0.5, 0.9), SAGE)
	_box(at + Vector3(0, 0.49, 0.05), Vector3(0.8, 0.1, 0.72), CREAM)
	var table: Vector3 = at + Vector3(-1.35, 0, 0.2)
	_model("cute_fill_cafe_table", table, Vector3(0.9, 0.56, 0.9), WOOD)
	_part(TunnelLook.cylinder(0.07, 0.12), table + Vector3(-0.15, 0.64, 0.1), ROSE)
	_box(table + Vector3(0.16, 0.6, -0.12), Vector3(0.3, 0.06, 0.22), CREAM)


## Bertram's counter: a steamer, and dumplings in a row, counted.
func _counter(at: Vector3) -> void:
	_box(at + Vector3.UP * 0.4, Vector3(2.0, 0.8, 0.7), PANEL)
	_box(at + Vector3.UP * 0.84, Vector3(2.16, 0.08, 0.84), WOOD)
	for tier: int in 3:
		_part(TunnelLook.cylinder(0.27, 0.13), at + Vector3(0.66, 0.96 + tier * 0.15, 0), HONEY if tier % 2 == 0 else CREAM)
	_box(at + Vector3(-0.32, 0.9, 0.02), Vector3(1.0, 0.04, 0.5), STEEL)
	for i: int in 8:
		_part(TunnelLook.sphere(0.085), at + Vector3(-0.68 + (i % 4) * 0.24, 0.96, -0.1 + floorf(i / 4.0) * 0.24), CREAM)
	var steam := MaybeShed.Puffs.new()
	steam.position = at + Vector3(0.66, 1.45, 0)
	steam.scale = Vector3.ONE * 0.3
	steam.add_puff(Vector3.ZERO, CREAM)
	add_child(steam)


## The counter on its stand with a bell on top, the source's case under it, and three strips of
## tape on the floor at their true distances.
func _meter(at: Vector3) -> void:
	_box(at + Vector3.UP * 0.5, Vector3(0.6, 1.0, 0.7), WOOD)
	_box(at + Vector3.UP * 1.4, Vector3(0.9, 0.8, 0.9), STEEL)
	# The dial faces the room, so it reads from where the camera is.
	const LYING := Vector3(90, 0, 0)
	_part(TunnelLook.cylinder(0.37, 0.05), at + Vector3(0, 1.46, 0.46), BRASS, LYING)
	_part(TunnelLook.cylinder(0.32, 0.06), at + Vector3(0, 1.46, 0.47), CREAM, LYING)
	_dial = _sign("", at + Vector3(0, 1.46, 0.51), 0.0055, INK)
	_box(at + Vector3(0, 1.84, 0), Vector3(0.12, 0.12, 0.12), DARK)
	_bell = _part(TunnelLook.sphere(0.2), at + Vector3(0, 2.0, 0), BRASS)
	_bell.name = "Bell"
	_bell_ready = _glow(TunnelLook.sphere(0.09), at + Vector3(0, 2.26, 0), GREEN, 1.6)
	_bell_ready.name = "BellReady"
	_box(at + Vector3(0, 0.82, 0.37), Vector3(0.5, 0.2, 0.04), CREAM)
	_sign(QuietCase.line("sign_meter"), at + Vector3(0, 0.82, 0.4), 0.0022, INK)
	_box(at + Vector3(-0.15, 0.12, 0.75), Vector3(0.42, 0.24, 0.34), STEEL)
	_box(at + Vector3(-0.15, 0.25, 0.75), Vector3(0.46, 0.04, 0.38), YELLOW)
	_box(at + Vector3(-0.6, 0.03, 0.75), Vector3(0.9, 0.04, 0.05), DARK)
	for spot: String in QuietCase.SPOTS:
		var tape: Vector3 = at + Vector3(-QuietCase.SPOTS[spot], 0.035, 0)
		_box(tape, Vector3(0.1, 0.02, 0.9), YELLOW)
		_sign(QuietCase.say(QuietCase.SPOTS[spot]) + "\u00a0m", tape + Vector3(0.0, 0.02, 0.68), 0.005, INK, 0.0, -90.0)


func _logbook(at: Vector3) -> void:
	_box(at + Vector3.UP * 0.45, Vector3(0.4, 0.9, 0.4), WOOD)
	_box(at + Vector3.UP * 0.94, Vector3(0.9, 0.08, 0.6), WOOD)
	for side: int in [-1, 1]:
		_box(at + Vector3(side * 0.19, 1.0, 0), Vector3(0.36, 0.05, 0.46), CREAM)
	_part(TunnelLook.sphere(0.05), at + Vector3(0.2, 1.04, 0.05), ROSE)


## The round front door, from inside.
func _door(at: Vector3) -> void:
	const LYING := Vector3(0, 0, 90)
	_part(TunnelLook.cylinder(1.0, 0.08), Vector3(LEFT_X + 0.05, 1.0, at.z), WOOD, LYING)
	_part(TunnelLook.cylinder(0.85, 0.1), Vector3(LEFT_X + 0.06, 1.0, at.z), ROSE, LYING)
	_glow(TunnelLook.cylinder(0.32, 0.12), Vector3(LEFT_X + 0.06, 1.3, at.z), LAMP, 0.9, LYING)
	_box(Vector3(LEFT_X + 0.7, 0.02, at.z), Vector3(1.0, 0.04, 1.4), SAGE)


## Three soft lamps on the ceiling line. Everything stays readable in both looks.
func _lamps() -> void:
	for x: float in [-6.0, 0.0, 6.0]:
		var at := Vector3(x, 2.9, -1.2)
		_glow(TunnelLook.sphere(0.2), at, LAMP, 1.2)
		_part(TunnelLook.cylinder(0.3, 0.06), at + Vector3.UP * 0.18, ROSE)
		var light := OmniLight3D.new()
		light.position = at
		light.light_color = LAMP
		light.light_energy = 1.5
		light.omni_range = 7.5
		add_child(light)
