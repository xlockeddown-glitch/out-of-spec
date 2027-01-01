class_name RiverBoat
extends Node3D
## Rick's rowboat on the West River (slice 1212), with the two posts, the stopwatch and the board for the
## best time. Everybody sees the boat where the farm's clock says it is. Only the player who holds a boat
## in place or rows for fun moves it by hand, through RiverHud.

const HULL := Color("#ff7a4f")
const CREAM := Color("#fff0c0")
const WOOD := Color("#b9713f")
const PALE := Color("#e0a05c")
const TEAL := Color("#2f9d94")
const GOLD := Color("#ffd14f")
const INK := Color("#33405a")
const LONG_M: float = 1.9  # from the middle to the bow
const SIDE_M: float = 1.3  # how far toward the landing it lies when nobody is out
const JUMP_M: float = 3.0
const DRIVE: float = 0.45  # the share of a stroke with the blades in the water
const LAG_S: float = 0.7
const AGAIN_S: float = 1.0  # before this player asks once more to hand the boat back

## Who sits in the boat on this screen: a player's id, or "rick".
static var aboard: String = ""
## What the camera follows while this player rows or takes the time, or null.
static var followed: Node3D

var site: RiverPumpSite  # Rick stands there, except while they row.
var hud: RiverHud
var m: float = RiverSpeedQuest.tune().moor_m
## Seconds since this run began, without jumps. INF when nobody is out.
var gone: float = INF
var _run: Array = []
var _turn: float = 1.0  # 1 points down the river and -1 up
var _hop: float = 0.0  # Above 0 the boat is being taken to another place.
var _from_m: float = 0.0
var _rider: Node3D
var _oars: Array[Node3D] = []
var _hull := Node3D.new()
var _fixed := Node3D.new()
var _board: Label3D
var _splash := AudioStreamPlayer3D.new()
var _stroke: float = 1.0
var _asked_s: float = 0.0


class Rower extends "res://scripts/walker/tractor_passenger.gd":
	## How far in from the boat's side an oar is held.
	const HELD_M: float = 0.46

	func _process(_delta: float) -> void:
		pass

	## How far the oars are ahead when it reaches for them. The main characters have shorter arms.
	func reaches() -> float:
		return -0.6 if _hero == null else -0.2

	## At 0 the arms reach forward, and at 1 the handles are at the chest.
	## The main characters hold on to `oars`, which are in the boat with them.
	func row(pulled: float, oars: Array[Node3D] = []) -> void:
		seat.hide()
		_lean = 0.0
		var leans: float = lerpf(-0.26 if _hero == null else -0.5, 0.2, pulled)
		_bend_over(Basis(Vector3.RIGHT, leans))
		if _hero != null:
			pose_head(Vector3(-leans * 0.7, 0.0, 0.0))
			for side: int in oars.size():
				# It faces the stern, so the oar on the boat's left is on its right.
				var handle: Vector3 = oars[side].transform * Vector3((0.5 - side) * 2.0 * HELD_M, 0, 0)
				_hold(1 - side, (transform * _figure.transform).affine_inverse() * handle)
			return
		for side: int in 2:
			pose_arm(side, lerpf(1.25, 0.55, pulled), 0.0, lerpf(0.25, 1.5, pulled), 0.0)


func _ready() -> void:
	name = "RiverBoat"
	add_child(_hull)
	add_child(_fixed)
	RoundKit.node(_hull, "Hull", "row_boat", _draw_hull)
	for side: int in [-1, 1]:
		var oar := RoundKit.node(_hull, "Oar", "row_oar%d" % side, _draw_oar.bind(side), Vector3(side * 0.78, 0.47, 0.28))
		_oars.append(oar)
	for side: float in [-1.0, 1.0]:
		var painted := Label3D.new()
		painted.text = RiverSpeedQuest.line("boat_name")
		painted.font_size = 56
		painted.pixel_size = 0.0028
		painted.modulate = CREAM
		painted.outline_size = 0
		painted.position = Vector3(side * 0.79, 0.3, 0.72)
		painted.rotation = Vector3(0, side * (PI * 0.5 - 0.12), 0)
		_hull.add_child(painted)
	_splash.stream = preload("res://assets/sounds/pucker_lap.wav")
	_splash.volume_db = -16.0
	_hull.add_child(_splash)
	_build_bank()
	GameState.farm_loaded.connect(_reset)
	_reset()


func _exit_tree() -> void:
	aboard = ""
	followed = null


func _reset() -> void:
	m = RiverSpeedQuest.tune().moor_m
	_run = []
	_hop = 0.0


## What there is to use here for a player on the bank: {"at", "verb", "job"}.
static func wanted(farm: Node, who: String) -> Dictionary:
	var row: Dictionary = RiverSpeedQuest.row_of(farm)
	if not RiverSpeedQuest.has_boat(farm):
		return {}
	var at: Vector2 = ClaimCase.foot_of(farm, who)
	var near: Dictionary = {}
	for job: String in ["boat", "watch"]:
		var spot: Vector2 = RiverSpeedQuest.LANDING if job == "boat" else RiverSpeedQuest.STAND
		if job == "watch" and row.stage not in ["down", "up"]:
			continue
		if at.is_finite() and at.distance_to(spot) <= RiverSpeedQuest.REACH_M and (near.is_empty() or at.distance_to(spot) < at.distance_to(near.at)):
			near = {"at": spot, "verb": RiverSpeedQuest.line("take_" + job), "job": job}
	return near


func open(job: String, parent: Node) -> void:
	if is_instance_valid(hud) or QuestsUI.other_panel_open(get_tree()):
		return
	hud = RiverHud.new()
	hud.boat = self
	hud.watches = job == "watch"
	parent.add_child(hud)


# --- Every frame -----------------------------------------------------------------

func _process(delta: float) -> void:
	var row: Dictionary = RiverSpeedQuest.row_of(GameState)
	visible = row.stage != "" and (row.stage == "done" or RiverSpeedQuest.offered(GameState))
	_keep_time(row, delta)
	_hand_back(row, delta)
	_sit(row)
	_move(row, delta)
	_row_oars(row)
	_write_board(row)


func _keep_time(row: Dictionary, delta: float) -> void:
	var now: float = under_way_s(row)
	var run: Array = [row.stage, row.value if row.stage != "done" else 0.0, row.wait_until]
	if now == INF or run != _run or gone == INF or absf(now - gone) > LAG_S:
		gone = now
	elif not GameClock.paused:
		gone += delta
	_run = run


## How far the run has come, or INF when nobody is out on this screen.
func under_way_s(row: Dictionary) -> float:
	return INF if _left_over(row) else RiverSpeedQuest.under_way_s(row)


## Whether the clock is on for this player's own run while its page is not open. It can be in a save from the
## middle of a run, and the host's answer can come in after the page has closed.
func _left_over(row: Dictionary) -> bool:
	if row.by != GameState.local_player_id or RiverSpeedQuest.under_way_s(row) == INF:
		return false
	return not _has_page() or hud.watches != RiverSpeedQuest.rick_rows(row)


## Ends such a run, so that friends can have the boat. The host may still be busy with the last request.
func _hand_back(row: Dictionary, delta: float) -> void:
	_asked_s = maxf(_asked_s - delta, 0.0)
	if _asked_s <= 0.0 and _left_over(row):
		_asked_s = AGAIN_S
		FarmCommands.request(&"side_answer", [RiverSpeedQuest.ID, RiverSpeedQuest.LEFT])


func _has_page() -> bool:
	return is_instance_valid(hud) and not hud.is_queued_for_deletion()


## Whether this player is the one in the boat. A friend who is out keeps the seat.
func _rows_here() -> bool:
	return _has_page() and not hud.watches and (gone == INF or RiverSpeedQuest.row_of(GameState).by == GameState.local_player_id)


func _sit(row: Dictionary) -> void:
	var who: String = ""
	if _rows_here():
		who = GameState.local_player_id
	elif gone != INF:
		who = "rick" if RiverSpeedQuest.rick_rows(row) else row.by
	var changed: bool = who != aboard or (who != "" and not is_instance_valid(_rider))
	aboard = who if visible else ""
	if changed:
		if is_instance_valid(_rider):
			_rider.queue_free()
		_rider = null
		if who == "rick":
			var rick := NpcFigure.make(DownstreamCase.NPC)
			_hull.add_child(rick)
			rick.act("sit", true)
			rick.set_process(false)
			_rider = rick
		elif who != "":
			var rower := Rower.new()
			_hull.add_child(rower)
			rower.dress_suit(who)
			rower.set_loadout(GameState.loadout_of(who).parts)
			rower.set_coat_color(GameState.lab_coat_color(who))
			_rider = rower
		if _rider != null:
			_rider.position = Vector3(0, 0.34, -0.3)
			_rider.rotation.y = PI
	if site != null and site.rill != null:
		site.rill.visible = aboard != "rick"


func _move(row: Dictionary, delta: float) -> void:
	var want: float = RiverSpeedQuest.tune().moor_m
	var bow: float = 1.0
	if _rows_here() and hud.by_hand():
		want = hud.m
		bow = hud.heading
	elif gone != INF:
		want = RiverSpeedQuest.at_m(row.stage, gone)
		bow = RiverSpeedQuest.heading(row.stage, gone)
	elif _rows_here():
		want = RiverSpeedQuest.at_m(row.stage, 0.0)
		bow = RiverSpeedQuest.heading(row.stage, 0.0)
	if _hop > 0.0:
		_hop = maxf(_hop - delta * 2.5, 0.0)
		if _hop < 0.5:
			m = want
	elif absf(want - m) > JUMP_M:
		_hop = 1.0
	else:
		m = move_toward(m, want, 5.0 * delta)
	_hull.scale = Vector3.ONE * maxf(absf(_hop * 2.0 - 1.0) if _hop > 0.0 else 1.0, 0.02)
	_turn = move_toward(_turn, bow, 2.0 * delta)
	var along: Vector2 = RiverSpeedQuest.flow(m)
	var aside: float = clampf(1.0 - (m - RiverSpeedQuest.tune().moor_m) / 4.0, 0.0, 1.0) * SIDE_M
	# The landing is on the left of somebody who looks down the river.
	var at: Vector2 = RiverSpeedQuest.river_at(m) + Vector2(along.y, -along.x) * aside
	var still: bool = GameSettings.reduced_effects()
	var bob: float = 0.0 if still else sin(Time.get_ticks_msec() * 0.0021) * 0.022
	_hull.position = Vector3(at.x, WestRiver.level_m(RiverSpeedQuest.river_at(m)) + 0.05 + bob, at.y)
	_hull.rotation = Vector3(0.0, atan2(-along.x, -along.y) + (1.0 - _turn) * PI * 0.5, 0.0 if still else sin(Time.get_ticks_msec() * 0.0014) * 0.025)
	if _rows_here():
		followed = _hull
	else:
		followed = _hull if is_instance_valid(hud) and gone != INF else null


## Where the rower is in a stroke, 0 to 1. It starts with the pull.
func _phase(row: Dictionary) -> float:
	if _rows_here():
		return minf(hud.since_pull_s / 0.9, 1.0)
	if row.stage == "done" or gone == INF or gone < RiverSpeedQuest.tune().ready_s:
		return 1.0
	return fposmod(gone, 1.0) if gone < RiverSpeedQuest.run_s(row.stage) else 1.0


func _row_oars(row: Dictionary) -> void:
	var p: float = _phase(row)
	if row.stage == "done" and gone != INF and not _rows_here():
		p = fposmod(gone, 1.0)
	if p < _stroke and p < 0.5 and visible and aboard != "":
		_splash.pitch_scale = 0.95 + 0.1 * fposmod(gone if gone != INF else 0.0, 1.0)
		_splash.play()
	_stroke = p
	var drives: bool = p < DRIVE
	var pulled: float = smoothstep(0.0, 1.0, p / DRIVE) if drives else 1.0 - smoothstep(0.0, 1.0, (p - DRIVE) / (1.0 - DRIVE))
	var sweep: float = lerpf((_rider as Rower).reaches() if _rider is Rower else -0.6, 0.55, pulled)
	var dip: float = 0.3 if drives else 0.3 - 0.26 * sin(PI * (p - DRIVE) / (1.0 - DRIVE))
	if aboard == "":
		sweep = 1.3
		dip = 0.06
		pulled = 0.0
	for i: int in 2:
		var side: float = i * 2.0 - 1.0
		_oars[i].rotation = Vector3(0.0, -side * sweep, -side * dip)
	if _rider is Rower:
		(_rider as Rower).row(pulled, _oars)
	elif _rider is NpcFigure:
		for arm: Node3D in (_rider as NpcFigure)._arms:
			arm.rotation = Vector3(lerpf(1.3, 0.75, pulled), 0.0, 0.0)


func _write_board(row: Dictionary) -> void:
	var best: Dictionary = RiverSpeedQuest.best(row)
	_board.get_parent().visible = row.stage == "done"
	var text: String = RiverSpeedQuest.line("board", {"who": RiverSpeedQuest.best_name(row), "s": RiverSpeedQuest.seconds_text(best.s)})
	if _board.text != text:
		_board.text = text


# --- The look --------------------------------------------------------------------

static func _draw_hull(k: RoundKit) -> void:
	var skins: Array = [[1.0, 0.0, [HULL, HULL, CREAM, CREAM]], [0.9, 0.1, [PALE]]]
	for skin: Array in skins:
		var rows: Array[PackedVector3Array] = []
		for i: int in 17:
			var along: float = i / 8.0 - 1.0
			var full: float = pow(maxf(1.0 - pow(absf(along), 2.7), 0.0), 0.55)
			var top: float = _gunwale(along)
			var points := PackedVector3Array()
			for j: int in 13:
				var turn: float = PI * j / 12.0
				var deep: float = (top + 0.17 - skin[1] * 1.9) * lerpf(0.5, 1.0, full)
				points.append(Vector3(cos(turn) * (0.8 * full * skin[0] + 0.03), top - pow(sin(turn), 0.7) * deep, along * LONG_M * (skin[0] + 0.06 * skin[1])))
			rows.append(points)
		var tints: Array[Color] = []
		if skin[1] > 0.0:
			tints.append(PALE)
			k.skin(rows, tints, false, RoundKit.MATTE, false, true)
		else:
			# A cream band under the edge, and coral below it.
			for j: int in 12:
				tints.append(CREAM if j in [0, 11] else HULL)
			k.skin(rows, tints, false, RoundKit.MATTE, false, true, true)
	for side: float in [-1.0, 1.0]:
		var edge: Array[Vector3] = []
		for i: int in 17:
			var along: float = i / 8.0 - 1.0
			edge.append(Vector3(side * (0.8 * pow(maxf(1.0 - pow(absf(along), 2.7), 0.0), 0.55) + 0.02), _gunwale(along), along * LONG_M))
		k.tube(edge, 0.055, WOOD, 7)
		k.can(0.07, 0.06, 0.1, GOLD, Vector3(side * 0.78, 0.38, 0.28))
	k.box(Vector3(1.38, 0.08, 0.42), WOOD, Vector3(0, 0.27, -0.3), Vector3.ZERO, 0.08)
	k.box(Vector3(1.0, 0.08, 0.34), WOOD, Vector3(0, 0.27, 1.14), Vector3.ZERO, 0.08)
	k.box(Vector3(0.94, 0.08, 0.34), WOOD, Vector3(0, 0.27, -1.2), Vector3.ZERO, 0.08)
	# A leaf for a flag, in honor of the one that Rick walked beside.
	k.rod(Vector3(0, 0.3, -1.5), Vector3(0, 1.0, -1.56), 0.026, WOOD)
	k.leaf(0.52, 0.3, TEAL, Vector3(0, 0.92, -1.55), Vector3(0, -90, 14))
	k.ball(Vector3.ONE * 0.1, GOLD, Vector3(0, 1.03, -1.56))


## The height of the boat's edge: a little higher at both ends, most at the bow.
static func _gunwale(along: float) -> float:
	return 0.36 + along * along * (0.2 if along < 0.0 else 0.1)


static func _draw_oar(k: RoundKit, side: int) -> void:
	k.rod(Vector3(-side * 0.56, 0, 0), Vector3(side * 1.45, 0, 0), 0.036, PALE)
	k.rod(Vector3(-side * 0.58, 0, 0), Vector3(-side * 0.34, 0, 0), 0.05, TEAL)
	k.box(Vector3(0.58, 0.05, 0.25), CREAM, Vector3(side * 1.65, 0, 0), Vector3(90, 0, 0), 0.1)
	k.box(Vector3(0.16, 0.056, 0.255), HULL, Vector3(side * 1.86, 0, 0), Vector3(90, 0, 0), 0.07)


static func _draw_post(k: RoundKit, tint: Color) -> void:
	for i: int in 5:
		k.can(0.13, 0.13, 0.46, [CREAM, tint][i % 2], Vector3(0, i * 0.44 - 0.1, 0), Vector3.ZERO, 12, 0.03)
	k.ball(Vector3.ONE * 0.34, GOLD, Vector3(0, 2.2, 0))
	for i: int in 3:
		k.leaf(0.7 - i * 0.16, 0.4 - i * 0.07, tint, Vector3(0.1, 1.9 - i * 0.05, 0), Vector3(0, 0, -6 - i * 9))


static func _draw_float(k: RoundKit) -> void:
	k.ball(Vector3(0.46, 0.42, 0.46), HULL, Vector3.UP * 0.06)
	k.ring(0.215, 0.04, CREAM, Vector3.UP * 0.08)
	k.can(0.05, 0.05, 0.2, GOLD, Vector3.UP * 0.24)


static func _draw_jetty(k: RoundKit) -> void:
	for i: int in 5:
		k.box(Vector3(0.36, 0.09, 1.15), [PALE, WOOD][i % 2], Vector3(-i * 0.4, 0.0, 0.0), Vector3(0, (i * 7) % 5 - 2, 0), 0.06)
	for i: int in 2:
		for side: float in [-1.0, 1.0]:
			k.can(0.11, 0.1, 1.15, WOOD, Vector3(-0.3 - i * 1.2, -0.75, side * 0.56))
	k.ring(0.13, 0.03, CREAM, Vector3(-1.5, 0.3, 0.56))
	k.ring(0.13, 0.03, CREAM, Vector3(-1.5, 0.23, 0.56))


static func _draw_stand(k: RoundKit) -> void:
	k.can(0.24, 0.2, 0.14, TEAL)
	k.can(0.085, 0.075, 1.35, WOOD, Vector3.UP * 0.1)
	k.rod(Vector3(0, 1.38, 0), Vector3(0, 1.38, 0.34), 0.05, WOOD)
	# The watch hangs from the arm.
	k.ring(0.075, 0.02, GOLD, Vector3(0, 1.28, 0.3), Vector3(0, 0, 90))
	k.can(0.27, 0.27, 0.13, GOLD, Vector3(0, 0.98, 0.23), Vector3(90, 0, 0), 20, 0.04)
	k.can(0.22, 0.22, 0.03, CREAM, Vector3(0, 0.98, 0.345), Vector3(90, 0, 0), 20, 0.01)
	k.rod(Vector3(0, 0.98, 0.385), Vector3(0.07, 1.11, 0.385), 0.018, HULL)
	k.can(0.05, 0.05, 0.08, HULL, Vector3(0, 1.22, 0.3))


static func _draw_board(k: RoundKit) -> void:
	for side: float in [-0.62, 0.62]:
		k.can(0.075, 0.065, 1.9, WOOD, Vector3(side, 0, 0))
		k.ball(Vector3.ONE * 0.17, GOLD, Vector3(side, 1.93, 0))
	k.box(Vector3(1.62, 0.95, 0.1), TEAL, Vector3(0, 1.34, 0.06), Vector3.ZERO, 0.05)
	k.box(Vector3(1.46, 0.8, 0.1), CREAM, Vector3(0, 1.34, 0.09), Vector3.ZERO, 0.05)
	k.leaf(0.34, 0.2, TEAL, Vector3(-0.16, 1.86, 0.1), Vector3(0, 0, 20))


func _build_bank() -> void:
	var tune: Dictionary = RiverSpeedQuest.tune()
	var face: float = 45.0  # toward the farm camera
	for i: int in 2:
		var along: float = [tune.post_1_m, tune.post_2_m][i]
		var middle: Vector3 = RiverSpeedQuest.river(along)
		var side: Vector2 = RiverSpeedQuest.flow(along).orthogonal()
		for way: float in [-1.0, 1.0]:
			var at := Vector2(middle.x, middle.y) + side * way * (middle.z + 0.5)
			var post := RoundKit.node(_fixed, "Post", "river_post%d" % i, _draw_post.bind([TEAL, HULL][i]), ClaimPatch.ground(at), Vector3(0, face, 0))
			if way * side.y < 0.0:
				post.add_child(TunnelLook.label(RiverSpeedQuest.line("post", {"n": SP811.integer(i + 1)}), Vector3(0, 2.75, 0), CREAM))
	for way: float in [-1.0, 1.0]:
		# The bow and the stern stay between these two.
		var at_m: float = tune.post_1_m + way * (tune.band_m + LONG_M)
		var at: Vector3 = RiverSpeedQuest.river(at_m)
		var spot := Vector2(at.x, at.y) - RiverSpeedQuest.flow(at_m).orthogonal() * (at.z - 0.75)
		RoundKit.node(_fixed, "Float", "river_float", _draw_float, Vector3(spot.x, WestRiver.level_m(spot), spot.y))
	var jetty: Vector3 = ClaimPatch.ground(RiverSpeedQuest.LANDING + Vector2(-0.5, 0))
	RoundKit.node(_fixed, "Jetty", "river_jetty", _draw_jetty, jetty + Vector3.UP * 0.05)
	var stand := RoundKit.node(_fixed, "Stand", "river_stand", _draw_stand, ClaimPatch.ground(RiverSpeedQuest.STAND), Vector3(0, face, 0))
	stand.add_child(TunnelLook.label(RiverSpeedQuest.line("watch_sign"), Vector3(0, 1.85, 0), CREAM))
	var board := RoundKit.node(_fixed, "Board", "river_board", _draw_board, ClaimPatch.ground(RiverSpeedQuest.BOARD), Vector3(0, face, 0))
	_board = Label3D.new()
	_board.font_size = 64
	_board.pixel_size = 0.0029
	_board.modulate = INK
	_board.outline_size = 0
	_board.position = Vector3(0, 1.34, 0.16)
	board.add_child(_board)
