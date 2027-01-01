class_name CrateCrab
extends MoonAnimal
## The crab on Deimos that lives in an old crate. It knocks from inside, and one knocks back just as often. After
## every right answer the lid goes up a little more, and after the last one it comes out with the crate on its back.

const Props: GDScript = preload("res://scripts/world/far_animal_models.gd")
const AT := Vector3(10.0, 0.0, 5.5)
## The box one clicks on.
const BOX := Vector3(2.0, 1.8, 2.0)
const SCALE: float = 0.052
const REST: float = -2.35
const DOTS: int = 6
const DOT_M: float = 0.27
const DOTS_UP_M: float = 1.75
const START_S: float = 0.6
const NOD_S: float = 1.1
const HOP_S: float = 0.24
const SHOW_S: float = 4.0
## Nobody knocks for this long, so it knocks once more.
const AGAIN_S: float = 7.0
## How far the lid is open after none, one, two and all of the rounds.
const LID: Array[float] = [0.0, 0.3, 0.62, 1.75]
const HIGH: Array[float] = [-3.5, 0.2, 3.4, 8.4]

## It knocks, it listens, or it has heard enough and makes up its mind.
enum Do { KNOCK, LISTEN, NOD }

var rig: Node3D
var knock_click: Clickable
var sign: Label3D
var doing: Do = Do.KNOCK
var step: int = 0
## Its own knocks so far in this round, and the player's.
var heard: int = 0
var knocked: int = 0
var patience: int = 0
var _doing_s: float = 0.0
var _hop_s: float = 0.0
var _lid: Node3D
var _crab: Node3D
var _stalks: Node3D
var _claws: Array[Node3D] = []
var _legs: Array[Node3D] = []
var _gold: Array[Node3D] = []
var _teal: Array[Node3D] = []
var _spoon: Node3D
var _marker: Node3D
var _open: float = 0.0
var _up: float = HIGH[0]
var _stand: float = 0.0
var _turn: float = REST
var _from: Vector3
var _right: bool = false


func _ready() -> void:
	near_m = 3.8
	# It stands beside the trail, so the trail is laid as if it were not there.
	set_meta(ZoneTrailsOpen.DAILY_META, true)
	rig = Node3D.new()
	rig.name = "Rig"
	rig.scale = Vector3.ONE * SCALE
	add_child(rig)
	Art.piece(rig, "Crate", Props.crate)
	_lid = Art.piece(rig, "Lid", Props.crate_lid, Vector3(0, 12.0, 8.6))
	_crab = Node3D.new()
	_crab.name = "Crab"
	rig.add_child(_crab)
	Art.piece(_crab, "Body", Props.crab_body)
	_stalks = Node3D.new()
	_stalks.name = "Stalks"
	_crab.add_child(_stalks)
	Art.piece(_stalks, "Stalk", Props.crab_stalks)
	Art.piece(_stalks, "Eyes", Props.crab_eyes)
	Art.piece(_stalks, "EyesShut", Props.crab_eyes_shut)
	for s: int in [-1, 1]:
		Art.bubble(_stalks, "Glass", 5.4, Vector3(s * 2.75, 4.7, -2.4))
	_claws.append(Art.piece(_crab, "ClawSmall", Props.crab_claw_small, Vector3(-6.4, -0.4, -2.0)))
	_claws.append(Art.piece(_crab, "ClawBig", Props.crab_claw_big, Vector3(6.4, -0.4, -2.0)))
	_spoon = Art.piece(_claws[0], "Spoon", Props.spoon, Vector3(-2.5, 7.0, -1.2))
	for i: int in 3:
		for s: int in [-1, 1]:
			var leg: Node3D = Art.piece(rig, "Leg", Props.crab_leg, Vector3(s * 9.5, 0, -5.0 + i * 5.0))
			leg.rotation.y = 0.0 if s > 0 else PI
			_legs.append(leg)
	for i: int in DOTS:
		_gold.append(Art.piece(self, "Gold", Props.knock_gold))
		_teal.append(Art.piece(self, "Teal", Props.knock_teal))
	_marker = Node3D.new()
	add_child(_marker)
	MaybeYardProps.solid_box(self, 1.35, 1.35)
	make_plan()
	_pose(1.0)


func settle(size: Vector3) -> void:
	super(size)
	sign = make_sign(1.75)
	knock_click = make_click(Vector3(0, 0.7, 0), Vector3(2.4, 1.7, 2.4), words().knock)
	knock_click.name = "KnockClick"
	knock_click.clicked.connect(knock)
	arm()


func pick() -> Clickable:
	if stage != Stage.PLAY:
		return super()
	return knock_click if is_free() and doing == Do.LISTEN else null


func arm() -> void:
	super()
	if knock_click != null:
		knock_click.enabled = stage == Stage.PLAY


## While one plays, the key knocks, whatever a pad has picked out.
func _unhandled_input(event: InputEvent) -> void:
	if stage == Stage.PLAY and event.is_action_pressed(&"interact") and is_free():
		get_viewport().set_input_as_handled()
		knock()


func knock() -> void:
	if stage != Stage.PLAY or not is_free() or doing != Do.LISTEN or knocked >= DOTS:
		return
	knocked += 1
	_doing_s = 0.0
	_hop_s = HOP_S * 0.6


func do(what: Do) -> void:
	doing = what
	_doing_s = 0.0


## How long it waits after the last knock before it takes that as the whole answer.
static func listen_s() -> float:
	return float(MoonMeetings.words("crate_crab").listen_s) * maxf(MinigameSettings.sweet_factor(MinigameSettings.mode()), 1.0)


## The time from one of its knocks to the next.
func beat_s(nth: int) -> float:
	var long: bool = plan.pauses[(step * 2 + nth) % plan.pauses.size()]
	return float(words().beat_s) * (1.7 if long else 1.0) / maxf(MinigameSettings.speed_factor(MinigameSettings.mode()), 0.4)


func rounds_done() -> int:
	return step


func _move(delta: float) -> void:
	_doing_s += delta
	_hop_s = maxf(_hop_s - delta, 0.0)
	sign.visible = shows_sign()
	match stage:
		Stage.IDLE:
			if day != GameClock.get_day_index():
				make_plan()
			step = 0
			# Now and then there is a knock in there, when somebody is near.
			if distance() < NOTICE_M and not GameSettings.reduced_effects() and fposmod(_life, 4.0) < delta:
				_hop_s = HOP_S
		Stage.READY:
			if _clock >= START_S and _stand == 0.0:
				step = 0
				patience = int(words().patience)
				go(Stage.PLAY)
				_listen_again()
		Stage.PLAY:
			_play()
		Stage.CHOOSE:
			if _answered:
				_answered = false
				show_reply(Vector3.UP * 1.3)
		Stage.SHOW:
			if not good:
				step = 0
			if _clock > SHOW_S:
				finish()
	_pose(delta)


func _listen_again() -> void:
	heard = 0
	knocked = 0
	do(Do.KNOCK)


func _play() -> void:
	match doing:
		Do.KNOCK:
			if heard < plan.rounds[step]:
				if _doing_s >= (0.7 if heard == 0 else beat_s(heard)):
					heard += 1
					_doing_s = 0.0
					_hop_s = HOP_S
			elif _doing_s >= 0.9:
				do(Do.LISTEN)
		Do.LISTEN:
			if knocked == 0:
				if _doing_s >= AGAIN_S:
					_listen_again()
			elif _doing_s >= listen_s():
				_right = knocked == plan.rounds[step]
				if _right:
					step += 1
				else:
					patience -= 1
					if patience > 0:
						tell(words().wrong.format({"its": plan.rounds[step], "yours": knocked}))
				do(Do.NOD)
		Do.NOD:
			if patience <= 0:
				go(Stage.CHOOSE)
				ask(-1)
			elif step >= plan.rounds.size():
				go(Stage.CHOOSE)
				ask(plan.answer)
			elif _doing_s >= NOD_S:
				_listen_again()


func _pose(delta: float) -> void:
	var calm := GameSettings.reduced_effects()
	var show := stage == Stage.SHOW and good
	var ease := 1.0 - exp(-7.0 * delta)
	var done := clampi(step, 0, 3) if stage != Stage.IDLE else 0
	# While it knocks it goes down into the crate again, but leaves the lid as it is.
	var want_open := LID[done]
	var want_up := HIGH[done]
	var shut := blinks()
	var tilt := 0.0
	var look := 0.0
	var arms: Array[float] = [0.0, 0.0]
	_spoon.visible = false
	if show and plan.id == "shy":
		var hides := smoothstep(0.7, 1.0, _clock) * (1.0 - smoothstep(1.9, 2.2, _clock))
		want_open = lerpf(want_open, 0.06, hides)
		want_up = lerpf(want_up, HIGH[0], hides)
		ease = 1.0 - exp(-14.0 * delta)
	_open = want_open if delta >= 1.0 else lerpf(_open, want_open, ease)
	_up = want_up if delta >= 1.0 else lerpf(_up, want_up, ease)
	_stand = move_toward(_stand, float(show and plan.id != "shy" and _clock < SHOW_S - 0.5), delta * 2.6)
	var at := Vector3.ZERO
	var turned := REST
	var walks := false
	if player() != null and (stage != Stage.IDLE or distance() < NOTICE_M):
		turned = REST + clampf(wrapf(heading(global_position, REST) - REST, -PI, PI), -0.5, 0.5) * float(step > 0)
	if show:
		var to_you := player().global_position - global_position
		to_you.y = 0.0
		match plan.id:
			"turn":
				walks = _clock > 0.5 and _clock < 2.9
				turned = REST + TAU * smoothstep(0.5, 2.9, _clock)
			"shake":
				arms[0] = -0.9 * smoothstep(0.5, 0.9, _clock)
				if not calm and _clock > 1.0 and _clock < 2.4:
					arms[0] += sin(_clock * 11.0) * 0.16
				if _clock < 0.1:
					_from = to_you.limit_length(maxf(to_you.length() - 1.15, 0.0)).limit_length(2.4)
				at = _from * smoothstep(0.2, 0.9, _clock) * (1.0 - smoothstep(2.9, 3.6, _clock))
				walks = _clock < 0.9 or _clock > 2.9
			"spoon":
				_spoon.visible = true
				arms[0] = -0.45 * smoothstep(0.4, 0.8, _clock)
				look = -0.35
			"dance":
				var beat_now := beat(_clock, 0.5, 3.1)
				at = ACROSS * sin(beat_now * TAU) * 0.55
				walks = beat_now > 0.0 and beat_now < 1.0
				arms = [-0.5 + (0.0 if calm else sin(_clock * 9.0) * 0.4), -0.5 - (0.0 if calm else sin(_clock * 9.0) * 0.4)]
				tilt = 0.0 if calm else sin(_clock * 9.0) * 0.08
			"helmet":
				if _clock < 0.1:
					_from = to_you.limit_length(maxf(to_you.length() - 1.0, 0.0)).limit_length(2.4)
				at = _from * smoothstep(0.2, 0.9, _clock) * (1.0 - smoothstep(2.9, 3.6, _clock))
				walks = _clock < 0.9 or _clock > 2.9
				arms[1] = -0.5 * smoothstep(0.8, 1.1, _clock)
				if _clock > 1.2 and _clock < 2.3:
					arms[1] -= 0.0 if calm else maxf(sin((_clock - 1.2) * 11.0), 0.0) * 0.5
			"lap":
				var lap := smoothstep(0.3, 3.2, _clock)
				var middle := ACROSS * 0.6 + TO_CAMERA * 0.35
				at = middle + (-middle).rotated(Vector3.UP, lap * TAU)
				walks = lap > 0.0 and lap < 1.0
				turned = REST + (0.0 if calm else sin(lap * TAU * 2.0) * 0.3)
	if show and plan.id == "turn":
		_turn = wrapf(turned, -PI, PI)
	else:
		_turn = turned if delta >= 1.0 else MeetingsView.move_toward_angle(_turn, turned, delta * TURN_RAD_S)
	var hop := sin(_hop_s / HOP_S * PI) if _hop_s > 0.0 and not calm else 0.0
	rig.position = at + Vector3.UP * (hop * 0.07 + _stand * 0.3)
	rig.rotation = Vector3(0, _turn, hop * 0.035 * (1.0 if (heard + knocked) % 2 else -1.0) + tilt)
	if walks and not calm:
		rig.position.y += absf(sin(_life * 11.0)) * 0.035
	_lid.rotation.x = _open + hop * 0.1
	_crab.position = Vector3(0, _up + (0.0 if calm else sin(_life * 2.1) * 0.15), -1.2 if _open > 1.0 else 0.6)
	_crab.visible = _open > 0.03
	_stalks.position = Vector3(0, 5.2 + (0.0 if calm else sin(_life * 1.6) * 0.2), 0.0)
	_stalks.rotation = Vector3(look, 0, 0.0 if calm else sin(_life * 1.3) * 0.05)
	if stage == Stage.PLAY and doing == Do.NOD:
		_stalks.rotation.x += sin(_doing_s * 9.0) * 0.2 if _right else 0.0
		_stalks.rotation.y = 0.0 if _right else sin(_doing_s * 11.0) * 0.4
	(_stalks.get_node(^"Eyes") as Node3D).visible = not shut
	(_stalks.get_node(^"EyesShut") as Node3D).visible = shut
	for i: int in 2:
		_claws[i].visible = done >= 2
		_claws[i].rotation = Vector3(arms[i], 0, 0)
	for i: int in _legs.size():
		var s := i % 2 * 2 - 1
		_legs[i].visible = _stand > 0.03
		_legs[i].position.y = lerpf(5.0, 0.0, _stand)
		_legs[i].rotation = Vector3(0, (0.0 if s > 0 else PI) + (sin(_life * 13.0 + i * 2.2) * 0.35 if walks and not calm else 0.0), 0)
	_show_dots()


## Its knocks are gold and stay until the player has to remember them. The player's own are teal.
func _show_dots() -> void:
	var playing := stage == Stage.PLAY
	var easy := MinigameSettings.mode() == MinigameSettings.Mode.OFF
	var golds := heard if playing and (doing == Do.KNOCK or easy) else 0
	var teals := knocked if playing and doing != Do.KNOCK else 0
	for row: int in 2:
		var dots: Array[Node3D] = _gold if row == 0 else _teal
		var count: int = golds if row == 0 else teals
		for i: int in DOTS:
			dots[i].visible = i < count
			dots[i].position = Vector3.UP * (DOTS_UP_M + (0.3 if row == 0 and easy and teals > 0 else 0.0)) + ACROSS * (i - (count - 1) * 0.5) * DOT_M
			dots[i].scale = Vector3.ONE * (1.0 + (0.5 * _hop_s / HOP_S if i == count - 1 else 0.0))


func view_m() -> float:
	return 6.4


func _aim(camera: IsoCamera, share: float) -> void:
	_marker.global_position = player().global_position.lerp(global_position + Vector3(0, 0.7, 0), share * 0.85)
	camera.target = _marker if share > 0.0 else player()
