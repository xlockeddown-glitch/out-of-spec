class_name UmbraSky
extends RefCounted
## The Umbra Society (slice 560): when Phobos passes, how much light it takes at each of four
## posts, and what a light meter writes. Pure sums: nothing here reads or writes the farm.
## Seen from Mars the moon covers only a third of the Sun, so it never gets dark.
## "km" is north of the camp, so south is negative. Numbers: data/umbra.json.

const TABLE: StringName = &"umbra"
const CAMP: int = 0
const EAST: int = 1
const NORTH: int = 2
const SOUTH: int = 3
const POSTS: int = 4  # Saved by number: never reorder the data's list.
const FLAG: int = 4  # Slice 567: no post and no meter; where it stands is UmbraEdge.flag_middle().
## The windows of each SEASON that fall from 10:00 to 14:00, as pass 1, 2, ... Written out, not
## worked out: a changed shuttle timetable has to fail a test, not quietly give another table.
const PASS_K: Array[int] = [7, 9, 11, 20, 22]
const SEASON: int = 24


static func num(key: String) -> float:
	return DataManager.get_number(TABLE, key, 0.0)


static func _post(post: int, key: String) -> float:
	return float(DataManager.get_value(TABLE, "meters/posts", [])[post][key])


# --- Time ---------------------------------------------------------------------

## The middle of Phobos window `k`, in hours since day 1, 06:00.
static func middle_h(k: int) -> float:
	var c: Array[float] = Shuttle.cycle(Shuttle.PHOBOS)
	return c[2] + c[1] / 2.0 + k * c[0]


## The pass number of window `k`, 1 to 5, or 0 for a window that is none.
static func pass_of(k: int) -> int:
	return 0 if k < 0 else PASS_K.find(k % SEASON) + 1


# --- The light ----------------------------------------------------------------

## km from the camp to the shadow's middle at pass 1 to 5.
static func middle_km(pass_number: int) -> float:
	return float(DataManager.get_value(TABLE, "sky/pass_middle_km", [])[pass_number - 1])


## The share of the Sun's light lost `d` km from the shadow's middle: what two circles share.
static func loss(d: float) -> float:
	var sun: float = num("sky/blur_km") / 2.0
	var moon: float = num("sky/moon_km") / 2.0
	if d >= sun + moon:
		return 0.0
	if d <= sun - moon:
		return pow(moon / sun, 2.0)
	var in_moon: float = acos(clampf((d * d + moon * moon - sun * sun) / (2.0 * d * moon), -1.0, 1.0))
	var in_sun: float = acos(clampf((d * d + sun * sun - moon * moon) / (2.0 * d * sun), -1.0, 1.0))
	var kite: float = 0.5 * sqrt(maxf((-d + moon + sun) * (d + moon - sun) * (d - moon + sun) * (d + moon + sun), 0.0))
	return (moon * moon * in_moon + sun * sun * in_sun - kite) / (PI * sun * sun)


## Seconds after the camp at which the shadow is nearest to `post`.
static func nearest_s(post: int) -> float:
	return 0.0 if post == FLAG else _post(post, "east_km") / num("sky/speed_km_s")


static func _off_km(post: int, pass_number: int) -> float:
	return (UmbraEdge.flag_middle() if post == FLAG else _post(post, "north_km")) - middle_km(pass_number)


static func bottom_loss(post: int, pass_number: int) -> float:
	return loss(absf(_off_km(post, pass_number)))


## The distance at which the loss is `share`, for a share between none and the most there is.
static func km_at_loss(share: float) -> float:
	var near: float = (num("sky/blur_km") - num("sky/moon_km")) / 2.0
	var far: float = (num("sky/blur_km") + num("sky/moon_km")) / 2.0
	for i: int in 60:
		var half: float = (near + far) / 2.0
		if loss(half) > share:
			near = half
		else:
			far = half
	return near


## Without noise, the seconds between a meter's two ten marks; 0 where the shadow takes less.
static func ten_seconds(post: int, pass_number: int) -> float:
	return bar_seconds(_off_km(post, pass_number))


## The same for a post `off` km from the shadow's middle.
static func bar_seconds(off: float) -> float:
	var reach: float = km_at_loss(1.0 - num("meters/mark_share"))
	return 2.0 * sqrt(maxf(reach * reach - off * off, 0.0)) / num("sky/speed_km_s")


## The shadow's middle in km from the ten-mark seconds at North and South Stone.
static func middle_from(north_s: float, south_s: float) -> float:
	var speed: float = num("sky/speed_km_s")
	return ((north_s * north_s - south_s * south_s) * speed * speed
		/ (8.0 * (_post(NORTH, "north_km") - _post(SOUTH, "north_km"))))


# --- The meters ---------------------------------------------------------------

## The poncho test: how far each meter's clock is ahead of meter A's, to 0.1 s, by post.
static func clock_offsets() -> Array[float]:
	var out: Array[float] = []
	for post: int in POSTS:
		out.append(snappedf(_post(post, "clock_s") - _post(CAMP, "clock_s"), 0.1))
	return out


## What the meter at `post` writes at window `k`: { s, lux }, its own printed seconds counted
## from the window's middle at the camp, or {} when `k` is no pass. The same every time asked,
## and on every player's screen.
static func strip(farm_seed: int, k: int, post: int) -> Dictionary:
	var pass_number: int = pass_of(k)
	if pass_number == 0 or post < 0 or post >= POSTS:
		return {}
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:umbra:%d:%d" % [farm_seed, k, post])
	var steady: float = num("meters/steady_lux") * _post(post, "gain")
	var noise: float = num("meters/noise_share")
	var off: float = _off_km(post, pass_number)
	var speed: float = num("sky/speed_km_s")
	var start: float = num("meters/strip_from_s")
	var step: float = num("meters/strip_step_s")
	var printed_zero: float = nearest_s(post) + _post(post, "clock_s")
	var seconds := PackedFloat64Array()
	var lux := PackedFloat64Array()
	for i: int in int(num("meters/strip_readings")):
		var from_nearest: float = start + i * step
		# Not Vector2.length(): its floats are too coarse for the seams.
		var d: float = sqrt(off * off + pow(speed * from_nearest, 2.0))
		seconds.append(printed_zero + from_nearest)
		lux.append(steady * (1.0 - loss(d)) * (1.0 + noise * rng.randfn()))
	return { "s": seconds, "lux": lux }


static func _mean(values: PackedFloat64Array, from: int, count: int) -> float:
	var sum: float = 0.0
	for i: int in range(from, from + count):
		sum += values[i]
	return sum / count


## Where the line from reading `a` to reading `b` crosses `level`, in seconds.
static func _crossing(seconds: PackedFloat64Array, lux: PackedFloat64Array, a: int, b: int, level: float) -> float:
	return lerpf(seconds[a], seconds[b], (lux[a] - level) / (lux[a] - lux[b]))


## A strip read: { steady, bottom, down, up }, lux and printed seconds. {} when the light never
## fell to the mark, or had not come back over it at either end.
static func read_strip(written: Dictionary) -> Dictionary:
	if written.is_empty():
		return {}
	var seconds: PackedFloat64Array = written["s"]
	var lux: PackedFloat64Array = written["lux"]
	var steady: float = _mean(lux, 0, int(num("meters/steady_readings")))
	var mark: float = num("meters/mark_share") * steady
	var first: int = -1
	var last: int = -1
	for i: int in lux.size():
		if lux[i] <= mark:
			first = i if first < 0 else first
			last = i
	if first <= 0 or last >= lux.size() - 1:
		return {}
	var down: float = _crossing(seconds, lux, first - 1, first, mark)
	var up: float = _crossing(seconds, lux, last + 1, last, mark)
	var middle: float = (down + up) / 2.0
	var nearest: int = 0
	for i: int in seconds.size():
		if absf(seconds[i] - middle) < absf(seconds[nearest] - middle):
			nearest = i
	var count: int = int(num("meters/bottom_readings"))
	@warning_ignore("integer_division")
	var from: int = clampi(nearest - count / 2, 0, lux.size() - count)
	return { "steady": steady, "bottom": _mean(lux, from, count), "down": down, "up": up }
