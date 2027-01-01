class_name PicnicSpot
extends Node3D
## The picnic spot on the canyon floor, a station project (StationProjects). While its awning goes up, each
## corner follows the knocks on its peg. Nothing of it is solid, like everything else on the canyon floor.

const PROJECT: String = StationProjects.PICNIC_SPOT
const CLEAR_M: float = 3.6
const PART_AT := Vector3(0.0, 0.0, 3.0)
const TURN: float = 45.0
const SWING_S: float = 0.32
const WHOLE_PIE: int = 8

signal said(text: String)

var _shown: Array = []
var _knocks: Array = []
var _slices: int = -1
var _mine: bool = false
var _swing_s: float = 0.0
var _place: Node3D
var _plates: Node3D
var _mallet: Node3D
var _pegs: Array[Node3D] = []
var _awning: Node3D


func _init() -> void:
	name = "PicnicSpot"
	rotation_degrees.y = TURN


func _ready() -> void:
	GameState.gem_pouch_changed.connect(refresh)
	GameState.project_hold_changed.connect(refresh)
	GameState.farm_loaded.connect(refresh)
	GameClock.day_started.connect(_on_day)
	GameClock.guest_time_shown.connect(refresh)
	set_process(false)
	refresh()


func _on_day(_day: int) -> void:
	refresh()


func refresh() -> void:
	var now: Array = [StationProjects.built(GameState, PROJECT), ProjectPart.state(GameState, PROJECT), pegs_out()]
	if now != _shown:
		_shown = now
		_draw(now[0], now[1])
	if now[2]:
		_hit()
	_serve(StationProjects.today(GameState, PROJECT).size())
	var mine: bool = StationProjects.holds(GameState, GameState.local_player_id, PROJECT)
	if _mine and not mine and StationProjects.dropped_text(GameState, PROJECT) != "":
		said.emit(StationProjects.dropped_text(GameState, PROJECT))
	_mine = mine


## Whether the cloth is here and waits for its pegs.
static func pegs_out() -> bool:
	return StationProjects.is_ready(GameState, PROJECT) and StationProjects.act_now(GameState) == StationProjects.PEGS


## Where peg `i` is, seen from this node.
static func _peg_at(i: int) -> Vector2:
	return StationProjects.peg_spots()[i].rotated(deg_to_rad(TURN))


func _draw(built: int, part: Array) -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_pegs.clear()
	_knocks = []
	_slices = -1
	_plates = null
	_mallet = null
	_awning = null
	_swing_s = 0.0
	_place = PicnicSpotLook.build(built)
	add_child(_place)
	if built > 0:
		add_child(TunnelLook.label("PICNIC SPOT", Vector3(0, 3.1, -1.9)))
	if built > 1 or pegs_out():
		var all: Array = StationProjects.knocks(GameState, PROJECT).duplicate()
		if built > 1:
			all.fill(int(StationProjects.number(StationProjects.PEGS, "knocks")))
		_stretch(all)
	if not part.is_empty():
		var lifted: Node3D = ProjectPart.build(PROJECT, part[0], part[1])
		lifted.position = PART_AT
		add_child(lifted)


func _stretch(knocks: Array) -> void:
	for i: int in knocks.size():
		if i < _pegs.size() and int(_knocks[i]) == int(knocks[i]):
			continue
		if i < _pegs.size():
			_pegs[i].queue_free()
		else:
			_pegs.append(null)
		_pegs[i] = PicnicSpotLook.peg(_place, i, int(knocks[i]), _peg_at(i))
	if _awning != null:
		_awning.queue_free()
	_awning = PicnicSpotLook.awning(_place, knocks)
	_knocks = knocks.duplicate()


## A knock landed: the mallet swings at that peg, and its corner comes up.
func _hit() -> void:
	var knocks: Array = StationProjects.knocks(GameState, PROJECT)
	if knocks == _knocks:
		return
	for i: int in knocks.size():
		if int(knocks[i]) > int(_knocks[i]):
			if _mallet == null:
				_mallet = RoundKit.node(_place, "Mallet", "picnic_mallet", PicnicSpotLook.mallet)
			var at: Vector2 = _peg_at(i)
			_mallet.position = Vector3(at.x, 0.3 + PicnicSpotLook.PEG_UP_M * (1.0 - int(knocks[i]) / StationProjects.number(StationProjects.PEGS, "knocks")), at.y)
			_swing_s = SWING_S
			set_process(true)
	_stretch(knocks)


func _process(delta: float) -> void:
	_swing_s = maxf(_swing_s - delta, 0.0)
	if _mallet == null or _swing_s <= 0.0:
		if _mallet != null:
			_mallet.queue_free()
			_mallet = null
		set_process(false)
		return
	_mallet.rotation_degrees.z = -75.0 * sin(PI * _swing_s / SWING_S)


## The pie gets a slice shorter, and a plate more stands on the table, for everyone who has been today.
func _serve(slices: int) -> void:
	if slices == _slices or _shown[0] < StationProjects.stages(PROJECT).size():
		return
	_slices = slices
	if _plates != null:
		_plates.queue_free()
	_plates = Node3D.new()
	_plates.name = "Plates"
	_place.add_child(_plates)
	var left: int = maxi(WHOLE_PIE - slices, 1)
	RoundKit.node(_plates, "Pie", "picnic_pie_%d" % left, PicnicSpotLook.pie.bind(left), PicnicSpotLook.TABLE + Vector3(0.32, PicnicSpotLook.TOP_Y + 0.03, -0.05))
	for i: int in slices:
		PicnicSpotLook.slice(_plates, i)
