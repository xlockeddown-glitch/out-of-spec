class_name HeroLife
extends RefCounted
## What a main character does beside walking and waiting: it looks at things, trips after a long run,
## lands softly, gets out of breath, feels the cold, and is happy about a calibration. HeroMotion asks
## for it every frame and keeps the pose. All of it comes from what every screen already knows, such as
## how fast somebody walks. Looks only: it never moves a player or holds up a key.
## The numbers are `life` in hero_bodies.json. Every one is a [PLACEHOLDER].

const WINDOW_S: float = 0.03

static var _numbers: Dictionary = {}

var notice := HeroNotice.new()
## How far forward the right foot is, catching a stumble, and how high, as a part of that.
var step_m: float = 0.0
var step_up: float = 0.0
## Eyes closed, from being happy or out of breath.
var shuts_eyes: bool = false

var _ran_s: float = 0.0
var _was_fast: float = 0.0
var _stumble_s: float = 0.0
var _steady_s: float = 0.0
var _effort: float = 0.0
var _tired_s: float = 0.0
var _tired_for: float = 0.0
var _last_y: float = INF
var _fall_dt: float = 0.0
var _fall_s: float = 0.0
var _fall_mps: float = 0.0
var _land_s: float = 0.0
var _land: float = 0.0
var _cold: float = 0.0
var _cold_s: float = 0.0
var _news_s: float = 0.0
var _happy_s: float = 0.0
var _content_s: float = 0.0
var _turn: float = 0.0
var _look: float = 0.0
var _way := Vector2.ZERO
var _page: bool = false
var _page_s: float = 0.0


static func number(key: String) -> float:
	if _numbers.is_empty():
		_numbers = DataManager.get_value(HeroBody.TABLE, "life")
	return float(_numbers[key])


func reset() -> void:
	notice.reset()
	step_m = 0.0
	shuts_eyes = false
	_ran_s = 0.0
	_was_fast = 0.0
	_stumble_s = 0.0
	_effort = 0.0
	_tired_s = 0.0
	_last_y = INF
	_fall_dt = 0.0
	_fall_s = 0.0
	_land_s = 0.0
	_cold = 0.0
	_happy_s = 0.0
	_turn = 0.0
	_look = 0.0


## Something was calibrated by this one. It waits for a page to close first.
func good_news() -> void:
	if _content_s <= 0.0:
		_news_s = number("news_s")


func is_stumbling() -> bool:
	return _stumble_s > 0.0


func is_tired() -> bool:
	return _tired_s > 0.0


func is_happy() -> bool:
	return _happy_s > 0.0


func is_falling() -> bool:
	return _fall_s > number("fall_after_s")


func lands() -> float:
	return _land if _land_s > 0.0 else 0.0


func coldness() -> float:
	return _cold


## What happened since the last frame. `turn` is how fast it turns, to the left.
func follow(model: WalkerModel, speed: float, turn: float, delta: float, busy: bool) -> void:
	if delta <= 0.0 or not model.is_inside_tree():
		return
	var calm: bool = GameSettings.reduced_effects()
	var moving: bool = speed >= WalkerMotion.MOVING_MPS
	_turn = lerpf(_turn, turn, 1.0 - exp(-8.0 * delta))
	_steady_s = maxf(_steady_s - delta, 0.0)
	_content_s = maxf(_content_s - delta, 0.0)
	_page_s -= delta
	if _page_s <= 0.0:
		_page_s = number("check_s")
		_page = model.reads_a_page()
	_feel_falls(model, speed, delta, calm)
	if moving or busy:
		_stumble_s = 0.0
		_tired_s = 0.0
		_happy_s = 0.0
	if moving:
		if speed >= number("run_mps"):
			_ran_s += delta
			_was_fast = number("sudden_s")
			_effort = minf(_effort + delta / number("effort_s"), 1.0)
		else:
			_was_fast -= delta
			if _was_fast <= 0.0:
				_ran_s = 0.0
			_effort = maxf(_effort - delta / number("breath_s"), 0.0)
	else:
		if _was_fast > 0.0 and not busy:
			if _ran_s >= number("stumble_after_s") and _steady_s <= 0.0 and not calm:
				_stumble_s = number("stumble_s")
				_steady_s = number("stumble_again_s")
			if _effort >= number("tired_from"):
				_tired_for = number("tired_s") * _effort
				_tired_s = _tired_for
				_effort *= 0.4
		_was_fast = 0.0
		_ran_s = 0.0
		_effort = maxf(_effort - delta / number("breath_s"), 0.0)
		_stumble_s = maxf(_stumble_s - delta, 0.0)
		if _stumble_s <= 0.0:
			_tired_s = maxf(_tired_s - delta, 0.0)
	_cold = move_toward(_cold, 1.0 if model.feels_cold() else 0.0, delta / number("cold_in_s"))
	_cold_s = _cold_s + delta if _cold > 0.0 and not moving else 0.0
	_news_s = maxf(_news_s - delta, 0.0)
	_happy_s = maxf(_happy_s - delta, 0.0)
	if _news_s > 0.0 and not moving and not busy and not _page:
		_news_s = 0.0
		_happy_s = number("happy_s")
		_content_s = number("happy_again_s")
		_tired_s = 0.0
	# Somebody who is out of breath or reads a page looks at nothing else.
	if model._carrier == "" or _page or busy or is_tired() or is_happy() or is_stumbling():
		_look = move_toward(_look, 0.0, delta * 3.0)
	else:
		if notice.watch(model, moving, delta) and not calm:
			model._hero.prick_ears(number("ears_mps"))
		_look = move_toward(_look, 1.0 if notice.seen() != null else 0.0, delta * 3.0)
	if notice.seen() != null and _look > 0.0:
		_way = notice.way(model)


## Whether it waits with nothing on its mind, so that it can do its own small things.
func at_ease() -> bool:
	return not (_page or is_tired() or is_happy() or is_stumbling() or _cold > 0.3 or _look > 0.0 or is_falling() or _land_s > 0.0)


func _feel_falls(model: WalkerModel, speed: float, delta: float, calm: bool) -> void:
	_land_s = maxf(_land_s - delta, 0.0)
	# A walker moves on physics ticks and a frame may be shorter, so it looks over a few.
	_fall_dt += delta
	if _fall_dt < WINDOW_S:
		return
	var y: float = model.global_position.y
	var down: float = (_last_y - y) / _fall_dt if is_finite(_last_y) else 0.0
	# One that is put somewhere else did not fall there.
	var fell: bool = absf(_last_y - y) < number("moved_m") and down > number("fall_mps") + number("slope") * speed
	var passed: float = _fall_dt
	_last_y = y
	_fall_dt = 0.0
	if fell:
		_fall_s += passed
		_fall_mps = maxf(_fall_mps, down)
		return
	if is_falling() and absf(down) < number("fall_mps") and not calm:
		_land = clampf(_fall_mps / number("hard_mps"), 0.35, 1.0)
		_land_s = number("land_s")
	_fall_s = 0.0
	_fall_mps = 0.0


## Adds to the walk: into the turn, and a look at somebody it passes.
func walk(motion: HeroMotion, hero: HeroBody) -> void:
	step_m = 0.0
	shuts_eyes = false
	var to: PackedFloat32Array = motion._to
	to[HeroMotion.HEAD_YAW] += clampf(_turn * number("lead"), -number("lead_most"), number("lead_most"))
	if _look > 0.0:
		_turn_head(to, 0.75, 0.0)
	if _cold > 0.0:
		to[HeroMotion.PITCH] -= 0.07 * _cold
		to[HeroMotion.HEAD_PITCH] -= 0.05 * _cold
		if motion._run < 0.7:
			for side: int in 2:
				var i: int = HeroMotion.ARMS + side * HeroMotion.ARM_SIZE
				to[i + HeroMotion.BEND] = lerpf(to[i + HeroMotion.BEND], 1.5, 0.8 * _cold)
				to[i + HeroMotion.SWING] *= 1.0 - 0.5 * _cold
				to[i + HeroMotion.TURN] = lerpf(to[i + HeroMotion.TURN], 0.75 if side == 0 else -0.75, 0.7 * _cold)
	_fly(to)


## Adds to the waiting. `free` hands hold nothing.
func stand(motion: HeroMotion, model: WalkerModel, hero: HeroBody, free: bool) -> void:
	step_m = 0.0
	shuts_eyes = false
	var to: PackedFloat32Array = motion._to
	var calm: bool = GameSettings.reduced_effects()
	# Turning round on the spot, the head goes first and the body comes after.
	to[HeroMotion.HEAD_YAW] += clampf(_turn * number("lead"), -number("lead_most"), number("lead_most"))
	to[HeroMotion.YAW] -= clampf(_turn * number("lag"), -number("lag_most"), number("lag_most"))
	if _look > 0.0:
		_turn_head(to, 1.0, number("look_body"))
	if is_happy():
		_be_happy(motion, hero, to, calm, free)
	elif is_stumbling():
		_stumble(to, free)
	elif is_tired():
		_catch_breath(motion, model, hero, to, calm, free)
	elif _cold > 0.0:
		_shiver(motion, model, to, calm, free)
	_fly(to)
	if is_happy() or is_stumbling() or is_tired():
		motion._still_s = 0.0


func _turn_head(to: PackedFloat32Array, how: float, body: float) -> void:
	var share: float = smoothstep(0.0, 1.0, _look)
	var most: float = deg_to_rad(number("head_most_deg")) * how
	var yaw: float = clampf(_way.y, -most, most)
	to[HeroMotion.HEAD_YAW] = lerpf(to[HeroMotion.HEAD_YAW], yaw * (1.0 - body), share)
	to[HeroMotion.HEAD_PITCH] = lerpf(to[HeroMotion.HEAD_PITCH], clampf(_way.x, -0.5, 0.4) * how, share)
	to[HeroMotion.HEAD_ROLL] = lerpf(to[HeroMotion.HEAD_ROLL], yaw * 0.12, share)
	to[HeroMotion.YAW] = lerpf(to[HeroMotion.YAW], yaw * body, share)


func _arm(to: PackedFloat32Array, side: int, swing: float, out: float, bend: float, how: float) -> void:
	var i: int = HeroMotion.ARMS + side * HeroMotion.ARM_SIZE
	to[i + HeroMotion.SWING] = lerpf(to[i + HeroMotion.SWING], deg_to_rad(swing), how)
	to[i + HeroMotion.OUT] = lerpf(to[i + HeroMotion.OUT], deg_to_rad(out), how)
	to[i + HeroMotion.BEND] = lerpf(to[i + HeroMotion.BEND], deg_to_rad(bend), how)


## Arms out on the way down, and soft knees at the bottom.
func _fly(to: PackedFloat32Array) -> void:
	if is_falling() and not GameSettings.reduced_effects():
		for side: int in 2:
			_arm(to, side, 15.0, 68.0, 30.0, 0.8)
		to[HeroMotion.HEAD_PITCH] -= 0.15
	if _land_s > 0.0:
		var t: float = 1.0 - _land_s / number("land_s")
		var e: float = _land * smoothstep(0.0, 0.2, t) * (1.0 - smoothstep(0.35, 1.0, t))
		to[HeroMotion.HIP_Y] -= number("land_m") * e
		to[HeroMotion.PITCH] -= 0.30 * e
		to[HeroMotion.HEAD_PITCH] += 0.20 * e
		to[HeroMotion.STRETCH] -= 0.05 * e
		for side: int in 2:
			_arm(to, side, 25.0, 42.0, 35.0, e)


## The feet stop and the rest does not, quite.
func _stumble(to: PackedFloat32Array, free: bool) -> void:
	var t: float = 1.0 - _stumble_s / number("stumble_s")
	var e: float = smoothstep(0.0, 0.18, t) * (1.0 - smoothstep(0.45, 1.0, t))
	step_m = number("stumble_step_m") * smoothstep(0.05, 0.3, t) * (1.0 - smoothstep(0.65, 1.0, t))
	step_up = maxf(sin(PI * clampf((t - 0.05) / 0.25, 0.0, 1.0)), sin(PI * clampf((t - 0.65) / 0.35, 0.0, 1.0)) * 0.7)
	to[HeroMotion.PITCH] -= number("stumble_lean") * e
	to[HeroMotion.HIP_Y] -= 0.035 * e
	to[HeroMotion.HEAD_PITCH] += 0.30 * e
	if free:
		_arm(to, 0, 50.0 + 75.0 * sin(t * 13.0), 52.0, 18.0, e)
		_arm(to, 1, 50.0 - 75.0 * sin(t * 13.0), 52.0, 18.0, e)


## Hands on the knees, breathing hard.
func _catch_breath(motion: HeroMotion, model: WalkerModel, hero: HeroBody, to: PackedFloat32Array, calm: bool, free: bool) -> void:
	var gone: float = _tired_for - _tired_s
	var e: float = smoothstep(0.0, 0.45, gone) * smoothstep(0.0, 0.6, _tired_s)
	var puff: float = 0.0 if calm else sin(gone * TAU * number("puff_hz"))
	var low: float = e * (1.0 if free else 0.35) * (0.6 if calm else 1.0)
	to[HeroMotion.PITCH] -= (hero.number("tired_lean") + 0.05 * puff) * low
	to[HeroMotion.HIP_Y] -= 0.045 * low
	to[HeroMotion.STRETCH] += 0.022 * puff * e
	to[HeroMotion.HEAD_PITCH] = lerpf(to[HeroMotion.HEAD_PITCH], 0.30 + 0.06 * puff, e)
	to[HeroMotion.HEAD_YAW] *= 1.0 - e
	shuts_eyes = puff > 0.3 and e > 0.8
	if not free or calm or _tired_s < 0.4:
		return
	for side: int in 2:
		var hip: Vector3 = hero.hips[side]
		var knee: Vector3 = hero.at("shin" + HeroBody.SIDES[side])
		var out: float = -1.0 if side == 0 else 1.0
		var on: Vector3 = hip.lerp(knee, hero.number("tired_knee")) + Vector3(out * 0.015, 0.0, -0.085)
		motion.want(side, model._upper.transform.affine_inverse() * on, Vector3(out, 0.1, 0.5))


## Arms round itself and a shiver now and then.
func _shiver(motion: HeroMotion, model: WalkerModel, to: PackedFloat32Array, calm: bool, free: bool) -> void:
	to[HeroMotion.PITCH] -= 0.13 * _cold
	to[HeroMotion.HIP_Y] -= 0.022 * _cold
	to[HeroMotion.HEAD_PITCH] -= 0.10 * _cold * (1.0 - _look)
	to[HeroMotion.STRETCH] -= 0.02 * _cold
	var at: float = fmod(_cold_s, number("cold_every_s"))
	if at > number("cold_hug_s"):
		return
	if free:
		for side: int in 2:
			var out: float = -1.0 if side == 0 else 1.0
			motion.want(side, Vector3(-out * 0.105, model._arms[side].position.y - 0.115 - 0.05 * side, -0.165 - 0.045 * side), Vector3(out * 0.9, -0.8, -0.35))
	if calm:
		return
	var shake: float = maxf(0.0, sin(at * TAU / number("cold_hug_s") * 1.5 - 0.6)) * _cold
	to[HeroMotion.ROLL] += sin(at * TAU * 7.0) * 0.045 * shake
	to[HeroMotion.HEAD_YAW] += sin(at * TAU * 7.0 + 1.0) * 0.09 * shake
	to[HeroMotion.HIP_X] += sin(at * TAU * 7.0) * 0.006 * shake


func _be_happy(motion: HeroMotion, hero: HeroBody, to: PackedFloat32Array, calm: bool, free: bool) -> void:
	var all: float = number("happy_s")
	var at: float = all - _happy_s
	var e: float = smoothstep(0.0, 0.15, at) * smoothstep(0.0, 0.35, _happy_s)
	shuts_eyes = true
	to[HeroMotion.HEAD_YAW] *= 1.0 - e
	to[HeroMotion.HEAD_PITCH] = lerpf(to[HeroMotion.HEAD_PITCH], 0.14, e)
	if calm:
		return
	match str(hero.tune.happy):
		"reach":
			# Down a little, then up with both arms, and the hands wave.
			var h: float = clampf((at - 0.22) / 0.5, 0.0, 1.0)
			to[HeroMotion.HIP_Y] -= 0.05 * (1.0 - smoothstep(0.12, 0.28, at))
			motion._jump = number("happy_jump_m") * 4.0 * h * (1.0 - h)
			to[HeroMotion.STRETCH] += 0.035 * sin(h * PI)
			to[HeroMotion.ROLL] += 0.07 * sin(at * 9.0) * e
			if free:
				var wave: float = 14.0 * sin(at * 13.0)
				_arm(to, 0, 158.0, 30.0 + wave, 16.0, e)
				_arm(to, 1, 158.0, 30.0 - wave, 16.0, e)
		"pump":
			# A fist pulled down twice, and a nod with each.
			var pull: float = maxf(0.0, sin(at * TAU / (all * 0.45) - 0.9))
			to[HeroMotion.PITCH] -= 0.13 * pull * e
			to[HeroMotion.HIP_Y] -= 0.035 * pull * e
			to[HeroMotion.YAW] += 0.20 * e
			to[HeroMotion.HEAD_PITCH] -= 0.20 * pull * e
			if free:
				hero.closed = [true, true]
				_arm(to, 1, lerpf(115.0, 20.0, pull), 20.0, lerpf(55.0, 125.0, pull), e)
				_arm(to, 0, 8.0, 26.0, 70.0, e)
		"bounce":
			# Three quick hops that turn a little each time, with the arms flapping.
			var hop: float = at / (all / 3.0)
			var h: float = fmod(hop, 1.0)
			motion._jump = number("happy_jump_m") * 0.95 * 4.0 * h * (1.0 - h)
			to[HeroMotion.YAW] += [0.38, -0.38, 0.0][mini(int(hop), 2)] * e
			to[HeroMotion.HEAD_ROLL] += [-0.25, 0.25, 0.0][mini(int(hop), 2)] * e
			to[HeroMotion.STRETCH] += 0.04 * sin(h * PI)
			if free:
				for side: int in 2:
					_arm(to, side, 30.0, 45.0 + 50.0 * sin(h * PI), 35.0, e)
