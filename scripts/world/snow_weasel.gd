class_name SnowWeasel
extends MoonAnimal
## The weasel in the snow at Frostline Base. It dives into a hole and digs from one to another, with only a bump
## of snow to see, and one says which hole it is in.

const SCALE: float = 0.036
const RING_M: float = 1.6
const SNOW_M: float = Art.SNOW_DEEP * SCALE
## So the three holes never look like two eyes and a mouth.
const TURNED: float = 2.15
const DEEP_M: float = 1.15
const DIVE_S: float = 0.75
const PEEK_S: float = 0.8
const SHOW_S: float = 3.4
const HALF: float = 0.6
const REST: float = -2.35
## How near one has to be for its key [PLACEHOLDER].
const KEY_M: float = 4.6

var holes: Array[Node3D] = []
var hole_clicks: Array[Clickable] = []
var weasel: Node3D
var sister: Node3D
var bumps: Array[Node3D] = []
## The hole it sits in, and the one that was looked in.
var sits: int = 0
var looked: int = -1
var _out: float = HALF
var _turn: float = REST
var _nod: float = 0.0
var _tape: Node3D
var _heap: Node3D
var _curled: Node3D
var _marker: Node3D
var _step: int = 0
var _ducked: float = 0.0
var _seen: bool = false
var sign: Label3D
## This screen's mini-game setting as the digging began (MinigameSettings).
var _mode: int = MinigameSettings.Mode.STANDARD


func _ready() -> void:
	near_m = KEY_M
	Art.piece(self, "Drift", Art.drift).scale = Vector3.ONE * SCALE
	for i: int in MoonMeetings.HOLES:
		var hole: Node3D = Art.piece(self, "Hole%d" % i, Art.hole, Vector3.BACK.rotated(Vector3.UP, TAU * i / 3.0 + TURNED) * RING_M + Vector3.UP * SNOW_M)
		hole.scale = Vector3.ONE * SCALE
		holes.append(hole)
	weasel = _make("Weasel")
	sister = _make("Sister")
	sister.visible = false
	for i: int in 2:
		var bump: Node3D = Art.piece(self, "Bump%d" % i, Art.bump)
		bump.scale = Vector3.ONE * SCALE
		bump.visible = false
		bumps.append(bump)
	_tape = Art.piece(self, "Tape", Art.tape)
	_tape.scale = Vector3.ONE * SCALE
	_heap = Art.piece(weasel.get_node(^"Head"), "Heap", Art.heap, Vector3(0, 9.0, 0))
	_curled = Art.piece(self, "Curled", Art.weasel_curled)
	_curled.scale = Vector3.ONE * SCALE
	_marker = Node3D.new()
	add_child(_marker)
	make_plan()
	sits = plan.path[0]


func settle(size: Vector3) -> void:
	super(size)
	sign = make_sign(3.0)
	var look: String = words().look
	for i: int in holes.size():
		var hole := hub._clickable(Clickable.new(), position + holes[i].position + Vector3.UP * 0.3, Vector3(1.3, 0.9, 1.3), look, look,
				func() -> bool: return pick() == hole_clicks[i])
		hole.name = "HoleClick%d" % i
		hole.enabled = false
		hole.clicked.connect(look_in.bind(i))
		hole_clicks.append(hole)


func _make(called: String) -> Node3D:
	var body := Node3D.new()
	body.name = called
	body.scale = Vector3.ONE * SCALE
	add_child(body)
	Art.piece(body, "Body", Art.weasel_body)
	Art.piece(body, "Tail", Art.weasel_tail, Vector3(0, 1.8, 3.4))
	for s: int in [-1, 1]:
		Art.piece(body, "Foot%d" % s, Art.weasel_foot, Vector3(s * 2.4, 0, -1.2))
		Art.piece(body, "Paw%d" % s, Art.weasel_paw, Vector3(s * 3.4, 12.6, -1.6))
	var head := Node3D.new()
	head.name = "Head"
	head.position = Vector3(0, 16.4, -0.4)
	body.add_child(head)
	Art.piece(head, "Face", Art.weasel_head)
	Art.piece(head, "Eyes", Art.weasel_eyes)
	Art.piece(head, "EyesShut", Art.weasel_eyes_shut)
	Art.bubble(head, "Glass", 12.6, Vector3(0, 4.0, -0.4))
	return body


func pick() -> Clickable:
	return super() if stage != Stage.CHOOSE or looked >= 0 else nearest_click(hole_clicks)


func arm() -> void:
	super()
	for hole: Clickable in hole_clicks:
		hole.enabled = stage == Stage.CHOOSE and looked < 0


func look_in(which: int) -> void:
	if stage != Stage.CHOOSE or looked >= 0 or not is_free():
		return
	if distance() > near_m:
		hub._toast(Shuttle.text("hub_too_far"))
		return
	looked = which
	arm()
	ask(which)


func go(to: Stage) -> void:
	# The key may be pressed again before it has changed holes. Then it comes up in the new one and dives there.
	if to == Stage.READY and sits != plan.path[0]:
		sits = plan.path[0]
		_out = 0.0
	super(to)


## Relaxed digs slower and Sharp faster. With mini-games off there is nothing to follow: one press and it comes out.
func use() -> void:
	var idle: bool = stage == Stage.IDLE and is_free() and distance() <= near_m
	_mode = MinigameSettings.mode()
	if not idle or _mode != MinigameSettings.Mode.OFF:
		super()
		return
	make_plan()
	sits = plan.answer
	looked = sits
	go(Stage.CHOOSE)
	ask(sits)


func give_up() -> void:
	sits = plan.path[_step] if _step < plan.path.size() else plan.answer
	super()


func finish() -> void:
	super()
	looked = -1
	make_plan()


## Where a bump is on its way from hole `from` to hole `to`. By way of the middle it slows down there.
func way_at(from: int, to: int, bends: bool, share: float) -> Vector3:
	var a := holes[from].position
	var b := holes[to].position
	if not bends:
		return a.lerp(b, smoothstep(0.0, 1.0, share))
	var middle := Vector3.UP * SNOW_M
	return a.lerp(middle, smoothstep(0.0, 0.5, share)) if share < 0.5 else middle.lerp(b, smoothstep(0.5, 1.0, share))


## How long it stays in the hole after move `i`.
func _rest_s(i: int) -> float:
	return PEEK_S if plan.id == "peek" and i == plan.path.size() / 2 else 0.12


func _move(delta: float) -> void:
	sign.visible = shows_sign()
	var near := distance() < NOTICE_M
	var out := HALF
	var back := 0.0
	var asleep := false
	var second := 0.0
	var bob := sin(_life * 2.2) * 0.018
	var bumped := -1.0
	_tape.visible = false
	_curled.visible = false
	match stage:
		Stage.IDLE:
			if day != GameClock.get_day_index():
				make_plan()
			# It ducks when somebody new comes by, or stands on its hole, and then has to look again.
			if near and not _seen:
				_ducked = 0.7
			_seen = near
			var on_top := Vector2(hub.walker.global_position.x, hub.walker.global_position.z).distance_to(
					Vector2(global_position.x + holes[sits].position.x, global_position.z + holes[sits].position.z)) < 0.8
			_ducked = maxf(_ducked - delta, 0.35 if on_top else 0.0)
			if sits != plan.path[0]:
				out = 0.0
				if _out <= 0.02:
					sits = plan.path[0]
			elif _ducked > 0.0:
				out = 0.12
			elif not near:
				out = HALF + 0.16 * smoothstep(0.5, 0.9, sin(_life * 0.6))
		Stage.READY:
			out = HALF + 0.12 * sin(beat(_clock, 0.0, 0.3) * PI) if _clock < 0.3 else 0.0
			if _clock >= DIVE_S:
				_step = 0
				go(Stage.PLAY)
		Stage.PLAY:
			out = 0.0
			var path: Array[int] = plan.path
			var run: float = _clock * MinigameSettings.speed_factor(_mode)
			var share: float = run / plan.beat_s
			if share < 1.0:
				bumped = share
				for i: int in 2:
					# The sister keeps one hole on, so they are never in the same one.
					bumps[i].position = way_at((path[_step] + i) % 3, (path[_step + 1] + i) % 3, plan.bends[_step + 1], share)
			else:
				var rest := _rest_s(_step + 1)
				if rest > 0.5:
					sits = path[_step + 1]
					out = 0.42 if run - plan.beat_s < rest * 0.6 else 0.0
				if run >= plan.beat_s + rest:
					_step += 1
					go(Stage.PLAY)
					if _step >= path.size() - 1:
						sits = plan.answer
						go(Stage.CHOOSE)
						hub._toast(words().choose)
		Stage.CHOOSE:
			out = 0.0
			if looked >= 0 and _answered:
				_answered = false
				show_reply(holes[plan.answer].position + Vector3.UP * 1.3)
		Stage.SHOW:
			out = HALF + absf(sin(_clock * 7.0)) * 0.1 * float(_clock < 1.4)
			if good:
				match plan.id:
					"tall":
						out = 1.0
						bob = 0.0
						_tape.visible = _clock > 0.4
					"tail":
						out = 1.0
						back = PI * smoothstep(0.3, 0.8, _clock)
					"backward":
						out = HALF
						back = PI * (1.0 - smoothstep(1.5, 1.9, _clock))
					"sister":
						second = HALF
					"asleep":
						asleep = true
						out = 0.0
					"hurry":
						bob = sin(_clock * 15.0) * 0.045
			if _clock > SHOW_S:
				finish()
	_heap.visible = stage == Stage.SHOW and good and plan.id == "heap"
	_out = move_toward(_out, out, delta * (4.5 if stage == Stage.SHOW else 3.2))
	var here := holes[sits].position
	if asleep:
		_curled.visible = true
		var rise := smoothstep(0.0, 0.5, _clock)
		_curled.position = here + Vector3.UP * (-0.25 + 0.27 * rise)
		_curled.rotation.y = REST
		_curled.scale = Vector3(1, 1.0 + sin(_life * 1.8) * 0.05, 1) * SCALE
	var idle_turn := REST + (0.0 if GameSettings.reduced_effects() else sin(_life * 0.55) * 1.0)
	# Its body turns halfway to the player and its head does the rest, so its face stays in the picture.
	var to_you := heading(global_position + here, idle_turn)
	_turn = MeetingsView.move_toward_angle(_turn, lerp_angle(REST, to_you, 0.25) if near else idle_turn, delta * TURN_RAD_S)
	_nod = lerpf(_nod, clampf(wrapf(to_you - _turn, -PI, PI), -0.35, 0.35) if near else 0.0, 1.0 - exp(-5.0 * delta))
	_tape.position = here + Basis(Vector3.UP, _turn) * Vector3(-0.42, 0.02, 0.05)
	_tape.rotation.y = _turn
	_pose(weasel, here, _out, _turn + back, bob, stage == Stage.SHOW and good and plan.id == "tail", near)
	sister.visible = second > 0.0
	if sister.visible:
		_pose(sister, holes[(sits + 1) % 3].position, second * smoothstep(0.7, 1.0, _clock), _turn, -bob, false, near)
	var high := sin(clampf(bumped, 0.0, 1.0) * PI)
	for i: int in 2:
		bumps[i].visible = bumped >= 0.0 and (i == 0 or plan.id == "sister")
		if bumps[i].visible:
			var push := 1.0 + (0.0 if GameSettings.reduced_effects() else sin(_life * 19.0 + i) * 0.07)
			bumps[i].scale = Vector3(push, 0.25 + 0.75 * minf(high * 1.8, 1.0), 2.0 - push) * SCALE


func _pose(who: Node3D, at: Vector3, out: float, turned: float, bob: float, wag: bool, near: bool) -> void:
	who.visible = out > 0.02
	who.position = at + Vector3.UP * (-(1.0 - out) * DEEP_M + bob)
	who.rotation.y = turned
	var full := smoothstep(0.75, 1.0, out)
	var head := who.get_node(^"Head") as Node3D
	var calm := GameSettings.reduced_effects()
	head.rotation = Vector3(-0.12 if near else 0.0, _nod if near or calm else sin(_life * 0.9) * 0.5, 0.0 if calm else sin(_life * 1.3) * 0.1)
	var shut := blinks(1.7 if who == sister else 0.0)
	(head.get_node(^"Eyes") as Node3D).visible = not shut
	(head.get_node(^"EyesShut") as Node3D).visible = shut
	for s: int in [-1, 1]:
		# On the rim of the hole, or down its sides once it is out.
		(who.get_node("Paw%d" % s) as Node3D).rotation = Vector3(lerpf(1.25, 0.12, full), 0, s * lerpf(0.35, 0.12, full))
	(who.get_node(^"Tail") as Node3D).rotation = Vector3(-0.1, sin(_life * (9.0 if wag else 2.0)) * (0.35 if wag else 0.15), 0)


func view_m() -> float:
	return 6.7


func _aim(camera: IsoCamera, share: float) -> void:
	_marker.global_position = hub.walker.global_position.lerp(global_position + Vector3.UP * 0.2, share)
	camera.target = _marker if share > 0.0 else hub.walker
