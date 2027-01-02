class_name GardenMole
extends RoomAnimal
## The mole of the winter garden. It digs from hill to hill, and one follows the earth it throws up and knocks on the
## hill that shakes before it digs on.

const Models: GDScript = preload("res://scripts/world/garden_mole_models.gd")
## The cells of its hills, in the order that MoonMeetings counts them: none next to the crank, the dial or the hen.
const HILLS: Array[Vector2i] = [Vector2i(6, 4), Vector2i(4, 8), Vector2i(9, 5), Vector2i(8, 8)]
const DIG_MPS: float = 4.6
const UP_S: float = 1.3
const SHOW_S: float = 3.8
const DOWN_M: float = -1.25
## Toward the camera, and how far it turns away from there to look at the player.
const FRONT: float = PI * 1.25
const TURNS_RAD: float = 0.7
const CLODS: int = 5

enum Do { DIG, SHAKE, UP }

var doing: Do = Do.DIG
## The hill it is in or digs to, counted along the plan's path.
var leg: int = 0
var pops: int = 0
var misses: int = 0
var hills: Array[Node3D] = []
var _doing_s: float = 0.0
## Where it digs to. INF while it sits in a hill.
var _to: Vector3 = Vector3.INF
var _up: float = 1.0
var _turn: float = FRONT
var _rig: Node3D
var _bump: Node3D
var _eyes: Node3D
var _eyes_shut: Node3D
var _paws: Array[Node3D] = []
var _clods: Array[Node3D] = []
var _things: Dictionary[String, Node3D] = {}


func _init(in_scene: WalkAreaScene) -> void:
	super(in_scene, "garden_mole", in_scene.area.cell_to_world(HILLS[0]))
	near_m = 2.6
	far_m = 60.0 # The whole room.
	settle(Vector3(1.7, 1.4, 1.7))


func _ready() -> void:
	for i: int in HILLS.size():
		var hill: Node3D = Models.piece(place(), "MoleHill%d" % i, Models.hill, scene.area.cell_to_world(HILLS[i]))
		hill.rotation.y = i * 1.3
		hills.append(hill)
	_rig = Node3D.new()
	_rig.name = "Rig"
	add_child(_rig)
	Models.piece(_rig, "Body", Models.body)
	_eyes = Models.piece(_rig, "Eyes", Models.eyes)
	_eyes_shut = Models.piece(_rig, "EyesShut", Models.eyes_shut)
	for s: int in [-1, 1]:
		_paws.append(Models.piece(_rig, "Paw", Models.paw))
	_things = {"helmet": Models.piece(_rig, "Thimble", Models.thimble), "glasses": Models.piece(_rig, "Glasses", Models.glasses),
		"flower": Models.piece(_rig, "Daisy", Models.daisy), "worm": Models.piece(_paws[1], "Worm", Models.worm, Vector3(0, 0.24, -0.04))}
	_bump = Models.piece(self, "Bump", Models.bump)
	for i: int in CLODS:
		_clods.append(Models.piece(self, "Clod", Models.clod))
	sign = make_sign(1.75)
	make_plan()
	position = hill_at(0)
	_pose(0.0)


func hill_at(nth: int) -> Vector3:
	return scene.area.cell_to_world(HILLS[plan.path[mini(nth, plan.path.size() - 1)]])


## On its way to the hill where the next round starts.
func is_digging_home() -> bool:
	return stage == Stage.IDLE and _to.is_finite()


func is_free() -> bool:
	return not is_digging_home() and super()


func shows_sign() -> bool:
	return super() and not is_digging_home()


## Whether one can knock now.
func is_shaking() -> bool:
	return stage == Stage.PLAY and doing == Do.SHAKE


func pick() -> Clickable:
	return click if (is_shaking() and is_free() and distance() <= near_m) else super()


func arm() -> void:
	click.enabled = is_shaking() or (stage == Stage.IDLE and not is_digging_home())
	click.verb = words().knock if stage == Stage.PLAY else words().verb
	click.hint = "%s: %s" % [words().name, click.verb]


func use() -> void:
	if is_shaking():
		knock()
		return
	super()
	if stage == Stage.READY:
		leg = 0
		pops = 0
		misses = 0


func do(what: Do) -> void:
	doing = what
	_doing_s = 0.0
	arm()
	scene._hint_dirty = true


## With the games off it waits for the player, and comes up for good the first time.
func shake_s() -> float:
	var mode := MinigameSettings.mode()
	return INF if mode == MinigameSettings.Mode.OFF else float(words().shake_s) * MinigameSettings.sweet_factor(mode)


func pops_needed() -> int:
	return 1 if MinigameSettings.mode() == MinigameSettings.Mode.OFF else int(words().pops)


func knock() -> void:
	if not is_free():
		return
	if distance() > near_m:
		tell(too_far())
		return
	pops += 1
	do(Do.UP)
	if pops >= pops_needed():
		go(Stage.CHOOSE)
		ask(plan.answer)
	else:
		tell(words().up)


func _next_hill() -> void:
	leg += 1
	_to = hill_at(leg)
	do(Do.DIG)


func _dig_home() -> void:
	var home := hill_at(0)
	_to = home if position.distance_to(home) > 0.1 else Vector3.INF
	arm()


func finish() -> void:
	super()
	make_plan()
	_dig_home()


func layout() -> void:
	var was := day
	super()
	if day != was and stage == Stage.IDLE:
		_dig_home()


func _move(delta: float) -> void:
	_doing_s += delta
	sign.visible = shows_sign()
	_dig(delta)
	match stage:
		Stage.READY:
			if _clock > 0.9:
				go(Stage.PLAY)
				_next_hill()
		Stage.PLAY:
			_play()
		Stage.CHOOSE:
			if _answered:
				_answered = false
				show_reply(Vector3.UP * 1.2)
		Stage.SHOW:
			if _clock > SHOW_S:
				finish()
	_pose(delta)


func _dig(delta: float) -> void:
	# It goes down before it digs off.
	if not _to.is_finite() or _up > 0.05:
		return
	position = position.move_toward(_to, DIG_MPS * delta)
	if position.distance_to(_to) < 0.001:
		_to = Vector3.INF
		arm()
		scene._hint_dirty = true


func _play() -> void:
	match doing:
		Do.DIG:
			if not _to.is_finite():
				do(Do.SHAKE)
		Do.SHAKE:
			if _doing_s > shake_s():
				misses += 1
				if misses >= int(words().misses):
					go(Stage.CHOOSE)
					ask(-1)
				else:
					tell(words().missed)
					_next_hill()
		Do.UP:
			if _doing_s > UP_S:
				_next_hill()


## Whether it has to be out of its hill now.
func is_up() -> bool:
	match stage:
		Stage.IDLE:
			return not _to.is_finite()
		Stage.READY:
			return _clock < 0.6
		Stage.PLAY:
			return doing == Do.UP and _doing_s < UP_S - 0.25
	return true


func _pose(delta: float) -> void:
	var calm := GameSettings.reduced_effects()
	_up = move_toward(_up, float(is_up()), delta * 4.5)
	_rig.visible = _up > 0.02
	var digs := _to.is_finite() and _up <= 0.05
	# Under the flower beds nobody sees where it goes.
	_bump.visible = digs and not scene.area.is_solid(scene.area.world_to_cell(global_position))
	_bump.rotation.y = 0.0 if calm else _life * 3.0
	_bump.scale = Vector3.ONE * (1.0 if calm else 1.0 + sin(_life * 19.0) * 0.06)
	for i: int in CLODS:
		var clod := _clods[i]
		clod.visible = is_shaking() or (_bump.visible and not calm)
		var hop := 0.5 if calm else absf(sin(_life * 7.0 + i * 1.3))
		var out := i * TAU / CLODS + 0.4
		clod.position = Vector3(sin(out) * 0.42, 0.24 + hop * (0.5 if is_shaking() else 0.25), cos(out) * 0.42)
	for i: int in hills.size():
		var mine: bool = is_shaking() and hills[i].position.distance_to(position) < 0.1
		hills[i].scale = Vector3.ONE * (1.0 if not mine or calm else 1.0 + sin(_life * 23.0) * 0.05)
	if not _rig.visible:
		return
	var off := clampf(wrapf(heading(global_position, FRONT) - FRONT, -PI, PI), -TURNS_RAD, TURNS_RAD)
	_turn = MeetingsView.move_toward_angle(_turn, FRONT + off, delta * TURN_RAD_S)
	# It comes up a little too high and settles.
	var rise := _up if calm else _up + sin(_up * PI) * 0.16
	var nod := 0.0 if calm else sin(_life * 1.7) * 0.05
	var tilt := 0.0
	var turn_by := 0.0
	var lift := 0.0
	var shut := blinks(0.8)
	# The paws rest on the rim of the hill.
	var paw_up: Array[float] = [0.0, 0.0]
	var paw_turn: Array[float] = [0.0, 0.0]
	for id: String in _things:
		_things[id].visible = stage == Stage.SHOW and good and plan.id == id
	if stage == Stage.IDLE and not calm:
		nod += maxf(sin(_life * 0.6), 0.0) * 0.14 + sin(_life * 11.0) * 0.012
	elif stage in [Stage.PLAY, Stage.CHOOSE]:
		paw_up = [0.42, 0.42]
		paw_turn = [0.3, -0.3]
	elif stage == Stage.SHOW and not good:
		tilt = 0.0 if calm else sin(_life * 9.0) * 0.05 * (1.0 - beat(_clock, 0.8, 1.4))
		shut = true
	elif stage == Stage.SHOW:
		match plan.id:
			"wave":
				var wag := 0.0 if calm else sin(_life * 9.0) * 0.4
				paw_up = [0.5, 0.5]
				paw_turn = [0.35 + wag, -0.35 + wag]
			"helmet":
				nod = 0.28
				lift = 0.0 if calm else -0.06 * absf(sin(_clock * 6.0)) * (1.0 - beat(_clock, 1.5, 1.6))
				shut = _clock < 1.6
			"glasses":
				shut = false
				nod = -0.1 if _clock < 1.3 else (0.1 if calm else 0.14 + sin(_life * 7.0) * 0.14)
			"worm":
				paw_up[1] = 0.34
				paw_turn[1] = 0.0 if calm else sin(_life * 3.0) * 0.14
				tilt = 0.08
			"sneeze":
				for i: int in 3:
					var at := _clock - 0.5 - i * 0.9
					nod += -0.3 * beat(at, 0.0, 0.4) + 0.75 * beat(at, 0.4, 0.48) - 0.45 * beat(at, 0.55, 0.8)
				shut = true
			"flower":
				tilt = 0.0 if calm else sin(_life * 2.4) * 0.1
				shut = _clock > 1.2
			"spin":
				turn_by = TAU * 3.0 * smoothstep(0.2, 2.6, _clock)
				paw_up = [0.3, 0.3]
				paw_turn = [0.9, -0.9]
				shut = true
				for i: int in CLODS:
					_clods[i].visible = not calm and _clock < 2.6
					var fly := fposmod(_clock * 1.3 + i * 0.2, 1.0)
					var way := i * TAU / CLODS + _clock
					_clods[i].position = Vector3(sin(way) * (0.4 + fly * 0.8), 0.3 + sin(fly * PI) * 0.7, cos(way) * (0.4 + fly * 0.8))
	_rig.position = Vector3.UP * (lerpf(DOWN_M, 0.12, rise) + lift)
	_rig.rotation = Vector3(-nod, _turn + turn_by, tilt)
	_eyes.visible = not shut
	_eyes_shut.visible = shut
	for i: int in 2:
		var s := -1.0 if i == 0 else 1.0
		_paws[i].position = Vector3(s * 0.36, 0.26 + paw_up[i], -0.2)
		_paws[i].rotation = Vector3(-0.9 if paw_up[i] == 0.0 else -0.1, 0, paw_turn[i] - s * 0.1)


## The whole room is in sight while one runs after it, and the picture comes closer at the end.
func wants_close() -> bool:
	return stage == Stage.SHOW


func view_m() -> float:
	return 8.0
