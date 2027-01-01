class_name CatchAct
extends RefCounted
## The Tollivers' trapeze act as plain arithmetic (slice 1030): who is where at each moment of a try.
## A person on a bar swings like a weight on a rope as long as from the hook to the middle of the
## body; one who has let go falls freely. Both use the pull of Mars, so the act looks as slow as it is.
##
## Meters and seconds in the tank's own space: the bars swing along X, up is Y. The flyers start on
## the west side and face east. Nothing here is drawn, saved or rolled.

## From a flyer's palms to the middle of the body, and from the back to the middle when lying down.
const BODY_M: float = 0.8
const BACK_M: float = 0.16
## Bruno hangs from his knees: this far from his bar down to his palms.
const BRUNO_REACH_M: float = 1.25
## The twins hold one bar side by side.
const PAIR_M: float = 0.30
## How the net throws somebody back up: the share of the landing speed that is left.
const BOUNCE: float = 0.42
const REST_S: float = 1.1


static func tune() -> Dictionary:
	return DataManager.get_value(&"side_quests", "the_catch")


## How long a swing takes, there and back, `deg` out to each side. Weight isn't asked for: it changes nothing.
static func period_s(length_m: float, deg: float = 0.0) -> float:
	var out: float = deg_to_rad(deg)
	return TAU * sqrt(length_m / MoonGravity.MARS_FALL_MPS2) * (1.0 + out * out / 16.0)


static func act_period_s() -> float:
	return period_s(tune().swing_m, tune().swing_deg)


## The rope's angle `s` seconds after leaving the far end of the flyers' swing. Forward is positive.
static func flyer_angle(s: float) -> float:
	return -deg_to_rad(tune().swing_deg) * cos(TAU * s / act_period_s())


## Bruno is nearest the flyers at 0 seconds, and again one swing later.
static func bruno_angle(s: float) -> float:
	return -deg_to_rad(tune().swing_deg) * cos(TAU * s / act_period_s())


static func hook(side: float) -> Vector3:
	return Vector3(side * tune().hook_x_m, tune().hook_m, tune().row_z_m)


## `length` meters down a rope that hangs at `angle`.
static func down_rope(side: float, angle: float, length: float) -> Vector3:
	return hook(side) + Vector3(sin(angle), -cos(angle), 0.0) * length


static func bruno_palms(angle: float) -> Vector3:
	return down_rope(1.0, angle, tune().bruno_bar_m + BRUNO_REACH_M)


## Seconds from leaving the platform to letting go.
static func swing_s(attempt: int) -> float:
	var t: Dictionary = tune()
	return act_period_s() * acos(-float(t.tries[attempt].let_go_deg) / t.swing_deg) / TAU


## The middle of the flyer's body, `s` seconds after letting go.
static func fall(attempt: int, s: float) -> Vector3:
	var start: Array[Vector3] = let_go(attempt)
	return start[0] + start[1] * s + Vector3.DOWN * MoonGravity.MARS_FALL_MPS2 * s * s * 0.5


## Where the middle of the body is on letting go, and how fast it moves.
static func let_go(attempt: int) -> Array[Vector3]:
	var t: Dictionary = tune()
	var on: float = swing_s(attempt)
	var angle: float = flyer_angle(on)
	var turning: float = deg_to_rad(t.swing_deg) * TAU / act_period_s() * sin(TAU * on / act_period_s())
	return [down_rope(-1.0, angle, t.swing_m), Vector3(cos(angle), sin(angle), 0.0) * turning * t.swing_m]


static func _net_y() -> float:
	return tune().net_cm / 100.0 + BACK_M


## Seconds in the air before the net.
static func air_s(attempt: int) -> float:
	var start: Array[Vector3] = let_go(attempt)
	var up: float = start[1].y
	var g: float = MoonGravity.MARS_FALL_MPS2
	return (up + sqrt(up * up + 2.0 * g * (start[0].y - _net_y()))) / g


## When a flyer who leaves on the beat is within reach of Bruno's nearest point.
static func meet_s() -> float:
	return 0.7


## The near end of Bruno's swing comes this long after the start of a try. Negative times are before it.
static func bruno_s(attempt: int, t: float) -> float:
	return t - (float(tune().wait_s) + swing_s(attempt) + meet_s()) + float(tune().tries[attempt].bruno_s)


## Down into the net, up again and to rest, `s` seconds after touching it:
## how high the body is over the flat net, and how deep the net is. `deep` is how far it gives way at first.
static func bounce(speed: float, s: float, deep: float = tune().sag_m) -> Vector2:
	var g: float = MoonGravity.MARS_FALL_MPS2
	var first: float = PI * deep / speed
	if s < first:
		var sag: float = deep * sin(PI * s / first)
		return Vector2(-sag, sag)
	s -= first
	var up: float = speed * BOUNCE
	var hop: float = 2.0 * up / g
	if s < hop:
		return Vector2(up * s - g * s * s * 0.5, 0.0)
	s -= hop
	# Then the net keeps hold: a bob that dies away around the depth a lying person makes.
	var lies: float = deep * 0.30
	var rate: float = up / lies
	var bob: float = lies * (1.0 - exp(-s * rate * 0.45) * cos(s * rate)) if s > 0.0 else 0.0
	return Vector2(-bob, bob)


static func net_s(attempt: int) -> float:
	var speed: float = landing_speed(attempt)
	return PI * tune().sag_m / speed + 2.0 * speed * BOUNCE / MoonGravity.MARS_FALL_MPS2 + REST_S


static func landing_speed(attempt: int) -> float:
	return MoonGravity.MARS_FALL_MPS2 * air_s(attempt) - let_go(attempt)[1].y


static func length_s(attempt: int) -> float:
	return tune().wait_s + swing_s(attempt) + air_s(attempt) + net_s(attempt)


## Everything about a try at `t` seconds. `at` is the middle of the body and `tilt` how far it leans
## back from standing, in radians. `part` is stand, swing, fly or net, and `along` how far through it.
## `net` is where the net gives way (x, z, depth).
static func at(attempt: int, t: float) -> Dictionary:
	var plan: Dictionary = tune()
	var wait: float = plan.wait_s
	var swing: float = swing_s(attempt)
	var air: float = air_s(attempt)
	var on: float = clampf(t - wait, 0.0, INF)
	var out: Dictionary = {"bruno": bruno_angle(bruno_s(attempt, t)), "bar": flyer_angle(on), "net": Vector3.ZERO,
		"gap": 0.0}
	if on < swing:
		out.part = "swing" if t > wait else "stand"
		out.along = on / swing if t > wait else clampf(t / wait, 0.0, 1.0)
		out.at = down_rope(-1.0, out.bar, plan.bar_m + BODY_M)
		out.tilt = out.bar
		return out
	var full: float = PI * 0.5 + TAU * plan.tries[attempt].turns
	var s: float = on - swing
	if s < air:
		var k: float = s / air
		out.part = "fly"
		out.along = k
		out.at = fall(attempt, s)
		out.tilt = lerpf(flyer_angle(swing), full, k * k * (3.0 - 2.0 * k) if plan.tries[attempt].turns > 0 else pow(k, 1.6))
		out.gap = out.at.distance_to(bruno_palms(out.bruno))
		return out
	s -= air
	var lands: Vector3 = fall(attempt, air)
	var bob: Vector2 = bounce(landing_speed(attempt), s)
	var slide: float = 0.35 * (1.0 - exp(-s * 2.0))
	out.part = "net"
	out.along = clampf(s / net_s(attempt), 0.0, 1.0)
	out.at = Vector3(lands.x + slide, _net_y() + bob.x, lands.z)
	out.tilt = full - 0.25 * clampf(bob.x, 0.0, 1.0)
	out.net = Vector3(out.at.x, out.at.z, bob.y)
	return out


## The test sandbag falls from just under the hooks: how high it is `s` seconds after it is let go,
## with the net under it. It comes to rest at the end.
const BAG_FROM_M: float = 5.6

static func bag(s: float) -> float:
	var net: float = tune().net_cm / 100.0
	var deep: float = (tune().net_cm - tune().stop_cm) / 100.0
	var g: float = MoonGravity.MARS_FALL_MPS2
	var air: float = sqrt(2.0 * (BAG_FROM_M - net) / g)
	if s < air:
		return BAG_FROM_M - g * s * s * 0.5
	s -= air
	var first: float = PI * deep / (g * air)
	if s < first:
		return net - deep * sin(PI * s / first)
	s -= first
	var lies: float = deep * 0.35
	return net - lies * (1.0 - exp(-s * 3.0) * cos(s * 7.0))


## When the bag is deepest in the net.
static func lowest_s() -> float:
	var net: float = tune().net_cm / 100.0
	var air: float = sqrt(2.0 * (BAG_FROM_M - net) / MoonGravity.MARS_FALL_MPS2)
	return air + PI * 0.5 * (tune().net_cm - tune().stop_cm) / 100.0 / (MoonGravity.MARS_FALL_MPS2 * air)


static func bag_s() -> float:
	return sqrt(2.0 * (BAG_FROM_M - tune().net_cm / 100.0) / MoonGravity.MARS_FALL_MPS2) + 2.2
