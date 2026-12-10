extends RefCounted
## Weather: deterministic seasonal dust-storm rolls, forecast and drift link.

const SEEDS: Array[int] = [7, 99, 424242]
const DAYS: int = 4000


func test_storm_rates_by_season() -> String:
	for seed_value: int in SEEDS:
		var dust_days: int = 0
		var dust_storms: int = 0
		var other_days: int = 0
		var other_storms: int = 0
		for day: int in range(1, DAYS + 1):
			var storm: bool = Weather.storm_on(seed_value, day)
			if Weather.season_for_day(day) == Weather.DUST_SEASON:
				dust_days += 1
				dust_storms += 1 if storm else 0
			else:
				other_days += 1
				other_storms += 1 if storm else 0
		var dust_rate: float = float(dust_storms) / float(dust_days)
		var other_rate: float = float(other_storms) / float(other_days)
		var overall: float = float(dust_storms + other_storms) / float(DAYS)
		if dust_rate < 0.28 or dust_rate > 0.42:
			return "Seed %d dust-season rate %.3f outside 0.28..0.42" % [seed_value, dust_rate]
		if other_rate < 0.02 or other_rate > 0.09:
			return "Seed %d other-season rate %.3f outside 0.02..0.09" % [seed_value, other_rate]
		if overall < 0.09 or overall > 0.16:
			return "Seed %d overall rate %.3f outside 0.09..0.16" % [seed_value, overall]
	return ""


func test_no_storm_before_day_one() -> String:
	for seed_value: int in SEEDS:
		for day: int in [-5, 0]:
			if Weather.storm_on(seed_value, day):
				return "Seed %d day %d should have no storm" % [seed_value, day]
	return ""


func test_deterministic_and_stateless() -> String:
	for seed_value: int in SEEDS:
		for day: int in range(1, 400):
			var host: bool = Weather.storm_on(seed_value, day)
			var guest: bool = Weather.storm_on(seed_value, day)
			if host != guest:
				return "Seed %d day %d storm differed between evaluations" % [seed_value, day]
			if Weather.forecast(seed_value, day) != Weather.forecast(seed_value, day):
				return "Seed %d day %d forecast differed between evaluations" % [seed_value, day]
	return ""


func test_forecast_is_tomorrow() -> String:
	for seed_value: int in SEEDS:
		for day: int in range(0, 500):
			if Weather.forecast(seed_value, day) != Weather.storm_on(seed_value, day + 1):
				return "Seed %d day %d forecast != storm_on(day + 1)" % [seed_value, day]
	return ""


func test_drift_follows_storms() -> String:
	for seed_value: int in SEEDS:
		for day: int in range(1, 300):
			var storm_recent: bool = false
			for offset: int in 3:
				if Weather.storm_on(seed_value, day - offset):
					storm_recent = true
			var drift: bool = EnvScatter.drift_active(seed_value, day)
			if Weather.storm_on(seed_value, day):
				for offset: int in 3:
					if not EnvScatter.drift_active(seed_value, day + offset):
						return "Seed %d storm day %d: drift inactive at +%d" % [seed_value, day, offset]
			if not storm_recent and drift:
				return "Seed %d day %d drift active with no storm in d..d-2" % [seed_value, day]
	return ""


func test_storm_matches_pinned_hash_rule() -> String:
	# Pins salt 201 and the permille threshold so a silent change breaks this test.
	for seed_value: int in SEEDS:
		for day: int in range(1, 200):
			var roll: int = SurfaceScatter.cell_hash(seed_value, day, 0, 201) % 1000
			var chance: int = 350 if EnvScatter.season_for_day(day) == &"summer" else 50
			if Weather.storm_on(seed_value, day) != (roll < chance):
				return "Seed %d day %d storm_on disagrees with the pinned hash rule" % [seed_value, day]
	return ""
