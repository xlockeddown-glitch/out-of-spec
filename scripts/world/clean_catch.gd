class_name CleanCatch
extends RefCounted
## The catch that works, as plain arithmetic (slice 1033). It uses the same rules as CatchAct. Gus hits
## his drum when Bruno is nearest to the flyers, and again after one whole swing. The flyer leaves so as
## to be in Bruno's hands on that second beat, swings back with him and drops into the net.
##
## It works on the old ropes and on the shorter ones, and only the numbers differ.

## The first beat comes this long after the start.
const FIRST_S: float = 0.8
const RELEASE_DEG: float = 20.0
## How far through Bruno's next swing the flyer is let down.
const CARRY: float = 0.75
## How long two people take to get a firm hold of each other.
const GRIP_S: float = 0.3


## Ropes and hooks as they hang now. Shorter ropes hang from lower hooks, closer together, so that the
## flyers still hold their bar at the height of the platform.
static func rig(short: bool) -> Dictionary:
	var t: Dictionary = CatchAct.tune()
	var cut: float = GusWaitsQuest.tune().short_rig.cut_m if short else 0.0
	return {"short": short, "swing_m": t.swing_m - cut, "bar_m": t.bar_m - cut, "bruno_bar_m": t.bruno_bar_m - cut,
		"hook_m": GusWaitsQuest.tune().short_rig.hook_m if short else t.hook_m,
		"hook_x_m": GusWaitsQuest.tune().short_rig.hook_x_m if short else t.hook_x_m}


## `length` meters down a rope that hangs at `angle`. The flyers' side is -1 and Bruno's is 1.
static func down_rope(on: Dictionary, side: float, angle: float, length: float) -> Vector3:
	return Vector3(side * on.hook_x_m, on.hook_m, CatchAct.tune().row_z_m) + Vector3(sin(angle), -cos(angle), 0.0) * length


static func _out() -> float:
	return deg_to_rad(CatchAct.tune().swing_deg)


static func period_s(on: Dictionary) -> float:
	return CatchAct.period_s(on.swing_m, CatchAct.tune().swing_deg)


static func _flying_s(on: Dictionary) -> float:
	return period_s(on) * acos(-deg_to_rad(RELEASE_DEG) / _out()) / TAU


static func catch_s(on: Dictionary) -> float:
	return FIRST_S + period_s(on)


## When the flyer leaves the platform, and when they let go of their bar.
static func leaves_s(on: Dictionary) -> float:
	return release_s(on) - _flying_s(on)


static func release_s(on: Dictionary) -> float:
	return catch_s(on) - CatchAct.meet_s()


## Two people on one bar swing like one weight on a longer rope.
static func pair_s(on: Dictionary) -> float:
	var one: float = on.swing_m
	var two: float = _pair_m(on)
	return CatchAct.period_s((2.0 * one * one + two * two) / (2.0 * one + two), CatchAct.tune().swing_deg)


## From Bruno's hook to the middle of whoever hangs from his hands.
static func _pair_m(on: Dictionary) -> float:
	return on.bruno_bar_m + CatchAct.BRUNO_REACH_M + CatchAct.BODY_M


static func drop_s(on: Dictionary) -> float:
	return catch_s(on) + pair_s(on) * CARRY


## Bruno on his own, `s` seconds after he was nearest to the flyers.
static func swing_angle(on: Dictionary, s: float) -> float:
	return -_out() * cos(TAU * s / period_s(on))


static func bruno_angle(on: Dictionary, t: float) -> float:
	if t < catch_s(on):
		return swing_angle(on, t - FIRST_S)
	if t < drop_s(on):
		return -_out() * cos(TAU * (t - catch_s(on)) / pair_s(on))
	# Alone again he goes on as fast as he was, which takes him a little less or more far out.
	return -_out() * period_s(on) / pair_s(on) * sin(TAU * (t - drop_s(on)) / period_s(on))


static func bar_angle(on: Dictionary, t: float) -> float:
	return swing_angle(on, maxf(t - leaves_s(on), 0.0))


static func bruno_palms(on: Dictionary, angle: float) -> Vector3:
	return down_rope(on, 1.0, angle, on.bruno_bar_m + CatchAct.BRUNO_REACH_M)


## The middle of the flyer's body `s` seconds after letting go of the bar.
static func fall(on: Dictionary, s: float) -> Vector3:
	var angle: float = deg_to_rad(RELEASE_DEG)
	var turning: float = _out() * TAU / period_s(on) * sin(TAU * _flying_s(on) / period_s(on))
	return down_rope(on, -1.0, angle, on.swing_m) + Vector3(cos(angle), sin(angle), 0.0) * turning * on.swing_m * s \
		+ Vector3.DOWN * MoonGravity.MARS_FALL_MPS2 * s * s * 0.5


## The middle of the body, and how fast it moves, on being let down.
static func _let_down(on: Dictionary) -> Array[Vector3]:
	return [down_rope(on, 1.0, 0.0, _pair_m(on)), Vector3.LEFT * _out() * TAU / pair_s(on) * _pair_m(on)]


static func _net_y() -> float:
	return CatchAct.tune().net_cm / 100.0 + CatchAct.BACK_M


## Falling into the net: [seconds in the air, how fast they land, how deep the net goes, seconds from then
## until everything is still]. A soft landing pushes the net down less than a miss does.
static func _fall(from: Vector3, speed: Vector3) -> Array[float]:
	var land: float = sqrt(speed.y * speed.y + 2.0 * MoonGravity.MARS_FALL_MPS2 * (from.y - _net_y()))
	var deep: float = CatchAct.tune().sag_m * minf(land / CatchAct.landing_speed(1), 1.0)
	return [(speed.y + land) / MoonGravity.MARS_FALL_MPS2, land, deep,
		PI * deep / land + 2.0 * land * CatchAct.BOUNCE / MoonGravity.MARS_FALL_MPS2 + CatchAct.REST_S]


static func air_s(on: Dictionary) -> float:
	return _fall(_let_down(on)[0], _let_down(on)[1])[0]


static func lands_s(on: Dictionary) -> float:
	return drop_s(on) + air_s(on)


static func length_s(on: Dictionary) -> float:
	return lands_s(on) + _fall(_let_down(on)[0], _let_down(on)[1])[3]


## Everything at `t` seconds, as in CatchAct.at. `part` is stand, swing, fly, caught, drop or net.
static func at(on: Dictionary, t: float) -> Dictionary:
	var out: Dictionary = {"bruno": bruno_angle(on, t), "bar": bar_angle(on, t), "net": Vector3.ZERO, "gap": 0.0}
	if t < release_s(on):
		var leaves: float = leaves_s(on)
		out.part = "swing" if t > leaves else "stand"
		out.along = (t - leaves) / _flying_s(on) if t > leaves else clampf(t / leaves, 0.0, 1.0)
		out.at = down_rope(on, -1.0, out.bar, on.bar_m + CatchAct.BODY_M)
		out.tilt = out.bar
		return out
	if t < catch_s(on):
		out.part = "fly"
		out.along = (t - release_s(on)) / CatchAct.meet_s()
		out.at = fall(on, t - release_s(on))
		out.tilt = lerpf(deg_to_rad(RELEASE_DEG), -_out(), smoothstep(0.0, 1.0, out.along))
		out.gap = out.at.distance_to(bruno_palms(on, out.bruno))
		return out
	if t < drop_s(on):
		out.part = "caught"
		out.along = (t - catch_s(on)) / (drop_s(on) - catch_s(on))
		out.at = down_rope(on, 1.0, out.bruno, _pair_m(on))
		out.tilt = out.bruno
		return out
	var from: Array[Vector3] = _let_down(on)
	out.merge(_into_net(from[0], from[1], 0.0, t - drop_s(on)), true)
	return out


## `s` seconds after somebody lost their hold at `from`, with their body at `tilt`. They turn onto their back
## in the air.
static func _into_net(from: Vector3, speed: Vector3, tilt: float, s: float) -> Dictionary:
	var fall: Array[float] = _fall(from, speed)
	var air: float = fall[0]
	if s < air:
		return {"part": "drop", "along": s / air, "at": from + speed * s + Vector3.DOWN * MoonGravity.MARS_FALL_MPS2 * s * s * 0.5,
			"tilt": lerpf(tilt, PI * 0.5, smoothstep(0.0, 1.0, s / air)), "net": Vector3.ZERO}
	s -= air
	var bob: Vector2 = CatchAct.bounce(fall[1], s, fall[2])
	var at := Vector3(from.x + speed.x * air + signf(speed.x) * 0.35 * (1.0 - exp(-s * 2.0)), _net_y() + bob.x, from.z)
	return {"part": "net", "along": clampf(s / fall[3], 0.0, 1.0), "at": at,
		"tilt": PI * 0.5 - 0.25 * clampf(bob.x, 0.0, 1.0), "net": Vector3(at.x, at.z, bob.y)}


## Where a flyer is, how fast, and how far over, who loses the catcher's hands `slips_s` after the two met.
static func _slipped(on: Dictionary, slips_s: float) -> Array:
	var last: Dictionary = at(on, catch_s(on) + slips_s - 0.0001)
	var before: Dictionary = at(on, catch_s(on) + slips_s - 0.0101)
	return [last.at, (last.at - before.at) / 0.01, last.tilt]


## As `at`, but the flyer isn't held, or only for `slips_s`, and falls into the net from there (slice 1035).
static func missed(on: Dictionary, t: float, slips_s: float) -> Dictionary:
	var falls_s: float = t - catch_s(on) - slips_s
	if falls_s < 0.0:
		return at(on, t)
	var from: Array = _slipped(on, slips_s)
	var out: Dictionary = {"bruno": swing_angle(on, t - FIRST_S), "bar": bar_angle(on, t), "gap": 0.0, "missed": true}
	out.merge(_into_net(from[0], from[1], from[2], falls_s))
	return out


## As _fall, for such a miss.
static func miss_times(on: Dictionary, slips_s: float) -> Array[float]:
	var from: Array = _slipped(on, slips_s)
	return _fall(from[0], from[1])
