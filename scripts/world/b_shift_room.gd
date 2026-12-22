class_name BShiftRoom
extends Node3D
## What stands in the B Shift tunnel (slice 420): fourteen people's worth of tidy, kept up
## for 26 years. Positions, sizes and colours are [PLACEHOLDER].

const TILE := Color("#c9d3c2")
const TRIM := Color("#4f79a6")
const CREAM := Color("#fff0ce")
const HONEY := Color("#e4a761")
const WOOD := Color("#935435")
const STEEL := Color("#9fb0b4")
const LOCKER := Color("#6f9a94")
const YELLOW := Color("#e6b34a")
const DARK := Color("#2a2630")
const INK := Color("#453443")
const RED := Color("#c34843")
const LAMP := Color("#ffca81")
const CARD_NEW := Color("#fff6e2")
const CARD_OLD := Color("#b98a55")
const ROOM := Vector2(18.0, 8.0)  # The floor, m.
const WALL_M: float = 3.2
const RIM_M: float = 0.2
const BACK_Z: float = -4.0
const LEFT_X: float = -9.0
const LOCKER_M: float = 0.5
const LOCKERS_X: float = 1.0  # The first locker's left edge.
const TUNNEL_X: float = -1.7
const TURN_RATE: float = 5.0

var _scene: WalkAreaScene
var _people: Dictionary[String, NpcFigure] = {}
var _lunch := Node3D.new()


func build(scene: WalkAreaScene) -> void:
	name = "BShiftRoom"
	_scene = scene
	# The whole room fits. Keep it still as the player walks.
	scene.camera.target = self
	scene.camera.follow_smoothing = 0.0
	scene.camera.v_offset = 1.4
	scene.camera.show_height(15.0)
	_walls()
	_timecards()
	_tunnel()
	_lockers()
	_desk(_spot("book") + Vector3(0, 0, -0.95))
	_urn(Vector3(LEFT_X + 0.55, 0, _spot("urn").z))
	_mat(_spot("mat"))
	_table(_spot("juniper") + Vector3(1.6, 0, 1.0))
	_ladder(scene.area.cell_to_world(scene.area.hatch_cell))
	_lamps()
	for who: String in SticksCase.PEOPLE:
		_person(who)
	GameState.sticks_changed.connect(_refresh)
	_refresh()


func _spot(station: String) -> Vector3:
	return _scene.area.cell_to_world(BShift.CELLS[station])


func _refresh() -> void:
	_lunch.visible = str(GameState.sticks_state.get("said", "")) == "lunch"
	for who: String in _people:
		_people[who].visible = not BridgeCase.is_up(GameState, who)  # Slice 421: up at the bridge.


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


## Everyone looks at whoever is nearest. They don't get many visitors.
func _process(delta: float) -> void:
	for figure: NpcFigure in _people.values():
		var nearest: Vector3 = _scene.walker.position - figure.position
		for friend: Node3D in _scene.friends.values():
			var offset: Vector3 = friend.position - figure.position
			if offset.length_squared() < nearest.length_squared():
				nearest = offset
		if nearest.length_squared() > 0.01:
			figure.rotation.y = lerp_angle(figure.rotation.y, atan2(-nearest.x, -nearest.z), 1.0 - exp(-TURN_RATE * delta))


func _part(mesh: Mesh, at: Vector3, tint: Color, turn_deg: Vector3 = Vector3.ZERO, parent: Node3D = self) -> MeshInstance3D:
	var part: MeshInstance3D = TunnelLook.part(mesh, at, TunnelLook.flat_mat(tint), turn_deg)
	parent.add_child(part)
	return part


func _box(at: Vector3, size: Vector3, tint: Color) -> MeshInstance3D:
	return _part(TunnelLook.box(size), at, tint)


## Lettering that lies on a wall: `yaw_deg` 0 faces +Z.
func _sign(text: String, at: Vector3, pixel: float, tint: Color, yaw_deg: float = 0.0, roll_deg: float = 0.0) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font_size = 64
	label.pixel_size = pixel
	label.outline_size = 0
	label.modulate = tint
	label.position = at
	label.rotation_degrees = Vector3(0, yaw_deg, roll_deg)
	add_child(label)
	return label


## A cute-look model in metres, or `size` as a plain box where there is none.
func _model(file: String, at: Vector3, size: Vector3, tint: Color, scale_by: float = 1.0) -> void:
	var path: String = "res://assets/voxels_cute/" + file + ".glb"
	if CuteLook.enabled() and ResourceLoader.exists(path):
		var model := (load(path) as PackedScene).instantiate() as Node3D
		model.position = at
		model.scale = Vector3.ONE * scale_by
		add_child(model)
	else:
		_box(at + Vector3.UP * size.y * 0.5, size, tint)


## Two tall walls at the back, two low rims toward the camera.
func _walls() -> void:
	_box(Vector3(0, -0.21, 0), Vector3(ROOM.x + 0.4, 0.32, ROOM.y + 0.4), DARK)
	_box(Vector3(0, WALL_M * 0.5, BACK_Z - 0.1), Vector3(ROOM.x + 0.4, WALL_M, 0.2), CREAM)
	_box(Vector3(LEFT_X - 0.1, WALL_M * 0.5, 0), Vector3(0.2, WALL_M, ROOM.y), CREAM)
	# Tiles to shoulder height, with a blue line on top.
	_box(Vector3(0, 0.6, BACK_Z + 0.02), Vector3(ROOM.x, 1.2, 0.04), TILE)
	_box(Vector3(LEFT_X + 0.02, 0.6, 0), Vector3(0.04, 1.2, ROOM.y), TILE)
	_box(Vector3(0, 1.24, BACK_Z + 0.03), Vector3(ROOM.x, 0.08, 0.06), TRIM)
	_box(Vector3(LEFT_X + 0.03, 1.24, 0), Vector3(0.06, 0.08, ROOM.y), TRIM)
	_box(Vector3(0, WALL_M, BACK_Z - 0.1), Vector3(ROOM.x + 0.5, 0.15, 0.3), TRIM)
	_box(Vector3(LEFT_X - 0.1, WALL_M, 0), Vector3(0.3, 0.15, ROOM.y + 0.1), TRIM)
	_box(Vector3(0, RIM_M * 0.5, -BACK_Z + 0.1), Vector3(ROOM.x + 0.4, RIM_M, 0.2), TRIM)
	_box(Vector3(-LEFT_X + 0.1, RIM_M * 0.5, 0), Vector3(0.2, RIM_M, ROOM.y), TRIM)
	for i: int in range(1, int(ROOM.x)):
		_box(Vector3(LEFT_X + i, 0.003, 0), Vector3(0.02, 0.006, ROOM.y), TILE)
	for i: int in range(1, int(ROOM.y)):
		_box(Vector3(0, 0.003, BACK_Z + i), Vector3(ROOM.x, 0.006, 0.02), TILE)


## A column of cards for every year, a row for everyone. The oldest have gone the colour of tea.
func _timecards() -> void:
	const BOARD := Vector2(4.6, 2.3)
	var years: int = int(SticksCase.num("YEARS"))
	var crew: int = int(SticksCase.num("CREW"))
	var middle := Vector3(_spot("cards").x - 0.2, 1.65, BACK_Z + 0.1)
	_box(middle, Vector3(BOARD.x + 0.2, BOARD.y + 0.2, 0.12), WOOD)
	var wide: float = BOARD.x / years
	for i: int in years:
		_box(middle + Vector3(-BOARD.x * 0.5 + wide * (i + 0.5), 0, 0.07), Vector3(wide * 0.8, BOARD.y, 0.03), CARD_OLD.lerp(CARD_NEW, float(i) / (years - 1)))
	for row: int in range(1, crew):
		_box(middle + Vector3(0, -BOARD.y * 0.5 + BOARD.y / crew * row, 0.09), Vector3(BOARD.x, 0.03, 0.02), WOOD)


## The way on to where the other twelve work. It is only a picture of a tunnel: nobody walks in.
func _tunnel() -> void:
	const SCALE: float = 0.45
	var arch := Vector3(TUNNEL_X, 0, BACK_Z + 0.45)
	if CuteLook.enabled() and ResourceLoader.exists("res://assets/voxels_cute/tunnel_mouth.glb"):
		_box(Vector3(TUNNEL_X, 0.6, BACK_Z + 0.06), Vector3(1.2, 1.2, 0.06), DARK)
		_model("tunnel_mouth", arch, Vector3.ONE, STEEL, SCALE)
	else:
		_box(Vector3(TUNNEL_X, 1.0, BACK_Z + 0.06), Vector3(2.4, 2.0, 0.06), DARK)
		for side: int in [-1, 1]:
			_box(arch + Vector3(side * 1.35, 1.05, -0.2), Vector3(0.35, 2.1, 0.5), STEEL)
		_box(arch + Vector3(0, 2.2, -0.2), Vector3(3.1, 0.35, 0.5), STEEL)
	_box(Vector3(TUNNEL_X, 2.78, BACK_Z + 0.06), Vector3(2.5, 0.66, 0.1), TRIM)
	_sign(SticksCase.line("sign_wall"), Vector3(TUNNEL_X, 2.89, BACK_Z + 0.13), 0.0055, CREAM)
	_sign(SticksCase.line("sign_wall_small"), Vector3(TUNNEL_X, 2.58, BACK_Z + 0.13), 0.0028, YELLOW)


## Fourteen names, one in chalk, and one kept for the relief.
func _lockers() -> void:
	const TALL: float = 1.9
	var names: Array = (DataManager.get_value(SticksCase.TABLE, "locker_names", []) as Array).duplicate()
	names.append(SticksCase.line("sign_juniper"))
	names.append(SticksCase.line("sign_relief"))
	for i: int in names.size():
		var at := Vector3(LOCKERS_X + LOCKER_M * (i + 0.5), 0, BACK_Z + 0.3)
		var relief: bool = i == names.size() - 1
		_box(at + Vector3.UP * TALL * 0.5, Vector3(LOCKER_M - 0.03, TALL, 0.5), YELLOW if relief else LOCKER)
		_box(at + Vector3(0.15, 0.85, 0.27), Vector3(0.04, 0.16, 0.05), STEEL)
		var chalk: bool = i == names.size() - 2
		if not chalk:
			_box(at + Vector3(-0.02, 1.32, 0.255), Vector3(0.19, 1.02, 0.02), CREAM)
		_sign(str(names[i]), at + Vector3(-0.02, 1.32, 0.275), 0.0023, Color.WHITE if chalk else INK, 0.0, 90.0)


func _desk(at: Vector3) -> void:
	_box(at + Vector3.UP * 0.72, Vector3(1.7, 0.08, 0.7), WOOD)
	for side: int in [-1, 1]:
		_box(at + Vector3(side * 0.7, 0.35, 0), Vector3(0.1, 0.7, 0.6), WOOD)
	# The log, open, squared up with the edge. A ruler lies beside it.
	_box(at + Vector3(0, 0.78, 0.05), Vector3(0.78, 0.05, 0.48), TRIM)
	for side: int in [-1, 1]:
		_box(at + Vector3(side * 0.18, 0.82, 0.05), Vector3(0.34, 0.05, 0.42), CREAM)
	_box(at + Vector3(0.6, 0.775, 0.05), Vector3(0.06, 0.02, 0.5), YELLOW)
	_part(TunnelLook.cylinder(0.07, 0.14), at + Vector3(-0.62, 0.83, -0.1), RED)


func _urn(at: Vector3) -> void:
	_box(at + Vector3.UP * 0.4, Vector3(0.7, 0.8, 1.3), WOOD)
	_part(TunnelLook.cylinder(0.25, 0.6), at + Vector3.UP * 1.1, HONEY)
	_part(TunnelLook.cylinder(0.27, 0.06), at + Vector3.UP * 1.42, STEEL)
	_part(TunnelLook.sphere(0.06), at + Vector3.UP * 1.49, DARK)
	_box(at + Vector3(0.28, 0.93, 0), Vector3(0.12, 0.06, 0.06), STEEL)
	for side: int in [-1, 1]:
		_part(TunnelLook.cylinder(0.06, 0.12), at + Vector3(0.12, 0.86, side * 0.48), CREAM)
	_box(Vector3(LEFT_X + 0.05, 2.05, at.z), Vector3(0.05, 0.34, 1.2), CREAM)
	_sign(SticksCase.line("sign_urn"), Vector3(LEFT_X + 0.09, 2.05, at.z), 0.0028, INK, 90.0)
	var steam := MaybeShed.Puffs.new()
	steam.position = at + Vector3.UP * 1.5
	steam.scale = Vector3.ONE * 0.3
	steam.add_puff(Vector3.ZERO, CREAM)
	add_child(steam)


## Aggie's doormat, and the sign for it. The sign has a second sign.
func _mat(at: Vector3) -> void:
	_box(at + Vector3.UP * 0.03, Vector3(1.3, 0.05, 0.8), HONEY)
	_box(at + Vector3.UP * 0.045, Vector3(1.1, 0.05, 0.6), WOOD)
	var post: Vector3 = at + Vector3(0, 0, -0.75)
	_box(post + Vector3.UP * 0.6, Vector3(0.07, 1.2, 0.07), STEEL)
	for row: int in 2:
		_box(post + Vector3(0, 1.25 - row * 0.36, 0.05), Vector3(0.9, 0.3, 0.05), YELLOW)
		_sign(SticksCase.line("sign_boots"), post + Vector3(0, 1.25 - row * 0.36, 0.085), 0.0034, INK)


func _table(at: Vector3) -> void:
	_model("cute_fill_cafe_table", at, Vector3(1.0, 0.56, 1.0), WOOD)
	for spot: Vector3 in [Vector3(-0.85, 0, 0.35), Vector3(0.1, 0, 0.95), Vector3(0.85, 0, -0.35)]:
		_model("cute_fill_cafe_stool", at + spot, Vector3(0.34, 0.41, 0.34), TRIM)
	_part(TunnelLook.cylinder(0.07, 0.13), at + Vector3(-0.25, 0.63, -0.15), RED)
	# Lunch, for the farm that said it had brought some.
	_lunch.name = "LunchBox"
	_lunch.position = at + Vector3(0.1, 0.57, 0.08)
	add_child(_lunch)
	_part(TunnelLook.box(Vector3(0.4, 0.2, 0.26)), Vector3.UP * 0.1, YELLOW, Vector3.ZERO, _lunch)
	_part(TunnelLook.box(Vector3(0.14, 0.05, 0.05)), Vector3.UP * 0.23, DARK, Vector3.ZERO, _lunch)


func _ladder(at: Vector3) -> void:
	var foot := Vector3(LEFT_X + 0.25, 0, at.z)
	for side: int in [-1, 1]:
		_box(foot + Vector3(0, WALL_M * 0.5, side * 0.3), Vector3(0.09, WALL_M, 0.09), YELLOW)
	for rung: int in 9:
		_box(foot + Vector3(0, 0.3 + rung * 0.34, 0), Vector3(0.07, 0.07, 0.6), YELLOW)


## Three bulbs on the ceiling line. Everything stays readable in both looks.
func _lamps() -> void:
	for x: float in [-6.0, 0.0, 6.0]:
		var at := Vector3(x, 2.9, -1.2)
		add_child(TunnelLook.part(TunnelLook.sphere(0.14), at, TunnelLook.glow_mat(LAMP, 1.4)))
		_box(at + Vector3.UP * 0.16, Vector3(0.3, 0.08, 0.3), STEEL)
		var light := OmniLight3D.new()
		light.position = at
		light.light_color = LAMP
		light.light_energy = 1.6
		light.omni_range = 7.5
		add_child(light)
