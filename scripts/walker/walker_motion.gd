class_name WalkerMotion
extends RefCounted
## How a WalkerModel moves on foot: a springy walk, breathing, blinking and looking around
## when it stands, a tap on its meter after a while, and the poses for reading an instrument
## and carrying the fuel can. Pure looks: it turns the model's joints and never moves the
## model itself, its collider or its speed. Every number here is a [PLACEHOLDER].

const MOVING_MPS: float = 0.1
## Cap the cadence beyond a normal run, even with a speed bonus.
const MAX_STEPS_PER_S: float = 9.2
const EASE_PER_S: float = 11.0
const FOOT_LIFT_M: float = 0.15
const BOB_M: float = 0.085
const LEAN_RAD: float = 0.15
const ROLL_RAD: float = 0.11
const SQUASH: float = 0.09
## The walking arms: how much further than the plain swing they go, and how far the elbows
## bend, the arm in front more than the one behind.
const ARM_REACH: float = 1.75
const WALK_ELBOW_RAD: float = 0.45
const BREATH_M: float = 0.012
const BREATH_RAD_S: float = 2.3
## Where it looks while it stands, in turn, this long each.
const GLANCES: Array[float] = [0.0, 0.0, 0.55, 0.25, 0.0, -0.6, 0.0]
const GLANCE_S: float = 1.5
const GLANCE_EASE_PER_S: float = 5.0
const BLINK_EVERY_S: float = 3.7
const BLINK_S: float = 0.13
## The first tap on the meter comes this long after it stops, and then every TAP_EVERY_S.
const TAP_AFTER_S: float = 9.0
const TAP_EVERY_S: float = 16.0
const TAP_S: float = 3.2
const TAP_RAD_S: float = 15.0
## It holds its meter up this long after it reads an instrument.
const READ_S: float = 3.0
## Reading: the meter goes up high beside the head, as if it looked for a better signal, so
## it shows from behind too. The shoulder, the elbow, the way out from the body, and the head
## and body that turn to it and lean back.
const ALOFT_ARM_RAD: float = 1.85
const ALOFT_ELBOW_RAD: float = 0.3
const ALOFT_OUTWARD_RAD: float = 0.38
const ALOFT_LOOK := Vector3(0.14, 0.5, 0.0)
const ALOFT_ROLL_RAD: float = -0.16
const ALOFT_LEAN_RAD: float = 0.1
## Tapping: how far the head bends down to the meter, how far the body hunches over it, and
## how much each tap shakes the body and the pack.
const TAP_NOD_RAD: float = 0.34
const TAP_HUNCH_RAD: float = 0.2
const TAP_SHAKE_RAD: float = 0.03
const TAP_PACK_RAD: float = 0.05
## A hand in front of the chest: the shoulder, the elbow, and how far it comes inward.
const RAISED_ARM_RAD: float = 0.55
const RAISED_ELBOW_RAD: float = 1.3
const RAISED_INWARD_RAD: float = 0.42
## The share of the arm's swing left when it carries the can.
const CARRY_SWING: float = 0.2

## Whether the fuel can hangs in its right hand.
var carries: bool = false

var bump_s: float = 0.0
var _last_speed: float = 0.0
var _last_yaw: float = 0.0
var _lean: float = 0.0
var _kick: float = 0.0
var _next_kick: float = 0.0
var _phase: float = 0.0
var _gait: float = 0.0
var _still_s: float = 0.0
var _time: float = 0.0
var _reading_s: float = 0.0
var _glance: float = 0.0
## How far each hand is in front of the chest, and the left one up high, 0 to 1.
var _raised: Array[float] = [0.0, 0.0]
var _aloft: float = 0.0
var _burden: float = 0.0


## Forgets the walk and the pose, for a model that was put back at rest.
func reset() -> void:
	_last_speed = 0.0
	_lean = 0.0
	_kick = 0.0
	_next_kick = 0.0
	bump_s = 0.0
	_phase = 0.0
	_gait = 0.0
	_still_s = 0.0
	_reading_s = 0.0
	_glance = 0.0
	_raised = [0.0, 0.0]
	_aloft = 0.0
	_burden = 1.0 if carries else 0.0


## It just read an instrument, so it holds its meter up for a moment.
func read() -> void:
	_reading_s = READ_S


## True while it stands and taps its meter.
func is_tapping() -> bool:
	return not carries and _reading_s <= 0.0 and _still_s >= TAP_AFTER_S and fmod(_still_s - TAP_AFTER_S, TAP_EVERY_S) < TAP_S


## True when the meter should be in its left hand.
func shows_meter() -> bool:
	return is_tapping() or (_reading_s > 0.0 and not carries)


## Ground-relative dimensions from cute947_atv.py, with the bars straight.
const ATV_WHEEL_RADIUS_M: float = 0.215
const ATV_SEAT_HEIGHT_M: float = 0.55
const ATV_GRIP_LEFT := Vector3(-0.28, 0.9, -0.4)
const ATV_GRIP_RIGHT := Vector3(0.28, 0.9, -0.4)
## Rides the driver sits on. The others are stood on.
const SAT_ON: Array[String] = [FirstWheels.ATV, FirstWheels.MOTORCYCLE, FirstWheels.MINE_CART]
const WHEEL_RADIUS_M := {
	FirstWheels.TRAIL: 0.18,
	FirstWheels.ATV: ATV_WHEEL_RADIUS_M,
	FirstWheels.MOTORCYCLE: Motorcycle.WHEEL_RADIUS_M,
	FirstWheels.MINE_CART: MineCart.WHEEL_RADIUS_M,
	FirstWheels.BOARD: 0.11,
	FirstWheels.SCOOTER: 0.14,
	FirstWheels.ELECTRIC: 0.17,
}


func ride(model: WalkerModel, kind: String, delta: float) -> void:
	var bike: bool = kind == FirstWheels.MOTORCYCLE
	var cart: bool = kind == FirstWheels.MINE_CART
	var board: bool = kind in [FirstWheels.BOARD, FirstWheels.TRAIL]
	var powered: bool = FirstWheels.powered(kind) and GameState.ride_charge(model._carrier, kind) > 0.0
	var still: bool = GameSettings.reduced_effects()
	var speed: float = absf(model.speed_mps)
	var yaw: float = model.global_rotation.y
	var turn: float = angle_difference(_last_yaw, yaw) / maxf(delta, 0.001) if _last_speed > 0.0 else 0.0
	_last_yaw = yaw
	_lean = 0.0 if still else move_toward(_lean, clampf(turn * 0.04, -0.17, 0.17), delta)
	bump_s = maxf(0.0, bump_s - delta)
	var hop: float = 0.0 if still else 0.06 * sin(PI * bump_s / 0.26)
	if not still and kind in [FirstWheels.TRAIL, FirstWheels.ATV, FirstWheels.MOTORCYCLE] and speed > MOVING_MPS:
		var road: FirstWheels = CoopWalkers.roads.get(model._carrier)
		if road != null and model._carrier != GameState.local_player_id:
			var at: Vector3 = model.global_position
			road.sample(Vector2(at.x, at.z), GameState.stone_pieces, Time.get_ticks_msec())
		if road != null and not road.path:
			_time += delta
			var bounce: float = 0.024 if kind == FirstWheels.TRAIL else 0.016
			hop += absf(sin(_time * 11.0)) * minf(bounce, speed * 0.003)
	model._ride_slot.position.y = hop
	var spin: float = -speed * delta / WHEEL_RADIUS_M[kind]
	for wheel: Node3D in model._wheels:
		wheel.rotation.x += spin
	if model._stem != null:
		model._stem.rotation = Vector3(0, _lean, 0)
		model._wheels[0].rotation.y = _lean
	if kind in SAT_ON:
		_last_speed = speed
		if not bike or Motorcycle.STEERED_WHEELS > 1:
			model._wheels[1].rotation.y = _lean
		var pivot: Vector3 = model._stem.position * model._ride_slot.model_scale
		var seat_m: float = Motorcycle.SEAT_HEIGHT_M if bike else (MineCart.SEAT_HEIGHT_M if cart else ATV_SEAT_HEIGHT_M)
		var seat_y: float = (seat_m + hop) / model._figure.scale.y
		model._figure.rotation.y = 0.0
		# The bottom of the suit sits 0.056 m below the hip joint in figure space.
		var seat_lift: float = seat_y + 0.056 - model._hip_voxels * WalkerModel.VOXEL_M
		model.pose_upper(seat_lift, Vector3(-0.14, 0.0, _lean * 0.6), Vector3.ONE)
		model.pose_head(Vector3(0.1, 0.0, 0.0))
		for side: int in 2:
			var sign_x: float = -1.0 if side == 0 else 1.0
			var leg: Node3D = model._legs[side]
			# Center the bottom of the sole on the sloped rubber step.
			var sole: Vector3 = model._soles[side].get_center()
			sole.y = model._soles[side].position.y
			var step: Vector3 = Motorcycle.FOOT_REST if bike else (MineCart.FOOT_REST if cart else Vector3(0.35, 0.25, -0.1))
			step = Vector3(sign_x * step.x, step.y + hop, step.z)
			leg.rotation = Vector3(0.52, 0.0, sign_x * 0.18)
			leg.position = step / model._figure.scale.y - leg.basis * sole
			model.fold_poncho(side, leg.rotation.x)
			var grip: Vector3 = ATV_GRIP_LEFT if side == 0 else ATV_GRIP_RIGHT
			if bike:
				grip = Motorcycle.GRIP_LEFT if side == 0 else Motorcycle.GRIP_RIGHT
			elif cart:
				grip = MineCart.GRIP_LEFT if side == 0 else MineCart.GRIP_RIGHT
			grip = pivot + model._stem.basis * (grip - pivot)
			_grip(model, side, (grip + Vector3.UP * hop) / model._figure.scale.y)
		return

	_next_kick -= delta
	if powered or speed < MOVING_MPS or speed < _last_speed - 0.02:
		_kick = 0.0
		_next_kick = 0.0
	elif _next_kick <= 0.0:
		_kick = 0.48
		_next_kick = 0.62 if speed > _last_speed + 0.02 else 2.1
	_last_speed = speed
	_kick = maxf(0.0, _kick - delta)
	var push: float = sin(PI * _kick / 0.48) * (0.35 if still else 1.0)
	var deck: float = 0.38 if kind == FirstWheels.TRAIL else (0.3 if board else 0.2)
	var lift: float = (deck + hop) / model._figure.scale.y
	model._figure.rotation.y = -1.32 if board else 0.0
	var crouch: float = 0.065 if board else (0.025 if powered else 0.0)
	model.pose_upper(lift - crouch, Vector3(-0.1, 0.4 if board else 0.0, _lean), Vector3.ONE)
	model.pose_head(Vector3(0.08, 0.8 if board else 0.0, 0.0))
	for side: int in 2:
		var leg: Node3D = model._legs[side]
		var sign_x: float = -1.0 if side == 0 else 1.0
		var kick: float = push if side == 1 else 0.0
		# Pivot the push at the hip. The boot swings out past the deck before dipping.
		var bend: float = 0.16 if board else (0.10 if powered else 0.0)
		leg.rotation = Vector3(bend - 0.68 * kick, 0.0, 0.48 * kick)
		model.fold_poncho(side, leg.rotation.x)
		leg.position = Vector3(sign_x * (0.18 if board else 0.1), model._leg_y + lift, 0.0)
		if not board:
			leg.position.z = sign_x * 0.12
		var hip := Vector3.UP * model._leg_y
		leg.position += (hip - leg.basis * hip) * kick
		# Follow the measured sole, including the tilted boot on the board.
		leg.position.y += lift - (leg.transform * model._soles[side]).position.y
		leg.position.y -= 0.055 * kick * kick
		if board:
			model.pose_arm(side, 0.13, 0.74, 0.12)
		else:
			model.pose_arm(side, 1.16 if powered else 1.10, 0.0, 0.52)


func advance(model: WalkerModel, delta: float, drinking: bool = false) -> void:
	var speed: float = model.speed_mps
	var moving: bool = speed >= MOVING_MPS
	var share: float = 1.0 - exp(-EASE_PER_S * delta)
	_time += delta
	# No idle meter tap while waiting at the hatch. Actual readings still take priority.
	_still_s = 0.0 if moving or drinking else _still_s + delta
	_reading_s = 0.0 if moving else maxf(_reading_s - delta, 0.0)
	_gait = move_toward(lerpf(_gait, 1.0 if moving else 0.0, share), 1.0 if moving else 0.0, delta * 0.5)
	if moving:
		var step_m: float = maxf(WalkerModel.STEP_M * WalkerModel.FIGURE_SCALE, speed / MAX_STEPS_PER_S)
		_phase = fmod(_phase + speed * delta * PI / step_m, TAU)
	elif _gait <= 0.0:
		_phase = 0.0
	var front: float = sin(_phase) * _gait
	var rise: float = cos(_phase) * _gait
	# Move the planted sole back at ground speed for one step. The other foot
	# travels forward the same distance while lifted.
	var travel: float = asin(sin(_phase)) / PI * WalkerModel.STEP_M * _gait
	var angle: float = asin(travel / (2.0 * model._leg_y))
	model.pose_leg(0, angle, maxf(rise, 0.0) * FOOT_LIFT_M)
	model.pose_leg(1, -angle, maxf(-rise, 0.0) * FOOT_LIFT_M)

	var breath: float = sin(_time * BREATH_RAD_S) * (1.0 - _gait)
	var spring: float = absf(rise)
	var squash: float = (0.5 * _gait - spring) * SQUASH - breath * 0.008
	model.pose_upper(spring * BOB_M + breath * BREATH_M,
		Vector3(-LEAN_RAD * _gait - TAP_HUNCH_RAD * _raised[0] + ALOFT_LEAN_RAD * _aloft
			+ _tap_beat() * TAP_SHAKE_RAD, 0.0, front * ROLL_RAD + ALOFT_ROLL_RAD * _aloft),
		Vector3(1.0 + squash * 0.5, 1.0 - squash, 1.0 + squash * 0.5))
	_pose_arms(model, front, breath, share)
	_pose_head(model, front, breath, delta)
	# The pack is heavy and follows the body half a beat late. The wrench rattles in it.
	model.pose_pack(Vector3(sin(_phase * 2.0 - 0.9) * 0.05 * _gait - _tap_beat() * TAP_PACK_RAD, 0.0, -sin(_phase - 0.7) * 0.07 * _gait))
	model.pose_wrench(sin(_phase * 2.0 - 1.6) * 0.08 * _gait)
	# The needle trembles at rest and jumps with each step. The dial faces back, so left is positive.
	model.pose_needle(0.35 + 0.12 * sin(_time * 2.3) * sin(_time * 0.9) - (0.9 + 0.5 * sin(_phase * 2.0)) * _gait)
	model.show_meter(shows_meter())


## The game starts at once. The cast and splash play over its first sweep.
func fish(model: WalkerModel, water: Vector3, phase: String, age: float) -> void:
	var still: bool = GameSettings.reduced_effects()
	var hot: bool = phase.begins_with("hot_")
	phase = phase.trim_prefix("hot_")
	var prize: bool = phase == "prize"
	var swing: float = 0.0
	var lift: float = 1.0 if still and prize else 0.0
	var dip: float = 0.0
	var flight: float = 1.0
	if not still:
		if phase in ["cast", "strike"]:
			swing = smoothstep(0.0, 0.19, age) - smoothstep(0.19, 0.43, age)
			flight = smoothstep(0.24, 0.57, age)
			dip = smoothstep(0.74, 0.85, age) - smoothstep(0.85, 1.04, age)
			if phase == "strike":
				swing -= 0.11 * smoothstep(0.65, 1.0, age)
		else:
			swing = 0.55 * (smoothstep(0.0, 0.15, age) - smoothstep(0.15, 0.34, age))
			flight = 1.0 - smoothstep(0.0, 0.34, age)
			if phase == "catch":
				lift = smoothstep(0.25, 0.48, age) - smoothstep(0.48, 0.85, age)
			elif prize:
				swing *= 1.6
				lift = smoothstep(0.23, 0.65, age)
	var raise: float = swing + lift * 0.7
	model.pose_upper(lift * 0.095, Vector3(raise * (0.36 if prize else 0.12), 0, -lift * 0.08), Vector3.ONE)
	model.pose_head(Vector3(-0.13 + lift * 0.29, 0, 0))
	var tilt: float = -1.2 + 1.68 * swing + 0.86 * lift
	_hold_pole(model, raise, lift, prize, tilt)
	model.place_line(water, tilt, flight, dip, phase == "strike")
	model.fishing_effects(water, phase, hot, age, still)


func _hold_pole(model: WalkerModel, raise: float, lift: float, prize: bool, _tilt: float) -> void:
	model.pose_arm(1, 0.55 + raise * 1.18, 0.13, 0.73, 0.0)
	model.pose_arm(0, 0.48 + lift * (1.65 if prize else 0.9), -0.36 + lift * 0.7, 0.96, 0.0)


func _pose_arms(model: WalkerModel, front: float, breath: float, share: float) -> void:
	# These ease in and out, on top of a swing that is followed at once. Reading lifts the
	# left hand up high. To tap, both hands meet in front of the chest.
	var tapping: float = 1.0 if is_tapping() else 0.0
	_aloft = lerpf(_aloft, 1.0 if shows_meter() and not is_tapping() else 0.0, share)
	for side: int in 2:
		_raised[side] = lerpf(_raised[side], tapping, share)
	_burden = lerpf(_burden, 1.0 if carries else 0.0, share)
	var tap: float = 0.13 * _tap_beat()
	for side: int in 2:
		# Leg 0 goes forward with a positive angle, and its arm goes back.
		var swing: float = WalkerModel.ARM_SWING * ARM_REACH * front * (-1.0 if side == 0 else 1.0)
		var burden: float = _burden if side == 1 else 0.0
		var outward: float = 0.05 + breath * 0.02 + 0.06 * _gait
		var aloft: float = _aloft if side == 0 else 0.0
		var angle: float = lerpf(swing * lerpf(1.0, CARRY_SWING, burden), RAISED_ARM_RAD, _raised[side])
		var walking: float = WALK_ELBOW_RAD * _gait * (1.0 + 0.7 * signf(swing) * absf(front))
		var bend: float = lerpf(walking * (1.0 - burden),
			RAISED_ELBOW_RAD + (tap if side == 1 else 0.0), _raised[side])
		model.pose_arm(side, lerpf(angle, ALOFT_ARM_RAD, aloft),
			lerpf(lerpf(outward, -RAISED_INWARD_RAD, _raised[side]), ALOFT_OUTWARD_RAD, aloft),
			lerpf(bend, ALOFT_ELBOW_RAD, aloft), 1.0 - burden)


## The tapping finger's beat, -1 to 1.
func _tap_beat() -> float:
	return sin(_still_s * TAP_RAD_S) if is_tapping() else 0.0


func _pose_head(model: WalkerModel, front: float, breath: float, delta: float) -> void:
	var busy: bool = _gait > 0.0 or shows_meter()
	var look: float = 0.0 if busy else GLANCES[int(_still_s / GLANCE_S) % GLANCES.size()]
	_glance = lerpf(_glance, look, 1.0 - exp(-GLANCE_EASE_PER_S * delta))
	model.pose_head(Vector3(-TAP_NOD_RAD * _raised[0] + LEAN_RAD * 0.7 * _gait + breath * 0.012, _glance,
		-front * ROLL_RAD * 0.8 - _glance * 0.08) + ALOFT_LOOK * _aloft)
	model.pose_eyes(fmod(_time, BLINK_EVERY_S) > BLINK_EVERY_S - BLINK_S)


## The shoulder leads the pick. The wrist follows through just after contact.
func mine(model: WalkerModel, phase: String, age: float) -> void:
	var big: bool = phase == "split"
	var still: bool = GameSettings.reduced_effects()
	var t: float = 0.0 if phase == "ready" else (0.41 if still else age)
	var wind: float = smoothstep(0, 0.24, t) - smoothstep(0.24, 0.38, t)
	var hit: float = smoothstep(0.24, 0.38, t) - smoothstep(0.4, 0.74, t)
	var cheer: float = (1.0 if still else smoothstep(0.56, 0.85, t)) if big else 0.0
	var lift: float = wind * (1.5 if big else 1.1) + cheer
	var stagger: float = 0 if still else sin(PI * clampf((t - 0.38) / 0.24, 0, 1))
	model.pose_upper(0.1 * cheer - 0.08 * hit, Vector3(0.18 * lift - 0.48 * hit, wind * 0.2, -0.13 * stagger), Vector3.ONE)
	model.pose_head(Vector3(0.24 * cheer - hit * 0.16, 0, 0))
	model.pose_arm(1, 0.85 + lift - hit * 0.42, 0.24, 0.53 + wind * 0.3, 0)
	model.pose_arm(0, 0.43 + 1.7 * cheer, 0.22 + hit * 0.4, 0.38, 0)
	model.pose_leg(0, -0.22 * stagger, 0.06 * stagger)
	model._pick.rotation.x = -1.88 - hit * 0.45


## The lower glove holds the shaft this far under the crossbar.
const SHAFT_HAND: float = 0.3

## Two links from each shoulder. Bend the elbows out and down, keeping the gloves
## on the crossbar and the shaft even at the ends of the stroke.
func _grip(model: WalkerModel, side: int, point: Vector3) -> void:
	var arm: Node3D = model._arms[side]
	var elbow: Node3D = model._elbows[side]
	var reach: Vector3 = model._upper.transform.affine_inverse() * point - arm.position
	var out := Vector3(-1 if side == 0 else 1, -1, 0).slide(reach.normalized()).normalized()
	var bend: Vector3 = reach * 0.5 + out * sqrt(maxf(0, 0.053 - reach.length_squared() * 0.25))
	arm.basis = Basis(Quaternion(elbow.position.normalized(), bend.normalized())) * (bend.length() / elbow.position.length())
	var forearm: Vector3 = arm.basis.inverse() * (reach - bend)
	elbow.basis = Basis(Quaternion(Vector3.DOWN, forearm.normalized())) * (forearm.length() / model._hands[side].position.length())


func shovel(model: WalkerModel, play: Dictionary) -> void:
	var still := GameSettings.reduced_effects()
	var fill: bool = play.phase == "fill"
	var t: float = play.age
	var wind := smoothstep(0, 0.18, t) - smoothstep(0.18, FarmShovel.BITE, t)
	var drive := smoothstep(0.18, FarmShovel.BITE, t) - smoothstep(0.41, 0.63, t)
	var lift := smoothstep(0.41, 0.64, t) - smoothstep(0.73, FarmShovel.DURATION, t)
	var side := smoothstep(0.57, 0.74, t) - smoothstep(0.74, FarmShovel.DURATION, t)
	if fill:
		side = smoothstep(0, 0.16, t) - smoothstep(0.26, FarmShovel.TIP, t)
		drive = side + smoothstep(0.56, 0.7, t) - smoothstep(0.72, FarmShovel.DURATION, t)
		lift = smoothstep(0.2, 0.38, t) - smoothstep(0.4, FarmShovel.TIP, t)
		wind = 0
	var center := (Vector2(play.cell) + Vector2.ONE * 0.5) * Terrain.CELL_M
	var toward := model.to_local(Vector3(center.x, model.global_position.y, center.y))
	model._figure.rotation.y = 0.0
	if t > 0 and not still:
		model._figure.rotation.y = atan2(-toward.x, -toward.z) * smoothstep(0, 0.15, t) * (1.0 - smoothstep(0.76, FarmShovel.DURATION, t))
		model.pose_upper(-0.08 * drive, Vector3(-0.46 * drive + 0.17 * lift, -side, 0.09 * wind), Vector3.ONE)
		model.pose_head(Vector3(-0.19 * (wind + lift), 0, 0))
		for i: int in 2:
			var step := (wind + drive) if i == 1 and not fill else 0.0
			model.pose_leg(i, 0.0, 0.23 * wind * step + 0.09 * drive * step)
			var boot: Node3D = model._legs[i]
			boot.position.z = -0.34 * step
			var foot: Vector3 = model._figure.to_global(Vector3(boot.position.x, 0, boot.position.z))
			var rim := Rect2(Vector2(play.cell * Terrain.CELL_M), Vector2.ONE * Terrain.CELL_M).grow(0.29)
			if rim.has_point(Vector2(foot.x, foot.z)):
				boot.position.z = 0.27
				foot = model._figure.to_global(Vector3(boot.position.x, 0, boot.position.z))
				boot.position.y = model._leg_y
			boot.position.y += (Terrain.height(Vector2(foot.x, foot.z), GameState.dug) - foot.y) / WalkerModel.FIGURE_SCALE
	elif still and t > 0:
		model.pose_upper(0.0, Vector3.ZERO, Vector3.ONE)
		model.pose_head(Vector3.ZERO)
		for i: int in 2:
			model.pose_leg(i, 0.0, 0.0)
		drive = 0.65 if t > 0.2 and t < 0.6 else 0.0
		side = 0
		wind = 0
		lift = 0
	var twist := Basis(Vector3.UP, -side)
	var grip := twist * Vector3(-0.09, 0.79 + 0.11 * wind - 0.19 * drive, -0.37 - 0.19 * drive + 0.1 * lift)
	var roll := smoothstep(0.39, FarmShovel.TIP, t) - smoothstep(0.72, FarmShovel.DURATION, t) if fill and not still else 0.0
	var tilt := Basis.from_euler(Vector3(0.29 + lift * 0.93 - 0.15 * drive + 0.31 * roll, 0, 0.55 - 0.13 * drive))
	if drive > 0 and not still:
		var tip: Vector3 = model._figure.to_global(grip - twist * tilt.y * 0.86)
		grip.y += drive * clampf(Terrain.height(Vector2(tip.x, tip.z), GameState.dug) - model.global_position.y, -0.15, 0.15)
	model._shovel.transform = Transform3D(twist * tilt * Basis(Vector3.UP, PI * roll), grip)
	_grip(model, 0, grip)
	_grip(model, 1, model._shovel.transform * (Vector3.DOWN * SHAFT_HAND))
	var scatter: float = (t - (FarmShovel.TIP if fill else FarmShovel.BITE)) / 0.24
	model._crumbs.visible = not still and scatter >= 0 and scatter < 1
	if model._crumbs.visible:
		model._crumbs.position = Vector3(0.21, 1.35 * scatter * (1 - scatter), -0.83 - 0.38 * scatter)
		model._crumbs.scale = Vector3.ONE * (1.0 - scatter)
	var release: float = FarmShovel.TIP if fill else 0.67
	model._clod.visible = not still and t >= (0.18 if fill else FarmShovel.BITE) and t < release + 0.24
	if model._clod.visible:
		if t <= release or not play.has("release"):
			play.release = model._shovel.transform * Vector3(0, -0.77, -0.12)
		var u := clampf((t - release) / 0.24, 0, 1)
		var landing := Vector3(0, 0, -1.15) if fill else Vector3(1.85, 0, -0.36)
		model._clod.position = (play.release as Vector3).lerp(landing, u) + Vector3.UP * (2.0 * u * (1.0 - u))
		model._clod.scale = Vector3.ONE * maxf(0.01, 1.0 - smoothstep(0.65, 1.0, u))
