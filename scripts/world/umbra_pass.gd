class_name UmbraPass
extends RefCounted
## The pass on the farm (slice 562): how much of the Sun's light is left at a farm clock, and where
## Phobos stands on the Sun card. Draws nothing and saves nothing: the clock alone says it all, so
## every PC has the same light. The sums are UmbraSky's.

## A span of farm days known to be clear at all four posts, so a frame without a pass costs two
## comparisons. A fact of the calendar, not of a farm. Empty while from > to.
static var _clear_from: float = 1.0
static var _clear_to: float = -1.0


## The part of the Sun's light left at farm clock `days`, 1.0 outside a pass.
static func share(days: float, post: int = UmbraSky.CAMP) -> float:
	if days >= _clear_from and days <= _clear_to:
		return 1.0
	if not is_finite(days) or days < 0.0:
		return 1.0
	var k: int = _window(days)
	var pass_number: int = UmbraSky.pass_of(k)
	if pass_number != 0:
		var t: float = _seconds_from(k, days)
		if absf(t) <= _half_s():
			var off: float = UmbraSky._off_km(post, pass_number)
			var along: float = UmbraSky.num("sky/speed_km_s") * (t - UmbraSky.nearest_s(post))
			return 1.0 - UmbraSky.loss(sqrt(off * off + along * along))
	_find_clear(days)
	return 1.0


## For the Sun card: {} when no part of the Sun is covered at `post`, else { at, share }. `at` is
## the moon's middle from the Sun's, km, y downward. The board faces south, the Sun is behind the
## viewer and a pinhole turns the picture over: in at the right, out at the left, north is down.
static func at_card(days: float, post: int = UmbraSky.CAMP) -> Dictionary:
	var left: float = share(days, post)
	if left >= 1.0:
		return {}
	var k: int = _window(days)
	var x: float = -UmbraSky.num("sky/speed_km_s") * (_seconds_from(k, days) - UmbraSky.nearest_s(post))
	return { "at": Vector2(x, -UmbraSky._off_km(post, UmbraSky.pass_of(k))), "share": left }


static func forget_span() -> void:
	_clear_from = 1.0
	_clear_to = -1.0


## The Phobos window whose middle is nearest.
static func _window(days: float) -> int:
	var first: float = UmbraSky.middle_h(0)
	return roundi((days * GameClock.HOURS_PER_DAY - first) / (UmbraSky.middle_h(1) - first))


static func _middle_days(k: int) -> float:
	return UmbraSky.middle_h(k) / GameClock.HOURS_PER_DAY


## The card's seconds from window `k`'s middle: a farm hour is 30 s whatever the day's length.
static func _seconds_from(k: int, days: float) -> float:
	return (days - _middle_days(k)) * GameClock.DEFAULT_SECONDS_PER_DAY


## Seconds either side of a pass's middle outside which no post loses any light.
static func _half_s() -> float:
	var reach: float = (UmbraSky.num("sky/blur_km") + UmbraSky.num("sky/moon_km")) / 2.0 / UmbraSky.num("sky/speed_km_s")
	var late: float = 0.0
	for post: int in UmbraSky.POSTS:
		late = maxf(late, absf(UmbraSky.nearest_s(post)))
	return reach + late + UmbraSky.num("pass_light/slack_s")


## Sets the clear span around `days`, which lies in no pass: from the last pass's end to the next
## one's start.
static func _find_clear(days: float) -> void:
	var half: float = _half_s() / GameClock.DEFAULT_SECONDS_PER_DAY
	var near: int = _window(days)
	var from: float = 0.0
	for k: int in range(near, near - UmbraSky.SEASON, -1):
		if UmbraSky.pass_of(k) != 0 and _middle_days(k) <= days:
			from = _middle_days(k) + half
			break
	for k: int in range(near, near + UmbraSky.SEASON):
		if UmbraSky.pass_of(k) != 0 and _middle_days(k) > days:
			_clear_from = from
			_clear_to = _middle_days(k) - half
			return
