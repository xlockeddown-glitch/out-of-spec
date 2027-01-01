class_name BirdPipe
extends Node3D
## The hall fan, its pipe along the front of B Shift and the tea pump at the far end (slice 1197).
## It is always there. The two places to use it from open with Juniper's quest, and the pipe stays
## open afterwards, when a drip sings on a peach tin in the evening. Sizes are [PLACEHOLDER].

const FRONT_Z := 3.8
const FAN_AT := Vector3(-3.0, 0, FRONT_Z)
const SWITCH_AT := Vector3(-1.55, 0, FRONT_Z + 0.02)
const PIPE_Y := 0.42
const FIRST_X := -0.6
const STEP_X := 1.4
const PUMP_AT := Vector3(6.35, 0, FRONT_Z)
## Where Wendell stands while he holds the switch.
const HELPER_AT := Vector3(-1.05, 0, 3.2)
const SPIN := 7.0
## From a thing in this room toward its camera.
const TO_CAMERA := Vector3(0.58, 0.57, 0.58)
## Where the drop hangs on the small water line, and where it lands on the tin, over the tin's foot.
const DROP_Y := 0.48
const TIN_Y := 0.22
const CHIRP: AudioStream = preload("res://assets/sounds/daily_chirp.wav")
const CHIRP_DB := -20.0
## How long to wait before letting go of the switch is said again.
const AGAIN_S := 0.5

var switch_click: Clickable
var pipe_click: Clickable
## Whether this player has the switch, as the host last answered, and the page they hold it from.
var holding := false
var page: Node
var _asked_s := 0.0
var _scene: WalkAreaScene
var _blades: MeshInstance3D
var _lever: MeshInstance3D
var _tin: Node3D
var _drop: MeshInstance3D
var _note: MeshInstance3D
var _tag: Label3D
var _audio := AudioStreamPlayer.new()
var _turn := SPIN
var _drip := 0.0
var _rang := false


static func plate_x(place: int) -> float:
	return FIRST_X + STEP_X * place


func build(scene: WalkAreaScene) -> void:
	name = "BirdPipe"
	_scene = scene
	RoundKit.node(self, "Fan", "bird_fan", _fan, FAN_AT)
	_blades = RoundKit.node(self, "Blades", "bird_blades", _fan_blades, FAN_AT + Vector3(0, 0.62, 0.0))
	RoundKit.node(self, "Pipe", "bird_pipe", _pipe, Vector3(0, PIPE_Y, FRONT_Z))
	RoundKit.node(self, "Pump", "bird_pump", _pump, PUMP_AT)
	RoundKit.node(self, "SwitchPost", "bird_switch", _switch, SWITCH_AT)
	_lever = RoundKit.node(self, "Lever", "bird_lever", func(k: RoundKit) -> void:
		k.rod(Vector3.ZERO, Vector3(0, 0.05, -0.2), 0.03, BShiftProps.STEEL, 8)
		k.ball(Vector3.ONE * 0.12, BShiftProps.TERRACOTTA, Vector3(0, 0.05, -0.22)), SWITCH_AT + Vector3(0, 0.86, -0.06))
	for place: int in BirdWallQuest.PLACES:
		_letter(str(place + 1), Vector3(plate_x(place), PIPE_Y, FRONT_Z) + TO_CAMERA * 0.34, 0.0045, BShiftRoom.INK)
	_build_tin()
	_audio.stream = CHIRP
	_audio.volume_db = CHIRP_DB
	add_child(_audio)
	var cells := scene.area
	switch_click = scene._click(cells.cell_to_world(BirdWallQuest.SWITCH_CELL), "", _visit.bind("switch"), "b_shift:bird_switch")
	pipe_click = scene._click(cells.cell_to_world(BirdWallQuest.PIPE_CELL), "", _visit.bind("pipe"), "b_shift:bird_pipe")
	FarmCommands.answered.connect(_answered)
	refresh()


func _visit(station: String) -> void:
	var click := switch_click if station == "switch" else pipe_click
	if click.enabled and _scene._near(click.position):
		BirdWallQuest.open(_scene, station)


func _row() -> Dictionary:
	return GameState.side_state[BirdWallQuest.ID]


func refresh() -> void:
	var stage: String = _row().stage
	var open := BirdWallQuest.offered(GameState) and stage != ""
	for click: Clickable in [switch_click, pipe_click]:
		click.enabled = open if click == switch_click else open or stage == "kept"
		click.collision_layer = 8 if click.enabled else 0
		click.hint = "[%s] %s" % [Controls.prompt(&"interact"), BirdWallQuest.line("use_switch" if click == switch_click else "use_pipe")]
	_tin.visible = stage in ["found", "kept"]
	_tag.visible = stage == "kept"
	if stage == "kept":
		_tag.text = BirdWallQuest.line("name_" + _row().pick)
	_scene._hint_dirty = true


## Wendell holds the switch until the bird is found.
func wendell_helps() -> bool:
	return _row().stage == "fan" and _row().found & (1 << BirdWallQuest.WENDELL) != 0


func _somebody_holds() -> bool:
	return _row().stage == "fan" and _row().found & (1 << BirdWallQuest.PLAYER) != 0


func is_down() -> bool:
	return wendell_helps() or _somebody_holds()


func _answered(action: StringName, arguments: Array, answer: Variant) -> void:
	if action == &"side_step" and arguments[0] == BirdWallQuest.ID and (answer.ok or arguments[1] == "serve" or not _somebody_holds()):
		holding = arguments[1] == "serve" and answer.ok
		_asked_s = 0.0


## The switch is on a spring, so closing the page lets go of it. The host may still be busy with the last
## request, or the page may have closed before the answer came, so this is said until the host has heard it.
func _let_go(delta: float) -> void:
	_asked_s = maxf(_asked_s - delta, 0.0)
	if holding and _asked_s <= 0.0 and (not is_instance_valid(page) or page.is_queued_for_deletion()):
		_asked_s = AGAIN_S
		FarmCommands.request(&"side_step", [BirdWallQuest.ID, "open"])


func sings() -> bool:
	return _row().stage == "kept" and BirdWallQuest.evening(GameClock.get_hour())


func _process(delta: float) -> void:
	_let_go(delta)
	var down := is_down()
	_lever.rotation.x = lerpf(_lever.rotation.x, -0.75 if down else 0.25, 1.0 - exp(-12.0 * delta))
	var calm := GameSettings.reduced_effects()
	_turn = move_toward(_turn, 0.0 if down or sings() else SPIN, delta * 9.0)
	if not calm:
		_blades.rotation.z += _turn * delta
	var dripping: bool = _tin.visible and (sings() or _row().stage == "found")
	_drop.visible = dripping and not calm
	_note.visible = dripping and calm
	if not dripping:
		return
	_drip += delta
	var every: float = BirdWallQuest.tune().drip_s
	if _drip >= every:
		_drip = fmod(_drip, every)
		_rang = false
	# The drop hangs, falls on the tin and the note goes up.
	var fall := clampf((_drip - every + 0.9) / 0.35, 0.0, 1.0)
	_drop.position.y = lerpf(DROP_Y, TIN_Y, fall * fall)
	_drop.scale = Vector3.ONE * clampf(_drip / (every - 0.9), 0.15, 1.0) if fall < 1.0 else Vector3.ZERO
	if fall >= 1.0 and not _rang:
		_rang = true
		if sings():
			_audio.play()
	if not calm:
		_note.visible = fall >= 1.0
		_note.position.y = 0.95 + (_drip - every + 0.55) * 0.5


func _letter(text: String, at: Vector3, pixel: float, tint: Color, parent: Node3D = self) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font_size = 64
	label.pixel_size = pixel
	label.outline_size = 0
	label.modulate = tint
	label.position = at
	label.rotation_degrees = Vector3(-35, 45, 0)
	label.no_depth_test = false
	parent.add_child(label)
	return label


func _build_tin() -> void:
	_tin = Node3D.new()
	_tin.name = "Tin"
	_tin.position = Vector3(plate_x(int(BirdWallQuest.tune().bird_at) - 1) + 0.52, PIPE_Y + 0.13, FRONT_Z)
	add_child(_tin)
	RoundKit.node(_tin, "PeachTin", "bird_tin", func(k: RoundKit) -> void:
		k.ring(0.22, 0.045, BShiftProps.GREEN_DARK, Vector3(0, 0.05, 0))
		k.can(0.17, 0.17, 0.2, BShiftProps.MUSTARD)
		k.ring(0.17, 0.018, BShiftProps.STEEL, Vector3(0, 0.2, 0))
		k.can(0.155, 0.155, 0.01, BShiftProps.STEEL, Vector3(0, 0.195, 0))
		k.ball(Vector3(0.13, 0.12, 0.05), BShiftProps.TERRACOTTA, Vector3(0.1, 0.1, 0.13), Vector3(0, 40, 0))
		k.leaf(0.08, 0.04, BShiftProps.LEAF, Vector3(0.11, 0.17, 0.14))
		# A small water line goes over the tin. Its joint is where the drip comes from.
		k.rod(Vector3(0, -0.1, -0.34), Vector3(0, 0.5, -0.34), 0.035, BShiftProps.TERRACOTTA, 10)
		k.ball(Vector3.ONE * 0.09, BShiftProps.TERRACOTTA, Vector3(0, 0.55, -0.32))
		k.rod(Vector3(0, 0.56, -0.32), Vector3(0, 0.56, 0), 0.035, BShiftProps.TERRACOTTA, 10)
		k.ball(Vector3(0.1, 0.11, 0.1), BShiftProps.CREAM, Vector3(0, 0.55, 0)))
	_drop = RoundKit.node(_tin, "Drop", "bird_drop", func(k: RoundKit) -> void:
		k.ball(Vector3(0.09, 0.12, 0.09), BShiftProps.BLUE), Vector3(0, DROP_Y, 0))
	# A modelled music note, because the game's fonts have no sign for one. It faces the camera.
	_note = RoundKit.node(_tin, "Note", "bird_note", func(k: RoundKit) -> void:
		k.ball(Vector3(0.13, 0.1, 0.07), BShiftRoom.YELLOW, Vector3(-0.05, -0.11, 0), Vector3(0, 0, 20))
		k.rod(Vector3(0.005, -0.1, 0), Vector3(0.005, 0.14, 0), 0.014, BShiftRoom.YELLOW, 8)
		k.tube([Vector3(0.005, 0.14, 0), Vector3(0.06, 0.08, 0), Vector3(0.1, 0.05, 0), Vector3(0.09, -0.01, 0)] as Array[Vector3], 0.02, BShiftRoom.YELLOW, 8), Vector3(0.1, 0.95, 0))
	_note.rotation_degrees = Vector3(-35, 45, 0)
	_tag = _letter("", Vector3(0, -0.13, 0) + TO_CAMERA * 0.36, 0.003, BShiftRoom.CREAM, _tin)
	_tag.outline_size = 14
	_tag.outline_modulate = BShiftRoom.INK


## A fat round drum with a cage in front, on two stubby feet.
static func _fan(k: RoundKit) -> void:
	k.can(0.6, 0.6, 0.42, BShiftProps.GREEN, Vector3(0, 0.62, -0.21), Vector3(90, 0, 0), 24, 0.08)
	k.can(0.5, 0.5, 0.03, BShiftProps.STEEL_DARK, Vector3(0, 0.62, 0.2), Vector3(90, 0, 0), 24)
	k.ring(0.56, 0.06, BShiftProps.CREAM, Vector3(0, 0.62, -0.2), Vector3(90, 0, 0), 28)
	k.ring(0.56, 0.06, BShiftProps.CREAM, Vector3(0, 0.62, 0.2), Vector3(90, 0, 0), 28)
	for side: float in [-0.34, 0.34]:
		k.box(Vector3(0.24, 0.16, 0.5), BShiftProps.GREEN_DARK, Vector3(side, 0.08, 0), Vector3.ZERO, 0.06, 0.03)


## Four soft paddles in front of the dark face of the drum.
static func _fan_blades(k: RoundKit) -> void:
	for i: int in 4:
		var turn := Vector3(0, 0, i * 90.0)
		var way := Vector3.RIGHT.rotated(Vector3.BACK, deg_to_rad(turn.z))
		k.ball(Vector3(0.44, 0.2, 0.05), BShiftProps.MUSTARD, way * 0.27 + Vector3(0, 0, 0.27), turn)
	k.ball(Vector3.ONE * 0.17, BShiftProps.TERRACOTTA, Vector3(0, 0, 0.29))


static func _pipe(k: RoundKit) -> void:
	var from := Vector3(FAN_AT.x + 0.5, 0, 0)
	var to := Vector3(PUMP_AT.x - 0.3, 0, 0)
	k.rod(from, to, 0.17, BShiftProps.STEEL, 16)
	for place: int in BirdWallQuest.PLACES:
		var at := Vector3(plate_x(place), 0, 0)
		k.rod(at + Vector3(-0.3, 0, 0), at + Vector3(0.3, 0, 0), 0.2, BShiftProps.CREAM, 16)
		for side: float in [-0.34, 0.34]:
			k.rod(at + Vector3(side - 0.035, 0, 0), at + Vector3(side + 0.035, 0, 0), 0.215, BShiftProps.GREEN_DARK, 16)
		k.box(Vector3(0.14, 0.34, 0.2), BShiftProps.WOOD_DARK, at + Vector3(0.7, -0.26, 0), Vector3.ZERO, 0.04, 0.02)


static func _pump(k: RoundKit) -> void:
	k.can(0.34, 0.3, 0.62, BShiftProps.TERRACOTTA, Vector3(0, 0.02, 0), Vector3.ZERO, 20, 0.08)
	k.ball(Vector3(0.6, 0.3, 0.6), BShiftProps.TERRACOTTA, Vector3(0, 0.64, 0))
	k.can(0.1, 0.1, 0.14, BShiftProps.CREAM, Vector3(0, 0.77, 0))
	k.ring(0.13, 0.035, BShiftProps.MUSTARD, Vector3(0, 0.93, 0))
	k.ring(0.34, 0.04, BShiftProps.CREAM, Vector3(0, 0.12, 0))


static func _switch(k: RoundKit) -> void:
	k.can(0.16, 0.12, 0.08, BShiftProps.GREEN_DARK)
	k.rod(Vector3(0, 0.06, 0), Vector3(0, 0.78, 0), 0.05, BShiftProps.STEEL_DARK, 10)
	k.box(Vector3(0.28, 0.3, 0.16), BShiftProps.CREAM, Vector3(0, 0.86, 0), Vector3.ZERO, 0.06, 0.03)
