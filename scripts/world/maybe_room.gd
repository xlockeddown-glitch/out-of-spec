class_name MaybeRoom
extends Node3D
## Tibby's workshop (slice 376).
## Positions, sizes, colors and captions are [PLACEHOLDER].

const CELLS: Dictionary[String, Vector2i] = {
	"tibby": Vector2i(3, 2), "board": Vector2i(1, 2), "bench": Vector2i(4, 2),
	"machine": Vector2i(6, 1), "tube": Vector2i(6, 5), "wall": Vector2i(1, 5),
}
## Where each machine waits when another one has the machine spot (slice 377).
const ASIDE: Dictionary[String, Vector3] = {
	"chute": Vector3(5.8, 0, -0.8), "robot": Vector3(5.9, 0, 0.5), "heater": Vector3(0.6, 0, -5.4),
	# Along the front rim, clear of the wall, the rug and the tube (slice 402).
	"cannon": Vector3(-3.7, 0, 5.2), "door": Vector3(-1.8, 0, 5.2), "scale": Vector3(0.1, 0, 5.2),
}
## The Wall of Sorry (slice 378): its honey panel, from the wall's middle, and one card.
const WALL_SLOTS := 9
const WALL_PANEL_AT := Vector3(0.12, 0, 0)
const WALL_PANEL := Vector3(0.06, 1.8, 1.62)
const SORRY_CARD := Vector3(0.03, 0.52, 0.44)
## Pinned to the edge away from the door: every slot is a case's, or lies under the frame.
const SCONE_CARD_AT := Vector3(0.17, 0.58, 1.02)
const SOUP_CARD_AT := Vector3(0.17, -0.62, 1.02)
const WEATHER_CARD_AT := Vector3(0.17, -0.02, 1.02)
## How far a card leans about the depth axis, one way or the other (radians).
const CARD_TILT := 0.06
const CREAM := Color("#fff0ce")
const WOOD := Color("#935435")
const HONEY := Color("#e4a761")
const BRASS := Color("#e7aa47")
const TEAL := Color("#369c98")
const LEAF := Color("#508456")
const RED := Color("#c34843")
const INK := Color("#453443")
## The old thermometer (slice 379) stands 0.5 m tall on its bottom, 0.1 m deep, back to +Z, front to -Z.
## Lying face up on the choir's empty cushion, along the choir's width.
const CUSHION := Vector3(0, 0.30, -0.45)
const ON_CUSHION := Transform3D(Basis(Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, -1, 0)), CUSHION + Vector3(-0.25, 0.05, 0))
## Lying along the frame, face to the room, on its cream back.
const IN_FRAME := Transform3D(Basis(Vector3(0, -1, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0)), Vector3(0.045, 0, -0.25))
## Standing on the lowest shelf, left of the teapot and clear of its steam, facing the room.
const ON_SHELF := Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1)), Vector3(-4.55, 0.86, -5.75))
const LESSON_CARD_AT := Vector3(-4.55, 0.86, -5.45)
## The frame, from the wall's middle: about 0.38 m by 0.74 m, lying across the two empty slots.
const FRAME := Vector3(0.1, 0.38, 0.74)
## The stand-in painter's voxels.
const PAINTER_VOXEL_M := 0.05
## Its panels, under all that paint, and its lamp.
const PAINTER_TINT := Color("#8fc4ba")
const PAINTER_LAMP := Color("#ffd15c")
## A free part of the bench top, clear of the meter and the dials (bench-local).
const KETTLE_AT := Vector3(-0.6, 0, 0.25)

var _scene: WalkAreaScene
var _tibby: NpcFigure
var _chute := Node3D.new()
var _robot := Node3D.new()
## What the painting robot's eyes hang on, when it has eyes to blink.
var _painter: Node3D
## Seconds since it last blinked.
var _painter_s: float = 0.0
var _tray: Array[Node3D] = []
var _parcels := Node3D.new()
var _extra_nose: MeshInstance3D
var _face := Node3D.new()
var _heater := Node3D.new()
var _cannon := Node3D.new()
var _dial: Label3D
var _beans := Node3D.new()
var _noon_door := Node3D.new()
var _duel_scale := Node3D.new()
## One card per episode on the Wall of Sorry, by episode id (slice 377).
var sorry_cards: Dictionary[String, Node3D] = {}
var _choir := Node3D.new()
var _old_thermometer := Node3D.new()
var _frame := Node3D.new()
var _soup_card := Node3D.new()
var _scone_card := Node3D.new()
var _weather_card := Node3D.new()
var _lesson_card := Node3D.new()
var _towel := Node3D.new()
var _kettle := Node3D.new()
## The back door to the Test Yard (slice 604): its leaf, and the note on it while it is shut.
var _back_leaf := Node3D.new()
var _back_note := Node3D.new()


static func caption(station: String) -> String:
	if station == "tibby":
		return NpcTalk.verb(station)
	return {"board": "Case board", "bench": "Bench", "machine": "Machine", "tube": "Speaking tube",
		"wall": "Wall of Sorry"}[station]


## The machine at the machine spot: the open case's, else the last one solved.
static func machine_at_spot(state: Dictionary) -> String:
	var id: String = state.open if state.open != "" else (state.solved.back() if not state.solved.is_empty() else "air_mail")
	return MaybeCase.episode(id).get("machine", "chute")


func build(scene: WalkAreaScene) -> void:
	name = "MaybeRoom"
	_scene = scene
	# The whole room fits. Keep it still as the player walks.
	scene.camera.target = self
	scene.camera.follow_smoothing = 0.0
	scene.camera.v_offset = 1.4
	scene.camera.show_height(13.0)
	var area := scene.area
	_tibby = NpcFigure.make("tibby")
	_tibby.position = area.cell_to_world(CELLS.tibby)
	_tibby.rotation.y = PI
	_tibby.set_mood(NpcTalk.mood_of("tibby"))
	add_child(_tibby)
	var tag := _tibby.get_node("NameTag") as Label3D
	tag.pixel_size = 0.01
	tag.position.y = 1.94
	var mood := _tibby.get_node("MoodIcon") as Sprite3D
	mood.pixel_size = 0.042
	mood.position.y = 2.48
	_door(area.cell_to_world(area.hatch_cell))
	_board(area.cell_to_world(CELLS.board))
	_bench(area.cell_to_world(CELLS.bench))
	_machines(area.cell_to_world(CELLS.machine))
	_tube(area.cell_to_world(CELLS.tube))
	_wall_of_sorry(area.cell_to_world(CELLS.wall))
	_furnish()
	_back_door(area.cell_to_world(MaybeYard.SHED_CELL))
	GameState.maybe_changed.connect(_refresh)
	_refresh()
	GameState.side_changed.connect(_weather)
	_weather()


func _process(delta: float) -> void:
	if _painter != null:
		_painter_s = 0.0 if GameSettings.reduced_effects() else fmod(_painter_s + delta, CastArt.BLINK_EVERY_S)
		RobotArt.blink(_painter, _painter_s)
	var nearest := _scene.walker.position - _tibby.position
	for friend: Node3D in _scene.friends.values():
		var offset := friend.position - _tibby.position
		if offset.length_squared() < nearest.length_squared():
			nearest = offset
	if nearest.length_squared() > 0.01:
		_tibby.rotation.y = lerp_angle(_tibby.rotation.y, atan2(-nearest.x, -nearest.z), 1.0 - exp(-5.0 * delta))
	_tibby.set_mood(NpcTalk.mood_of("tibby"))


## The painting robot, or null when there is no model at all. If a part of it is missing, the
## older one in assets/voxels stands in.
static func painter(parent: Node3D, file: String = "maybe_robot") -> Node3D:
	var model: Node3D = MaybeShed.model(parent, file, PAINTER_VOXEL_M)
	if model == null or RobotArt.dress(model, PAINTER_TINT, PAINTER_LAMP):
		return model
	parent.remove_child(model)
	model.free()
	model = (load("res://assets/voxels/%s.glb" % file) as PackedScene).instantiate() as Node3D
	model.scale = Vector3.ONE * PAINTER_VOXEL_M
	parent.add_child(model)
	return model


func _refresh() -> void:
	var state: Dictionary = GameState.maybe_state
	_parcels.visible = "air_mail" not in state.solved
	for part: Node3D in _tray:
		part.visible = not _parcels.visible
	_robot.visible = _seen(state, "second_nose")
	_face.visible = _robot.visible
	_extra_nose.visible = state.open == "second_nose"
	_heater.visible = _seen(state, "hiccuping_heater")
	_dial.text = "21.4" if "hiccuping_heater" in state.solved else "21"  # [PLACEHOLDER]
	_cannon.visible = _seen(state, "seed_cannon")
	_beans.visible = state.open == "seed_cannon"
	_noon_door.visible = _seen(state, "the_noon_door")
	_duel_scale.visible = _seen(state, "the_great_turnip_duel")
	_choir.visible = _seen(state, "everyone_agrees")
	# One machine at the spot. The others roll aside (slice 377).
	var here := machine_at_spot(state)
	for pair: Array in [["chute", _chute], ["robot", _robot], ["heater", _heater], ["cannon", _cannon],
			["door", _noon_door], ["scale", _duel_scale], ["choir", _choir]]:
		var machine: Node3D = pair[1]
		if pair[0] == here:
			machine.position = _scene.area.cell_to_world(CELLS.machine)
		elif ASIDE.has(pair[0]):
			machine.position = ASIDE[pair[0]]
		else:
			machine.visible = false  # No spot to wait in yet: the choir is the last machine.
	for id: String in sorry_cards:
		sorry_cards[id].visible = id in state.solved
	_ending()
	var open: bool = MaybeYard.is_open(GameState)
	_back_leaf.rotation_degrees.y = -100.0 if open else 0.0
	_back_note.visible = not open
	if _scene.is_node_ready():
		_scene.refresh()  # Everyone in here can use the door at once.


## A half door in the low front rim, clear of every machine. Its note faces the camera.
func _back_door(at: Vector3) -> void:
	var root := Node3D.new()
	root.name = "BackDoor"
	root.position = at + Vector3(0, 0, 1.0)
	add_child(root)
	for side: float in [-1.0, 1.0]:
		MaybeYardProps.box(root, Vector3(side * 0.88, 0.62, 0), Vector3(0.18, 1.24, 0.2), WOOD)
		MaybeYardProps.ball(root, Vector3(side * 0.88, 1.3, 0), Vector3(0.24, 0.2, 0.24), BRASS)
	_back_leaf.name = "Leaf"
	_back_leaf.position.x = -0.78
	root.add_child(_back_leaf)
	MaybeYardProps.box(_back_leaf, Vector3(0.78, 0.55, 0), Vector3(1.5, 1.0, 0.1), TEAL)
	MaybeYardProps.ball(_back_leaf, Vector3(1.38, 0.6, 0.07), Vector3.ONE * 0.13, BRASS)
	_back_note.name = "ShutNote"
	root.add_child(_back_note)
	MaybeYardProps.box(_back_note, Vector3(0, 0.62, 0.09), Vector3(1.16, 0.72, 0.05), CREAM, Vector3(0, 0, 4))
	MaybeYardProps.words(_back_note, MaybeYard.SHUT_NOTE, Vector3(0, 0.62, 0.13), INK, 0.0026, Vector3(0, 0, 4))


## One old thermometer that moves with the signed form; a towel until then, a kettle after (slice 379).
func _ending() -> void:
	var ending: String = GameState.maybe_ending
	_frame.visible = ending == "wall"
	_lesson_card.visible = ending == "lesson"
	_old_thermometer.visible = ending != "" or _choir.visible
	if ending == "wall":
		_old_thermometer.transform = _frame.transform * IN_FRAME
	elif ending == "lesson":
		_old_thermometer.transform = ON_SHELF
	else:
		_old_thermometer.transform = _choir.transform * ON_CUSHION
	_towel.visible = MaybeCase.ending_open(GameState)
	_kettle.visible = ending != ""


func _seen(state: Dictionary, id: String) -> bool:
	return state.open == id or id in state.solved


func _part(parent: Node3D, mesh: Mesh, at: Vector3, color: Color, turn: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var part := TunnelLook.part(mesh, at, TunnelLook.flat_mat(color), turn)
	parent.add_child(part)
	return part


func _box(at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	return _part(self, TunnelLook.box(size), at, color)


func _door(at: Vector3) -> void:
	var back := at + Vector3(-0.9, 0, 0)
	_box(back + Vector3.UP * 1.5, Vector3(0.2, 3, 2.4), WOOD)
	_box(back + Vector3.UP * 1.1, Vector3(0.24, 2.2, 1.9), TEAL)
	_part(self, TunnelLook.sphere(0.12), back + Vector3(0.18, 0.95, -0.65), BRASS)
	_box(back + Vector3.UP * 2.6, Vector3(0.3, 0.65, 2), CREAM)
	var sign := MaybeShed.DoorSign.new()
	sign.position = back + Vector3(0.16, 2.6, 0)
	sign.rotation.y = PI / 2.0
	add_child(sign)


func _board(at: Vector3) -> void:
	_box(at + Vector3(-0.55, 1.5, 0), Vector3(0.24, 2.2, 2.6), WOOD)
	_box(at + Vector3(-0.4, 1.5, 0), Vector3(0.1, 1.95, 2.35), HONEY)
	for i: int in 3:
		var card := at + Vector3(-0.32, 1.55, (i - 1) * 0.72)
		_box(card, Vector3(0.05, 1, 0.6), CREAM).rotation.x = (i - 1) * 0.1
		_part(self, TunnelLook.sphere(0.08), card + Vector3(0.04, 0.4, 0), [LEAF, RED, TEAL][i])
		for line: int in 3:
			_box(card + Vector3(0.04, 0.15 - line * 0.17, 0), Vector3(0.02, 0.05, 0.36), WOOD)


func _bench(at: Vector3) -> void:
	var bench := Node3D.new()
	bench.position = at
	add_child(bench)
	var top := 0.9  # [PLACEHOLDER] the model's top, where the meter sits
	if MaybeShed.model(bench, "lab_calibration_bench", 0.1) == null:
		_part(bench, TunnelLook.box(Vector3(2, 0.95, 1.2)), Vector3.UP * 0.475, WOOD)
		top = 0.95
	_tea_things(bench, KETTLE_AT + Vector3.UP * top)
	var meter := MaybeShed.model(bench, "field_meter_fm3", 0.025)
	if meter != null:
		meter.position = Vector3(0.35, 0.9, 0.3)
	for side: int in [-1, 1]:
		var dial := at + Vector3(side * 0.43, 1.37, -0.38)
		_box(dial - Vector3.UP * 0.32, Vector3(0.1, 0.3, 0.1), BRASS)
		_disc(dial, 0.35, BRASS)
		_disc(dial + Vector3.BACK * 0.06, 0.28, CREAM)
		_box(dial + Vector3(0, 0.09, 0.13), Vector3(0.045, 0.26, 0.04), RED).rotation.z = side * 0.6


## Slice 379. A towel over the kettle while the form waits; the kettle, steaming, once it's signed.
func _tea_things(bench: Node3D, at: Vector3) -> void:
	_towel.name = "TeaTowel"
	_kettle.name = "Kettle"
	for thing: Node3D in [_towel, _kettle]:
		thing.position = at
		bench.add_child(thing)
	var lump := TunnelLook.cylinder(0.2, 0.26)
	lump.top_radius = 0.15
	_part(_towel, lump, Vector3.UP * 0.13, CREAM)
	_part(_towel, TunnelLook.sphere(0.15), Vector3.UP * 0.26, CREAM).scale.y = 0.6
	_part(_towel, TunnelLook.box(Vector3(0.18, 0.08, 0.08)), Vector3(-0.2, 0.16, 0), CREAM)
	for i: int in 3:
		var stripe := TunnelLook.cylinder(0.205 - i * 0.02, 0.025)
		_part(_towel, stripe, Vector3.UP * (0.05 + i * 0.08), TEAL if i != 1 else RED)
	var kettle := MaybeShed.model(_kettle, "maybe_kettle", 0.025)
	if kettle != null:
		kettle.rotation.y = PI  # Spout to the bench's near end, flower to the room.
	else:
		var body := TunnelLook.cylinder(0.18, 0.22)
		body.top_radius = 0.13
		_part(_kettle, body, Vector3.UP * 0.11, TEAL)
		_part(_kettle, TunnelLook.cylinder(0.11, 0.04), Vector3.UP * 0.24, BRASS)
		_part(_kettle, TunnelLook.sphere(0.035), Vector3.UP * 0.28, BRASS)
		_part(_kettle, TunnelLook.cylinder(0.03, 0.2), Vector3(-0.2, 0.16, 0), BRASS, Vector3(0, 0, 50))
		_ring_on(_kettle, Vector3(0, 0.3, 0), 0.12, 0.02, BRASS).rotation.x = PI / 2.0
	var steam := MaybeShed.Puffs.new()
	steam.position = Vector3(-0.24, 0.36, 0)  # The whistle, at the tip of the spout.
	steam.scale = Vector3.ONE * 0.2
	steam.add_puff(Vector3.ZERO, CREAM)
	_kettle.add_child(steam)


func _disc(at: Vector3, radius: float, color: Color, parent: Node3D = self) -> MeshInstance3D:
	return _part(parent, TunnelLook.cylinder(radius, 0.1), at, color, Vector3(90, 0, 0))


func _tube(at: Vector3) -> void:
	_part(self, TunnelLook.cylinder(0.44, 0.2), at + Vector3.UP * 0.1, WOOD)
	_part(self, TunnelLook.cylinder(0.14, 1.35), at + Vector3.UP * 0.75, BRASS)
	_part(self, TunnelLook.sphere(0.21), at + Vector3.UP * 1.4, BRASS)
	var bell := TunnelLook.cylinder(0.15, 0.64)
	bell.top_radius = 0.46
	_part(self, bell, at + Vector3(0, 1.4, 0.31), BRASS, Vector3(90, 0, 0))
	_disc(at + Vector3(0, 1.4, 0.59), 0.36, INK)


func _parcel(parent: Node3D, at: Vector3) -> Node3D:
	var parcel := Node3D.new()
	parcel.position = at
	parent.add_child(parcel)
	_part(parcel, TunnelLook.box(Vector3(0.66, 0.45, 0.54)), Vector3.ZERO, HONEY)
	_part(parcel, TunnelLook.box(Vector3(0.08, 0.47, 0.56)), Vector3.ZERO, CREAM)
	_part(parcel, TunnelLook.box(Vector3(0.68, 0.47, 0.08)), Vector3.ZERO, RED)
	return parcel


func _machines(at: Vector3) -> void:
	_chute.name = "Chute"
	_robot.name = "MuralRobot"
	_heater.name = "Heater"
	_cannon.name = "SeedCannon"
	_noon_door.name = "NoonDoor"
	_duel_scale.name = "DuelScale"
	_choir.name = "ThermometerChoir"
	_robot.position = at
	for machine: Node3D in [_chute, _robot, _heater, _cannon, _noon_door, _duel_scale, _choir]:
		machine.rotation.y = PI
		add_child(machine)
	var chute := MaybeShed.model(_chute, "maybe_chute", 0.05)
	if chute != null:
		# The model includes a wrapped parcel in the tray.
		for piece: String in ["parcel", "string", "tag"]:
			var found := chute.find_child(piece, true, false) as Node3D
			if found != null:
				_tray.append(found)
	else:
		_part(_chute, TunnelLook.box(Vector3(0.8, 2.2, 1)), Vector3(-0.4, 1.1, 0), TEAL)
		_part(_chute, TunnelLook.box(Vector3(0.9, 1, 1)), Vector3(0.45, 0.5, 0), BRASS)
		_tray.append(_parcel(_chute, Vector3(0.45, 1.23, 0)))
	var painting: Node3D = painter(_robot)
	if painting != null and painting.find_child("Eyes", true, false) != null:
		_painter = painting.find_child("Eyes", true, false).get_parent() as Node3D
	if painting == null:
		_part(_robot, TunnelLook.box(Vector3(1.3, 1.5, 1)), Vector3.UP * 0.75, TEAL)
		for side: int in [-1, 1]:
			_part(_robot, TunnelLook.sphere(0.14), Vector3(side * 0.3, 1.1, -0.5), CREAM)
	_heater_and_cannon(at)
	_door_and_scale()
	_thermometer_choir()
	_parcels.name = "CeilingParcels"
	add_child(_parcels)
	for i: int in 4:
		_parcel(_parcels, at + Vector3((i % 2 - 0.5) * 0.9, 2.94, (i >> 1) * 0.86 - 0.36)).rotation.y = i * 0.24
	# A face on the north wall, beside the machine.
	add_child(_face)
	_face.position = at + Vector3(-1.85, 1.68, -0.9)
	_disc(Vector3.ZERO, 1.17, TEAL, _face)
	_disc(Vector3.BACK * 0.06, 1.02, HONEY, _face)
	for side: int in [-1, 1]:
		_disc(Vector3(side * 0.46, 0.27, 0.13), 0.1, INK, _face)
	_part(_face, TunnelLook.box(Vector3(0.49, 0.07, 0.08)), Vector3(0, -0.46, 0.13), INK)
	_disc(Vector3(0, -0.06, 0.15), 0.18, RED, _face)
	_extra_nose = _disc(Vector3(0.53, -0.12, 0.15), 0.18, RED, _face)


## Slice 377. The models face -Z; the machines are turned to face the room.
func _heater_and_cannon(at: Vector3) -> void:
	if MaybeShed.model(_heater, "maybe_heater", 0.05) == null:
		_part(_heater, TunnelLook.box(Vector3(0.9, 1.1, 0.55)), Vector3.UP * 0.55, RED)
		for i: int in 4:
			_part(_heater, TunnelLook.box(Vector3(0.7, 0.04, 0.04)), Vector3(0, 0.25 + i * 0.12, -0.29), INK)
	# The whole-number dial, on the front either way.
	_disc(Vector3(0, 0.88, -0.3), 0.2, BRASS, _heater)
	_disc(Vector3(0, 0.88, -0.36), 0.16, CREAM, _heater)
	_dial = Label3D.new()
	_dial.name = "Dial"
	_dial.font_size = 48
	_dial.pixel_size = 0.004
	_dial.outline_size = 0
	_dial.modulate = INK
	_dial.position = Vector3(0, 0.88, -0.42)
	_dial.rotation.y = PI
	_heater.add_child(_dial)
	if MaybeShed.model(_cannon, "maybe_cannon", 0.05) == null:
		_part(_cannon, TunnelLook.cylinder(0.45, 0.2), Vector3.UP * 0.1, WOOD)
		_part(_cannon, TunnelLook.box(Vector3(0.2, 0.7, 0.2)), Vector3.UP * 0.55, WOOD)
		_part(_cannon, TunnelLook.cylinder(0.16, 1.2), Vector3(0, 1.05, -0.2), TEAL, Vector3(-60, 0, 0))
		# The brass clamp round the barrel.
		_part(_cannon, TunnelLook.cylinder(0.21, 0.14), Vector3(0, 0.98, -0.08), BRASS, Vector3(-60, 0, 0))
		_part(_cannon, TunnelLook.box(Vector3(0.08, 0.14, 0.12)), Vector3(0.24, 0.98, -0.08), BRASS)
	_beans.name = "CeilingBeans"
	add_child(_beans)
	for i: int in 9:
		var bean := _part(_beans, TunnelLook.sphere(0.07), at + Vector3((i % 3 - 1) * 0.7 + 0.1 * (i % 2), 3.0, floori(i / 3.0) * 0.6 - 0.6), [LEAF, HONEY, RED][i % 3])
		bean.scale = Vector3(1.0, 0.7, 1.5)
		bean.rotation.y = i * 0.7


## Slice 378. Box stand-ins face -Z like the models, about 1.4 m wide, 1.6 m tall and 1.2 m deep.
func _door_and_scale() -> void:
	if MaybeShed.model(_noon_door, "maybe_door", 0.05) == null:
		_part(_noon_door, TunnelLook.box(Vector3(1.4, 0.06, 1.2)), Vector3.UP * 0.03, WOOD)
		for side: int in [-1, 1]:
			_part(_noon_door, TunnelLook.box(Vector3(0.1, 1.6, 0.16)), Vector3(side * 0.65, 0.8, 0), CREAM.darkened(0.15))
		_part(_noon_door, TunnelLook.box(Vector3(1.4, 0.1, 0.16)), Vector3(0, 1.55, 0), CREAM.darkened(0.15))
		# The floor rail, and the pale door slid a little open along it.
		_part(_noon_door, TunnelLook.box(Vector3(1.3, 0.04, 0.08)), Vector3(0, 0.08, -0.12), BRASS)
		_part(_noon_door, TunnelLook.box(Vector3(1.1, 1.38, 0.06)), Vector3(0.08, 0.81, -0.12), CREAM)
		_part(_noon_door, TunnelLook.box(Vector3(0.06, 0.32, 0.03)), Vector3(0.5, 1.0, -0.16), BRASS)
		_part(_noon_door, TunnelLook.cylinder(0.035, 0.26), Vector3(0.5, 1.02, -0.18), RED)
	if MaybeShed.model(_duel_scale, "maybe_scale", 0.05) == null:
		_part(_duel_scale, TunnelLook.box(Vector3(1.4, 0.15, 1.2)), Vector3.UP * 0.075, WOOD)
		_part(_duel_scale, TunnelLook.box(Vector3(0.14, 1.1, 0.14)), Vector3(0, 0.7, 0.2), BRASS)
		_disc(Vector3(0, 1.3, 0.12), 0.3, BRASS, _duel_scale)
		_disc(Vector3(0, 1.3, 0.06), 0.25, CREAM, _duel_scale)
		_part(_duel_scale, TunnelLook.box(Vector3(0.04, 0.22, 0.03)), Vector3(0, 1.38, 0.0), RED)
		for side: int in [-1, 1]:
			_part(_duel_scale, TunnelLook.cylinder(0.06, 0.35), Vector3(side * 0.45, 0.32, -0.1), BRASS)
			_part(_duel_scale, TunnelLook.cylinder(0.26, 0.05), Vector3(side * 0.45, 0.52, -0.1), BRASS)
			_part(_duel_scale, TunnelLook.cylinder(0.015, 0.6), Vector3(side * 0.62, 0.85, -0.1), INK)
			_part(_duel_scale, TunnelLook.box(Vector3(0.02, 0.12, 0.18)), Vector3(side * 0.62, 1.08, -0.19), LEAF if side < 0 else TEAL)
		# Vance's rosette, still in its box.
		_disc(Vector3(0, 0.22, -0.5), 0.1, RED, _duel_scale)
		_disc(Vector3(0, 0.22, -0.54), 0.05, BRASS, _duel_scale)


## Slice 379. Faces -Z like the others: a two-step riser, four singers a step, the soloist's cushion empty.
func _thermometer_choir() -> void:
	if MaybeShed.model(_choir, "maybe_choir", 0.05) == null:
		var steps: Array[float] = [0.4, 0.8]
		for row: int in 2:
			var depth := 0.5 if row == 0 else 0.4
			_part(_choir, TunnelLook.box(Vector3(1.4, steps[row], depth)), Vector3(0, steps[row] * 0.5, -0.05 + row * 0.45), WOOD)
			for i: int in 4:
				_singer(Vector3((i - 1.5) * 0.32, steps[row], -0.1 + row * 0.45), [TEAL, LEAF, HONEY, RED][(i + row) % 4])
		_part(_choir, TunnelLook.box(Vector3(0.4, 0.2, 0.26)), Vector3(0, 0.1, CUSHION.z), WOOD)
		_part(_choir, TunnelLook.box(Vector3(0.6, 0.1, 0.24)), CUSHION - Vector3.UP * 0.05, RED.darkened(0.35))
	_old_thermometer.name = "OldThermometer"
	add_child(_old_thermometer)
	if MaybeShed.model(_old_thermometer, "maybe_old_thermometer", 0.025) == null:
		_part(_old_thermometer, TunnelLook.box(Vector3(0.15, 0.5, 0.03)), Vector3.UP * 0.25, BRASS)
		_part(_old_thermometer, TunnelLook.cylinder(0.03, 0.42), Vector3(0, 0.28, -0.035), CREAM)
		_part(_old_thermometer, TunnelLook.sphere(0.045), Vector3(0, 0.07, -0.035), RED)
		# The red thread, with its gap.
		_part(_old_thermometer, TunnelLook.cylinder(0.012, 0.14), Vector3(0, 0.17, -0.06), RED)
		_part(_old_thermometer, TunnelLook.cylinder(0.012, 0.12), Vector3(0, 0.36, -0.06), RED)


## One thermometer singer on a step, in its scarf.
func _singer(at: Vector3, scarf: Color) -> void:
	_part(_choir, TunnelLook.sphere(0.07), at + Vector3.UP * 0.07, RED)
	_part(_choir, TunnelLook.cylinder(0.04, 0.6), at + Vector3.UP * 0.4, CREAM)
	_part(_choir, TunnelLook.cylinder(0.014, 0.4), at + Vector3(0, 0.32, -0.042), RED)
	_part(_choir, TunnelLook.box(Vector3(0.13, 0.06, 0.13)), at + Vector3.UP * 0.52, scarf)


## Where card i sits on the Wall of Sorry, from the wall's middle (slice 378).
## Three rows of three, rows 0.6 m apart so a card tilted by CARD_TILT still sits on the panel.
## Past the ninth, cards share the last slot.
static func wall_slot(i: int) -> Vector3:
	i = clampi(i, 0, WALL_SLOTS - 1)
	return Vector3(0.17, 0.58 - floori(i / 3.0) * 0.6, ((i % 3) - 1) * 0.52)


## Slice 377. One paper card per episode, pinned once its case is solved.
func _wall_of_sorry(at: Vector3) -> void:
	var middle := at + Vector3(-0.55, 1.55, 0.2)
	_box(middle, Vector3(0.2, 2.0, 1.8), WOOD)
	_box(middle + WALL_PANEL_AT, WALL_PANEL, HONEY)
	var title := Label3D.new()
	title.text = "SORRY"
	title.font_size = 48
	title.pixel_size = 0.006
	title.outline_size = 0
	title.modulate = INK
	title.position = middle + Vector3(0.11, 1.12, 0)
	title.rotation.y = PI / 2.0
	add_child(title)
	var stories := MaybeCase.episodes()
	for i: int in stories.size():
		var card := Node3D.new()
		card.name = "SorryCard_" + stories[i].id
		card.position = middle + wall_slot(i)
		card.rotation.x = ((i % 2) - 0.5) * 2.0 * CARD_TILT
		add_child(card)
		_paper(card, 0.0)
		sorry_cards[stories[i].id] = card
	_framed(middle)
	_weather_card.name = "WeatherCard"
	_weather_card.position = middle + WEATHER_CARD_AT
	add_child(_weather_card)
	_paper(_weather_card, -0.14)
	_scone_card.name = "SconeCard"
	_scone_card.position = middle + SCONE_CARD_AT
	add_child(_scone_card)
	_paper(_scone_card, -0.14)
	_soup_card.name = "SoupCard"
	_soup_card.position = middle + SOUP_CARD_AT
	add_child(_soup_card)
	_paper(_soup_card, -0.14)


## A pinned card's paper, its pin `pin_z` from the middle, and its writing.
func _paper(card: Node3D, pin_z: float) -> void:
	_part(card, TunnelLook.box(SORRY_CARD), Vector3.ZERO, CREAM)
	_part(card, TunnelLook.sphere(0.05), Vector3(0.03, 0.2, pin_z), RED)
	for line: int in 3:
		_part(card, TunnelLook.box(Vector3(0.02, 0.04, 0.3 - line * 0.06)), Vector3(0.02, 0.05 - line * 0.11, 0), INK)


## Slice 605. "Sorry about the weather." It hangs from the first good cloud on.
func _weather() -> void:
	_soup_card.visible = SoupQuest.stage_now() == "served"
	_scone_card.visible = TrayQuest.stage_now() == "braked"
	_weather_card.visible = YardQuests.sorry_card()


## Where the frame's middle sits, from the wall's middle: across the two slots past the seventh card (slice 379).
static func frame_at() -> Vector3:
	return (wall_slot(7) + wall_slot(8)) * 0.5


## Slice 379. A frame for the old thermometer, face to the room, tilted like the cards.
func _framed(middle: Vector3) -> void:
	_frame.name = "FramedThermometer"
	_frame.position = middle + frame_at()
	_frame.rotation.x = CARD_TILT
	add_child(_frame)
	var inner := FRAME - Vector3(0.02, 0.08, 0.08)
	_part(_frame, TunnelLook.box(Vector3(0.03, inner.y, inner.z)), Vector3(-0.005, 0, 0), CREAM)
	# The moulding stands proud of the back, so the thermometer sits inside it.
	var proud := FRAME.x * 0.5 - 0.025
	for side: int in [-1, 1]:
		_part(_frame, TunnelLook.box(Vector3(FRAME.x, 0.04, FRAME.z)), Vector3(proud, side * (FRAME.y - 0.04) * 0.5, 0), WOOD)
		_part(_frame, TunnelLook.box(Vector3(FRAME.x, inner.y, 0.04)), Vector3(proud, 0, side * (FRAME.z - 0.04) * 0.5), WOOD)


func _ring(at: Vector3, radius: float, thickness: float, color: Color) -> MeshInstance3D:
	return _ring_on(self, at, radius, thickness, color)


func _ring_on(parent: Node3D, at: Vector3, radius: float, thickness: float, color: Color) -> MeshInstance3D:
	var ring := TorusMesh.new()
	ring.outer_radius = radius + thickness
	ring.inner_radius = radius - thickness
	ring.ring_segments = 8
	return _part(parent, ring, at, color)


func _wall(at: Vector3, length: float, along_x: bool, tall: bool) -> void:
	var height := 3.2 if tall else 0.2
	var size := Vector3(length, height, 0.2) if along_x else Vector3(0.2, height, length)
	_box(at + Vector3.UP * height * 0.5, size, CREAM if tall else HONEY)
	_box(at + Vector3.UP * height, Vector3(size.x + 0.1, 0.15, size.z + 0.1), WOOD)


func _furnish() -> void:
	# A low rim on the camera side keeps the tube and chute in sight.
	_box(Vector3(0, -0.21, 0), Vector3(14.4, 0.32, 8.4), WOOD)
	_box(Vector3(0, -0.21, 0), Vector3(10.4, 0.32, 12.4), WOOD)
	for side: int in [-1, 1]:
		_wall(Vector3(0, 0, side * 6.1), 10.4, true, side < 0)
		_wall(Vector3(side * 7.1, 0, 0), 8.4, false, side < 0)
		for corner: int in [-1, 1]:
			_wall(Vector3(corner * 6, 0, side * 4.1), 2.2, true, side < 0 and corner < 0)
			_wall(Vector3(side * 5.1, 0, corner * 5), 2.2, false, side < 0 and corner < 0)
	for i: int in range(-11, 12):
		var width := 14.0 if absi(i) < 8 else 10.0
		_box(Vector3(0, 0.002, i * 0.5), Vector3(width, 0.004, 0.018), WOOD)
		_box(Vector3((i % 3) * 2.0, 0.002, i * 0.5 + 0.25), Vector3(0.018, 0.004, 0.5), WOOD)
	var rug := Vector3(0, 0.04, 0.8)
	_part(self, TunnelLook.cylinder(1.95, 0.06), rug, RED)
	for i: int in 10:
		_ring(rug, 0.31 + i * 0.19, 0.104, [LEAF, CREAM, RED][i % 3]).scale.y = 0.65
	for i: int in 36:
		var angle := TAU * i / 36.0
		var stitch := rug + Vector3(sin(angle) * 1.82, 0.061, cos(angle) * 1.82)
		_box(stitch, Vector3(0.08, 0.026, 0.26), CREAM).rotation.y = angle + 0.6
	var window := Vector3(-1.05, 1.83, -5.93)
	_disc(window, 1.15, WOOD)
	_disc(window + Vector3.BACK * 0.06, 1.03, TEAL)
	_box(window + Vector3.BACK * 0.14, Vector3(0.09, 2.1, 0.08), BRASS)
	_box(window + Vector3.BACK * 0.14, Vector3(2.1, 0.09, 0.08), BRASS)
	for side: int in [-1, 1]:
		_plant(Vector3(-6.45, 2.35, -0.65) if side < 0 else Vector3(6.05, 0.24, 1.65))
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(-5.6, 2.65, -3.72) if side < 0 else Vector3(0.56, 2.65, -5.72)
		_box(lamp.position + Vector3(0, 0.19, -0.18), Vector3(0.13, 0.12, 0.34), WOOD)
		lamp.light_color = Color("#ffca81")
		lamp.light_energy = 1.6
		lamp.omni_range = 7.5
		add_child(lamp)
		add_child(TunnelLook.part(TunnelLook.sphere(0.19), lamp.position, TunnelLook.glow_mat(lamp.light_color, 1.5)))
		_part(self, TunnelLook.cylinder(0.25, 0.12), lamp.position + Vector3.UP * 0.18, BRASS)
	_shelves(Vector3(-3.68, 0, -5.65))


func _plant(at: Vector3) -> void:
	if at.y > 1.0:
		_part(self, TunnelLook.cylinder(0.026, 0.9), at + Vector3.UP * 0.5, BRASS)
		_box(at + Vector3(-0.27, 0.9, 0), Vector3(0.64, 0.07, 0.07), WOOD)
	_part(self, TunnelLook.cylinder(0.34, 0.45), at, RED)
	for i: int in 7:
		var angle := TAU * i / 7.0
		var leaf := at + Vector3(0.4 * sin(angle), 0.13, 0.4 * cos(angle))
		var sprig := _part(self, TunnelLook.sphere(0.17), leaf, LEAF.lightened(0.1 * (i % 3)))
		sprig.scale.y = 1.7 + (i % 2)
		sprig.rotation = Vector3(0.5, angle, 0)


func _shelves(at: Vector3) -> void:
	for level: int in 3:
		var shelf := at + Vector3.UP * (0.8 + 0.87 * level)
		_box(shelf, Vector3(2.5, 0.12, 0.7), WOOD)
		if level == 0:
			_teapot(shelf + Vector3.UP * 0.34)
			_label_card()
			continue
		for i: int in 4:
			var item := shelf + Vector3((i - 1.5) * 0.54, 0.1, 0)
			if (level + i) % 2 == 0:
				for turn: int in 5:
					_ring(item + Vector3.UP * turn * 0.095, 0.16, 0.032, INK).rotation.z = 0.15
			else:
				_part(self, TunnelLook.cylinder(0.18, 0.4), item + Vector3.UP * 0.16, TEAL if level == 1 else RED)
				_part(self, TunnelLook.cylinder(0.17, 0.08), item + Vector3.UP * 0.4, BRASS)


## Slice 379. The little card in front of the kept thermometer.
func _label_card() -> void:
	_lesson_card.name = "LessonCard"
	_lesson_card.position = LESSON_CARD_AT
	_lesson_card.rotation.x = -0.3
	add_child(_lesson_card)
	_part(_lesson_card, TunnelLook.box(Vector3(0.36, 0.16, 0.02)), Vector3.UP * 0.08, CREAM)
	var words := Label3D.new()
	words.name = "Plaque"
	words.text = MaybeCase._find(MaybeCase.ending().get("choices", []), "lesson").get("plaque", "")
	words.font_size = 24
	words.pixel_size = 0.0012
	words.outline_size = 0
	words.modulate = INK
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.width = 270
	words.position = Vector3(0, 0.08, 0.012)
	_lesson_card.add_child(words)


func _teapot(at: Vector3) -> void:
	_part(self, TunnelLook.sphere(0.33), at, TEAL).scale.y = 0.85
	_part(self, TunnelLook.cylinder(0.22, 0.08), at + Vector3.UP * 0.26, BRASS)
	_ring(at + Vector3.LEFT * 0.34, 0.18, 0.045, TEAL).rotation.x = PI / 2.0
	_part(self, TunnelLook.cylinder(0.09, 0.47), at + Vector3(0.4, 0.12, 0), TEAL, Vector3(0, 0, -45))
	var steam := MaybeShed.Puffs.new()
	steam.position = at + Vector3(0.56, 0.3, 0)
	steam.scale = Vector3.ONE * 0.38
	steam.add_puff(Vector3.ZERO, CREAM)
	steam.add_puff(Vector3.ZERO, CREAM)
	add_child(steam)
