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


static func air_s(on: Dictionary) -> float:
	return sqrt(2.0 * (_let_down(on)[0].y - _net_y()) / MoonGravity.MARS_FALL_MPS2)


static func lands_s(on: Dictionary) -> float:
	return drop_s(on) + air_s(on)


static func _landing(on: Dictionary) -> float:
	return air_s(on) * MoonGravity.MARS_FALL_MPS2


## A soft landing pushes the net down less than a miss does.
static func _deep(on: Dictionary) -> float:
	return CatchAct.tune().sag_m * minf(_landing(on) / CatchAct.landing_speed(1), 1.0)


static func length_s(on: Dictionary) -> float:
	var speed: float = _landing(on)
	return lands_s(on) + PI * _deep(on) / speed + 2.0 * speed * CatchAct.BOUNCE / MoonGravity.MARS_FALL_MPS2 + CatchAct.REST_S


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
	var air: float = air_s(on)
	var s: float = t - drop_s(on)
	if s < air:
		out.part = "drop"
		out.along = s / air
		out.at = from[0] + from[1] * s + Vector3.DOWN * MoonGravity.MARS_FALL_MPS2 * s * s * 0.5
		out.tilt = PI * 0.5 * smoothstep(0.0, 1.0, out.along)
		return out
	s -= air
	var bob: Vector2 = CatchAct.bounce(_landing(on), s, _deep(on))
	out.part = "net"
	out.along = clampf(s / (length_s(on) - lands_s(on)), 0.0, 1.0)
	out.at = Vector3(from[0].x + from[1].x * air - 0.35 * (1.0 - exp(-s * 2.0)), _net_y() + bob.x, from[0].z)
	out.tilt = PI * 0.5 - 0.25 * clampf(bob.x, 0.0, 1.0)
	out.net = Vector3(out.at.x, out.at.z, bob.y)
	return out
