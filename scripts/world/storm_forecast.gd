class_name StormForecast
extends RefCounted
## Pure evening phone forecast for dust storms; no saved state.

## Hour of day (24 h) from which the forecast is announced [PLACEHOLDER].
const FORECAST_HOUR: float = 18.0 # [PLACEHOLDER]
const LINE: String = "FORECAST: dust storm tomorrow. Beacons go up at dawn." # [PLACEHOLDER]


## The forecast line, or "" unless it is evening and a storm is due on `day + 1`.
static func forecast_line(world_seed: int, day: int, hour: float) -> String:
	if hour < FORECAST_HOUR or not Weather.forecast(world_seed, day):
		return ""
	return LINE
