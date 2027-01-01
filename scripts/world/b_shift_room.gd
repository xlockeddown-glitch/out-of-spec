class_name BShiftRoom
extends Node3D
## What stands in the B Shift tunnel (slice 420): fourteen people's worth of tidy, kept up
## for 26 years. Positions, sizes and colours are [PLACEHOLDER].

const Art := preload("res://scripts/world/airing_cupboard_art.gd")
const CREAM := Color("#fff0ce")
const YELLOW := Color("#e6b34a")
const DARK := Color("#2a2630")
const INK := Color("#453443")
const LAMP := Color("#ffca81")
const ROOM := Vector2(18.0, 8.0)  # The floor, m.
const WALL_M: float = 3.2
const RIM_M: float = 0.2
const BACK_Z: float = -4.0
const LEFT_X: float = -9.0
const LOCKER_M: float = 0.5
const LOCKERS_X: float = 1.0  # The first locker's left edge.
const TUNNEL_X: float = -1.7
## Where the ribs stand along the back wall and the left one: beside things, never over a sign.
const RIBS_X: Array[float] = [-3.5, 0.6, 4.9, 8.8]
const RIBS_Z: Array[float] = [-2.6, 1.7]
const TURN_RATE: float = 5.0

var _scene: WalkAreaScene
var _people: Dictionary[String, NpcFigure] = {}
var _lunch := Node3D.new()
var _stations: Dictionary[String, Clickable] = {}
var _phone: Array[String] = []
var _day: int
var _flags: MeshInstance3D
var _kept := Node3D.new()
var _correction: MeshInstance3D
var _ruler: MeshInstance3D
var _card: MeshInstance3D
var _lock: MeshInstance3D
var _hands: Array[Node3D] = []
var _bird_pipe := BirdPipe.new()
const PARTY: Dictionary[String, Vector3] = {"aggie": Vector3(4.0, 0, 2.8), "wendell": Vector3(8.12, 0, 0.45), "juniper": Vector3(6.35, 0, 1.25)}

class Invitation extends SideCardUI:
	var station: String
	var older: Button

	func _refresh() -> void:
		super()
		if not older:
			older = _shell.key(DeepLockers.line("older"), _ordinary)
			_shell.footer.move_child(older, 1)
			_hold_until = Time.get_ticks_msec() + ElevatorMissingUI.HOLD_MS
		if older not in _stops:
			_stops.append(older)

	func _send(action: StringName, arg: Variant) -> void:
		await super(action, arg)
		# The result is already on the page.
		if is_inside_tree() and _shell.note.text in (describe.call(GameState.side_state[quest]) as Dictionary).lines:
			_shell.note.text = ""

	func _ordinary() -> void:
		if Time.get_ticks_msec() >= _hold_until:
			var scene: Node = get_parent()
			queue_free()
			await tree_exited
			if is_instance_valid(scene):
				SticksUI.open_for(scene, station)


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
	_table(_table_at())
	_ladder(scene.area.cell_to_world(scene.area.hatch_cell))
	_lamps()
	_birthday()
	_marks()
	for who: String in SticksCase.PEOPLE:
		_person(who)
	for key: String in BShift.CELLS:
		_stations[key] = scene._click(_spot(key), "", _visit.bind(key), "b_shift:" + key)
	add_child(_bird_pipe)
	_bird_pipe.build(scene)
	GameState.phone_message.connect(func(line: String) -> void: _phone.append(line))
	GameState.quests_changed.connect(_refresh)
	GameState.side_changed.connect(_refresh)
	GameState.side_changed.connect(scene.refresh)
	GameClock.day_started.connect(_refresh.unbind(1))
	GameState.sticks_changed.connect(_refresh)
	_refresh()


func _spot(station: String) -> Vector3:
	return _scene.area.cell_to_world(BShift.CELLS[station])


func _visit(key: String) -> void:
	if not _scene._near(_stations[key].position) or QuestsUI.other_panel_open(get_tree()):
		return
	var stage: String = GameState.side_state[DeepLockers.QUEST].stage
	if BirthdayQuest.is_below(GameState, "wendell") and ((key == "wendell" and stage in ["", "aged"]) \
			or (key == "book" and stage in ["asked", "aged"]) or (key == "cards" and stage == "asked") or (key == "juniper" and stage == "gathered")):
		var page := Invitation.new()
		page.station = key
		page.quest = DeepLockers.QUEST
		page.describe = BirthdayQuest.card.bind(key)
		_scene.add_child(page)
	elif key == "wendell" and (FrostlineClockQuest.open_home(_scene) or RulerQuest.open(_scene)):
		return
	elif key == "juniper" and BirdWallQuest.open(_scene, "juniper"):
		return
	else:
		SticksUI.open_for(_scene, key)


func _refresh() -> void:
	_day = GameClock.get_day_index()
	_scene._hint_dirty = true
	var stage: String = GameState.side_state[DeepLockers.QUEST].stage
	_lock.visible = not DeepLockers.is_open(GameState)
	_flags.visible = stage != ""
	var row: Dictionary = GameState.side_state[RulerQuest.ID]
	_correction.visible = row.stage in ["height", "kept"]
	_card.visible = row.pick == "hang"
	_ruler.visible = row.stage == "kept"
	_ruler.get_node("Start").visible = row.pick == "ten"
	if row.pick == "give":
		_ruler.position = Vector3(LOCKERS_X + (SticksCase.num("CREW") + 0.5) * LOCKER_M, 0.68, BACK_Z + 0.59)
		_ruler.rotation_degrees.z = -90
	else:
		_ruler.position = Vector3(-0.06, 1.29, BACK_Z + 0.15)
		_ruler.rotation_degrees.z = 0
	# The player serving sees this on the card. Friends hear it before the thanks.
	if stage == "party" and not _kept.visible and not _scene.get_children().any(func(child: Node) -> bool: return child is Invitation):
		_phone.push_front(DeepLockers.line("party"))
	_kept.visible = stage in ["party", "rung"]
	_lunch.visible = not _kept.visible and str(GameState.sticks_state.get("said", "")) == "lunch"
	for who: String in _people:
		var up: bool = BridgeCase.is_up(GameState, who)
		_people[who].visible = not up
		var at: Vector3 = PARTY[who] if stage == "party" and BirthdayQuest.is_below(GameState, who) else _spot(who)
		if who == "wendell" and stage == "told":
			at = _spot("book") + Vector3(1.12, 0, -0.38)
		if who == "wendell" and _bird_pipe.wendell_helps():
			at = BirdPipe.HELPER_AT
		_people[who].position = at
		_stations[who].position = at + Vector3.UP
	# He can't talk about the clock or the ruler with both hands on the switch.
	_stations.wendell.enabled = not _bird_pipe.wendell_helps()
	_stations.wendell.collision_layer = 8 if _stations.wendell.enabled else 0
	_bird_pipe.refresh()
	for key: String in _stations:
		var note: bool = key in _people and not _people[key].visible
		_stations[key].hint = "[%s] %s" % [Controls.prompt(&"interact"), BridgeCase.line("verb_note") if note else SticksCase.line("stations/" + key)]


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
	if _kept.visible:
		for i: int in 2:
			var hour: float = GameClock.get_hour() + i * GameClock.elapsed_days * BirthdayQuest.EXTRA_S / 3600.0
			_hands[i * 2].rotation.z = -TAU * hour / 12
			_hands[i * 2 + 1].rotation.z = -TAU * hour
	if _day != GameClock.get_day_index():
		_refresh()
	if not _phone.is_empty() and _scene._toast_left <= 0 and not RoverController.input_blocked:
		_scene._toast(_phone.pop_front())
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


## Two tall walls at the back, two low rims toward the camera.
func _walls() -> void:
	BShiftProps.shell(self, ROOM, WALL_M, LEFT_X, BACK_Z)
	for x: float in RIBS_X:
		BShiftProps.rib(self, Vector3(x, 0, BACK_Z), 0.0)
	for z: float in RIBS_Z:
		BShiftProps.rib(self, Vector3(LEFT_X, 0, z), 90.0)
	RoundKit.node(self, "ShiftShelf", "shift_shelf", Art.shelf.bind(RIBS_X), Vector3(0, 0, BACK_Z))
	var urn_z: float = _spot("urn").z
	BShiftProps.pipes(self, [
		[Vector3(LEFT_X + 0.2, 3.12, 3.9), Vector3(LEFT_X + 0.2, 3.12, BACK_Z + 0.2), Vector3(8.9, 3.12, BACK_Z + 0.2)],
		[Vector3(LEFT_X + 0.2, 3.12, urn_z - 0.75), Vector3(LEFT_X + 0.14, 0.95, urn_z - 0.75), Vector3(LEFT_X + 0.5, 0.95, urn_z - 0.2)],
		[Vector3(0.2, 3.12, BACK_Z + 0.2), Vector3(0.2, 0.0, BACK_Z + 0.12)],
	])


## A column of cards for every year, a row for everyone. The oldest have gone the colour of tea.
func _timecards() -> void:
	Art.cards(self, int(SticksCase.num("YEARS")), int(SticksCase.num("CREW")), Vector3(_spot("cards").x - 0.2, 1.65, BACK_Z + 0.1))


## The way on to where the other twelve work. It is only a picture of a tunnel: nobody walks in.
func _tunnel() -> void:
	RoundKit.node(self, "Tunnel", "shift_arch", Art.tunnel, Vector3(TUNNEL_X, 0, BACK_Z))
	RoundKit.node(self, "DutyBoard", "shift_board", Art.duty_board, Vector3(TUNNEL_X, 2.78, BACK_Z + 0.36))
	_sign(SticksCase.line("sign_wall"), Vector3(TUNNEL_X, 2.89, BACK_Z + 0.43), 0.0055, CREAM)
	_sign(SticksCase.line("sign_wall_small"), Vector3(TUNNEL_X, 2.58, BACK_Z + 0.43), 0.0028, YELLOW)


## Fourteen names, one in chalk, and one kept for the relief.
func _lockers() -> void:
	var names: Array = (DataManager.get_value(SticksCase.TABLE, "locker_names", []) as Array).duplicate()
	names.append(SticksCase.line("sign_juniper"))
	names.append(SticksCase.line("sign_relief"))
	BShiftProps.lockers(self, names.size(), LOCKER_M, Vector3(LOCKERS_X, 0, BACK_Z + 0.3))
	for i: int in names.size():
		var chalk: bool = i == names.size() - 2
		_sign(str(names[i]), Vector3(LOCKERS_X + LOCKER_M * (i + 0.5) - 0.02, 1.32, BACK_Z + 0.58), 0.0023, Color.WHITE if chalk else INK, 0.0, 90.0)


func _desk(at: Vector3) -> void:
	BShiftProps.desk(self, at)


func _urn(at: Vector3) -> void:
	BShiftProps.urn(self, at)
	BShiftProps.plant(self, Vector3(LEFT_X, 1.75, 0.8))
	RoundKit.node(self, "TeaBoard", "shift_tea", Art.tea_board, Vector3(LEFT_X + 0.05, 2.05, at.z))
	_sign(SticksCase.line("sign_urn"), Vector3(LEFT_X + 0.09, 2.05, at.z), 0.0028, INK, 90.0)
	var steam := MaybeShed.Puffs.new()
	steam.position = at + Vector3.UP * 1.5
	steam.scale = Vector3.ONE * 0.3
	steam.add_puff(Vector3.ZERO, CREAM)
	add_child(steam)


## Aggie's doormat, and the sign for it. The sign has a second sign.
func _mat(at: Vector3) -> void:
	BShiftProps.mat(self, at, 1.25)
	for row: int in 2:
		_sign(SticksCase.line("sign_boots"), at + Vector3(0, 1.25 - row * 0.36, -0.665), 0.0034, INK)


## Juniper's table: its rug and stools clear the floor hatch, and Wendell has room to stand at the party.
func _table_at() -> Vector3:
	return _spot("juniper") + Vector3(1.6, 0, 0.62)


func _table(at: Vector3) -> void:
	BShiftProps.table(self, at, [Vector3(-0.85, 0, 0.35), Vector3(0.1, 0, 0.95), Vector3(0.85, 0, -0.35)])
	# Lunch, for the farm that said it had brought some.
	_lunch.name = "LunchBox"
	_lunch.position = at + Vector3(0.1, 0.57, 0.08)
	add_child(_lunch)
	RoundKit.node(_lunch, "Tin", "shift_lunch", Art.lunch, Vector3.UP * 0.1)
	RoundKit.node(_lunch, "Handle", "shift_handle", Art.handle, Vector3.UP * 0.23)


func _ladder(at: Vector3) -> void:
	BShiftProps.ladder(self, WALL_M, Vector3(LEFT_X + 0.25, 0, at.z))


## A string of bulbs from rib to rib, and the light they give. Everything stays readable in both looks.
func _lamps() -> void:
	# One string over the cards and one over the lockers. The sign over the tunnel stays clear.
	BShiftProps.bulbs(self, "cards", [Vector3(LEFT_X + 0.75, 3.36, RIBS_Z[0]), _hook(0)])
	BShiftProps.bulbs(self, "lockers", [_hook(1), _hook(2), _hook(3)])
	for x: float in [-6.0, 0.0, 6.0]:
		var at := Vector3(x, 2.9, -1.2)
		var light := OmniLight3D.new()
		light.position = at
		light.light_color = LAMP
		light.light_energy = 1.6
		light.omni_range = 7.5
		add_child(light)


## The cut end of a rib on the back wall.
static func _hook(rib: int) -> Vector3:
	return Vector3(RIBS_X[rib], 3.36, BACK_Z + 0.75)


func _birthday() -> void:
	var door: Vector3 = _scene.area.cell_to_world(BShift.DOWN) + Vector3(0.25, 0.03, 0.38)
	RoundKit.node(self, "Steps", "deep_steps", func(k: RoundKit) -> void:
		k.box(Vector3(1.28, 0.06, 1.04), DARK, Vector3.ZERO)
		for i: int in 4:
			k.rod(Vector3(-0.47, 0.05, i * 0.24 - 0.36), Vector3(0.47, 0.05, i * 0.24 - 0.36), 0.04, YELLOW), door)
	_lock = RoundKit.node(self, "Padlock", "deep_lock", func(k: RoundKit) -> void:
		k.box(Vector3(1.31, 0.09, 1.1), BShiftProps.GREEN, Vector3.UP * 0.13)
		k.ring(0.16, 0.04, CREAM, Vector3.UP * 0.46, Vector3(90, 0, 0))
		k.box(Vector3(0.49, 0.32, 0.2), YELLOW, Vector3.UP * 0.33)
		k.ball(Vector3(0.11, 0.16, 0.05), DARK, Vector3(0, 0.33, 0.1)), door)
	_flags = RoundKit.node(self, "Bunting", "birthday_flags", Art.bunting)
	_kept.name = "BirthdayShelf"
	add_child(_kept)
	RoundKit.node(_kept, "Presents", "birthday_gifts", _gifts, _table_at() + Vector3.UP * 0.565)
	for i: int in 2:
		var at := Vector3(2.4 + i * 1.62, 2.82, -3.45)
		RoundKit.node(_kept, "Clock", "birthday_face", Art.clock, at)
		var label: Label3D = _sign(DeepLockers.line("shift" if i == 0 else "birthdays"), at + Vector3(0, -0.52, 0.13), 0.0028, CREAM)
		label.reparent(_kept, false)
		for hand: int in 2:
			_hands.append(RoundKit.node(_kept, "Hand", "hour" + str(hand), Art.hand.bind(hand), at + Vector3(0, 0, 0.15)))


static func _gifts(k: RoundKit) -> void:
	Art.gifts(k)


## The strip of wall between the tunnel arch and the pipe. No new interaction on the floor.
func _marks() -> void:
	var at := Vector3(-0.22, 0, BACK_Z + 0.1)
	RoundKit.node(self, "BirthdayMarks", "shift_marks", func(k: RoundKit) -> void:
		k.box(Vector3(0.5, 0.046, 1.74), CREAM, Vector3(0, 1.09, 0), Vector3(90, 0, 0), 0.04, 0.01)
		for y: float in [0.28, 1.9]:
			k.ball(Vector3.ONE * 0.036, BShiftProps.WOOD, Vector3(0, y, 0.023))
		var earlier := int(RulerQuest.tune().age) - 1
		for i: int in earlier:
			var y := 0.73 + 0.87 * (1.0 - pow(1.0 - i / float(earlier), 1.55))
			var x := 0.038 * (i % 3) - 0.18
			k.rod(Vector3(x, y, 0.025), Vector3(x + 0.14, y + sin(i) * 0.012, 0.025), 0.006, INK, 6)
			if i in [1, 5, 9]:
				_bird(k, Vector3(0.06, y, 0.026), [BShiftProps.BLUE, BShiftProps.GREEN_DARK, BShiftProps.TERRACOTTA][i % 3])
		k.square_box(Vector3(0.22, 0.01, 0.004), INK, Vector3(-0.09, RulerQuest.shown_cm() / 100, 0.026)), at)
	_correction = RoundKit.node(self, "NewMark", "shift_corrected", func(k: RoundKit) -> void:
		k.square_box(Vector3(0.24, 0.012, 0.004), BShiftProps.ROCK, Vector3(-0.08, 0, 0.027))
		_bird(k, Vector3(0.12, 0, 0.027), BShiftProps.BLUE), at + Vector3.UP * RulerQuest.height_cm() / 100)
	_card = _box(at + Vector3(-0.05, 1.78, 0.032), Vector3(0.35, 0.1, 0.01), YELLOW)
	var note := _sign(RulerQuest.line("note"), _card.position + Vector3.UP * 0.002 + Vector3.BACK * 0.007, 0.00068, INK)
	note.reparent(_card)
	_ruler = RoundKit.node(self, "WornRuler", "shift_ruler", func(k: RoundKit) -> void:
		var d := RulerQuest.tune()
		var length: float = d.length_cm / 100 - d.worn_mm / 1000
		k.box(Vector3(0.055, 0.02, length), YELLOW, Vector3.ZERO, Vector3(90, 0, 0), 0.016, 0.004)
		for cm: int in range(1, int(d.length_cm) + 1):
			var y: float = cm / 100.0 - d.worn_mm / 1000.0 - length / 2
			k.square_box(Vector3(0.03 if cm % 5 == 0 else 0.015, 0.002, 0.002), INK, Vector3(-0.01, y, 0.011)))
	var data := RulerQuest.tune()
	var start: float = (data.start_cm - data.length_cm / 2) / 100 - data.worn_mm / 2000
	RoundKit.node(_ruler, "Start", "shift_start", func(k: RoundKit) -> void:
		k.square_box(Vector3(0.055, 0.007, 0.003), BShiftProps.ROCK), Vector3(0, start, 0.014))


static func _bird(k: RoundKit, at: Vector3, ink: Color) -> void:
	k.ball(Vector3(0.098, 0.069, 0.005), ink, at)
	k.ball(Vector3(0.061, 0.061, 0.005), ink, at + Vector3(0.034, 0.035, 0))
	k.ball(Vector3.ONE * 0.012, DARK, at + Vector3(0.044, 0.04, 0.004))
	k.rod(at + Vector3(0.058, 0.03, 0), at + Vector3(0.082, 0.026, 0), 0.009, YELLOW)
	k.rod(at, at + Vector3(-0.075, 0.035, 0), 0.012, ink)
