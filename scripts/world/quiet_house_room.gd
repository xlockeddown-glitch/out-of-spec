class_name QuietHouseRoom
extends Node3D
## What stands in the Quiet House's lounge (slice 422): soft chairs, green displays, a voice in
## a lamp, and one honest-looking meter. On the night of the storm everyone is in the shelter
## under it, so the room is that instead (slice 423). Afterwards the lounge looks the way the
## farm chose: plain and full of cards, or soft with the post room's door off. Everything comes
## from GameState. Positions, sizes and colours are [PLACEHOLDER].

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
const PLAIN := Color("#e6ecea")  # The lamps without any flattery.
const CONCRETE := Color("#7f8790")
const BLANKETS: Array[Color] = [Color("#d98f86"), Color("#8fae93"), Color("#e4a761"), Color("#7f9cb8"), Color("#c9a0b8")]
const FACES: Array[Color] = [Color("#f0c8a0"), Color("#c98e62"), Color("#8a5a3c"), Color("#e2b088")]
const LAMP_ENERGY: float = 1.5
const PLAIN_ENERGY: float = 1.0
const NIGHT_ENERGY: float = 0.7
## Where people sit in the shelter: this many to a bunk row, then round the lantern.
const ROW_SEATS: int = 12
const LANTERN := Vector3(-0.4, 0, 0.9)
const RING_M: float = 2.1
const ROOM := Vector2(18.0, 8.0)  # The floor, m.
const WALL_M: float = 3.2
const RIM_M: float = 0.2
const BACK_Z: float = -4.0
const LEFT_X: float = -9.0
## The counter's stand, m to the right of where a player reads it. The tape is laid to its left.
const METER_DX: float = 2.3
const TURN_RATE: float = 5.0
const BREATH_S: float = 4.0  # Hush's lamp swells and fades once in this time.

const Q := preload("res://scripts/quest/watches_quest.gd")
var _away: bool = false
var _hands: Array[Node3D] = []
var _clockwork := Node3D.new()
var _watches := Node3D.new()
var _kind := Node3D.new()
var _frost := Node3D.new()
var _clock: Clickable
var _scene: WalkAreaScene
var _people: Dictionary[String, NpcFigure] = {}
var _hush: MeshInstance3D
var _dial: Label3D
var _bell: MeshInstance3D
var _bell_ready: MeshInstance3D
var _time_s: float = 0.0
## What _part() and the rest build into, and the two rooms: the lounge, and the shelter under it.
var _into: Node3D = self
var _lounge := Node3D.new()
var _shelter := Node3D.new()
var _folk: Array[Node3D] = []
## Shown while Hush speaks and the house is soft, and shown once the house is plain.
var _soft := Node3D.new()
var _plain := Node3D.new()
var _post_door := Node3D.new()
var _true_bell := Node3D.new()
var _wall_title: Label3D
var _post_small: Label3D
var _people_not_beds: Label3D
var _places: Array[Label3D] = []
var _lights: Array[OmniLight3D] = []


func build(scene: WalkAreaScene) -> void:
	name = "QuietHouseRoom"
	_scene = scene
	# The whole room fits. Keep it still as the player walks.
	scene.camera.target = self
	scene.camera.follow_smoothing = 0.0
	scene.camera.v_offset = 1.4
	scene.camera.show_height(15.0)
	for part: Array in [[_lounge, "Lounge", self], [_shelter, "Shelter", self], [_soft, "Soft", _lounge], [_plain, "Plain", _lounge], [_post_door, "PostDoor", _lounge], [_true_bell, "TrueBell", _lounge]]:
		part[0].name = part[1]
		part[2].add_child(part[0])
	_into = _lounge
	_walls()
	_hall_clock()
	_board(_spot("board").x)
	_hush_lamp(_spot("hush").x)
	_post_room(_spot("post").x)
	_shelter_sign(_spot("sign").z)
	_armchair(_spot("philippa") + Vector3(-1.3, 0, -0.2))
	_counter(_spot("bertram") + Vector3(1.2, 0, 0.9))
	_meter(_spot("meter") + Vector3(METER_DX, 0, 0))
	_logbook(_spot("log") + Vector3(0.6, 0, 0.55))
	_door(scene.area.cell_to_world(scene.area.hatch_cell))
	_after()
	DailyDialProp.put(_lounge, "quiet_warm")
	_lamps()
	_into = _shelter
	_build_shelter()
	_into = self
	for who: String in QuietCase.PEOPLE:
		_person(who)
	add_child(QuietHouseSounds.new())
	GameState.quiet_changed.connect(_refresh)
	GameState.side_changed.connect(_refresh)
	_refresh()


func _spot(station: String) -> Vector3:
	return _scene.area.cell_to_world(QuietHouse.CELLS[station])


func _refresh() -> void:
	_dial.text = PlayerText.glue(QuietCase.say(QuietCase.num("ROOM_RATE")))
	_bell_ready.visible = GameState.quiet_stage == "alarm_set"
	var state: Dictionary = GameState.quiet_state
	var plan: String = BedsCase.plan_of(state)
	var given: bool = BedsCase.is_given(state)
	var night: bool = BedsCase.is_night(state)
	var plain: bool = BedsCase.is_plain(state)
	_lounge.visible = not night
	_shelter.visible = night
	_soft.visible = not plain
	_plain.visible = plain
	_post_door.visible = not (given and plan == "two")
	_true_bell.visible = BedsCase.lived(state) == "two"
	_wall_title.text = BedsCase.line("sign_wall_" + plan) if BedsCase.lived(state) != "" else QuietCase.line("sign_wall")
	_post_small.text = BedsCase.line("sign_post_small_done") if given else QuietCase.line("sign_post_small")
	var worked_out: bool = int(BedsCase.card_of(state).get("places", 0)) > 0
	_people_not_beds.visible = worked_out
	for label: Label3D in _places:
		label.text = QuietCase.line("sign_places") % QuietCase.say(BedsCase.room_for(state) if worked_out else QuietCase.num("PLACES"))
	# Everyone who is down here, but for the ones with a name and a figure of their own.
	var here: int = roundi(QuietCase.num("PLATES")) - (roundi(BedsCase.num("AWAY")) + 1 if plan == "two" else QuietCase.PEOPLE.size())
	for i: int in _folk.size():
		_folk[i].visible = i < here
	_away = Q.philippa_in_garden(GameState)
	var row: Dictionary = GameState.side_state[Q.ID]
	_watches.visible = row.stage != ""
	_scene._hint_dirty = true
	_clock.enabled = not night
	_clock.collision_layer = 0 if night else 8
	_clock.hint = Q.key_hint("board" if _watches.visible else "clock")
	_kind.visible = row.pick == "card"
	_frost.visible = not WinterGarden.is_open(GameState)
	_tick()
	_people["philippa"].visible = not _away and not (night and plan == "two")  # She went with the eleven.
	for light: OmniLight3D in _lights:
		light.light_color = PLAIN if plain and not night else LAMP
		light.light_energy = NIGHT_ENERGY if night else PLAIN_ENERGY if plain else LAMP_ENERGY
	for station: String in QuietHouse.CELLS:
		var spot: Array = _scene._interactions.get("quiet_house:" + station, [])
		if not spot.is_empty():
			(spot[1] as Clickable).hint = hint(station)


## What the key does at `station` now.
static func hint(station: String) -> String:
	if station == "philippa" and Q.philippa_in_garden(GameState):
		return Q.line("away")
	var said: String = BedsCase.line("station_night") if BedsCase.is_night(GameState.quiet_state) else QuietCase.line("stations/" + station)
	return "[%s] %s" % [Controls.prompt(&"interact"), said]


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
	if _away != Q.philippa_in_garden(GameState):
		_refresh()
	_tick()
	_time_s += delta
	_hush.scale = Vector3.ONE * (1.0 if GameSettings.reduced_effects() else 1.0 + 0.03 * sin(TAU * _time_s / BREATH_S))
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
	_into.add_child(part)
	return part


func _box(at: Vector3, size: Vector3, tint: Color) -> MeshInstance3D:
	return _part(TunnelLook.box(size), at, tint)


func _glow(mesh: Mesh, at: Vector3, tint: Color, energy: float, turn_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var part: MeshInstance3D = TunnelLook.part(mesh, at, TunnelLook.glow_mat(tint, energy), turn_deg)
	_into.add_child(part)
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
	_into.add_child(label)
	return label


## A model in metres, or `size` as a plain box where there is none.
func _model(file: String, at: Vector3, size: Vector3, tint: Color) -> void:
	var path: String = "res://assets/voxels_cute/" + file + ".glb"
	if ResourceLoader.exists(path):
		var model := (load(path) as PackedScene).instantiate() as Node3D
		model.position = at
		_into.add_child(model)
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
	_wall_title = _sign("", Vector3(x, 2.48, BACK_Z + 0.13), 0.0032, CREAM)
	_into = _plain
	for row: int in 4:  # Hush's cards, put up a little crooked, each with its line of small print.
		var turn := Vector3(0, 0, 1.6 if row % 2 == 0 else -1.2)
		_part(TunnelLook.box(Vector3(2.3, 0.23, 0.02)), Vector3(x, 2.16 - row * 0.3, BACK_Z + 0.13), CREAM, turn)
		_part(TunnelLook.box(Vector3(1.7 - 0.3 * (row % 2), 0.05, 0.02)), Vector3(x - 0.1, 2.16 - row * 0.3, BACK_Z + 0.14), INK, turn)
	_into = _soft
	for row: int in 4:
		var y: float = 2.16 - row * 0.3
		_glow(TunnelLook.sphere(0.07), Vector3(x - 1.15, y, BACK_Z + 0.14), GREEN, 1.3)
		_glow(TunnelLook.box(Vector3(1.9 - 0.25 * (row % 2), 0.09, 0.02)), Vector3(x + 0.1 - 0.125 * (row % 2), y, BACK_Z + 0.13), GREEN, 0.5)
	_into = _lounge


## Hush is a round, warm lamp in the wall, almost with a face, and a small speaker under it. Once it has given its
## voice up the lamp is out, and the cards come from a slot where the speaker was.
func _hush_lamp(x: float) -> void:
	QuietProps.hush_frame(_into, Vector3(x, 1.95, BACK_Z + 0.02))
	_into = _plain
	QuietProps.hush_out(_into, Vector3(x, 1.95, BACK_Z + 0.1))
	_box(Vector3(x, 1.2, BACK_Z + 0.07), Vector3(0.9, 0.12, 0.08), BRASS)
	_box(Vector3(x, 1.2, BACK_Z + 0.1), Vector3(0.76, 0.05, 0.06), DARK)
	_part(TunnelLook.box(Vector3(0.66, 0.42, 0.02)), Vector3(x + 0.02, 0.98, BACK_Z + 0.15), CREAM, Vector3(0, 0, -3))
	_sign(BedsCase.line("sign_card"), Vector3(x + 0.02, 0.98, BACK_Z + 0.17), 0.0022, INK).rotation_degrees.z = -3
	_into = _soft
	_hush = QuietProps.hush(_into, Vector3(x, 1.95, BACK_Z + 0.1))
	QuietProps.speaker(_into, Vector3(x, 1.12, BACK_Z + 0.06))
	_into = _lounge


func _post_room(x: float) -> void:
	_box(Vector3(x, 1.05, BACK_Z + 0.05), Vector3(1.6, 2.1, 0.08), WOOD)
	# Empty shelves, for whoever sees them with the door off.
	_box(Vector3(x, 1.02, BACK_Z + 0.08), Vector3(1.36, 1.96, 0.06), DARK)
	for shelf: int in 4:
		_box(Vector3(x, 0.3 + shelf * 0.46, BACK_Z + 0.12), Vector3(1.3, 0.06, 0.1), HONEY)
	_into = _post_door
	_box(Vector3(x, 1.02, BACK_Z + 0.1), Vector3(1.36, 1.96, 0.06), SAGE)
	_box(Vector3(x, 1.12, BACK_Z + 0.15), Vector3(0.6, 0.14, 0.04), BRASS)
	_box(Vector3(x, 1.12, BACK_Z + 0.17), Vector3(0.48, 0.05, 0.03), DARK)
	_part(TunnelLook.sphere(0.06), Vector3(x + 0.54, 0.95, BACK_Z + 0.17), BRASS)
	_into = _lounge
	_box(Vector3(x, 2.5, BACK_Z + 0.06), Vector3(2.3, 0.62, 0.08), CREAM)
	_sign(QuietCase.line("sign_post"), Vector3(x, 2.6, BACK_Z + 0.12), 0.0046, INK)
	_post_small = _sign("", Vector3(x, 2.33, BACK_Z + 0.12), 0.0022, INK)


func _shelter_sign(z: float) -> void:
	_box(Vector3(LEFT_X + 0.06, 1.95, z), Vector3(0.08, 1.0, 2.0), YELLOW)
	_sign(QuietCase.line("sign_shelter"), Vector3(LEFT_X + 0.12, 2.16, z), 0.0036, INK, 90.0)
	_places.append(_sign("", Vector3(LEFT_X + 0.12, 1.82, z), 0.0044, INK, 90.0))
	_people_not_beds = _sign(BedsCase.line("sign_places_small"), Vector3(LEFT_X + 0.12, 1.56, z), 0.0022, INK, 90.0)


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
	_into.add_child(steam)


## The counter on its stand with a bell on top, the source's case under it, and three strips of
## tape on the floor at their true distances.
func _meter(at: Vector3) -> void:
	var stand := Node3D.new()
	stand.name = "Meter"
	stand.position = at
	_into.add_child(stand)
	QuietProps.meter(stand)
	_dial = _sign("", at + Vector3(0, 1.46, 0.51), 0.0055, INK)
	_bell = QuietProps.bell(_into, at + Vector3(0, 2.05, 0))
	_bell_ready = _glow(TunnelLook.sphere(0.09), at + Vector3(0, 2.36, 0), GREEN, 1.6)
	_bell_ready.name = "BellReady"
	_sign(QuietCase.line("sign_meter"), at + Vector3(0, 0.82, 0.4), 0.0022, INK)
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


## What each ending leaves in the lounge: folded blankets for anybody and an open kitchen, or the
## alarm's little brass bell under Hush's lamp.
func _after() -> void:
	_into = _plain
	var pile: Vector3 = _spot("log") + Vector3(-1.5, 0, 0.6)
	_box(pile + Vector3.UP * 0.14, Vector3(1.1, 0.28, 0.8), WOOD)
	for i: int in 5:
		_box(pile + Vector3(0.03 * (i % 2), 0.35 + i * 0.14, 0), Vector3(0.94, 0.13, 0.66), BLANKETS[i])
	var kitchen: Vector3 = _spot("bertram") + Vector3(1.2, 0, 1.27)
	_box(kitchen + Vector3.UP * 0.45, Vector3(1.5, 0.42, 0.04), CREAM)
	_sign(BedsCase.line("sign_kitchen"), kitchen + Vector3(0, 0.45, 0.03), 0.0034, INK)
	_into = _true_bell
	var bell := Vector3(_spot("hush").x + 0.95, 1.5, BACK_Z + 0.12)
	_box(bell + Vector3.UP * 0.2, Vector3(0.1, 0.16, 0.2), WOOD)
	_part(TunnelLook.cylinder(0.17, 0.05), bell + Vector3.DOWN * 0.1, BRASS)
	_part(TunnelLook.sphere(0.14), bell, BRASS)
	_part(TunnelLook.sphere(0.045), bell + Vector3.DOWN * 0.15, DARK)
	_into = _lounge


## The room under the lounge on the one night it is needed: two rows of bunks, a lantern on a
## rug, and everybody in a blanket. Bertram counts them, and so can the players.
func _build_shelter() -> void:
	_box(Vector3(0, -0.04, 0), Vector3(ROOM.x, 0.1, ROOM.y), CONCRETE.darkened(0.25))
	_box(Vector3(0, WALL_M * 0.5, BACK_Z - 0.1), Vector3(ROOM.x + 0.4, WALL_M, 0.2), CONCRETE)
	_box(Vector3(LEFT_X - 0.1, WALL_M * 0.5, 0), Vector3(0.2, WALL_M, ROOM.y), CONCRETE)
	_box(Vector3(0, RIM_M * 0.5, -BACK_Z + 0.1), Vector3(ROOM.x + 0.4, RIM_M, 0.2), STEEL)
	_box(Vector3(-LEFT_X + 0.1, RIM_M * 0.5, 0), Vector3(0.2, RIM_M, ROOM.y), STEEL)
	for row: int in 2:
		var y: float = 0.4 + row * 1.35
		_box(Vector3(0.2, y, BACK_Z + 0.5), Vector3(17.2, 0.12, 0.95), WOOD)
		_box(Vector3(0.2, y + 0.1, BACK_Z + 0.5), Vector3(17.0, 0.1, 0.85), CREAM)
	for post: int in 7:
		_box(Vector3(-8.35 + post * 2.85, 1.3, BACK_Z + 0.98), Vector3(0.1, 2.6, 0.1), WOOD)
	_part(TunnelLook.cylinder(3.0, 0.03), LANTERN + Vector3.UP * 0.03, ROSE)
	_part(TunnelLook.cylinder(2.8, 0.04), LANTERN + Vector3.UP * 0.035, RUG)
	_part(TunnelLook.cylinder(0.2, 0.08), LANTERN + Vector3.UP * 0.1, BRASS)
	_glow(TunnelLook.cylinder(0.15, 0.34), LANTERN + Vector3.UP * 0.3, LAMP, 1.6)
	_part(TunnelLook.cylinder(0.2, 0.06), LANTERN + Vector3.UP * 0.5, BRASS)
	var glow := OmniLight3D.new()
	glow.position = LANTERN + Vector3.UP * 1.2
	glow.light_color = LAMP
	glow.light_energy = 1.6
	glow.omni_range = 8.0
	_shelter.add_child(glow)
	_box(Vector3(LEFT_X + 0.06, 1.95, 0.6), Vector3(0.08, 1.0, 2.0), YELLOW)
	_sign(QuietCase.line("sign_shelter"), Vector3(LEFT_X + 0.12, 2.16, 0.6), 0.0036, INK, 90.0)
	_places.append(_sign("", Vector3(LEFT_X + 0.12, 1.78, 0.6), 0.0044, INK, 90.0))
	var most: int = roundi(QuietCase.num("PLATES")) - QuietCase.PEOPLE.size()
	for i: int in most:
		var at := Vector3(-7.7 + (i % ROW_SEATS) * 1.43, 0.52 + floorf(float(i) / ROW_SEATS) * 1.35, BACK_Z + 0.62)
		if i >= ROW_SEATS * 2:
			var turn: float = TAU * float(i - ROW_SEATS * 2) / (most - ROW_SEATS * 2)
			at = LANTERN + Vector3(sin(turn), 0, cos(turn)) * RING_M
		_folk.append(_sitter(i, at))


## Somebody in a blanket, from the floor or the bunk they sit on. No two in a row look the same.
func _sitter(i: int, at: Vector3) -> Node3D:
	var who := Node3D.new()
	who.name = "Sitter%d" % i
	who.position = at
	who.scale = Vector3.ONE * (0.9 + 0.07 * (i * 5 % 4))
	var blanket: Color = BLANKETS[i * 3 % BLANKETS.size()]
	var body := CapsuleMesh.new()
	body.radius = 0.27
	body.height = 0.72
	who.add_child(TunnelLook.part(body, Vector3(0, 0.3, 0), TunnelLook.flat_mat(blanket)))
	who.add_child(TunnelLook.part(TunnelLook.sphere(0.19), Vector3(0, 0.76, 0), TunnelLook.flat_mat(FACES[i * 7 % FACES.size()])))
	who.add_child(TunnelLook.part(TunnelLook.sphere(0.2), Vector3(0, 0.82, -0.05), TunnelLook.flat_mat([DARK, WOOD, STEEL, CREAM][i * 5 % 4])))
	_into.add_child(who)
	return who


## Three soft lamps on the ceiling line. Everything stays readable in both looks.
func _lamps() -> void:
	for x: float in [-6.0, 0.0, 6.0]:
		var at := Vector3(x, 2.9, -1.2)
		_glow(TunnelLook.sphere(0.2), at, LAMP, 1.2)
		_part(TunnelLook.cylinder(0.3, 0.06), at + Vector3.UP * 0.18, ROSE)
		var light := OmniLight3D.new()
		light.position = at
		light.omni_range = 7.5
		add_child(light)  # Not in the lounge: the shelter is lit from the same three spots.
		_lights.append(light)


func visit() -> void:
	if Q.philippa_in_garden(GameState):
		_scene._toast(Q.line("away"))
	elif Q.offered(GameState) and GameState.side_state[Q.ID].stage == "" and not BedsCase.is_night(GameState.quiet_state):
		SideCardUI.open_for(_scene, Q.ID, func(row: Dictionary) -> Dictionary:
			return Q.card(row) if row.stage == "" else {"title": Q.line("title"), "lines": [Q.line("board")]})
	else:
		QuietUI.open_for(_scene, "philippa")

func _seconds() -> float:
	return fposmod(GameClock.get_hour() * 3600 - (0 if GameState.side_state[Q.ID].pick == "set" else Q.SLOW), 86400)

func _tick() -> void:
	var seconds: float = _seconds()
	for i: int in 3:
		_hands[i].rotation.z = -TAU * fmod(seconds / [43200.0, 3600.0, 60.0][i], 1.0)

func _reading() -> String:
	var seconds: int = floori(_seconds() + 0.00001) % 86400
	return "%02d:%02d:%02d" % [seconds / 3600, seconds / 60 % 60, seconds % 60]

func _read_clock() -> void:
	if GameState.side_state[Q.ID].stage == "":
		_scene._toast(_reading())
	else:
		SideCardUI.open_for(_scene, Q.ID, func(row: Dictionary) -> Dictionary:
			var page: Dictionary = Q.card(row)
			page.title += "   " + _reading()
			return page)

# The mouse follows the object. Reach and the interact key still use the floor cell.
func fit_targets() -> void:
	var post: Clickable = _scene._interactions["quiet_house:post"][1]
	var meter: Clickable = _scene._interactions["quiet_house:meter"][1]
	var door: Clickable = _scene._side_door_clicks[WinterGarden.DOOR]
	post.position = _spot("post") + Vector3(0, 1.4, -0.8)
	(post.get_child(0).shape as BoxShape3D).size = Vector3(1.9, 2.82, 0.52)
	meter.position = _spot("meter") + Vector3(METER_DX, 1.2, 0)
	(meter.get_child(0).shape as BoxShape3D).size = Vector3(1.5, 2.5, 1.2)
	door.position = _scene.area.cell_to_world(WinterGarden.GLASS) + Vector3(0, 1.34, -0.7)
	(door.get_child(0).shape as BoxShape3D).size = Vector3(1.9, 2.7, 0.7)

func _hall_clock() -> void:
	_lounge.add_child(_clockwork)
	var at: Vector3 = _scene.area.cell_to_world(WinterGarden.CLOCK)
	_clock = _scene._click(at, "", _read_clock, "watches:clock", true)
	# Pick the face high on the wall, including the hooks below.
	_clock.position += Vector3(0.1, 0.6, -0.6)
	(_clock.get_child(0).shape as BoxShape3D).size = Vector3(1.92, 2.95, 0.83)
	var face := Vector3(at.x + 0.12, 2.22, BACK_Z + 0.2)
	for i: int in 2:
		MaybeYardProps.drum(_clockwork, face + Vector3.BACK * i * 0.06, 0.8 - i * 0.1, 0.09, BRASS if i == 0 else CREAM, Vector3(90, 0, 0))
	for i: int in 12:
		MaybeYardProps.ball(_clockwork, face + Vector3(0.6 * sin(i * TAU / 12), 0.6 * cos(i * TAU / 12), 0.12), Vector3.ONE * 0.065, DARK)
	for i: int in 3:
		var hand := Node3D.new()
		hand.position = face + Vector3.BACK * (0.16 + i * 0.03)
		_clockwork.add_child(hand)
		_hands.append(hand)
		var length: float = [0.36, 0.52, 0.64][i]
		MaybeYardProps.box(hand, Vector3.UP * length * 0.5, Vector3(0.08 - i * 0.026, length, 0.022), DARK if i < 2 else Color("#ce473b"))
	_clockwork.add_child(_watches)
	_clockwork.add_child(_kind)
	_clockwork.add_child(_frost)
	MaybeYardProps.box(_watches, Vector3(4.12, 0.74, -3.87), Vector3(1.95, 0.8, 0.14), WOOD)
	for i: int in 7:
		var hook := Vector3(3.34 + 0.26 * i, 0.79, -3.77)
		MaybeYardProps.box(_watches, hook, Vector3(0.13, 0.56, 0.05), BLANKETS[i % 5])
		MaybeYardProps.drum(_watches, hook + Vector3.BACK * 0.05, 0.11, 0.06, CREAM, Vector3(90, 0, 0))
	MaybeYardProps.box(_kind, Vector3(4.12, 1.28, -3.81), Vector3(1.95, 0.25, 0.04), CREAM)
	MaybeYardProps.words(_kind, Q.line("kind"), Vector3(4.12, 1.28, -3.77), INK, 0.0014)
	MaybeYardProps.box(_clockwork, Vector3(8, 1.34, -3.92), Vector3(1.9, 2.68, 0.15), WOOD)
	MaybeYardProps.box(_clockwork, Vector3(8, 1.33, -3.81), Vector3(1.62, 2.45, 0.09), SAGE)
	MaybeYardProps.box(_frost, Vector3(8, 1.33, -3.73), Vector3(1.62, 2.45, 0.1), WinterGardenRoom.ICE)
	for h: float in [0.95, 1.76]:
		MaybeYardProps.box(_clockwork, Vector3(8, h, -3.64), Vector3(1.74, 0.08, 0.09), CREAM)
	MaybeYardProps.ball(_clockwork, Vector3(7.3, 1.16, -3.57), Vector3.ONE * 0.18, BRASS)
