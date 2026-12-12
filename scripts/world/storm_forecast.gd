class_name StormForecast
extends RefCounted
## Pure evening phone forecast for dust storms; no saved state.

## Hour of day (24 h) from which the forecast is announced [PLACEHOLDER].
const FORECAST_HOUR: float = 18.0 # [PLACEHOLDER]
const LINE: String = "FORECAST: dust storm tomorrow. Beacons go up at dawn." # [PLACEHOLDER]
## Phone badge texts (slice 314) [PLACEHOLDER].
const BADGE_TOMORROW: String = "STORM TOMORROW" # [PLACEHOLDER]
const BADGE_TODAY: String = "STORM TODAY" # [PLACEHOLDER]


## The phone's storm badge: "STORM TODAY" all through a storm day (it wins), else
## "STORM TOMORROW" from the forecast hour before a storm day, else "". Display only.
static func badge_text(world_seed: int, day: int, hour: float) -> String:
	if Weather.storm_on(world_seed, day):
		return BADGE_TODAY
	if hour >= FORECAST_HOUR and Weather.forecast(world_seed, day):
		return BADGE_TOMORROW
	return ""


## The badge for the live world and clock (reads only).
static func badge_now() -> String:
	return badge_text(GameState.world_seed, GameClock.get_day_index(), GameClock.get_hour())


## The forecast line, or "" unless it is evening and a storm is due on `day + 1`.
static func forecast_line(world_seed: int, day: int, hour: float) -> String:
	if hour < FORECAST_HOUR or not Weather.forecast(world_seed, day):
		return ""
	return LINE


## Line to push now, or "" when `day` was already announced (`last_day`) or there is no forecast.
static func announce_line(world_seed: int, day: int, hour: float, last_day: int) -> String:
	if day == last_day:
		return ""
	return forecast_line(world_seed, day, hour)


## Line to push as the night passes (bedtime), whatever the hour: "" when `day` was announced already.
static func bedtime_line(world_seed: int, day: int, last_day: int) -> String:
	if day == last_day or not Weather.forecast(world_seed, day):
		return ""
	return LINE
