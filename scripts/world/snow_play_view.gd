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
var _stands: Array[int] = []
var _ticket := 0
var _removing := false
var _turn := 0
var _elapsed := 0.0
var _hearts := -1
var _waiting := false
# What the host never answered in time: its late refusal is still told.
var _lost: Array = []

func _ready() -> void:
	for changed: Signal in [GameState.structures_changed, GameState.stone_changed, GameState.crops_changed]:
		changed.connect(_check_cells)
	GameState.terrain_changed.connect(refresh)
	GameState.snow_play_changed.connect(refresh)
	GameState.farm_loaded.connect(_load_farm)
	CoopSession.late_answer.connect(_late)
	_load_farm()

func _load_farm() -> void:
	_turn += 1
	_ticket = 0
	_waiting = false
	_lost.clear()
	_hearts = -1
	refresh()

# Planting elsewhere on the farm need not rebuild the whole blanket.
func _check_cells() -> void:
	if _open_cells() != _clear:
		refresh()

func _open_cells() -> Dictionary[Vector2i, bool]:
	var cells: Dictionary[Vector2i, bool] = {}
	for cell: Vector2i in SnowPlay.cells():
		if SnowPlay.reserved(cell) and OldShapes.open(GameState, Vector2(cell * Terrain.CELL_M) + Vector2.ONE):
			cells[cell] = true
	return cells

func refresh() -> void:
	for child: Node in get_children():
		child.queue_free()
	_clear = _open_cells()
	_stands.clear()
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
			_stands.append(slot)
			var base := RoundKit.node(self, "Stand", "snow_stand", _stand, ForageView._ground(at))
			base.quaternion = Quaternion(Vector3.UP, ForageView.lean(at))
			var b := SnowPlay.friend(GameState.snow_play, slot)
			if b:
				var age: int = GameClock.get_day_index() - b.day
				var pal := MeshInstance3D.new()
				pal.mesh = friend_mesh(b.style, b.lean, age == 0 and b.bird)
				pal.position.y = 0.26
				pal.rotation.y = 0.56
				if age == 4:
					pal.scale.y = 0.71
				base.add_child(pal)

static func _stand(k: RoundKit) -> void:
	k.can(0.75, 0.68, 0.14, ICE, Vector3.UP * 0.08)
	k.can(0.62, 0.59, 0.06, SNOW, Vector3.UP * 0.2)
	for i: int in 8:
		k.ball(Vector3(0.12, 0.13, 0.12), SNOW, Vector3(0.65, 0.23, 0).rotated(Vector3.UP, TAU * i / 8), Vector3.ZERO, 6)

static func _heart(k: RoundKit) -> void:
	for side: int in [-1, 1]:
		k.ball(Vector3(0.24, 0.38, 0.16), ROSE, Vector3(side * 0.07, 0, 0), Vector3(0, 0, -side * 37))

# The arm and boot sweeps press the same mesh as the soft rim.
func _point(p: Vector2) -> Vector4:
	var d := p - SnowPlay.CENTER
	var edge := (d.abs() - Vector2.ONE * 2.92).max(Vector2.ZERO).length() + 2.92 + 0.095 * (sin(d.x * 4) + cos(d.y * 5))
	var height := 0.14 - 0.21 * smoothstep(3.42, 3.83, edge)
	for mound: Vector2 in [Vector2(-3.3, 2), Vector2(3.2, 3.1), Vector2(3.4, -1)]:
		height += 0.28 * (1 - smoothstep(0, 0.71, d.distance_to(mound))) * (1 - smoothstep(3.45, 3.8, edge))
	var sink := 0.0
	for a: Dictionary in _marks:
		if p.distance_squared_to(a.at) > 1:
			continue
		var q: Vector2 = (p - a.at).rotated(a.yaw)
		q.x = absf(q.x)
		# Rounded fans leave a slim waist and a gap between the boots.
		var wing := maxf(q.distance_to(Vector2(0.14, 0.12)) - 0.74, absf(q.y - 0.12) - 0.5 * q.x)
		var boots := (q - Vector2(0.25, -0.51)).rotated(-0.46)
		var legs := ((boots / Vector2(0.15, 0.34)).length() - 1) * 0.15
		var body := ((q / Vector2(0.19, 0.44)).length() - 1) * 0.19
		var head := q.distance_to(Vector2(0, 0.65)) - 0.22
		sink = maxf(sink, 1 - smoothstep(-0.115, 0.073, minf(minf(wing, legs), minf(body, head))))
	var v := ForageView._ground(p)
	return Vector4(v.x, v.y + height - 0.115 * sink, v.z, maxf(sink, 0.45 * smoothstep(3.33, 3.8, edge)))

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
				st.set_color(Color("#d9edfc").lerp(Color("#4777ad"), p.w))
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
	for i: int in _stands:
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
			var wait := ""
			if first > 0:
				wait = ". Free tomorrow." if first == 1 else ". Next stand in %d days." % first
			reason += wait
			if b.who == who:
				words = "Take yours down" + wait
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
	_lost.clear()
	_removing = slot >= 0
	var action := &"snow_remove" if _removing else &"snow_start"
	var args: Array = [slot, b.day, b.number] if _removing else [-1, GameClock.get_day_index(), "", 0]
	var answer: Dictionary = await FarmCommands.request(action, args)
	if run != _turn:
		if answer.has("ticket"):
			FarmCommands.request(&"snow_cancel", [answer.ticket])
		return
	_waiting = false
	if not answer.ok:
		if slot < 0 and answer.reason == ZonePresence.NO_ANSWER:
			FarmCommands.request(&"snow_cancel", [0])
		_told(action, args, answer)
	elif slot < 0:
		_ticket = answer.ticket
		sound(get_parent(), preload("res://assets/sounds/farm_angel.wav"))
		_elapsed = 0

func _input(event: InputEvent) -> void:
	# With a panel open, Esc belongs to the panel.
	if (_ticket or _waiting) and not PlaytestNotes.is_typing() and not QuestsUI.other_panel_open(get_tree()) and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_stop()

func _stop() -> void:
	_turn += 1
	if _waiting:
		FarmCommands.cancel_wait()
	# A friend being taken down holds no turn on the host.
	if _ticket or not _removing:
		FarmCommands.request(&"snow_cancel", [_ticket])
	_waiting = false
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
		var args: Array = [_ticket, 0]
		var answer: Dictionary = await FarmCommands.request(&"snow_finish", args)
		if answer.ok:
			line.emit(angel_words(answer))
		if run == _turn:
			_ticket = 0
			_waiting = false
			if not answer.ok:
				_told(&"snow_finish", args, answer)

func _told(action: StringName, args: Array, answer: Dictionary) -> void:
	if answer.reason == FarmCommands.MAYBE_DONE_TEXT:
		_lost = [action, args]
	line.emit(answer.reason)

## What to tell the player once their angel is in the snow.
static func angel_words(reply: Variant) -> String:
	var got := Winnings.xp_words(reply)
	return "You made a snow angel. " + (got if got != "" else "Only the first one each day earns XP.")

func _late(action: StringName, args: Array, reply: Variant) -> void:
	if _lost != [action, args]:
		return
	_lost.clear()
	if reply is Dictionary:
		if not reply.ok:
			line.emit(reply.reason)
		elif action == &"snow_finish":
			line.emit(angel_words(reply))

static func sound(parent: Node, stream: AudioStream) -> void:
	var audio := AudioStreamPlayer.new()
	audio.stream = stream
	audio.volume_db = -15
	parent.add_child(audio)
	audio.finished.connect(audio.queue_free)
	audio.play()

static func friend_mesh(style: String, lean: bool = false, bird: bool = false) -> ArrayMesh:
	var k := RoundKit.new()
	var parts := style.split("/")
	var tall: float = {"Tall": 1.19, "Round": 0.91, "Tiny": 0.6}[parts[0]]
	var wide := 1.13 if parts[0] == "Round" else tall * 0.77
	var head := Vector3(0.21 if lean else 0.0, tall, 0)
	var peach := Color("#ff9858")
	var teal := Color("#249598")
	k.ball(Vector3(wide, tall, wide), SNOW, Vector3.UP * tall * 0.5)
	k.ball(Vector3(0.77, 0.72, 0.77), SNOW, head)
	k.ring(0.31, 0.08, teal, head - Vector3.UP * 0.23, Vector3(0, 0, -14 if lean else 0))
	k.ball(Vector3(0.13, 0.12, 0.26), peach, head + Vector3.BACK * 0.4)
	for side: int in [-1, 1]:
		var eye := head + Vector3(side * 0.145, 0.066, 0.349)
		k.ball(Vector3(0.081, 0.029 if parts[2] == "Sleepy" else 0.111, 0.06), INK, eye)
		k.ball(Vector3(0.11, 0.06, 0.064), ROSE.lightened(0.27), eye + Vector3(side * 0.08, -0.13, -0.058))
		if parts[3] != "None":
			var twig := parts[3] == "Twigs"
			var tint := Color("#98543a") if twig else INK
			var tip := Vector3(side * 0.72, tall * 0.79, 0.03)
			k.rod(Vector3(0, tall * 0.36, 0), tip, 0.04 if twig else 0.057, tint)
			if twig:
				k.rod(tip - Vector3(side * 0.14, 0.09, 0), tip + Vector3(-side * 0.14, 0.1, 0), 0.035, tint)
			else:
				k.ring(0.084, 0.036, tint, tip, Vector3(90, 0, 0), 10)
	var lip := head + Vector3(0, -0.128, 0.354)
	if parts[2] == "Smile":
		k.tube([lip + Vector3(-0.11, 0.04, 0), lip, lip + Vector3(0.11, 0.04, 0)], 0.022, INK)
	else:
		k.ball(Vector3(0.082, 0.102 if parts[2] == "Surprised" else 0.04, 0.05), INK, lip)
	var top := head + Vector3.UP * 0.35
	if parts[1] == "Knit cap":
		k.ball(Vector3(0.7, 0.52, 0.7), ROSE, top - Vector3.UP * 0.1)
		k.ring(0.32, 0.061, ROSE.lightened(0.32), top - Vector3.UP * 0.14)
		top.y += 0.22
		k.ball(Vector3.ONE * 0.18, SNOW, top)
	elif parts[1] != "None":
		var pot := parts[1] == "Flower pot"
		k.can(0.31, 0.225, 0.34, peach if pot else teal, top - Vector3.UP * 0.12)
		k.ring(0.305, 0.044, INK, top - Vector3.UP * 0.08)
		if not pot:
			k.tube([top + Vector3(-0.29, 0, 0), top + Vector3(0, -0.11, 0.36), top + Vector3(0.29, 0, 0)], 0.021, INK)
		top.y += 0.22
	if bird:
		top.y += 0.13
		k.ball(Vector3(0.36, 0.29, 0.28), peach, top)
		k.ball(Vector3(0.24, 0.17, 0.1), ROSE, top + Vector3(-0.06, 0, 0.11))
		k.ball(Vector3.ONE * 0.24, INK, top + Vector3(0.1, 0.11, 0))
		k.ball(Vector3.ONE * 0.052, SNOW, top + Vector3(0.14, 0.14, 0.1))
		k.ball(Vector3(0.13, 0.069, 0.08), peach, top + Vector3(0.23, 0.1, 0))
	return k.mesh()
