class_name SlipperHedgehog
extends RoomAnimal
## The hedgehog of the Quiet House. One follows it a few steps at a time and stands still in between. Steps are loud,
## and when it has heard too much it rolls up and then trots off to another corner.

const Props: GDScript = preload("res://scripts/world/place_animal_models.gd")
const SCALE: float = 0.046
## The corners of MoonMeetings.CORNERS: three along the back wall and three along the front.
const CORNERS: Array[Vector3] = [Vector3(-4.0, 0, -2.3), Vector3(0.1, 0, -2.3), Vector3(3.0, 0, -2.0),
		Vector3(-4.6, 0, 3.0), Vector3(-0.2, 0, 3.0), Vector3(5.3, 0, 3.0)]
## It goes from the back to the front between the two armchairs, and never through them.
const CROSS_X: float = -0.5
const TROT_MPS: float = 3.4
const ROLLED_S: float = 1.4
const SHOW_S: float = 3.8
const BESIDE_M: float = 0.95
const BODY_M: float = 0.32
## Toward the camera, and how far it turns away from there to look at the player.
const FRONT: float = PI * 1.25
const TURNS_RAD: float = 0.8

enum Do { TROT, LISTEN, ROLLED }

var doing: Do = Do.LISTEN
## How much it has heard, from 0 to 1.
var heard: float = 0.0
## The corner it goes to or sits in, counted along the plan's path.
var leg: int = 0
var stops: int = 0
var frights: int = 0
var _doing_s: float = 0.0
var _way: Array[Vector3] = []
var _rig: Node3D
var _ball: Node3D
var _head: Node3D
var _eyes: Node3D
var _eyes_shut: Node3D
var _ears: Array[Node3D] = []
var _feet: Array[Node3D] = []
var _bows: Array[Node3D] = []
var _hearing: Node3D
var _button: Node3D
var _turn: float = 0.0
var _gait: float = 0.0
var _was_at: Vector3 = Vector3.INF
var _steps_mps: float = 0.0


func _init(in_scene: WalkAreaScene) -> void:
	super(in_scene, "slipper_hedgehog", CORNERS[0])
	near_m = 2.6
	far_m = 40.0 # The whole room.
	settle(Vector3(1.0, 1.0, 1.0))


func _ready() -> void:
	_rig = Node3D.new()
	_rig.name = "Rig"
	_rig.scale = Vector3.ONE * SCALE
	add_child(_rig)
	Art.piece(_rig, "Body", Props.hedgehog_body)
	_head = Node3D.new()
	_head.name = "Head"
	_head.position = Vector3(0, 7.4, -5.6)
	_rig.add_child(_head)
	Art.piece(_head, "Skull", Props.hedgehog_head)
	_eyes = Art.piece(_head, "Eyes", Props.hedgehog_eyes)
	_eyes_shut = Art.piece(_head, "EyesShut", Props.hedgehog_eyes_shut)
	for s: int in [-1, 1]:
		_ears.append(Art.piece(_head, "Ear", Props.hedgehog_ear, Vector3(s * 3.5, 2.5, -1.4)))
	for at: Vector3 in [Vector3(-3.4, 0, -3.9), Vector3(3.4, 0, -3.9), Vector3(-3.5, 0, 4.4), Vector3(3.5, 0, 4.4)]:
		_feet.append(Art.piece(_rig, "Slipper", Props.slipper, at))
	_ball = Art.piece(self, "Ball", Props.hedgehog_ball)
	_ball.scale = Vector3.ONE * SCALE
	_button = Art.piece(self, "Button", Props.button)
	_button.scale = Vector3.ONE * SCALE
	_hearing = Node3D.new()
	_hearing.name = "Hearing"
	_hearing.rotation.y = PI * 0.25
	_hearing.position.y = 0.72
	_hearing.scale = Vector3.ONE * SCALE
	add_child(_hearing)
	for draw: Callable in [Props.bow_0, Props.bow_1, Props.bow_2]:
		_bows.append(Art.piece(_hearing, "Bow", draw))
	sign = make_sign(1.35)
	make_plan()
	position = corner(0)
	_turn = PI * 1.25


## At night the lights are out and it sleeps somewhere else.
static func is_out() -> bool:
	return not BedsCase.is_night(GameState.quiet_state)


func corner(nth: int) -> Vector3:
	return CORNERS[plan.path[mini(nth, plan.path.size() - 1)]]


func is_free() -> bool:
	return is_out() and not is_walking_home() and super()


## On its way to the corner where the next round starts. Nobody can start one until it is there.
func is_walking_home() -> bool:
	return stage == Stage.IDLE and not _way.is_empty()


func shows_sign() -> bool:
	return super() and not is_walking_home()


func use() -> void:
	super()
	if stage == Stage.READY:
		heard = 0.0
		stops = 0
		frights = 0
		leg = 0


func do(what: Do) -> void:
	doing = what
	_doing_s = 0.0


## Off to `at`, along the wall, across the middle and along the other wall.
func trot_to(at: Vector3) -> void:
	_way.clear()
	if signf(at.z) != signf(position.z) and absf(position.x - CROSS_X) > 0.3:
		_way.append(Vector3(CROSS_X, 0, position.z))
	if signf(at.z) != signf(position.z):
		_way.append(Vector3(CROSS_X, 0, at.z))
	_way.append(at)


func _next_corner() -> void:
	leg += 1
	heard = 0.0
	trot_to(corner(leg))
	do(Do.TROT)


func finish() -> void:
	super()
	make_plan()
	trot_to(corner(0))


## A new day has a new path, and it walks over to where that one starts.
func layout() -> void:
	var was := day
	super()
	if day != was and stage == Stage.IDLE:
		trot_to(corner(0))


func _process(delta: float) -> void:
	_listen_to_steps(delta)
	super(delta)


## How fast the player goes, whatever moves them.
func _listen_to_steps(delta: float) -> void:
	var at := player().global_position
	var off := at - _was_at if _was_at.is_finite() else Vector3.ZERO
	off.y = 0.0
	_was_at = at
	# Somebody set down elsewhere has not walked there.
	_steps_mps = off.length() / maxf(delta, 0.0001) if off.length() < 1.0 else 0.0


## How much one meter counts. Wider for RELAXED, as in the timed games, and nothing at all with the games off.
func loud_per_m() -> float:
	var mode := MinigameSettings.mode()
	if mode == MinigameSettings.Mode.OFF:
		return 0.0
	var run := float(words().run_times) if _steps_mps > float(words().run_mps) else 1.0
	return float(words().loud_per_m) * run / MinigameSettings.sweet_factor(mode)


func _move(delta: float) -> void:
	_doing_s += delta
	visible = is_out()
	if not visible:
		if stage != Stage.IDLE:
			go(Stage.IDLE)
			make_plan()
		click.enabled = false
		_way.clear()
		position = corner(0)
		return
	click.enabled = stage == Stage.IDLE and _way.is_empty()
	sign.visible = shows_sign()
	_walk(delta)
	match stage:
		Stage.READY:
			if _clock > 0.9:
				go(Stage.PLAY)
				_next_corner()
		Stage.PLAY:
			_play(delta)
		Stage.CHOOSE:
			if _answered:
				_answered = false
				show_reply(Vector3.UP * 0.7)
				if good:
					_sit_beside()
		Stage.SHOW:
			if _clock > SHOW_S:
				finish()
	_pose(delta)


func _walk(delta: float) -> void:
	var went_home := is_walking_home()
	var left := TROT_MPS * delta * (0.55 if stage in [Stage.IDLE, Stage.SHOW] else 1.0)
	_gait = 0.0
	while left > 0.0 and not _way.is_empty():
		var off := _way[0] - position
		if off.length() <= left:
			position = _way.pop_front()
			left -= off.length()
			continue
		position += off.normalized() * left
		_turn = MeetingsView.move_toward_angle(_turn, atan2(-off.x, -off.z), delta * 9.0)
		left = 0.0
	if not _way.is_empty():
		_gait = 1.0
	elif went_home:
		scene._hint_dirty = true


func _play(delta: float) -> void:
	match doing:
		Do.TROT:
			if _way.is_empty():
				do(Do.LISTEN)
		Do.LISTEN:
			if _steps_mps > 0.15:
				heard += _steps_mps * delta * loud_per_m()
			else:
				heard -= float(words().calm_per_s) * delta
			heard = maxf(heard, 0.0)
			if heard >= 1.0:
				frights += 1
				do(Do.ROLLED)
				if frights >= int(words().frights):
					go(Stage.CHOOSE)
					ask(-1)
				else:
					tell(words().curled)
			elif distance() <= float(words().reach_m):
				stops += 1
				if stops >= int(words().stops):
					go(Stage.CHOOSE)
					ask(plan.answer)
				else:
					tell(words().saw)
					_next_corner()
		Do.ROLLED:
			if _doing_s >= ROLLED_S:
				_next_corner()


## It comes the last bit by itself and sits down next to the player, where the camera sees it. When there is no free way
## to either side, it stays where it is, which is no more than a few steps from the player.
func _sit_beside() -> void:
	var at := player().global_position * Vector3(1, 0, 1)
	var best := INF
	_way.clear()
	for s: float in [1.0, -1.0]:
		for nearer: float in [0.1, 0.5, -0.4]:
			var to := at + ACROSS * s * sqrt(BESIDE_M * BESIDE_M - nearer * nearer) + TO_CAMERA * nearer
			# The nearer side, and level with the player if that is free.
			var far := position.distance_to(to) + absf(nearer - 0.1)
			if far < best and _is_clear(to):
				best = far
				_way = [to] as Array[Vector3]


## Whether it can walk straight to `to` without touching the furniture or a wall.
func _is_clear(to: Vector3) -> bool:
	var ask := PhysicsShapeQueryParameters3D.new()
	var form := SphereShape3D.new()
	form.radius = BODY_M
	ask.shape = form
	ask.collision_mask = 1
	ask.exclude = [scene.walker.get_rid()]
	var steps := ceili(position.distance_to(to) / 0.15)
	for i: int in range(1, steps + 1):
		ask.transform = Transform3D(Basis.IDENTITY, position.lerp(to, float(i) / steps) + Vector3.UP * 0.5)
		if not get_world_3d().direct_space_state.intersect_shape(ask, 1).is_empty():
			return false
	return true


func _pose(delta: float) -> void:
	var calm := GameSettings.reduced_effects()
	var rolled := (stage == Stage.PLAY and doing == Do.ROLLED) or (stage == Stage.CHOOSE and doing == Do.ROLLED) or (stage == Stage.SHOW and not good)
	_ball.visible = rolled
	_rig.visible = not rolled
	_button.visible = stage == Stage.SHOW and good and plan.id == "button" and _clock > 0.5
	var listens := stage == Stage.PLAY and doing == Do.LISTEN
	for i: int in 3:
		_bows[i].visible = listens and heard > [0.12, 0.42, 0.72][i]
	_hearing.scale = Vector3.ONE * SCALE * (1.0 if calm or heard < 0.72 else 1.0 + sin(_life * 26.0) * 0.07)
	_hearing.rotation.y = PI * 0.25
	if rolled:
		_ball.rotation = Vector3(0, PI * 1.25, 0.0 if calm else sin(_life * 21.0) * 0.05 * (1.0 - beat(_clock, 0.0, 1.0)))
		_ball.scale = Vector3.ONE * SCALE * (1.0 if calm else 1.0 + sin(_life * 2.4) * 0.02)
		_turn = PI * 1.25
		return
	if _gait == 0.0:
		var off := clampf(wrapf(heading(global_position, FRONT) - FRONT, -PI, PI), -TURNS_RAD, TURNS_RAD)
		_turn = MeetingsView.move_toward_angle(_turn, FRONT + off, delta * TURN_RAD_S)
	var up := 0.0
	var nod := 0.0 if calm else sin(_life * 1.6) * 0.04
	var tilt := 0.0
	var look := 0.0
	var ears := 0.0 if calm else sin(_life * 2.3) * 0.05
	var shut := blinks(1.3)
	var turn_by := 0.0
	var roll := 0.0
	var squash := 1.0
	if _gait > 0.0:
		up = 0.0 if calm else absf(sin(_life * 13.0)) * 0.035
		tilt = 0.0 if calm else sin(_life * 13.0) * 0.05
	elif listens:
		ears = 0.22 * minf(heard * 2.0, 1.0) + (0.0 if calm or heard < 0.1 else sin(_life * 17.0) * 0.06)
		nod = -0.14 * heard
	elif stage == Stage.IDLE:
		# It sniffs about.
		look = 0.0 if calm else sin(_life * 0.7) * 0.3
		nod += 0.0 if calm else maxf(sin(_life * 0.45), 0.0) * 0.22
	elif stage == Stage.SHOW and _way.is_empty():
		match plan.id:
			"sit":
				tilt = 0.14
				shut = _clock > 1.6
				if not calm:
					_feet[0].position.y = absf(sin(_life * 5.0)) * 0.9 * beat(_clock, 1.0, 1.3) * (1.0 - beat(_clock, 2.6, 2.9))
			"sniff":
				nod = 0.3 * beat(_clock, 0.5, 0.9) - 0.6 * beat(_clock, 1.5, 1.9) + 0.9 * beat(_clock, 1.95, 2.1) - 0.6 * beat(_clock, 2.3, 2.7)
				shut = _clock > 1.6 and _clock < 2.4
				if not calm and _clock > 0.8 and _clock < 1.5:
					nod += sin(_life * 24.0) * 0.05
			"nap":
				squash = lerpf(1.0, 0.86, beat(_clock, 0.6, 1.1)) + (0.0 if calm else sin(_life * 1.8) * 0.02)
				nod = 0.34 * beat(_clock, 0.6, 1.1)
				shut = _clock > 0.7
			"button":
				nod = 0.25
				look = 0.0 if calm else sin(_life * 2.0) * 0.2
			"dance":
				turn_by = TAU * 3.0 * smoothstep(0.3, 3.0, _clock)
				up = 0.0 if calm else absf(sin(_life * 8.0)) * 0.05
				shut = true
			"slipper":
				nod = 0.28 * (1.0 - beat(_clock, 1.6, 2.0))
				look = 0.5 * (1.0 - beat(_clock, 1.6, 2.0))
			"belly":
				roll = PI * 0.93 * smoothstep(0.3, 1.0, _clock)
				shut = _clock > 1.3
				up = 0.2 * sin(beat(_clock, 0.3, 1.0) * PI)
	_rig.rotation = Vector3(0, _turn + turn_by, tilt)
	_rig.position = Vector3.UP * up
	if roll > 0.0:
		# Onto its back, with its feet in the air.
		_rig.basis = Basis(Vector3.UP, PI * 1.5) * Basis(Vector3.BACK, roll)
		_rig.position = Vector3.UP * (up + 0.6 * sin(roll * 0.5))
	_rig.scale = Vector3(1.0, squash, 1.0) * SCALE
	_head.rotation = Vector3(-nod, look, 0)
	_eyes.visible = not shut
	_eyes_shut.visible = shut
	for i: int in 2:
		_ears[i].rotation = Vector3(0.15, 0, (-1.0 if i == 1 else 1.0) * (0.42 - ears * 1.4))
		_ears[i].scale = Vector3(1, 1.0 + ears * 1.3, 1)
	for i: int in 4:
		var swing := sin(_life * 13.0 + (PI if i in [1, 2] else 0.0)) if _gait > 0.0 else 0.0
		if roll > 0.0 and not calm:
			swing = sin(_life * 6.0 + i * 1.4) * 0.5
		var home: Vector3 = [Vector3(-3.4, 0, -3.9), Vector3(3.4, 0, -3.9), Vector3(-3.5, 0, 4.4), Vector3(3.5, 0, 4.4)][i]
		var lifted := _feet[i].position.y if plan.id == "sit" and i == 0 and stage == Stage.SHOW else maxf(swing, 0.0) * 1.3
		_feet[i].position = home + Vector3(0, lifted, -swing * 1.5)
		# The lost slipper lies next to it until it is on again.
		if plan.id == "slipper" and i == 1 and stage == Stage.SHOW and good and _way.is_empty():
			var on := beat(_clock, 1.5, 2.1)
			_feet[i].position = home + Vector3(5.5 * (1.0 - on), sin(on * PI) * 3.0, -4.5 * (1.0 - on))
	if _button.visible:
		var ahead := Basis(Vector3.UP, _turn) * Vector3.FORWARD
		_button.position = ahead * 0.62 + Vector3.UP * 0.05


## The room stays in sight while one follows it, and the picture comes closer at the end.
func wants_close() -> bool:
	return stage == Stage.SHOW


func view_m() -> float:
	return 8.0
