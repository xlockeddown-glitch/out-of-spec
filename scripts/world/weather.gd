class_name Weather
extends RefCounted
## Pure, deterministic dust-storm weather. No saved state: every client derives it from seed + day.

## Season with the most dust storms [PLACEHOLDER].
const DUST_SEASON: StringName = &"summer" # [PLACEHOLDER]
## Storm chance per day in the dust season, out of 1000 [PLACEHOLDER].
const DUST_SEASON_PERMILLE: int = 350 # [PLACEHOLDER]
## Storm chance per day in other seasons, out of 1000 (overall ~1 day in 8) [PLACEHOLDER].
const OTHER_SEASON_PERMILLE: int = 50 # [PLACEHOLDER]
## A new farm's first days have no storm: the player has not met the link or the dust yet [PLACEHOLDER].
const CALM_DAYS: int = 3 # [PLACEHOLDER]
## Deterministic salt (same one EnvScatter used for its stand-in).
const SALT_STORM: int = 201


## Season name for a 1-based day; EnvScatter owns the season calendar.
static func season_for_day(day: int) -> StringName:
	return EnvScatter.season_for_day(day)


## Storm chance out of 1000 for `day`, by season.
static func storm_chance_permille(day: int) -> int:
	if season_for_day(day) == DUST_SEASON:
		return DUST_SEASON_PERMILLE
	return OTHER_SEASON_PERMILLE


## True when a dust storm blows on 1-based `day` for `world_seed`; never in a farm's first days.
static func storm_on(world_seed: int, day: int) -> bool:
	if day <= CALM_DAYS:
		return false
	return (SurfaceScatter.cell_hash(world_seed, day, 0, SALT_STORM) % 1000) < storm_chance_permille(day)


## Tomorrow's forecast: true when a storm is due on `day + 1`.
static func forecast(world_seed: int, day: int) -> bool:
	return storm_on(world_seed, day + 1)
