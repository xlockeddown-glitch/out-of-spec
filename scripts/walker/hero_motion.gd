class_name HeroMotion
extends WalkerMotion
## How the three main characters move on foot: a walk and a run whose planted foot stays
## planted and rolls from heel to toe, arms of their own, weight that shifts while they stand,
## and small habits of their own. HeroLife adds what happens around them. The vehicles, tools and games start from the poses of WalkerMotion.
## Looks only, like WalkerMotion. Every number here is a [PLACEHOLDER].

enum { HIP_X, HIP_Y, PITCH, YAW, ROLL, STRETCH, HEAD_PITCH, HEAD_YAW, HEAD_ROLL, ARMS }
enum { SWING, OUT, TURN, BEND, HAND, ARM_SIZE }
const CHANNELS: int = ARMS + ARM_SIZE * 2
## Where a hand holds the handlebar of a scooter, measured from the ground.
const SCOOTER_GRIP := Vector3(0.31, 1.085, -0.485)

## Below the first speed it strolls. Above the second it is at a full run.
const STROLL_MPS: float = 0.8
const RUN_MPS: float = 6.5
## Where the running arms take over from the walking ones.
const ARMS_FROM_MPS: float = 4.3
const ARMS_TO_MPS: float = 6.4
## How far a planted foot travels, in leg lengths, and the share of the stride it is planted.
const REACH := Vector2(0.98, 1.24)
const STANDS := Vector2(0.62, 0.28)
## The foot lands on its heel and leaves from its toe.
const HEEL_RAD := Vector2(0.38, 0.30)
const TOE_RAD := Vector2(0.62, 1.05)
const SWING_LIFT_M := Vector2(0.05, 0.15)
## The springs the body follows its pose on, in turns a second.
const BODY_HZ: float = 6.0
const ARM_HZ: float = 5.0
const HEAD_HZ: float = 3.6
const WALK_HZ: float = 7.5
const CALM: float = 0.72
const HABIT_S: float = 2.4
## Two small jumps with the arms up.
const CHEER_S: float = 1.1
const REACH_PER_S: float = 18.0
const LOOK_S: float = 2.3
const LOOK_YAW: Array[float] = [0.0, 0.50, 0.12, -0.55, -0.10, 0.0, 0.34, -0.38]
const LOOK_PITCH: Array[float] = [0.0, 0.08, -0.16, 0.05, 0.16, -0.05]
## The same for the one that looks about in jerks.
const PERKY_S: float = 0.9
const PERKY_YAW: Array[float] = [0.0, 0.62, 0.62, 0.15, -0.70, -0.70, -0.30, 0.0, 0.0, 0.0, 0.45, -0.45, 0.0]
const PERKY_ROLL: Array[float] = [0.0, 0.0, 0.26, 0.0, 0.0, -0.26, 0.0, 0.0, 0.30, 0.30, 0.0, 0.0]
const SHUT_EVERY_S: float = 3.6
## Which way the pick's shaft points from the lower hand, and how far up it the other hand is.
const PICK_READY := Vector3(-0.10, 0.62, -0.72)
const PICK_BACK := Vector3(0.12, 0.75, 0.62)
const PICK_DOWN := Vector3(-0.04, -0.02, -1.0)
const PICK_UP := Vector3(0.10, 1.0, 0.0)
const PICK_HANDS_M: float = 0.20
## How far under the upper hand the other one holds the fishing pole.
const POLE_HANDS_M: float = 0.17
## The cup in its own model units: its size, the tip of its straw, and where a hand holds it.
const CUP_SCALE: float = 0.036
const CUP_STRAW := Vector3(1.34, 8.9, 0.0)
const CUP_HELD_AT := Vector3(-0.058, -0.125, -0.052)
const MOUTH := Vector3(0.0, 0.075, -0.225)

var _pose: PackedFloat32Array
var _to: PackedFloat32Array
var _going: PackedFloat32Array
var _run: float = 0.0
var _slow_speed: float = 0.0
var _turning: float = 0.0
var _smiles: bool = false
## Hips that sink so the planted legs reach the ground.
var _sink: float = 0.0
## How far each hand is on its way to a place of its own, and where that is, in _upper.
var _reaching: Array[float] = [0.0, 0.0]
var _reach: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _toes: float = 0.0
var _tap_toe: float = 0.0
var _jump: float = 0.0
var _moves_feet: bool = false
var _cheer_s: float = 0.0
## Which hands are wanted somewhere, where, and which way their elbows go.
var _wants: Array[bool] = [false, false]
var _aim: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _aim_pole: Array[Vector3] = [Vector3.DOWN, Vector3.DOWN]
var _pole: Array[Vector3] = [Vector3.DOWN, Vector3.DOWN]
var _turn_rate: float = 0.0
## Looks around, trips, tires, shivers and is happy.
var life := HeroLife.new()


func _init() -> void:
	_pose.resize(CHANNELS)
	_to.resize(CHANNELS)
	_going.resize(CHANNELS)


func reset() -> void:
	super()
	_pose.fill(0.0)
	_going.fill(0.0)
	_run = 0.0
	_slow_speed = 0.0
	_turning = 0.0
	_sink = 0.0
	_reaching = [0.0, 0.0]
	_toes = 0.0
	_tap_toe = 0.0
	_jump = 0.0
	_cheer_s = 0.0
	_turn_rate = 0.0
	life.reset()


## Is happy for a moment, if it stands still.
func cheer() -> void:
	_cheer_s = CHEER_S


## Sends the hand of `side` to `point` in _upper, with its elbow toward `pole`.
func want(side: int, point: Vector3, pole: Vector3) -> void:
	_wants[side] = true
	_aim[side] = point
	_aim_pole[side] = pole


func advance(model: WalkerModel, delta: float, drinking: bool = false) -> void:
	var hero: HeroBody = model._hero
	hero.closed = [false, false]
	var speed: float = absf(model.speed_mps)
	var moving: bool = speed >= MOVING_MPS
	var share: float = 1.0 - exp(-EASE_PER_S * delta)
	_time += delta
	_still_s = 0.0 if moving or drinking or carries or shows_meter() else _still_s + delta
	_reading_s = 0.0 if moving else maxf(_reading_s - delta, 0.0)
	_gait = move_toward(lerpf(_gait, 1.0 if moving else 0.0, share), 1.0 if moving else 0.0, delta * 0.5)
	if moving:
		_run = lerpf(_run, smoothstep(STROLL_MPS, RUN_MPS, speed), share if _gait > 0.2 else 1.0)
		_phase = fmod(_phase + speed * delta / _stride_m(hero) * TAU, TAU)
	elif _gait <= 0.0:
		_phase = 0.0
	_follow_turns(model, speed, delta)
	life.follow(model, speed, _turn_rate, delta, drinking or carries or shows_meter() or model.both_hands_held)
	_aloft = lerpf(_aloft, 1.0 if shows_meter() else 0.0, share)
	_burden = lerpf(_burden, 1.0 if carries else 0.0, share)

	_to.fill(0.0)
	_smiles = false
	_jump = 0.0
	_toes = 0.0
	_tap_toe = 0.0
	_wants = [false, false]
	if moving:
		_walk(hero, speed)
		life.walk(self, hero)
	else:
		_idle(hero, drinking)
		if _cheer_s > 0.0:
			_cheer(hero)
		else:
			var free: bool = not (drinking or hero.holds(0) or hero.holds(1) or model.both_hands_held)
			if free and life.at_ease():
				_habit(model, hero)
			life.stand(self, model, hero, free)
	_cheer_s = maxf(_cheer_s - delta, 0.0)
	_hold(drinking)
	_spring(delta, moving)
	for side: int in 2:
		var far: float = 1.0 if _wants[side] else 0.0
		if _wants[side]:
			# A hand on its way from one place to the next goes there, and does not jump.
			var near: float = 1.0 if _reaching[side] < 0.02 else 1.0 - exp(-REACH_PER_S * delta)
			_reach[side] = _reach[side].lerp(_aim[side], near)
			_pole[side] = _pole[side].lerp(_aim_pole[side], near)
		_reaching[side] = move_toward(lerpf(_reaching[side], far, share), far, delta * 0.4)
	_set_feet(model, hero)
	model.pose_head(Vector3(_pose[HEAD_PITCH], _pose[HEAD_YAW], _pose[HEAD_ROLL]))
	for side: int in 2:
		_set_arm(model, hero, side)
	model.pose_eyes(_smiles or life.shuts_eyes or blinks(_time))
	var g: float = _gait
	model.pose_pack(Vector3(sin(_phase * 2.0 - 0.9) * 0.04 * g, 0.0, -sin(_phase - 0.7) * 0.05 * g))
	model.pose_wrench(sin(_phase * 2.0 - 1.6) * 0.08 * g)
	model.pose_needle(0.35 + 0.12 * sin(_time * 2.3) * sin(_time * 0.9) - (0.9 + 0.5 * sin(_phase * 2.0)) * g)
	model.show_meter(shows_meter())


## How high a pose can lift the hips while the feet stay where they are: a third of the
## foot's length, which puts the heels up and still looks like standing.
func most_rise(hero: HeroBody) -> float:
	hero.tiptoes = not _moves_feet
	return INF if _moves_feet else -hero.sole(0).position.z * 0.34


## How far it gets in one whole stride, two steps, on the ground.
func _stride_m(hero: HeroBody) -> float:
	return _step(hero) * WalkerModel.FIGURE_SCALE / _stands(hero)


func _step(hero: HeroBody) -> float:
	return hero.hips[0].y * lerpf(REACH.x, REACH.y, _run) * hero.number("stride")


func _stands(hero: HeroBody) -> float:
	return lerpf(STANDS.x, STANDS.y, _run) * hero.number("stands")


## Feels the turns and the starts and stops, a little late.
func _follow_turns(model: WalkerModel, speed: float, delta: float) -> void:
	if not model.is_inside_tree() or delta <= 0.0:
		return
	var yaw: float = model.global_rotation.y
	var turn: float = clampf(angle_difference(_last_yaw, yaw) / delta, -5.0, 5.0)
	_last_yaw = yaw
	_turn_rate = turn
	_turning = lerpf(_turning, turn * speed, 1.0 - exp(-7.0 * delta))
	_slow_speed = lerpf(_slow_speed, speed, 1.0 - exp(-5.0 * delta))


func _walk(hero: HeroBody, speed: float) -> void:
	var r: float = _run
	# Counted from where the left foot is the farthest ahead.
	var a: float = _phase - TAU * 0.25
	var twist: float = cos(a)
	var bounce: float = hero.number("bounce")
	var lean: float = hero.number("lean")
	var brake: float = clampf((_slow_speed - speed) * 0.11, -0.22, 0.20)
	var bank: float = clampf(_turning * HeroLife.number("bank"), -HeroLife.number("bank_most"), HeroLife.number("bank_most")) * hero.number("bank")
	_to[HIP_X] = -0.018 * sin(a) * hero.number("sway") * (1.0 - 0.6 * r)
	_to[HIP_Y] = lerpf(-0.012, -0.030, r)
	_to[PITCH] = -lerpf(0.06, 0.36, r) * lean + brake
	_to[YAW] = twist * lerpf(0.12, 0.20, r)
	_to[ROLL] = -sin(a) * 0.03 + bank
	_to[STRETCH] = bounce * lerpf(0.012, 0.030, r) * cos(2.0 * (a - TAU * lerpf(0.31, 0.43, r)))
	_to[HEAD_YAW] = -twist * lerpf(0.10, 0.17, r)
	_to[HEAD_PITCH] = lerpf(0.03, 0.25, r) * lean + 0.035 * sin(2.0 * a) * bounce - brake * 0.6
	_to[HEAD_ROLL] = sin(a) * 0.03 - bank * 0.5
	var style: String = hero.tune.run_arms
	var own: float = smoothstep(ARMS_FROM_MPS, ARMS_TO_MPS, speed)
	for side: int in 2:
		var way: float = (-1.0 if side == 0 else 1.0) * twist
		var i: int = ARMS + side * ARM_SIZE
		var swing: float = lerpf(5.0 + 30.0 * way, 2.0 + 50.0 * way, r)
		var out: float = hero.number("arms_out") + 7.0 * r
		var bend: float = lerpf(20.0 + 10.0 * way, 84.0 + 14.0 * way, r * r)
		var hand: float = 0.0
		if style == "back":
			swing = lerpf(swing, -62.0 + 7.0 * way, own)
			out = lerpf(out, hero.number("arms_out") + 12.0, own)
			bend = lerpf(bend, 12.0, own)
			hand = -20.0 * own
		elif style == "wide":
			swing = lerpf(swing, 10.0 * way, own)
			out = lerpf(out, 74.0 + 9.0 * sin(2.0 * a), own)
			bend = lerpf(bend, 14.0, own)
		_to[i + SWING] = deg_to_rad(swing)
		_to[i + OUT] = deg_to_rad(out)
		_to[i + BEND] = deg_to_rad(bend)
		_to[i + HAND] = deg_to_rad(hand)
		_to[i + TURN] = deg_to_rad(-10.0 * r * (-1.0 if side == 0 else 1.0)) * (1.0 - own)


func _idle(hero: HeroBody, drinking: bool) -> void:
	var breath: float = sin(_time * TAU * 0.27)
	var lean: float = tanh(2.2 * sin(_time * TAU / 8.5)) * hero.number("sway")
	_to[HIP_X] = lean * 0.024
	_to[HIP_Y] = -0.002 - 0.003 * absf(lean)
	_to[YAW] = lean * 0.05
	_to[ROLL] = lean * 0.015
	_to[PITCH] = 0.015 * breath
	_to[STRETCH] = 0.010 * breath
	_to[HEAD_ROLL] = -lean * 0.05
	for side: int in 2:
		var i: int = ARMS + side * ARM_SIZE
		_to[i + SWING] = deg_to_rad(3.0 + 2.5 * breath + lean * (-3.0 if side == 0 else 3.0))
		_to[i + OUT] = deg_to_rad(hero.number("arms_out") + 1.6 * breath)
		_to[i + BEND] = deg_to_rad(hero.number("arms_bend") + 3.0 * breath)
		_to[i + TURN] = deg_to_rad(hero.number("arms_in") * (1.0 if side == 0 else -1.0))
		_to[i + HAND] = deg_to_rad(-0.25 * hero.number("arms_bend"))
	var perky: bool = hero.tune.idle == "perky"
	if perky:
		# Low and ready to go, with its hands together in front of it.
		_to[HIP_Y] -= 0.022
		_to[PITCH] -= 0.10
		_to[HEAD_PITCH] += 0.08
	if drinking or shows_meter():
		return
	if perky:
		# Quick looks, and a head on one side.
		var k: int = int(_time / PERKY_S)
		_to[HEAD_YAW] += PERKY_YAW[k % PERKY_YAW.size()]
		_to[HEAD_ROLL] += PERKY_ROLL[k % PERKY_ROLL.size()]
		_to[YAW] += PERKY_YAW[k % PERKY_YAW.size()] * 0.15
		return
	var n: int = int(_time / LOOK_S)
	var look: float = LOOK_YAW[n % LOOK_YAW.size()] * hero.number("look")
	_to[HEAD_YAW] += look
	_to[HEAD_PITCH] += LOOK_PITCH[n % LOOK_PITCH.size()] * hero.number("look")
	_to[HEAD_ROLL] += look * 0.16
	_to[YAW] += look * 0.22


func _cheer(hero: HeroBody) -> void:
	_still_s = 0.0
	_smiles = true
	_to[HEAD_YAW] = 0.0
	_to[HEAD_PITCH] = 0.10
	if GameSettings.reduced_effects():
		return
	var at: float = CHEER_S - _cheer_s
	var h: float = fmod(at / (CHEER_S * 0.5), 1.0)
	_jump = 0.11 * 4.0 * h * (1.0 - h) * hero.number("bounce") * (1.0 if at < CHEER_S * 0.5 else 0.6)
	_to[STRETCH] += 0.03 * sin(h * PI)
	for side: int in 2:
		var i: int = ARMS + side * ARM_SIZE
		_to[i + SWING] = deg_to_rad(150.0)
		_to[i + OUT] = deg_to_rad(34.0)
		_to[i + BEND] = deg_to_rad(24.0)


## The things it does now and then while it waits, one after the other, others for each.
func _habit(model: WalkerModel, hero: HeroBody) -> void:
	var every: float = hero.number("gesture_every_s")
	if _still_s < every or GameSettings.reduced_effects():
		return
	var at: float = fmod(_still_s, every)
	if at > HABIT_S:
		return
	var e: float = smoothstep(0.0, 0.35, at) * (1.0 - smoothstep(1.9, HABIT_S, at))
	var left: int = ARMS
	var right: int = ARMS + ARM_SIZE
	var away: float = at if at < 1.95 else -1.0
	var all: Array = [hero.tune.gesture] + hero.tune.gesture_more
	match str(all[(int(_still_s / every) - 1) % all.size()]):
		"look_far":
			# A hand over the eyes, up on the toes.
			if away >= 0.0:
				want(1, model._head.position + Vector3(0.15, 0.27, -0.20), Vector3(0.7, -0.75, 0.55))
			_to[HIP_Y] += 0.012 * e
			_to[PITCH] += -0.10 * e
			_to[HEAD_PITCH] = lerpf(_to[HEAD_PITCH], 0.10, e)
			_to[HEAD_YAW] = lerpf(_to[HEAD_YAW], 0.45 * sin((at - 0.5) * 2.6), e)
			_to[YAW] += 0.14 * sin((at - 0.5) * 2.6) * e
			_to[right + HAND] = lerpf(_to[right + HAND], deg_to_rad(38.0), e)
			_to[left + SWING] = lerpf(_to[left + SWING], deg_to_rad(-25.0), e)
			_to[left + OUT] = lerpf(_to[left + OUT], deg_to_rad(24.0), e)
			_toes = e
		"tap_foot":
			# Arms crossed and one toe tapping.
			for side: int in 2:
				if away >= 0.0:
					cross_arm(model, side)
			_to[HIP_X] += -0.03 * e
			_to[HEAD_ROLL] += 0.12 * e
			_to[PITCH] += 0.05 * e
			_tap_toe = 0.42 * maxf(0.0, sin(at * 11.0)) * e
		"hop":
			# A few small jumps for no reason at all.
			var h: float = fmod(at / 0.5, 1.0)
			var tucked: float = minf(h, 1.0 - h)
			_jump = (0.085 * 4.0 * h * (1.0 - h) * hero.number("bounce") - 0.03 * (1.0 - smoothstep(0.0, 0.25, tucked))) * e
			for i: int in [left, right]:
				_to[i + SWING] = lerpf(_to[i + SWING], deg_to_rad(20.0), e)
				_to[i + OUT] = lerpf(_to[i + OUT], deg_to_rad(30.0 + 22.0 * sin(h * PI)), e)
				_to[i + BEND] = lerpf(_to[i + BEND], deg_to_rad(62.0), e)
			_to[HEAD_PITCH] = lerpf(_to[HEAD_PITCH], 0.10, e)
			_to[STRETCH] += 0.03 * sin(h * PI) * e
			_smiles = e > 0.6
		"stretch":
			# Both arms up, a long back, and a yawn.
			for side: int in 2:
				var i: int = ARMS + side * ARM_SIZE
				_to[i + SWING] = lerpf(_to[i + SWING], deg_to_rad(168.0), e)
				_to[i + OUT] = lerpf(_to[i + OUT], deg_to_rad(20.0 + 5.0 * sin(at * 5.0)), e)
				_to[i + BEND] = lerpf(_to[i + BEND], deg_to_rad(22.0), e)
			_to[PITCH] += 0.13 * e
			_to[ROLL] += 0.09 * sin(at * 2.6) * e
			_to[STRETCH] += 0.035 * e
			_to[HEAD_PITCH] = lerpf(_to[HEAD_PITCH], 0.26, e)
			_to[HEAD_YAW] *= 1.0 - e
			_toes = 0.7 * e
			_smiles = e > 0.5
		"fix_cap":
			# A hand to the cap, and a small nod when it sits right.
			if away >= 0.0:
				want(1, model._head.position + Vector3(0.155, 0.285 + 0.018 * sin(at * 9.0), -0.07), Vector3(1.0, -0.5, 0.1))
			_to[HEAD_ROLL] += 0.13 * e
			_to[HEAD_YAW] *= 1.0 - e
			_to[HEAD_PITCH] = lerpf(_to[HEAD_PITCH], -0.06 - 0.20 * smoothstep(1.5, 1.7, at) * (1.0 - smoothstep(1.85, 2.1, at)), e)
			_to[left + OUT] = lerpf(_to[left + OUT], deg_to_rad(30.0), e)
			_to[left + BEND] = lerpf(_to[left + BEND], deg_to_rad(70.0), e)
		"sniff":
			# Nose to the ground, left and right.
			_to[PITCH] -= 0.62 * e
			_to[HIP_Y] -= 0.045 * e
			_to[YAW] += 0.30 * sin(at * 3.4) * e
			_to[HEAD_PITCH] = lerpf(_to[HEAD_PITCH], -0.22 + 0.07 * sin(at * 21.0), e)
			_to[HEAD_YAW] = lerpf(_to[HEAD_YAW], 0.35 * sin(at * 3.4), e)
			for i: int in [left, right]:
				_to[i + SWING] = lerpf(_to[i + SWING], deg_to_rad(-30.0), e)
				_to[i + BEND] = lerpf(_to[i + BEND], deg_to_rad(30.0), e)
		"scratch":
			# Fast, behind the ear, and it feels good.
			if away >= 0.0:
				want(1, model._head.position + Vector3(0.20, 0.13 + 0.05 * sin(at * 34.0), 0.03), Vector3(1.0, -0.6, 0.2))
			_to[HEAD_ROLL] = lerpf(_to[HEAD_ROLL], -0.34, e)
			_to[HEAD_YAW] = lerpf(_to[HEAD_YAW], 0.18, e)
			_to[ROLL] -= 0.07 * e
			_to[HIP_Y] += 0.005 * sin(at * 34.0) * e
			_smiles = e > 0.6


## One forearm over the other, tight to the chest, each hand at the other elbow.
func cross_arm(model: WalkerModel, side: int) -> void:
	var out: float = -1.0 if side == 0 else 1.0
	want(side, Vector3(-out * 0.125, model._arms[side].position.y - 0.165 + 0.02 * side, -0.150 - 0.055 * side), Vector3(out * 0.9, -0.9, 0.1))


## A meter held up high, or a can that hangs heavy.
func _hold(drinking: bool) -> void:
	if _aloft > 0.0:
		_to[HEAD_PITCH] = lerpf(_to[HEAD_PITCH], ALOFT_LOOK.x, _aloft)
		_to[HEAD_YAW] = lerpf(_to[HEAD_YAW], ALOFT_LOOK.y, _aloft)
		_to[ROLL] += ALOFT_ROLL_RAD * 0.7 * _aloft
		_to[PITCH] += ALOFT_LEAN_RAD * _aloft
		_to[ARMS + SWING] = lerpf(_to[ARMS + SWING], ALOFT_ARM_RAD, _aloft)
		_to[ARMS + OUT] = lerpf(_to[ARMS + OUT], ALOFT_OUTWARD_RAD + 0.3, _aloft)
		_to[ARMS + BEND] = lerpf(_to[ARMS + BEND], ALOFT_ELBOW_RAD, _aloft)
		_to[ARMS + TURN] = lerpf(_to[ARMS + TURN], 0.0, _aloft)
	if _burden > 0.0:
		var i: int = ARMS + ARM_SIZE
		_to[i + SWING] *= lerpf(1.0, CARRY_SWING, _burden)
		_to[i + OUT] = lerpf(_to[i + OUT], 0.24, _burden)
		_to[i + BEND] = lerpf(_to[i + BEND], 0.0, _burden)
		_to[i + TURN] = lerpf(_to[i + TURN], 0.0, _burden)
		_to[ROLL] += 0.05 * _burden
	elif drinking:
		# The cup's own pose takes the arm. It only swings a little under it.
		var i: int = ARMS + ARM_SIZE
		_to[i + SWING] *= 0.35


func _spring(delta: float, moving: bool) -> void:
	if GameSettings.reduced_effects() or delta <= 0.0:
		for i: int in CHANNELS:
			_pose[i] = lerpf(_pose[i], _to[i], 1.0 - exp(-EASE_PER_S * delta))
			_going[i] = 0.0
		return
	# A long frame moves as if it were a short one or two, and never past its goal by much.
	var step: float = minf(delta, 0.1)
	for i: int in CHANNELS:
		var hz: float = BODY_HZ
		if i >= ARMS:
			hz = ARM_HZ
		elif i >= HEAD_PITCH:
			hz = HEAD_HZ
		if moving:
			hz = maxf(hz, WALK_HZ)
		var w: float = TAU * hz
		var k: float = w * w * step
		_going[i] = (_going[i] + k * (_to[i] - _pose[i])) / (1.0 + 2.0 * CALM * w * step + k * step)
		_pose[i] += _going[i] * step


static func blinks(time: float) -> bool:
	var t: float = fmod(time, SHUT_EVERY_S)
	return t > SHUT_EVERY_S - BLINK_S or (int(time / SHUT_EVERY_S) % 3 == 0 and t > 3.16 and t < 3.28)


## The feet first, where the ground wants them. Then the hips, low enough for the legs to
## reach. The walker's own leg joint carries the foot, and the knee finds its own place.
func _set_feet(model: WalkerModel, hero: HeroBody) -> void:
	var step: float = _step(hero)
	var stands: float = _stands(hero)
	var lift: float = _pose[HIP_Y] + _jump + _bob(hero)
	var hips := Transform3D.IDENTITY
	var feet: Array[Transform3D] = []
	var needs: float = 0.0
	_moves_feet = true
	model.pose_upper(lift - _sink, Vector3(_pose[PITCH], _pose[YAW], _pose[ROLL]),
		Vector3(1.0 - 0.45 * _pose[STRETCH], 1.0 + _pose[STRETCH], 1.0 - 0.45 * _pose[STRETCH]), _pose[HIP_X])
	_moves_feet = false
	hips = model._upper.transform
	for side: int in 2:
		var s: float = fposmod(_phase / TAU - 0.5 + stands * 0.5 + (0.5 if side == 1 else 0.0), 1.0)
		var foot := foot_at(hero, side, s, step, stands, _run)
		var rest := _standing_foot(hero, side)
		if _gait < 1.0:
			foot = rest.interpolate_with(foot, _gait)
			foot.origin.y += sin(PI * _gait) * 0.02 * (1.0 if side == 0 else 0.4)
		feet.append(foot)
		# Only a foot that is on the ground pulls the hips down.
		var on: float = lerpf(1.0, 1.0 - smoothstep(stands, stands + 0.06, s) + smoothstep(0.96, 1.0, s), _gait)
		if on > 0.0 and _jump <= 0.0:
			var hip: Vector3 = hips * (hero.hips[side] + model._upper_from_ground())
			var long: float = (hero._long[side].x + hero._long[side].y) * 0.992
			var flat := Vector2(foot.origin.x - hip.x, foot.origin.z - hip.z)
			var high: float = sqrt(maxf(0.0, long * long - flat.length_squared()))
			needs = maxf(needs, (hip.y + _sink - foot.origin.y - high) * on)
	# The body rides the leg down at once and comes up from it softly.
	var was: float = _sink
	_sink = maxf(needs, 0.0) if needs > _sink else lerpf(_sink, maxf(needs, 0.0), 0.35)
	model._upper.position.y += was - _sink
	if model._coat_root != null:
		model._place_coat()
	for side: int in 2:
		var leg: MeshInstance3D = model._legs[side]
		leg.transform = feet[side] * Transform3D(Basis.IDENTITY, -hero._foot_from_leg[side])
		# The cloth in front folds with the thigh, not with the ankle.
		model.fold_poncho(side, atan2(-(feet[side].origin.z - hero.at("foot_l").z), hero.hips[side].y) * 0.9)


## Where the ankle of leg `side` is at share `s` of its stride. It is planted until `stands`:
## it lands on the heel, rolls flat, and leaves from the toe, and the touching point moves back
## exactly as fast as the walker moves forward.
func foot_at(hero: HeroBody, side: int, s: float, step: float, stands: float, run: float) -> Transform3D:
	var strike: float = lerpf(HEEL_RAD.x, HEEL_RAD.y, run)
	var off: float = -lerpf(TOE_RAD.x, TOE_RAD.y, run)
	if s < stands:
		var t: float = s / stands
		var pitch: float = strike * (1.0 - smoothstep(0.0, 0.22, t)) + off * smoothstep(0.55, 1.0, t)
		return _rolled(hero, side, lerpf(-0.5, 0.5, t) * step, pitch)
	var t: float = (s - stands) / (1.0 - stands)
	var from: Transform3D = _rolled(hero, side, 0.5 * step, off)
	var to: Transform3D = _rolled(hero, side, -0.5 * step, strike)
	# The foot leaves with its speed over the ground, swings through fast and lands softly.
	var way: float = t + sin(TAU * t) * -0.09
	var high: float = sin(PI * minf(t * 1.12, 1.0)) * lerpf(SWING_LIFT_M.x, SWING_LIFT_M.y, run)
	var kick: float = lerpf(off - 0.25 * sin(PI * minf(t * 1.8, 1.0)), strike, smoothstep(0.18, 0.95, t))
	return Transform3D(Basis(Vector3.RIGHT, kick), from.origin.lerp(to.origin, way) + Vector3.UP * (high + 0.02 * sin(PI * t)))


## A foot turned by `pitch` about the heel, or about the toe for a negative one, with the flat
## foot standing `along` behind its place.
func _rolled(hero: HeroBody, side: int, along: float, pitch: float) -> Transform3D:
	var sole: AABB = hero.sole(side)
	var ankle: Vector3 = hero.at("foot" + HeroBody.SIDES[side])
	var turn := Basis(Vector3.RIGHT, pitch)
	var about := Vector3(0.0, sole.position.y, sole.end.z * 0.94 if pitch > 0.0 else sole.position.z * 0.94)
	return Transform3D(turn, ankle + Vector3(0.0, 0.0, along) + about - turn * about)


func _standing_foot(hero: HeroBody, side: int) -> Transform3D:
	var pitch: float = 0.0
	if _toes > 0.0:
		pitch = -0.45 * _toes
	elif side == 1 and _tap_toe > 0.0:
		pitch = _tap_toe
	var foot: Transform3D = _rolled(hero, side, 0.0, pitch)
	if side == 1 and life.step_m > 0.0:
		# A quick step that catches the weight.
		foot.origin += Vector3(0.0, 0.05 * life.step_up, -life.step_m)
	if _jump > 0.0:
		foot.origin.y += _jump
		foot.basis = Basis(Vector3.RIGHT, -2.2 * _jump)
		foot.origin.y += 0.25 * _jump
	return foot


## Up in the air between two steps, down in the knees when one lands.
func _bob(hero: HeroBody) -> float:
	return _gait * hero.number("bounce") * lerpf(0.010, 0.036, _run) * cos(2.0 * (_phase - TAU * lerpf(0.56, 0.69, _run)))


func _set_arm(model: WalkerModel, hero: HeroBody, side: int) -> void:
	var i: int = ARMS + side * ARM_SIZE
	var out: float = -1.0 if side == 0 else 1.0
	var arm: Node3D = model._arms[side]
	var elbow: Node3D = model._elbows[side]
	arm.rotation = Vector3(_pose[i + SWING], _pose[i + TURN], _pose[i + OUT] * out)
	elbow.rotation = Vector3(_pose[i + BEND], 0.0, 0.0)
	if side == 1:
		model._arm_pose = arm.rotation
		model._elbow_pose = elbow.rotation.x
	# The hand trails behind a swinging arm.
	hero.wrists[side].rotation = Vector3(_pose[i + HAND] - clampf((_going[i + SWING] + _going[i + BEND] * 0.6) * 0.045, -0.5, 0.5), 0.0, 0.0)
	if _reaching[side] > 0.0:
		var hung := arm.quaternion
		var bent := elbow.quaternion
		reach_for(model, side, _reach[side], _pole[side])
		arm.quaternion = hung.slerp(arm.quaternion, _reaching[side])
		elbow.quaternion = bent.slerp(elbow.quaternion, _reaching[side])


## Two links of the arm's own length from the shoulder to the palm, with no stretching.
## `point` is in _upper, and the elbow goes toward `pole`.
func reach_for(model: WalkerModel, side: int, point: Vector3, pole: Vector3) -> void:
	var arm: Node3D = model._arms[side]
	var elbow: Node3D = model._elbows[side]
	var palm: Vector3 = model._hands[side].position
	var found: Array[Vector3] = HeroBody.bend_to(arm.position, point, elbow.position.length(), palm.length(), pole)
	arm.basis = HeroBody.frame(found[0] - arm.position, -found[1])
	var fore: Basis = HeroBody.frame(found[2] - found[0], -found[1]) * HeroBody.frame(palm, HeroBody.AHEAD).transposed()
	elbow.basis = arm.basis.transposed() * fore


## Closes a hand round `point`, measured in the figure.
func grip(model: WalkerModel, side: int, point: Vector3) -> void:
	model._hero.closed[side] = true
	model._hero.wrists[side].rotation = Vector3.ZERO
	reach_for(model, side, model._upper.transform.affine_inverse() * point, Vector3(-1.0 if side == 0 else 1.0, -1.0, 0.25))


func _grip(model: WalkerModel, side: int, point: Vector3) -> void:
	grip(model, side, point)


## Standing on a scooter, both hands close round the handlebar and turn with it.
func ride(model: WalkerModel, kind: String, delta: float) -> void:
	super(model, kind, delta)
	if kind not in [FirstWheels.SCOOTER, FirstWheels.ELECTRIC] or model._stem == null:
		return
	var hop: Vector3 = Vector3.UP * model._ride_slot.position.y
	var pivot: Vector3 = model._stem.position * model._ride_slot.model_scale
	for side: int in 2:
		var bar := Vector3(-SCOOTER_GRIP.x if side == 0 else SCOOTER_GRIP.x, SCOOTER_GRIP.y, SCOOTER_GRIP.z)
		grip(model, side, (pivot + model._stem.basis * (bar - pivot) + hop) / model._figure.scale.y)


## Lays an open hand on `point`, measured in the figure.
func lay_hand(model: WalkerModel, side: int, point: Vector3) -> void:
	model._hero.closed[side] = false
	reach_for(model, side, model._upper.transform.affine_inverse() * point, Vector3(-1.0 if side == 0 else 1.0, -0.6, 0.6))


## Both hands on the shaft, one over the other: back over the shoulder, and down in front.
## A cheer lets one hand go. The pick itself, and a smith's pick in its place, follow the grip.
func mine(model: WalkerModel, phase: String, age: float) -> void:
	super(model, phase, age)
	var still: bool = GameSettings.reduced_effects()
	var big: bool = phase == "split"
	var t: float = 0.0 if phase == "ready" else (0.41 if still else age)
	var wind: float = smoothstep(0.0, 0.24, t) - smoothstep(0.24, 0.38, t)
	var hit: float = smoothstep(0.24, 0.38, t) - smoothstep(0.4, 0.74, t)
	var cheer: float = (1.0 if still else smoothstep(0.56, 0.85, t)) if big else 0.0
	var chest: float = model._arms[0].position.y
	var hold := Vector3(0.10, chest - 0.20, -0.25)
	hold = hold.lerp(Vector3(0.17, chest + 0.10, -0.21), wind)
	hold = hold.lerp(Vector3(-0.03, chest - 0.20, -0.235), hit)
	hold = hold.lerp(Vector3(0.24, chest + 0.22, -0.16), cheer)
	var way: Vector3 = PICK_READY.lerp(PICK_BACK, wind).lerp(PICK_DOWN, hit).lerp(PICK_UP, cheer).normalized()
	model._hero.closed = [cheer < 0.3, true]
	reach_for(model, 1, hold, Vector3(1.0, -0.8, 0.3))
	if cheer < 1.0:
		var hung := model._arms[0].quaternion
		var bent := model._elbows[0].quaternion
		reach_for(model, 0, hold + way * PICK_HANDS_M * (1.0 - 0.5 * hit), Vector3(-1.0, -0.8, 0.1))
		model._arms[0].quaternion = model._arms[0].quaternion.slerp(hung, cheer)
		model._elbows[0].quaternion = model._elbows[0].quaternion.slerp(bent, cheer)
	for side: int in 2:
		model._hero.wrists[side].rotation = Vector3.ZERO
	# The head of the pick lies in the plane of the swing.
	var across: Vector3 = Vector3.RIGHT.slide(way).normalized()
	model._pick.basis = (model._arms[1].basis * model._elbows[1].basis).inverse() * Basis(across, way, across.cross(way))


## Both hands on the pole's grip. A catch lets the left one go, to hold it up.
func _hold_pole(model: WalkerModel, raise: float, lift: float, prize: bool, tilt: float) -> void:
	super(model, raise, lift, prize, tilt)
	var chest: float = model._arms[0].position.y
	var up: float = smoothstep(0.0, 1.0, raise)
	var hold := Vector3(0.11, chest - 0.20, -0.27).lerp(Vector3(0.20, chest + 0.12, -0.20), up)
	var way: Vector3 = model._upper.basis.inverse() * (Basis(Vector3.RIGHT, tilt) * Vector3.UP)
	model._hero.closed = [lift < 0.3, true]
	var hung := model._arms[0].quaternion
	var bent := model._elbows[0].quaternion
	reach_for(model, 1, hold, Vector3(1.0, -0.8, 0.3))
	reach_for(model, 0, hold - way * POLE_HANDS_M, Vector3(-1.0, -0.8, 0.3))
	var free: float = smoothstep(0.0, 0.5, lift)
	model._arms[0].quaternion = model._arms[0].quaternion.slerp(hung, free)
	model._elbows[0].quaternion = model._elbows[0].quaternion.slerp(bent, free)
	for side: int in 2:
		model._hero.wrists[side].rotation = Vector3.ZERO


## The cup in front of the chest, and its straw up to the mouth and back.
func sip(model: WalkerModel, lift: float, hold: float) -> void:
	var arm: Node3D = model._arms[1]
	var elbow: Node3D = model._elbows[1]
	arm.rotation = model._arm_pose
	elbow.rotation = Vector3(model._elbow_pose, 0.0, 0.0)
	if hold <= 0.0:
		return
	var hung := arm.quaternion
	var bent := elbow.quaternion
	var low := Vector3(0.17, arm.position.y - 0.20, -0.24)
	var high: Vector3 = model._head.transform * mouth(model) - cup_turn(1.0) * CUP_STRAW * CUP_SCALE - CUP_HELD_AT
	reach_for(model, 1, low.lerp(high, lift), Vector3(1.0, -1.0, 0.2))
	arm.quaternion = hung.slerp(arm.quaternion, hold)
	elbow.quaternion = bent.slerp(elbow.quaternion, hold)
	model._hero.wrists[1].rotation = Vector3.ZERO


## Where a straw ends, as the head sees it: the mouth, or the filter of a hood in front of it.
func mouth(model: WalkerModel) -> Vector3:
	return Vector3(MOUTH.x, MOUTH.y, -model._hero.number("hood_front")) if model._wears_hood() else MOUTH


## The cup as the body sees it: its bent straw toward the mouth, and tipped a little to drink.
static func cup_turn(lift: float) -> Basis:
	return Basis(Vector3.RIGHT, 0.12 * lift) * Basis(Vector3.UP, -2.6)


func cup_in_hand(model: WalkerModel, lift: float) -> Transform3D:
	var upright: Basis = (model._arms[1].basis * model._elbows[1].basis).inverse()
	return Transform3D(upright * cup_turn(lift) * CUP_SCALE, upright * CUP_HELD_AT)
