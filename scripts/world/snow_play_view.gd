class_name SnowPlayView
extends Node3D

signal line(words: String)
signal build(slot: int)
const SNOW := Color("#f4fbff")
const ICE := Color("#84b5dc")
const INK := Color("#324465")
const ROSE := Color("#e94e71")
var _marks: Array[Dictionary] = []
var _clear: Dictionary[Vector2i, bool] = {}
var _ticket := 0
var _turn := 0
var _elapsed := 0.0
var _hearts := -1
var _waiting := false

func _ready() -> void:
	for changed: Signal in [GameState.snow_play_changed, GameState.terrain_changed, GameState.structures_changed, GameState.stone_changed, GameState.crops_changed]:
		changed.connect(refresh)
	GameState.farm_loaded.connect(_load_farm)
	CoopSession.late_answer.connect(_late)
	_load_farm()

func _load_farm() -> void:
	_turn += 1
	_ticket = 0
	_waiting = false
	_hearts = -1
	refresh()

func refresh() -> void:
	for child: Node in get_children():
		child.queue_free()
	_clear.clear()
	for cell: Vector2i in SnowPlay.cells():
		if SnowPlay.reserved(cell) and OldShapes.open(GameState, Vector2(cell * Terrain.CELL_M) + Vector2.ONE):
			_clear[cell] = true
	_marks.clear()
	var hearts := 0
	for who: String in GameState.snow_play:
		for a: Dictionary in GameState.snow_play[who].angels:
			if not SnowPlay.open(GameState, a.at):
				continue
			for other: Dictionary in _marks:
				var heart := SnowPlay.heart(a, other)
				if who != other.who and heart.is_finite():
					RoundKit.node(self, "Heart", "snow_heart", _heart, ForageView._ground(heart) + Vector3.UP * 0.31)
					hearts += int(GameState.local_player_id in [who, other.who])
			_marks.append(a.merged({"who": who}))
			var k := RoundKit.new()
			k.rod(Vector3.ZERO, Vector3.UP * 0.6, 0.023, INK)
			var tint := WalkerModel.suit_for(who, CoopSession.players)
			for i: int in 4:
				var high: float = [[4, 4, 4, 4], [4, 3, 2, 1], [4, 3, 3, 4], [1, 3, 4, 2]][a.seat][i] * 0.05
				k.box(Vector3(0.085, high, 0.06), tint, Vector3(i * 0.075 + 0.04, 0.49, 0))
			var flag := MeshInstance3D.new()
			flag.mesh = k.mesh()
			flag.position = ForageView._ground(a.at + Vector2(-0.52, 0.55).rotated(-a.yaw))
			add_child(flag)
	if _hearts >= 0 and hearts > _hearts:
		line.emit("Your snow angels are holding hands!")
	_hearts = hearts
	if _clear.is_empty():
		return
	_blanket()
	for slot: int in 3:
		var at: Vector2 = SnowPlay.STANDS[slot]
		if SnowPlay.open(GameState, at):
			var base := RoundKit.node(self, "Stand", "snow_stand", _stand, ForageView._ground(at))
			base.quaternion = Quaternion(Vector3.UP, ForageView.lean(at))

static func _stand(k: RoundKit) -> void:
	k.can(0.75, 0.68, 0.14, ICE, Vector3.UP * 0.15)
	k.can(0.62, 0.59, 0.06, SNOW, Vector3.UP * 0.23)
	for i: int in 8:
		k.ball(Vector3(0.12, 0.13, 0.12), SNOW, Vector3(0.65, 0.23, 0).rotated(Vector3.UP, TAU * i / 8), Vector3.ZERO, 6)

static func _heart(k: RoundKit) -> void:
	for side: int in [-1, 1]:
		k.ball(Vector3(0.24, 0.38, 0.16), ROSE, Vector3(side * 0.07, 0, 0), Vector3(0, 0, -side * 37))

# The arm and boot sweeps press the same mesh as the soft rim.
func _point(p: Vector2) -> Vector4:
	var d := p - SnowPlay.CENTER
	var edge := maxf(absf(d.x), absf(d.y)) + 0.07 * (sin(d.x * 5) + cos(d.y * 6))
	var height := 0.14 - 0.21 * smoothstep(3.55, 3.87, edge)
	for mound: Vector2 in [Vector2(-3.3, 2), Vector2(3.2, 3.1), Vector2(3.4, -1)]:
		height += 0.24 * (1 - smoothstep(0, 0.63, d.distance_to(mound)))
	var sink := 0.0
	for a: Dictionary in _marks:
		if p.distance_squared_to(a.at) > 1:
			continue
		var q: Vector2 = (p - a.at).rotated(a.yaw)
		q.x = absf(q.x)
		var wing := ((q - Vector2(0.19, 0.11)) / Vector2(0.71, 0.51)).length()
		var boots := maxf(absf(q.x - 0.26) / 0.29, absf(q.y + 0.51) / 0.27)
		var body := (q / Vector2(0.25, 0.53)).length()
		var head := q.distance_to(Vector2(0, 0.62)) / 0.26
		sink = 1 - smoothstep(0.69, 1.04, minf(minf(wing, boots), minf(body, head)))
	var v := ForageView._ground(p)
	return Vector4(v.x, v.y + lerpf(height, 0.025, sink), v.z, sink)

func _blanket() -> void:
	var st := UmbraCamp._begin()
	var prev: Array[Vector4] = []
	for z: int in 65:
		var row: Array[Vector4] = []
		for x: int in 65:
			var at := SnowPlay.PATCH.position + Vector2(x, z) / 8
			row.append(_point(at))
			if x == 0 or z == 0 or Terrain.cell_at(at - Vector2.ONE * 0.06) not in _clear:
				continue
			for p: Vector4 in [prev[x-1], prev[x], row[x], prev[x-1], row[x], row[x-1]]:
				st.set_color(SNOW.lerp(ICE, p.w))
				st.add_vertex(Vector3(p.x, p.y, p.z))
		prev = row
	st.index()
	UmbraCamp._finish(self, st, "SoftSnow")

func target() -> Dictionary:
	var who := GameState.local_player_id
	var p := ClaimCase.foot_of(GameState, who)
	if not SnowPlay.PATCH.grow(1).has_point(p) or _waiting or _ticket != 0 or who in CoopWalkers.rolling:
		return {}
	var slot := -1
	var best := 1.6
	var first := 6
	for i: int in 3:
		var b := SnowPlay.friend(GameState.snow_play, i)
		first = mini(first, b.day + 5 - GameClock.get_day_index() if b else 0)
		var gap := p.distance_to(SnowPlay.STANDS[i])
		if gap <= best:
			slot = i
			best = gap
	var at: Vector2 = p if slot < 0 else SnowPlay.STANDS[slot]
	if Terrain.cell_at(at) not in _clear:
		return {}
	var words := "Make a snow angel"
	var reason := ""
	if slot >= 0:
		var b := SnowPlay.friend(GameState.snow_play, slot)
		words = "Build a snow friend"
		if b:
			reason = "Made by %s" % CoopUI.player_name(b.who)
			if first > 0:
				reason += ". Free tomorrow." if first == 1 else ". Next stand in %d days." % first
			if b.who == who:
				words = "Take yours down" + (". " + reason.get_slice(". ", 1) if first > 0 else "")
				reason = ""
	else:
		reason = SnowPlay.problem(GameState.snow_play, who, p)
		for a: Dictionary in _marks:
			if p.distance_to(a.at) < SnowPlay.RADIUS:
				reason = "Snow angel by %s" % CoopUI.player_name(a.who)
	return {"at": ForageView._ground(at), "action": &"interact", "verb": words if reason == "" else reason, "snow": slot, "reason": reason}

func use(target_row: Dictionary) -> void:
	if target_row.reason != "":
		line.emit(target_row.reason)
		return
	var slot: int = target_row.snow
	var b := SnowPlay.friend(GameState.snow_play, slot)
	if slot >= 0 and b.is_empty():
		build.emit(slot)
		return
	_turn += 1
	var run := _turn
	_waiting = true
	var answer: Dictionary
	if slot >= 0:
		answer = await FarmCommands.request(&"snow_remove", [slot, b.day, b.number])
	else:
		answer = await FarmCommands.request(&"snow_start", [-1, GameClock.get_day_index(), "", 0])
	if run != _turn:
		if answer.has("ticket"):
			FarmCommands.request(&"snow_cancel", [answer.ticket])
		return
	_waiting = false
	if not answer.ok:
		line.emit(answer.reason)
	elif slot < 0:
		_ticket = answer.ticket
		_elapsed = 0

func _input(event: InputEvent) -> void:
	if (_ticket or _waiting) and not PlaytestNotes.is_typing() and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_stop()

func _stop() -> void:
	_turn += 1
	_waiting = false
	if _ticket:
		FarmCommands.request(&"snow_cancel", [_ticket])
		_ticket = 0

func _process(delta: float) -> void:
	if not _ticket or _waiting:
		return
	if GameState.local_player_id not in CoopWalkers.angels:
		_stop()
		return
	_elapsed += delta
	if _elapsed >= 3:
		_waiting = true
		var run := _turn
		var answer: Dictionary = await FarmCommands.request(&"snow_finish", [_ticket, 0])
		if run == _turn:
			_ticket = 0
			_waiting = false
			if not answer.ok:
				line.emit(answer.reason)

func _late(action: StringName, args: Array, reply: Variant) -> void:
	if action == &"snow_start" and args[0] == -1 and reply is Dictionary and reply.ok:
		FarmCommands.request(&"snow_cancel", [reply.ticket])
