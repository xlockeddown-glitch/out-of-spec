class_name StationCat
extends MoonAnimal
## The cat at the belt hub. It sleeps on the warmest pipe, and one lures it down with a toy on a string: pull while it
## wiggles and it jumps after the toy, one pipe lower or down to the floor.

const Props: GDScript = preload("res://scripts/world/place_animal_models.gd")
const SCALE: float = 0.043
const REST: float = -2.35
const WAKE_S: float = 0.8
const LEAP_S: float = 0.8
const LEAP_M: float = 0.5
const SULK_S: float = 1.1
const DUCK_S: float = 0.55
const SHOW_S: float = 3.6
const WORDS_M: float = 3.6
const FLOOR_AT := Vector3(1.08, 0.0, 0.35)

## What it does while one plays: watch the toy, wiggle, jump or look away.
enum Do { WATCH, WIGGLE, LEAP, SULK }

var rig: Node3D
var bun: Node3D
var pull_click: Clickable
var sign: Label3D
## The pipe it is on, 3 is the top one and 0 the floor.
var seat: int = 3
var doing: Do = Do.WATCH
var step: int = 0
var patience: int = 0
var _doing_s: float = 0.0
var _wait_s: float = 0.0
var _head: Node3D
var _bun_head: Node3D
var _tail: Node3D
var _legs: Array[Node3D] = []
var _toy: Node3D
var _stick: Node3D
var _string: Node3D
var _marker: Node3D
var _from: Vector3
var _to: Vector3
var _leap_s: float = -1.0
var _turn: float = REST
var _low: float = 0.0
var _nod: float = 0.0
var _toy_at: Vector3
var _asleep: bool = true
var _beside: Vector3
var _side: float = 1.0


func _ready() -> void:
	near_m = 4.2
	Art.piece(self, "Pipes", Props.pipes)
	Art.piece(self, "Blanket", Props.blanket, Props.PIPES[2])
	MaybeYardProps.solid_box(self, 2.3, 2.9)
	(get_node(^"Solid") as Node3D).position = Vector3(-0.45, 0, 0.1)
	rig = Node3D.new()
	rig.name = "Rig"
	rig.scale = Vector3.ONE * SCALE
	add_child(rig)
	Art.piece(rig, "Body", Props.cat_body)
	_tail = Art.piece(rig, "Tail", Props.cat_tail, Vector3(0, 1.6, 4.2))
	for s: int in [-1, 1]:
		_legs.append(Art.piece(rig, "Leg", Props.cat_leg, Vector3(s * 1.75, 8.4, -3.0)))
	_head = _make_head(rig, Vector3(0, 13.2, -0.6))
	bun = Node3D.new()
	bun.name = "Bun"
	bun.scale = Vector3.ONE * SCALE
	add_child(bun)
	Art.piece(bun, "Body", Props.cat_curled)
	_bun_head = _make_head(bun, Vector3(-2.6, 2.3, -5.2))
	_bun_head.rotation = Vector3(0.1, 0.25, 0.2)
	_toy = Art.piece(self, "Toy", Props.toy)
	_stick = Art.piece(self, "Stick", Props.stick)
	_string = Art.piece(self, "String", Props.string)
	_marker = Node3D.new()
	add_child(_marker)
	make_plan()


func _make_head(on: Node3D, at: Vector3) -> Node3D:
	var head := Node3D.new()
	head.name = "Head"
	head.position = at
	on.add_child(head)
	Art.piece(head, "Face", Props.cat_head)
	Art.piece(head, "Eyes", Props.cat_eyes)
	Art.piece(head, "EyesShut", Props.cat_eyes_shut)
	Art.bubble(head, "Glass", 15.4, Vector3(0, 5.0, -0.2))
	return head


func settle(size: Vector3) -> void:
	super(size)
	sign = make_sign(3.5)
	pull_click = make_click(Vector3(0, 1.2, 0), Vector3(3.2, 2.4, 3.0), words().pull)
	pull_click.name = "PullClick"
	pull_click.clicked.connect(pull)
	arm()


## Where the words with the key hang while one plays: over its head, also when it sits on the top pipe.
func words_at() -> Vector3:
	return global_position + Vector3.UP * WORDS_M


func pick() -> Clickable:
	if stage != Stage.PLAY:
		return super()
	return pull_click if is_free() else null


func arm() -> void:
	super()
	if pull_click != null:
		pull_click.enabled = stage == Stage.PLAY


## While one plays, the key pulls the string, whatever a pad has picked out.
func _unhandled_input(event: InputEvent) -> void:
	if stage == Stage.PLAY and event.is_action_pressed(&"interact") and is_free():
		get_viewport().set_input_as_handled()
		pull()


func seat_at(which: int) -> Vector3:
	if which == 0:
		return FLOOR_AT
	return Props.PIPES[which - 1] + (Vector3.UP * 0.05 if which == 3 else Vector3.ZERO)


func leaping() -> bool:
	return _leap_s >= 0.0


func leap_to(which: int) -> void:
	_from = seat_at(seat)
	_to = seat_at(which)
	seat = which
	_leap_s = 0.0


## How long it wiggles. Slower for RELAXED, as in the other timed games.
static func window_s() -> float:
	return float(MoonMeetings.words("station_cat").window_s) * MinigameSettings.sweet_factor(MinigameSettings.mode())


func do(what: Do) -> void:
	doing = what
	_doing_s = 0.0


func pull() -> void:
	if stage != Stage.PLAY or not is_free() or doing in [Do.LEAP, Do.SULK]:
		return
	if doing == Do.WIGGLE or MinigameSettings.mode() == MinigameSettings.Mode.OFF:
		do(Do.LEAP)
		leap_to(plan.path[step + 1])
		return
	patience -= int(words().early_costs)
	tell(words().early)
	do(Do.SULK)


func give_up() -> void:
	super()
	make_plan()


func finish() -> void:
	super()
	make_plan()


func _move(delta: float) -> void:
	_doing_s += delta
	if leaping():
		_leap_s += delta
		if _leap_s >= LEAP_S:
			_leap_s = -1.0
	sign.visible = shows_sign()
	_asleep = false
	var low := 0.0
	match stage:
		Stage.IDLE:
			if day != GameClock.get_day_index():
				make_plan()
			# Back up to the warm pipe, one after the other.
			if not leaping():
				if seat == 3:
					_asleep = true
				elif _clock > 0.5:
					leap_to(seat + 1)
		Stage.READY:
			if not leaping():
				if seat != 3:
					leap_to(seat + 1)
					_clock = 0.0
				elif _clock >= WAKE_S:
					step = 0
					patience = int(words().patience)
					_wait_s = plan.waits[0] / 1000.0
					go(Stage.PLAY)
					do(Do.WATCH)
		Stage.PLAY:
			low = _play()
		Stage.CHOOSE:
			if _answered:
				_answered = false
				show_reply(seat_at(seat) + Vector3.UP * 1.1)
		Stage.SHOW:
			_asleep = not good
			if _clock > SHOW_S:
				finish()
	_low = move_toward(_low, low, delta * 7.0)
	_pose(delta)


func _play() -> float:
	match doing:
		Do.WATCH:
			# Now and then it ducks and comes up again without a wiggle.
			var duck := _wait_s * 0.4
			if plan.feints[step] and _wait_s > 0.9 and _doing_s > duck and _doing_s < duck + DUCK_S:
				return 0.6
			if _doing_s >= _wait_s:
				do(Do.WIGGLE)
		Do.WIGGLE:
			if _doing_s >= window_s():
				patience -= int(words().late_costs)
				tell(words().late)
				_wait_again()
			return 1.0
		Do.LEAP:
			if not leaping():
				step += 1
				if step >= plan.answer:
					go(Stage.CHOOSE)
					ask(step)
				else:
					_wait_s = plan.waits[step] / 1000.0
					do(Do.WATCH)
		Do.SULK:
			if _doing_s >= SULK_S:
				_wait_again()
	return 0.0


func _wait_again() -> void:
	if patience <= 0:
		go(Stage.CHOOSE)
		ask(-1)
		return
	_wait_s = 0.8 + plan.waits[step] / 2000.0
	do(Do.WATCH)


## Where the toy is: over the next place it should jump to, and at its feet once it has come down.
func _toy_spot(calm: bool) -> Vector3:
	if stage == Stage.SHOW or stage == Stage.CHOOSE:
		return seat_at(seat) + Vector3(0.42, 0.1, 0.32)
	var next: Vector3 = seat_at(plan.path[mini(step + 1, plan.answer)] if stage == Stage.PLAY else plan.path[1])
	if doing == Do.LEAP and stage == Stage.PLAY:
		return _to + Vector3(0.4, 0.12, 0.3)
	return next + Vector3(0.3, 0.62 + (0.0 if calm else sin(_life * 2.6) * 0.06), 0.36 + (0.0 if calm else sin(_life * 1.7) * 0.12))


static func _span(node: Node3D, from: Vector3, to: Vector3) -> void:
	var off := to - from
	if off.length() < 0.01:
		return
	node.transform = Transform3D(Basis.looking_at(off, Vector3.UP if absf(off.normalized().y) < 0.99 else Vector3.BACK).scaled_local(Vector3(1, 1, off.length())), from)


func _pose(delta: float) -> void:
	var calm := GameSettings.reduced_effects()
	var at := seat_at(seat)
	var fly := -1.0
	if leaping():
		fly = clampf(_leap_s / LEAP_S, 0.0, 1.0)
		at = _from.lerp(_to, smoothstep(0.0, 1.0, fly)) + Vector3.UP * LEAP_M * sin(fly * PI)
	var show := stage == Stage.SHOW and good
	var to_you := player().global_position - global_position
	to_you.y = 0.0
	if show and plan.id in ["boot", "lean"]:
		# It goes over to the player.
		if _clock < delta * 1.5:
			# On the side where it is already, so the player never stands in front of it.
			_side = 1.0 if (at - to_you).dot(ACROSS) >= 0.0 else -1.0
			_beside = to_you + ACROSS * _side * (0.62 if plan.id == "boot" else 0.72) + TO_CAMERA * 0.16
			_beside = at + (_beside - at).limit_length(3.2)
		var gone := smoothstep(0.2, 1.1, _clock)
		at = at.lerp(_beside, gone) + Vector3.UP * absf(sin(gone * PI * 3.0)) * 0.1
	var toy := _toy_spot(calm)
	var holds := stage in [Stage.READY, Stage.PLAY]
	_toy_at = toy if calm or not _toy.visible else _toy_at.lerp(toy, 1.0 - exp(-9.0 * delta))
	_toy.visible = holds or stage == Stage.CHOOSE or show
	_stick.visible = holds
	_string.visible = holds
	_toy.position = _toy_at
	_toy.rotation = Vector3(-PI * 0.5 if holds else 0.0, 0.6 + (0.0 if calm or not holds else sin(_life * 1.9) * 0.6), 0.0 if holds else PI * 0.5)
	if holds:
		var way := to_you.direction_to(Vector3(toy.x, 0, toy.z))
		var hand := to_you + way * 0.3 + Vector3.UP * 1.05
		var tip := hand + way * 0.95 + Vector3.UP * 0.85
		_span(_stick, hand, tip)
		_span(_string, tip, _toy_at + Vector3.UP * 0.15)
	# Curled up, or sitting.
	bun.visible = _asleep or (show and plan.id == "nap" and _clock > 0.8)
	rig.visible = not bun.visible
	if bun.visible:
		bun.position = at + (Vector3(0.1, 0.12, 0.1) if show else Vector3.ZERO)
		bun.rotation.y = REST + 0.35
		bun.scale = Vector3(1, 1.0 + (0.0 if calm else sin(_life * 1.7) * 0.045), 1) * SCALE
		# One eye opens when somebody comes near.
		var peeks := stage == Stage.IDLE and distance() < NOTICE_M and fposmod(_life, 5.0) < 1.6
		_face(_bun_head, not peeks)
		_bun_head.position.y = 2.3 + (0.0 if calm else sin(_life * 1.7) * 0.25)
		_toy.position = at + Vector3(0.34, 0.1, 0.42) if show else _toy_at
		return
	var look := _turn_to(toy, at, to_you)
	if show and plan.id in ["boot", "lean"]:
		look = REST + clampf(look - REST, -0.8, 0.8) * (1.0 if plan.id == "boot" else 0.3)
	_turn = MeetingsView.move_toward_angle(_turn, look, delta * (9.0 if leaping() else TURN_RAD_S))
	rig.position = at
	rig.rotation = Vector3(0, _turn, 0)
	rig.scale = Vector3(1.0 + _low * 0.1, 1.0 - _low * 0.2, 1.0 + _low * 0.12) * SCALE
	if doing == Do.WIGGLE and stage == Stage.PLAY and not calm:
		rig.rotation.y += sin(_life * 24.0) * 0.17
		rig.position += Basis(Vector3.UP, _turn) * Vector3.RIGHT * sin(_life * 24.0) * 0.025
	var reach := 0.0
	if fly >= 0.0:
		rig.rotation = (Basis(Vector3.UP, _turn) * Basis(Vector3.RIGHT, lerpf(0.35, -0.5, fly))).get_euler()
		rig.scale = Vector3(0.94, 0.96, 1.16) * SCALE
		reach = sin(fly * PI)
	var tilt := 0.0 if calm else sin(_life * 1.1) * 0.06
	var nod := 0.0
	var turned := 0.0
	var wag := 1.0
	var raised := 0.0
	var shut := blinks()
	if stage == Stage.PLAY and doing in [Do.WATCH, Do.WIGGLE]:
		nod = clampf((_toy_at.y - at.y - 0.55) * 0.5, -0.5, 0.3)
		raised = 0.5 if doing == Do.WATCH and not calm and fposmod(_life, 2.1) < 0.35 else 0.0
		wag = 2.4
	elif stage == Stage.PLAY and doing == Do.SULK:
		turned = 1.15
		shut = true
		nod = 0.2
	elif show:
		match plan.id:
			"boot":
				nod = 0.3
				shut = shut or _clock > 2.2
			"lean":
				tilt = -0.3 * _side * smoothstep(0.9, 1.3, _clock)
				rig.rotation.z = -0.2 * _side * smoothstep(0.9, 1.3, _clock)
				shut = _clock > 1.2
				if not calm and _clock > 1.2:
					rig.position.x += sin(_life * 42.0) * 0.004
			"roll":
				var over := smoothstep(0.4, 1.0, _clock)
				rig.rotation = (Basis(Vector3.UP, REST + 0.5) * Basis(Vector3.BACK, over * 1.45)).get_euler()
				rig.position += Vector3.UP * over * 0.19
				raised = over * (0.9 if calm else 0.9 + sin(_life * 7.0) * 0.25)
				_toy.position = at + Vector3(0.28, 0.24, 0.42)
			"bring":
				var carried := smoothstep(0.5, 1.2, _clock) * (1.0 - smoothstep(1.7, 2.0, _clock))
				nod = -0.45 * smoothstep(0.2, 0.5, _clock) + 0.55 * smoothstep(0.5, 0.9, _clock) - 0.4 * smoothstep(1.6, 1.9, _clock) + 0.4 * smoothstep(2.2, 2.6, _clock)
				_toy.position = at + Basis(Vector3.UP, _turn) * Vector3(0, 0.1 + carried * 0.32, -0.5)
				_toy.rotation = Vector3(0, _turn + PI * 0.5, 0.0 if carried > 0.3 else PI * 0.5)
			"proud":
				rig.scale = Vector3(0.96, 1.07, 0.96) * SCALE
				nod = 0.22
				shut = _clock > 1.0
			"spin":
				var spun := beat(_clock, 0.2, 2.2)
				rig.rotation.y = _turn + TAU * 2.0 * smoothstep(0.0, 1.0, spun)
				turned = 0.9 * sin(spun * PI)
				if not calm:
					rig.position.y += absf(sin(spun * PI * 6.0)) * 0.06
	elif distance() < NOTICE_M and stage == Stage.IDLE:
		nod = 0.1
	_face(_head, shut)
	_nod = lerpf(_nod, nod, 1.0 - exp(-9.0 * delta))
	_head.rotation = Vector3(_nod, turned, tilt)
	_head.position = Vector3(0, 13.2, -0.6 - _low * 2.4) + Vector3.DOWN * _low * 2.2
	(_head.get_node(^"Eyes") as Node3D).scale = Vector3.ONE * (1.0 + 0.04 * _low)
	for i: int in 2:
		_legs[i].rotation = Vector3(-1.25 * reach - raised * float(i) + _low * -0.25, 0, 0)
	_tail.rotation = Vector3(0, (0.0 if calm else sin(_life * 2.2 * wag)) * 0.3, 0)


## Where it looks: at the toy, at where it jumps, or at the player.
func _turn_to(toy: Vector3, at: Vector3, to_you: Vector3) -> float:
	var off := to_you - at
	if leaping():
		off = _to - _from
	elif is_playing() and not stage == Stage.CHOOSE:
		off = toy - at
	off.y = 0.0
	if off.length() < 0.05:
		return _turn
	# Never with its back to the camera.
	return REST + clampf(wrapf(atan2(-off.x, -off.z) - REST, -PI, PI), -1.35, 1.35)


func _face(head: Node3D, shut: bool) -> void:
	(head.get_node(^"Eyes") as Node3D).visible = not shut
	(head.get_node(^"EyesShut") as Node3D).visible = shut


func view_m() -> float:
	return 6.6


func _aim(camera: IsoCamera, share: float) -> void:
	_marker.global_position = player().global_position.lerp(global_position + Vector3(0.2, 0.55, 0.3), share)
	camera.target = _marker if share > 0.0 else player()
