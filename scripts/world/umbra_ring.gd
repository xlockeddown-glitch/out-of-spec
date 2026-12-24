class_name UmbraRing
extends Node3D
## The farm clock drives the shadow. The counter shows minutes on the modeled chord.

static func num(key: String) -> float:
	return UmbraCase.num("ledge/" + key)


static func sample(row: Variant, days: float) -> Dictionary:
	var result := {"active": false, "phase": 0.0, "dark": false, "lux": num("day_lux"), "minutes": 0}
	if not row is Dictionary or str(row.get("moon")) != Shuttle.PHOBOS or not is_finite(days) or days < 0:
		return result
	var until: Variant = row.get("ends_at")
	if not (until is float or until is int) or not is_finite(until) or days >= float(until):
		return result
	if not row.get("expedition", false) is bool or Shuttle.is_expedition(row):
		return result
	var departure: float = float(until) - Shuttle.trip_hours() / 24.0
	if departure > days + UmbraCase.TIME_SLACK or departure < -UmbraCase.TIME_SLACK:
		return result
	var start: float = departure + num("offset_h") / 24.0
	var length: float = num("duration_h") / 24.0
	var phase: float = (days - start) / length
	# Two ways of adding hours to a fractional day can differ by a few ulps.
	if absf(days - start) <= UmbraCase.TIME_SLACK:
		phase = 0.0
	if absf(days - start - length) <= UmbraCase.TIME_SLACK:
		phase = 1.0
	result.active = true
	result.phase = clampf(phase, 0.0, 1.0)
	result.dark = phase >= 0.0 and phase < 1.0
	result.minutes = floori(result.phase * num("minutes") + UmbraCase.TIME_SLACK)
	if result.dark:
		result.lux = num("dark_lux")
	return result


static func local() -> Dictionary:
	return sample(GameState.shuttle_trips.get(GameState.local_player_id), GameClock.elapsed_days)
