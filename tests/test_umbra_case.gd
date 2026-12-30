extends RefCounted
## The Umbra Society (slice 560): the pass table, the light, the meters, the judging, the saved
## state and what a guest gets.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
## A second of the stopwatch, in farm days.
const SECOND: float = 1.0 / GameClock.DEFAULT_SECONDS_PER_DAY
## Day 12, after every window the states below name.
const NOW: float = 11.0
const MIDDLES: Array[float] = [-8.5, -4.0, 0.5, 5.0, 9.5]
## Seconds between the ten marks and the share lost at the bottom, by pass: North, camp and East, South.
const TABLE_S: Array = [
	[11.64, 20.63, 22.37], [17.10, 22.04, 21.55], [20.15, 22.42, 19.61], [21.82, 21.82, 16.17], [22.42, 20.15, 9.73]]
const TABLE_LOSS: Array = [
	[0.156, 0.331, 0.333], [0.242, 0.333, 0.333], [0.320, 0.333, 0.305], [0.333, 0.333, 0.223], [0.333, 0.320, 0.138]]
## Which of the three columns a post is in: camp, East, North, South.
const COLUMN: Array[int] = [1, 1, 0, 2]


func _got(what: String, got: Variant, want: Variant) -> String:
	return "" if typeof(got) == typeof(want) and got == want else "%s: got %s, not %s." % [what, got, want]


func _about(what: String, got: float, want: float, give: float) -> String:
	return "" if absf(got - want) <= give else "%s: got %s, not %s." % [what, got, want]


func _first(problems: Array) -> String:
	for problem: String in problems:
		if problem != "":
			return problem
	return ""


## Runs `body` and puts the clock and the guest flag back.
func _guarded(body: Callable) -> String:
	var held_guest: bool = FarmCommands.guest
	var held_days: float = GameClock.elapsed_days
	FarmCommands.guest = false
	var got: Variant = body.call()
	FarmCommands.guest = held_guest
	GameClock.elapsed_days = held_days
	return got if got is String else "The test stopped early."


func _farm() -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(560)
	gs.local_player_id = GameStateScript.HOST_PLAYER_ID
	return gs


## Every key away from its clean value, and legal at NOW.
func _full() -> Dictionary:
	var viewers: int = 0
	for i: int in 11:
		viewers |= (1 if i == 6 else 3) << (2 * i)
	return {
		"stage": "dark", "viewers": viewers, "out": 15, "since": 1.5, "strips": [7, 9, 11, 20],
		"strip_posts": [1, 15, 3, 8], "now": [-11.0, 10.5, -999.0, -999.0, -60.0, 60.0, -4.0, -999.0],
		"now_pass": 22, "matched": true, "flag": -9.5, "flag_pass": 5, "seen": 15, "wait_until": NOW + 0.02,
		"by": ["host", "guest_2"], "now_owner": ["", "", "", "guest_2"], "line_seconds": 0.0,
		"bar_passes": [7, 9], "bars": [14.5, 21.0, 18.0, 20.25], "flag_at": NOW - 1.0,
		"near_side": false, "angles": [], "lux_step": 0, "lamp": 0, "audience": {}, "watched": false, "lin_due": false,
	}


func _with(key: String, value: Variant) -> Dictionary:
	var out: Dictionary = _full()
	out[key] = value
	return out


# --- When it passes -------------------------------------------------------------

func test_the_pass_table() -> String:
	# k, pass, hours since the start, day, hour of day.
	var rows: Array = [
		[7, 1, 80, 4, 14], [9, 2, 102, 5, 12], [11, 3, 124, 6, 10], [20, 4, 223, 10, 13], [22, 5, 245, 11, 11],
		[31, 1, 344, 15, 14], [33, 2, 366, 16, 12], [35, 3, 388, 17, 10], [44, 4, 487, 21, 13], [46, 5, 509, 22, 11],
	]
	var problems: Array = []
	for row: Array in rows:
		var hours: float = UmbraSky.middle_h(row[0])
		var about: String = "Window %d " % row[0]
		problems.append(_got(about + "pass", UmbraSky.pass_of(row[0]), row[1]))
		problems.append(_about(about + "hours", hours, row[2], 1.0e-6))
		problems.append(_got(about + "day", floori((hours + 6.0 + 1.0e-6) / 24.0) + 1, row[3]))
		problems.append(_about(about + "hour", fposmod(hours + 6.0, 24.0), row[4], 1.0e-6))
		problems.append(_about(about + "shadow km", UmbraSky.middle_km(row[1]), MIDDLES[row[1] - 1], 0.0))
	return _first(problems)


func test_forty_seasons_of_passes_and_no_others() -> String:
	var passes: int = 0
	var last: float = -1.0
	var longest: float = 0.0
	for k: int in 40 * 24:
		var hours: float = UmbraSky.middle_h(k)
		var hour: float = fposmod(hours + 6.0, 24.0)
		var by_day: bool = hour >= 10.0 - 1.0e-6 and hour <= 14.0 + 1.0e-6
		if by_day != (UmbraSky.pass_of(k) != 0):
			return "Window %d at %.2f o'clock is pass %d." % [k, hour, UmbraSky.pass_of(k)]
		# The saved check holds window numbers to its own copy of the timetable.
		var saved: float = UmbraCase.SAVED_FIRST_MIDDLE_H + k * UmbraCase.SAVED_BETWEEN_H
		if not is_equal_approx(saved, hours):
			return "The timetable moved: window %d is at %s h, the saves' check says %s." % [k, hours, saved]
		if not by_day:
			continue
		if not Shuttle.is_open(Shuttle.PHOBOS, hours / 24.0):
			return "Window %d's middle is not in an open window." % k
		if last >= 0.0:
			longest = maxf(longest, hours - last)
		last = hours
		passes += 1
	return _first([_got("Passes", passes, 200), _about("The longest wait", longest, 99.0, 1.0e-6),
		_got("Window -1", UmbraSky.pass_of(-1), 0), _got("Window -17", UmbraSky.pass_of(-17), 0)])


# --- The light -----------------------------------------------------------------

func test_the_light_lost_at_each_distance() -> String:
	var problems: Array = []
	var want: Dictionary = { 0.0: 0.3334, 5.0: 0.3334, 9.5: 0.3199, 12.0: 0.2797, 15.0: 0.2233, 18.5: 0.1563,
		25.0: 0.0478, 30.1: 0.0 }
	for d: float in want:
		problems.append(_about("Loss at %s km" % d, UmbraSky.loss(d), want[d], 0.0002))
	for seam: float in [8.05, 30.05]:
		problems.append(_about("The seam at %s km" % seam, UmbraSky.loss(seam - 1.0e-4), UmbraSky.loss(seam + 1.0e-4), 1.0e-4))
	problems.append(_about("The ten mark's distance", UmbraSky.km_at_loss(0.1), 21.643, 0.001))
	# Right in the middle: first to last touch, and the whole moon inside the Sun.
	problems.append(_about("First to last touch", 2.0 * 30.05 / 1.93, 31.1, 0.05))
	problems.append(_about("Data: first to last",
		(UmbraSky.num("sky/blur_km") + UmbraSky.num("sky/moon_km")) / UmbraSky.num("sky/speed_km_s"), 31.1, 0.05))
	problems.append(_about("Data: moon inside",
		(UmbraSky.num("sky/blur_km") - UmbraSky.num("sky/moon_km")) / UmbraSky.num("sky/speed_km_s"), 8.3, 0.05))
	return _first(problems)


func test_seconds_and_bottom_of_every_pass_at_every_post() -> String:
	var problems: Array = []
	for pass_number: int in range(1, 6):
		for post: int in 4:
			var about: String = "Pass %d, post %d " % [pass_number, post]
			var column: int = COLUMN[post]
			problems.append(_about(about + "seconds", UmbraSky.ten_seconds(post, pass_number),
				TABLE_S[pass_number - 1][column], 0.02))
			problems.append(_about(about + "bottom", UmbraSky.bottom_loss(post, pass_number),
				TABLE_LOSS[pass_number - 1][column], 0.0006))
		var north: float = UmbraSky.ten_seconds(UmbraSky.NORTH, pass_number)
		var south: float = UmbraSky.ten_seconds(UmbraSky.SOUTH, pass_number)
		problems.append(_about("Pass %d middle" % pass_number, UmbraSky.middle_from(north, south),
			MIDDLES[pass_number - 1], 0.01))
		problems.append(_about("Pass %d middle from the printed table" % pass_number,
			UmbraSky.middle_from(TABLE_S[pass_number - 1][0], TABLE_S[pass_number - 1][2]), MIDDLES[pass_number - 1], 0.02))
	problems.append(_about("East sees it late", UmbraSky.nearest_s(UmbraSky.EAST), 12.435, 0.001))
	for post: int in [UmbraSky.CAMP, UmbraSky.NORTH, UmbraSky.SOUTH]:
		problems.append(_about("Post %d is on the camp's time" % post, UmbraSky.nearest_s(post), 0.0, 0.0))
	return _first(problems)


# --- The meters ------------------------------------------------------------------

func test_strips() -> String:
	var problems: Array = []
	var gain: Array[float] = [1.0, 0.9, 1.04, 0.97]
	var clock: Array[float] = [0.0, 2.4, -1.7, 0.9]
	var shares: float = 0.0
	problems.append(_got("Clocks", UmbraSky.clock_offsets().size(), 4))
	for post: int in 4:
		problems.append(_about("Clock of post %d" % post, UmbraSky.clock_offsets()[post], clock[post], 1.0e-9))
	for k: int in [7, 9, 11, 20, 22]:
		for post: int in 4:
			var strip: Dictionary = UmbraSky.strip(560, k, post)
			var about: String = "Window %d, post %d " % [k, post]
			var seconds: PackedFloat64Array = strip["s"]
			var lux: PackedFloat64Array = strip["lux"]
			problems.append(_got(about + "readings", [seconds.size(), lux.size()], [121, 121]))
			problems.append(_got(about + "asked twice", UmbraSky.strip(560, k, post) == strip, true))
			for other: Dictionary in [UmbraSky.strip(561, k, post), UmbraSky.strip(560, k + 24, post),
					UmbraSky.strip(560, k, (post + 1) % 4)]:
				if is_equal_approx(other["lux"][0] / lux[0], 1.0) and is_equal_approx(other["lux"][1] / lux[1], 1.0):
					return about + "another seed, window or post gives the same noise."
			var late: float = 12.435 if post == UmbraSky.EAST else 0.0
			problems.append(_about(about + "first time", seconds[0], -30.0 + late + clock[post], 0.001))
			problems.append(_about(about + "second time", seconds[1] - seconds[0], 0.5, 1.0e-9))
			problems.append(_about(about + "last time", seconds[120], 30.0 + late + clock[post], 0.001))
			var read: Dictionary = UmbraSky.read_strip(strip)
			var mean: float = 0.0
			for i: int in 20:
				mean += lux[i]
			mean /= 20.0
			problems.append(_about(about + "steady", read["steady"], mean, 1.0e-6 * mean))
			shares += read["steady"] / (41000.0 * gain[post])
	# One mean of twenty readings strays by chance; the mean of all twenty strips hardly does.
	problems.append(_about("Steady light over all strips", shares / 20.0, 1.0, 0.0025))
	problems.append(_got("A window that is no pass", UmbraSky.strip(560, 8, 0), {}))
	problems.append(_got("A post that isn't", UmbraSky.strip(560, 7, 4), {}))
	problems.append(_got("Nothing to read", UmbraSky.read_strip({}), {}))
	var flat := PackedFloat64Array()
	flat.resize(121)
	flat.fill(41000.0)
	problems.append(_got("A strip that never fell", UmbraSky.read_strip({ "s": flat, "lux": flat }), {}))
	var whole: Dictionary = UmbraSky.strip(560, 7, 0)
	for row: Array in [["first", 0], ["last", 120]]:
		var cut: PackedFloat64Array = whole["lux"].duplicate()
		cut[row[1]] = 20000.0
		problems.append(_got("Dark at the %s reading" % row[0], UmbraSky.read_strip({ "s": whole["s"], "lux": cut }), {}))
	return _first(problems)


func test_strips_without_noise_give_the_table() -> String:
	var meters: Dictionary = DataManager.get_value(UmbraSky.TABLE, "meters", {})
	var noise: float = meters["noise_share"]
	meters["noise_share"] = 0.0
	var problems: Array = []
	for pass_number: int in range(1, 6):
		var k: int = UmbraSky.PASS_K[pass_number - 1]
		for post: int in 4:
			var about: String = "Pass %d, post %d " % [pass_number, post]
			var read: Dictionary = UmbraSky.read_strip(UmbraSky.strip(560, k, post))
			var column: int = COLUMN[post]
			problems.append(_about(about + "seconds", read["up"] - read["down"], TABLE_S[pass_number - 1][column], 0.02))
			problems.append(_about(about + "bottom", 1.0 - read["bottom"] / read["steady"],
				TABLE_LOSS[pass_number - 1][column], 0.002))
			var middle: float = (read["down"] + read["up"]) / 2.0 - UmbraSky.clock_offsets()[post]
			problems.append(_about(about + "middle time", middle, UmbraSky.nearest_s(post), 0.001))
	# A shows 41,000 and 27,330; B 36,900 and 24,597.
	for row: Array in [[0, 41000.0, 27330.0], [1, 36900.0, 24597.0]]:
		var read: Dictionary = UmbraSky.read_strip(UmbraSky.strip(560, 11, row[0]))
		problems.append(_about("Steady at post %d" % row[0], read["steady"], row[1], 5.0))
		problems.append(_about("Deepest at post %d" % row[0], read["bottom"], row[2], 5.0))
	# The mark is a tenth below the strip's own steady light, whatever the gain.
	var south: Dictionary = UmbraSky.strip(560, 22, UmbraSky.SOUTH)
	var half: PackedFloat64Array = south["lux"].duplicate()
	for i: int in half.size():
		half[i] *= 0.5
	var full_read: Dictionary = UmbraSky.read_strip(south)
	var half_read: Dictionary = UmbraSky.read_strip({ "s": south["s"], "lux": half })
	problems.append(_about("Half the gain, same down mark", half_read.get("down", NAN), full_read["down"], 1.0e-6))
	problems.append(_about("Half the gain, same up mark", half_read.get("up", NAN), full_read["up"], 1.0e-6))
	meters["noise_share"] = noise
	return _first(problems)


func test_a_thousand_sets_of_strips_can_be_worked() -> String:
	var offsets: Array[float] = UmbraSky.clock_offsets()
	var pairs: Array = []
	for a: int in range(1, 6):
		for b: int in range(a + 1, 6):
			pairs.append(Vector2i(a, b))
	var loss_ok: int = 0
	var moon_ok: int = 0
	var speed_ok: int = 0
	var middle_ok: int = 0
	# For each pass, its middle as measured in each set that saw it.
	var measured: Array = [[], [], [], [], []]
	for i: int in 1000:
		var pass_number: int = i % 5 + 1
		@warning_ignore("integer_division")
		var k: int = UmbraSky.PASS_K[pass_number - 1] + 24 * (i / 5 % 3)
		var reads: Array = []
		for post: int in 4:
			var read: Dictionary = UmbraSky.read_strip(UmbraSky.strip(1000 + i, k, post))
			if read.is_empty():
				return "Set %d, post %d can't be read." % [i, post]
			reads.append(read)
		var share: float = 1.0 - reads[0]["bottom"] / reads[0]["steady"]
		loss_ok += int(UmbraCase.judge_loss(100.0 * share) == "")
		moon_ok += int(UmbraCase.judge_moon(UmbraSky.num("sky/blur_km") * sqrt(share)) == "")
		var camp_at: float = (reads[0]["down"] + reads[0]["up"]) / 2.0 - offsets[0]
		var east_at: float = (reads[1]["down"] + reads[1]["up"]) / 2.0 - offsets[1]
		speed_ok += int(UmbraCase.judge_speed(24.0 / (east_at - camp_at)) == "")
		var middle: float = UmbraSky.middle_from(reads[2]["up"] - reads[2]["down"], reads[3]["up"] - reads[3]["down"])
		middle_ok += int(absf(middle - MIDDLES[pass_number - 1]) <= 1.5)
		measured[pass_number - 1].append(middle)
	for count: Array in [["loss", loss_ok], ["moon", moon_ok], ["speed", speed_ok], ["middle", middle_ok]]:
		if count[1] < 990:
			return "Only %d of 1000 strip sets give an accepted %s." % [count[1], count[0]]
	for pair: Vector2i in pairs:
		var target: int = UmbraCase.target_pass(pair.x, pair.y)
		var accepted: int = 0
		for i: int in 200:
			var first: float = measured[pair.x - 1][i]
			var second: float = measured[pair.y - 1][i]
			var line: float = first + (second - first) * (target - pair.x) / (pair.y - pair.x)
			var got: String = UmbraCase.judge_flag(line, target, [first, second])
			if got == "same_middle":
				return "The line through passes %s is refused as a middle already seen." % pair
			accepted += int(got == "")
		if accepted < 198:
			return "Passes %s place the flag only %d times in 200." % [pair, accepted]
	return ""


# --- The judging ----------------------------------------------------------------

## rows: [judge, value, want]
func _judged(rows: Array) -> String:
	for row: Array in rows:
		var judge: Callable = row[0]
		var got: String = judge.call(row[1])
		if got != row[2]:
			return "%s(%s) gives '%s', not '%s'." % [judge.get_method(), row[1], got, row[2]]
	return ""


## Both ends of a range are in, just outside is "near".
func _span(judge: Callable, low: float, high: float, want: String) -> String:
	return _judged([[judge, low, want], [judge, high, want], [judge, low - 0.001, "near"], [judge, high + 0.001, "near"]])


func test_the_judging_table() -> String:
	var loss: Callable = UmbraCase.judge_loss
	var moon: Callable = UmbraCase.judge_moon
	var speed: Callable = UmbraCase.judge_speed
	var minutes: Callable = UmbraCase.judge_dark_minutes
	var lux: Callable = UmbraCase.judge_dark_lux
	var problems: Array = [
		_span(loss, 31.0, 35.0, ""), _span(loss, 38.0, 42.0, "two_meters"), _span(loss, 24.0, 28.0, "two_meters"),
		_span(loss, 65.0, 69.0, "what_was_left"),
		_span(moon, 20.0, 24.0, ""), _span(moon, 12.0, 13.5, "width_not_area"),
		_span(speed, 1.78, 2.08, ""), _span(speed, 1.55, 1.70, "clocks_unmatched"),
		_span(speed, 1.33, 1.47, "clock_wrong_way"), _span(speed, 1.02, 1.24, "time_it_stayed"),
		_span(minutes, 45.0, 51.0, ""), _span(minutes, 52.5, 55.5, "mars_widest"),
		_span(lux, 2.6, 3.4, ""), _span(lux, 3.7, 4.5, "cap_forgotten"),
		_judged([
			[loss, 100.0 * (41000.0 - 24597.0) / 41000.0, "two_meters"],
			[loss, 100.0 * (36900.0 - 27330.0) / 36900.0, "two_meters"],
			[loss, 100.0 * 27330.0 / 41000.0, "what_was_left"],
			[loss, 100.0 * (41000.0 - 27330.0) / 41000.0, ""],
			[moon, 38.1 * 0.333, "width_not_area"], [moon, 38.1 * sqrt(0.3334), ""],
			[speed, 24.0 / 12.435, ""], [speed, 24.0 / 14.835, "clocks_unmatched"],
			[speed, 24.0 / 17.235, "clock_wrong_way"], [speed, 24.0 / 20.15, "time_it_stayed"],
			[speed, 24.0 / 22.42, "time_it_stayed"],
			[minutes, 7.65 * 60.0 * 37.8 / 360.0, ""], [minutes, 7.65 * 60.0 * 42.4 / 360.0, "mars_widest"],
			[lux, 3.0, ""], [lux, 3.0 + 1.1, "cap_forgotten"],
		]),
	]
	for judge: Callable in [loss, moon, speed, minutes, lux]:
		problems.append(_judged([[judge, NAN, "near"], [judge, INF, "near"], [judge, -INF, "near"]]))
	# The width is 1.93 x seconds, give or take a tenth.
	for row: Array in [[38.6, 20.0, ""], [34.74, 20.0, ""], [42.46, 20.0, ""], [34.73, 20.0, "near"],
			[42.47, 20.0, "near"], [NAN, 20.0, "near"], [38.6, NAN, "near"], [INF, 20.0, "near"], [INF, INF, "near"], [0.0, 0.0, "near"], [-38.6, -20.0, "near"],
			[1.0e308, 20.0, "near"], [-1.0e308, 6.0e307, "near"], [38.6, 1.0e308, "near"], [1.0e308, 1.0e308, "near"], [38.6, INF, "near"], [NAN, NAN, "near"]]:
		problems.append(_got("Width %s km in %s s" % [row[0], row[1]], UmbraCase.judge_width(row[0], row[1]), row[2]))
	return _first(problems)


func _viewers(but: Array) -> Array:
	var out: Array = []
	for i: int in 11:
		out.append(not i in but)
	return out


func test_the_eleven_viewers() -> String:
	var problems: Array = [
		_got("All but the bad one", UmbraCase.judge_viewers(_viewers([6])), ""),
		_got("None", UmbraCase.judge_viewers(_viewers(range(11))), "none_pass"),
		_got("All", UmbraCase.judge_viewers(_viewers([])), "all_pass"),
		_got("The wrong one failed", UmbraCase.judge_viewers(_viewers([5])), "near"),
		_got("A good one failed too", UmbraCase.judge_viewers(_viewers([0, 6])), "near"),
		_got("Ten answers", UmbraCase.judge_viewers(_viewers([6]).slice(1)), "near"),
		_got("No yes or no", UmbraCase.judge_viewers([1, 1, 1, 1, 1, 1, 0, 1, 1, 1, 1]), "near"),
		_about("Safe light", 41000.0 / 32000.0, UmbraCase.num("viewers/safe_lux"), 0.05),
	]
	var over: int = 0
	for i: int in 11:
		var raw: float = UmbraCase.viewer_lux(i)
		if raw < 1.4 - 1.0e-6 or raw > 2.8 + 1.0e-6 or raw <= UmbraCase.num("viewers/safe_lux"):
			return "Viewer %d reads %s with the cap's light in it." % [i, raw]
		var through: float = raw - 1.1
		if through > 1.3:
			over += 1
			problems.append(_got("The bad viewer", i, 6))
			problems.append(_about("Its light", through, 1.7, 1.0e-6))
		elif through < 0.3 - 1.0e-6 or through > 0.5 + 1.0e-6:
			return "Viewer %d lets through %s." % [i, through]
	problems.append(_got("Bad viewers", over, 1))
	return _first(problems)


func test_the_pass_to_predict_and_the_flag() -> String:
	var problems: Array = []
	for row: Array in [[1, 2, 3], [1, 3, 4], [1, 4, 5], [1, 5, 4], [2, 3, 4], [2, 4, 5], [2, 5, 4], [3, 4, 5],
			[3, 5, 4], [4, 5, 3]]:
		problems.append(_got("Target after %d and %d" % [row[0], row[1]], UmbraCase.target_pass(row[0], row[1]), row[2]))
		problems.append(_got("Target after %d and %d" % [row[1], row[0]], UmbraCase.target_pass(row[1], row[0]), row[2]))
	for a: int in range(1, 6):
		problems.append(_got("The same pass twice", UmbraCase.target_pass(a, a), 0))
	for none: int in [0, 6, -1]:
		problems.append(_got("Target after %d and 2" % none, UmbraCase.target_pass(none, 2), 0))
		problems.append(_got("Target after 2 and %d" % none, UmbraCase.target_pass(2, none), 0))
	var measured: Array = [-8.5, -4.0]
	# The example: target 3 at +0.5 (and both edges of each rule).
	for row: Array in [[0.5, ""], [5.5, ""], [-3.0, ""], [-4.0, "same_middle"], [-3.2, "same_middle"],
			[-3.1, "same_middle"], [-3.09, ""], [-8.5, "same_middle"], [5.6, "near"], [NAN, "near"], [INF, "near"]]:
		problems.append(_got("Flag at %s km" % row[0], UmbraCase.judge_flag(row[0], 3, measured), row[1]))
	for row: Array in [[4.5, ""], [14.5, ""], [4.49, "near"], [14.51, "near"], [-9.5, "wrong_side"],
			[-11.0, "wrong_side"], [-8.0, "wrong_side"], [-11.01, "near"], [-7.99, "near"]]:
		problems.append(_got("Flag for pass 5 at %s km" % row[0], UmbraCase.judge_flag(row[0], 5, [-4.0, 0.5]), row[1]))
	problems.append(_got("A flag for no pass", UmbraCase.judge_flag(0.0, 0, []), "near"))
	return _first(problems)


func test_every_hint_is_used_and_has_words() -> String:
	var said: Dictionary = {}
	for judge: Callable in [UmbraCase.judge_loss, UmbraCase.judge_moon, UmbraCase.judge_speed,
			UmbraCase.judge_dark_minutes, UmbraCase.judge_dark_lux]:
		for step: int in 8000:
			said[judge.call(step / 100.0)] = true
	for but: Array in [[6], [], range(11), [0]]:
		said[UmbraCase.judge_viewers(_viewers(but))] = true
	said[UmbraCase.judge_width(1.0, 20.0)] = true
	for km: float in [-9.5, 9.5, -4.0, 30.0]:
		said[UmbraCase.judge_flag(km, 5, [-4.0])] = true
	said.erase("")
	var ids: Array = said.keys()
	ids.sort()
	var texts: Array = DataManager.get_value(UmbraCase.TABLE, "hints", {}).keys()
	texts.sort()
	if ids != texts:
		return "The judges say %s; the texts are %s." % [ids, texts]
	for id: String in ids:
		if UmbraCase.hint(id) == "":
			return "Hint '%s' has no words." % id
	return _got("Accepted says nothing", UmbraCase.hint(""), "")


# --- State and saves ----------------------------------------------------------------

## Rows that each break one limit, with words of the message of the check that must refuse it.
func _each_by_its_check() -> Array:
	var five: Dictionary = _with("strips", [7, 9, 11, 20, 22])
	five["strip_posts"] = [1, 1, 1, 1, 1]
	var nine: Array = []
	nine.resize(9)
	nine.fill(-999.0)
	var rows: Array = [
		[five, "too many"],
		[_with("strip_posts", [1, 15, 3, -1]), "from no post"],
		[_with("strip_posts", [1, 15, 3, 1.5]), "from no post"],
		[_with("strip_posts", [1, 15, 3, "1"]), "from no post"],
		[_with("now", nine), "wrong number of presses"],
		[_with("now_pass", 1.5), "bad 'now_pass'"],
		[_with("now_pass", UmbraCase.MAX_K + 1), "bad 'now_pass'"],
		[_with("strips", [-1, 9, 11, 20]), "strip that is no pass"],
		[_with("strips", [7, 9, 11, UmbraCase.MAX_K + 1]), "strip that is no pass"],
		[_with("now_pass", 8), "window that is no pass"],
		[_with("flag_pass", 1.5), "bad flag"],
		[_with("out", 1.5), "bad 'out' or 'seen'"],
		[_with("seen", 1.5), "bad 'out' or 'seen'"],
		[_with("matched", 0), "bad 'matched'"],
		[_with("wait_until", 1), "waits until"],
	]
	for i: int in range(1, 11):
		rows.append([_with("viewers", 2 << (2 * i)), "passed but not tested"])
	return rows


func test_each_limit_is_refused_by_its_own_check() -> String:
	for row: Array in _each_by_its_check():
		var why: String = UmbraCase.problem(row[0], NOW)
		if not why.contains(row[1]):
			return "%s gives '%s', not '%s'." % [row[0], why, row[1]]
	return ""


func test_the_clock_a_save_is_checked_by() -> String:
	var farm: GameStateScript = _farm()
	var got: String = _guarded(func() -> String:
		GameClock.elapsed_days = NOW
		farm.umbra_state = _full()
		var data: Dictionary = farm.farm_to_dict()
		for now: float in [NAN, INF, -INF, -1.0]:
			if UmbraCase.problem(_full(), now) != UmbraMeters.line("bad_clock"):
				return "A full book loads at %s." % now
		for now: Variant in [NAN, INF, -INF, -1.0, "3"]:
			var why: String = farm.farm_dict_problem(data, {}, now)
			if why != UmbraMeters.line("bad_clock"):
				return "The farm at %s gives '%s'." % [now, why]
		for valid: Variant in [null, int(NOW), NOW]:
			if farm.farm_dict_problem(data, {}, valid) != "":
				return "A valid clock was refused: %s." % valid
		data["umbra_state"] = UmbraCase.clean()
		GameClock.elapsed_days = GameClock.elapsed_at_hour(0, 8.0)
		return _first([_got("No clock given", farm.farm_dict_problem(data, {}, null), ""),
			_got("Broken clock given", farm.farm_dict_problem(data, {}, GameClock.elapsed_days), UmbraMeters.line("bad_clock"))]))
	farm.free()
	return got


## One limit broken in each.
func _broken() -> Array:
	var extra: Dictionary = _full()
	extra["passes"] = []
	var renamed: Dictionary = _full()
	renamed.erase("seen")
	renamed["sen"] = 15
	var lost_posts: Dictionary = _full()
	lost_posts.erase("strip_posts")
	var out: Array = [extra, renamed, lost_posts]
	# Numbers far past every limit, but finite, and none at all.
	for key: String in ["viewers", "out", "since", "now_pass", "flag", "flag_pass", "seen", "wait_until", "line_seconds", "flag_at"]:
		for value: float in [1.0e300, -1.0e300, 1.0e19, INF, -INF, NAN]:
			out.append(_with(key, value))
	for value: float in [1.0e300, 1.0e19, INF, NAN]:
		out.append(_with("strips", [7, 9, 11, value]))
		out.append(_with("strip_posts", [1, 15, 3, value]))
		out.append(_with("now", [value, -999.0, -999.0, -999.0, -999.0, -999.0, -999.0, -999.0]))
	# Of a kind no field may be: read by nothing, refused by all.
	for key: String in UmbraCase.KEYS:
		for value: Variant in [null, {}, [[]], "x"]:
			if key == "audience" and value is Dictionary:
				continue
			out.append(_with(key, value))
	for row: Array in [
			["now_owner", []], ["now_owner", ["", "", "", "", ""]], ["now_owner", ["", "", "", 1]],
			["now_owner", ["", "", "", "x".repeat(65)]], ["now_owner", ["x", "", "", ""]], ["now_owner", ["", "x", "", ""]],
			["line_seconds", 0], ["line_seconds", 1.0], ["line_seconds", -0.1], ["stage", "blinked"],
			["stage", "noon"], ["stage", 1],
			["viewers", -1], ["viewers", 4194304], ["viewers", 1.5], ["viewers", "3"], ["viewers", 2],
			["out", -1], ["out", 16], ["since", -0.1], ["since", NOW + 0.01], ["since", NAN], ["since", 1],
			["strips", 7], ["strips", [7, 9, 11, 20, 22]], ["strips", [7, 9, 11]], ["strips", [9, 7, 11, 20]],
			["strips", [7, 7, 11, 20]], ["strips", [7, 8, 11, 20]], ["strips", [7, 9, 11, 31]],
			["strips", [7, 9, 11, "20"]], ["strips", [7, 9, 11, 20.5]],
			["strip_posts", [1, 15, 3]], ["strip_posts", [1, 15, 3, 0]], ["strip_posts", [1, 15, 3, 16]],
			["now", [-999.0]], ["now", [-60.1, -999.0, -999.0, -999.0, -999.0, -999.0, -999.0, -999.0]],
			["now", [60.1, -999.0, -999.0, -999.0, -999.0, -999.0, -999.0, -999.0]],
			["now", [NAN, -999.0, -999.0, -999.0, -999.0, -999.0, -999.0, -999.0]],
			["now", [0, -999.0, -999.0, -999.0, -999.0, -999.0, -999.0, -999.0]],
			["now_pass", -2], ["now_pass", -1], ["now_pass", 23], ["now_pass", 31],
			["matched", 1], ["flag", 30.1], ["flag", -30.1], ["flag", INF], ["flag", 5],
			["flag_pass", -1], ["flag_pass", 6], ["flag_pass", 0],
			["seen", -1], ["seen", 16],
			["flag_at", -0.1], ["flag_at", NOW + 1.0], ["flag_at", 3], ["wait_until", -0.1], ["wait_until", NOW + 1.0 / 24.0 + 0.001], ["wait_until", NAN],
			["by", "host"], ["by", ["a", "b", "c", "d", "e"]], ["by", [""]], ["by", ["x".repeat(65)]], ["by", [2]],
			["by", ["host", "host"]], ["bar_passes", [7]], ["bar_passes", []], ["bar_passes", [9, 7]], ["bar_passes", [7, 7]],
			["bar_passes", [7, 8]], ["bar_passes", [7, 31]], ["bar_passes", [7, 9.5]], ["bars", [14.5, 21.0, 18.0]],
			["bars", [14.5, 21.0, 18.0, 0.0]], ["bars", [14.5, 21.0, 18.0, 120.1]], ["bars", [14.5, 21.0, 18.0, NAN]],
			["bars", [14.5, 21.0, 18.0, "20"]]]:
		out.append(_with(row[0], row[1]))
	for row: Array in _each_by_its_check():
		out.append(row[0])
	return out


func test_the_state_and_its_limits() -> String:
	var clean: Dictionary = UmbraCase.clean()
	var problems: Array = [
		_got("The keys", clean.keys(), Array(UmbraCase.KEYS)),
		_got("Clean at the start", UmbraCase.problem(clean, 0.0), ""),
		_got("Full", UmbraCase.problem(_full(), NOW), ""),
		_got("Made this very moment", UmbraCase.problem(_with("since", NOW), NOW), ""),
		_got("Every longest id", UmbraCase.problem(_with("by", ["x".repeat(64), "b", "c", "d"]), NOW), ""),
		_got("Not a dictionary", UmbraCase.problem(null, NOW) != "", true),
		_got("The data's viewers", UmbraCase.VIEWERS, (DataManager.get_value(UmbraCase.TABLE, "viewers/lux", []) as Array).size()),
	]
	var timed: Dictionary = clean.merged({"stage": "blinked", "line_seconds": 120.0}, true)
	problems.append(_got("Longest crossing", UmbraCase.problem(timed, NOW), ""))
	timed.line_seconds = 120.01
	problems.append(_got("Overlong crossing", UmbraCase.problem(timed, NOW) != "", true))
	for bad: Dictionary in _broken():
		if UmbraCase.problem(bad, NOW) == "":
			return "This passes: %s" % bad
	# A strip is over 45 s after its pass's middle, and presses begin 60 s before.
	var middle: float = 245.0 / 24.0
	var last: Dictionary = UmbraCase.clean()
	last["strips"] = [22]
	last["strip_posts"] = [1]
	problems.append(_got("Just over", UmbraCase.problem(last, middle + 45.0 * SECOND), ""))
	problems.append(_got("Not over", UmbraCase.problem(last, middle + 44.0 * SECOND) != "", true))
	var pressing: Dictionary = UmbraCase.with_press(UmbraCase.clean(), 22, 0, false, -11.0)
	problems.append(_got("Just begun", UmbraCase.problem(pressing, middle - 60.0 * SECOND), ""))
	problems.append(_got("Not begun", UmbraCase.problem(pressing, middle - 61.0 * SECOND) != "", true))
	return _first(problems)


func test_only_ordered_marks_and_reportable_widths_load() -> String:
	var book: Dictionary = UmbraCase.clean()
	book.stage = "blinked"
	book.now_pass = 22
	book.now[3] = 2.0
	for down: float in [UmbraCase.EMPTY, 2.0, 3.0]:
		book.now[2] = down
		if "rising mark" not in UmbraCase.problem(book, NOW):
			return "Loaded a rise after %s." % down
	book.now[2] = 1.0
	book.line_seconds = 0.001
	if "camp duration" not in UmbraCase.problem(book, NOW):
		return "Loaded a width no player can enter."
	book.line_seconds = 20.0
	return UmbraCase.problem(book, NOW)


func test_json_floats_come_back_as_ints() -> String:
	var parsed: Variant = JSON.parse_string(JSON.stringify(_full()))
	var problem: String = UmbraCase.problem(parsed, NOW)
	if problem != "":
		return "A state from JSON is refused: %s" % problem
	var back: Dictionary = UmbraCase.filled(parsed)
	for key: String in ["viewers", "out", "now_pass", "flag_pass", "seen"]:
		if typeof(back[key]) != TYPE_INT or back[key] != _full()[key]:
			return "'%s' came back as %s." % [key, back[key]]
	for key: String in ["strips", "strip_posts", "bar_passes"]:
		if not (back[key] as Array).all(func(value: Variant) -> bool: return value is int) or back[key] != _full()[key]:
			return "'%s' came back as %s." % [key, back[key]]
	var older: Dictionary = { "stage": "timed", "out": 3.0 }
	var older_problem: String = UmbraCase.problem(older, NOW)
	older = UmbraCase.filled(older)
	return _first([_got("An older key set", older_problem, ""), _got("Its keys, filled", older.size(), 26),
		_got("No side yet", older.near_side, false), _got("No readings yet", older.angles, []),
		_got("Its stage", older["stage"], "timed"), _got("Its meters", older["out"], 3)])


## Some tests run farms on day 0, where the clock is below zero: a book with nothing out still loads.
func test_an_empty_book_loads_before_the_first_day() -> String:
	var early: float = GameClock.elapsed_at_hour(0, 8.0)
	if early >= 0.0:
		return "Day 0 starts at %s." % early
	var old: Dictionary = UmbraCase.clean()
	old.erase("now_owner")
	old.erase("line_seconds")
	old.erase("bar_passes")
	old.erase("bars")
	if UmbraCase.problem(old, early) != "" or UmbraCase.filled(old) != UmbraCase.clean():
		return "A clean fourteen-field book failed on day 0."
	var why: String = UmbraCase.problem(UmbraCase.clean(), early)
	if why != "":
		return "An empty book: %s" % why
	var late: Dictionary = UmbraCase.clean()
	late["since"] = 1.0
	return "" if UmbraCase.problem(late, early) != "" else "Meters put out later than now load."


func test_save_and_load() -> String:
	var held: Dictionary = SaveGame.snapshot()
	var got: String = _guarded(func() -> String:
		GameClock.elapsed_days = NOW
		GameState.umbra_state = _full()
		var full: Dictionary = SaveGame.snapshot().duplicate(true)
		GameState.umbra_state = UmbraCase.clean()
		var clean: Dictionary = SaveGame.snapshot().duplicate(true)
		# The save's own clock counts, not that of the farm in memory.
		GameClock.elapsed_days = 0.0
		var heard: Array = []
		var hear: Callable = func() -> void: heard.append(GameState.umbra_stage)
		GameState.umbra_changed.connect(hear)
		var why: String = SaveGame.restore(full.duplicate(true))
		GameState.umbra_changed.disconnect(hear)
		if why != "" or GameState.umbra_state != _full() or GameState.umbra_stage != "dark":
			return "A full save gives %s (%s)." % [GameState.umbra_state, why]
		if heard != ["dark"]:
			return "A load told %s." % [heard]
		why = SaveGame.restore(clean.duplicate(true))
		if why != "" or GameState.umbra_state != UmbraCase.clean() or GameState.umbra_stage != "":
			return "A clean save gives %s (%s)." % [GameState.umbra_state, why]
		var without: Dictionary = full.duplicate(true)
		without["farm"].erase("umbra_state")
		GameState.umbra_state = _full()
		why = SaveGame.restore(without)
		if why != "" or GameState.umbra_state != UmbraCase.clean():
			return "A save without the field gives %s (%s)." % [GameState.umbra_state, why]
		# One from before the last keys came: they start clean.
		var older: Dictionary = full.duplicate(true)
		older.farm.umbra_state.erase("now_owner")
		older.farm.umbra_state.erase("line_seconds")
		why = SaveGame.restore(older.duplicate(true))
		if why != "" or GameState.umbra_state != _with("now_owner", ["", "", "", ""]):
			return "An ownerless book lost its marks."
		older = full.duplicate(true)
		older["farm"]["umbra_state"].erase("by")
		older["farm"]["umbra_state"].erase("wait_until")
		var want: Dictionary = _with("by", [])
		want["wait_until"] = 0.0
		why = SaveGame.restore(older)
		if why != "" or GameState.umbra_state != want:
			return "An older save gives %s (%s)." % [GameState.umbra_state, why]
		# A new farm keeps nothing of the one before.
		GameClock.elapsed_days = 0.0
		GameState.new_farm()
		if GameState.umbra_state != UmbraCase.clean():
			return "A new farm starts with %s." % GameState.umbra_state
		GameClock.elapsed_days = NOW
		GameState.umbra_state = _with("stage", "timed")
		var before: Dictionary = GameState.farm_to_dict().duplicate(true)
		var bad: Array = _broken()
		var early: Dictionary = full.duplicate(true)
		early["clock"]["elapsed_days"] = 9.0  # its strips and presses are still to come
		early["farm"]["umbra_state"]["since"] = 1.0
		early["farm"]["umbra_state"]["wait_until"] = 0.0
		var saves: Array = [early]
		for state: Dictionary in bad:
			var save: Dictionary = full.duplicate(true)
			save["farm"]["umbra_state"] = state
			saves.append(save)
		for save: Dictionary in saves:
			why = SaveGame.restore(save)
			if why == "" or GameClock.elapsed_days != NOW or GameState.farm_to_dict() != before:
				return "A broken save wasn't refused whole: %s (%s)." % [save["farm"]["umbra_state"], why]
		return "")
	var back: String = SaveGame.restore(held)
	return got if got != "" else back


func test_presses_and_kept_strips() -> String:
	var start: Dictionary = UmbraCase.clean()
	var state: Dictionary = start
	for k: int in [9, 7, 20, 11]:
		state = UmbraCase.with_strip(state, k, 1)
	var problems: Array = [
		_got("The given one", start, UmbraCase.clean()),
		_got("Four, rising", state["strips"], [7, 9, 11, 20]),
	]
	var before: Dictionary = state.duplicate(true)
	var fifth: Dictionary = UmbraCase.with_strip(state, 22, 4)
	problems.append(_got("The oldest goes", fifth["strips"], [9, 11, 20, 22]))
	problems.append(_got("Its posts", fifth["strip_posts"], [1, 1, 1, 4]))
	var again: Dictionary = UmbraCase.with_strip(fifth, 11, 6)
	problems.append(_got("The same window", again["strips"], [9, 11, 20, 22]))
	problems.append(_got("Merged", again["strip_posts"], [1, 7, 1, 4]))
	problems.append(_got("The given one stays", state, before))
	problems.append(_got("Kept strips can be saved", UmbraCase.problem(again, NOW), ""))
	# Older than all four: it goes in at the front and is the one that goes out again.
	var older: Dictionary = UmbraCase.with_strip(fifth, 7, 2)
	problems.append(_got("Four stay", older, fifth))
	problems.append(_got("Lists of one length", [older["strips"].size(), older["strip_posts"].size()], [4, 4]))
	var first: Dictionary = UmbraCase.with_press(start, 20, 0, false, -10.0, "host")
	first = UmbraCase.with_press(first, 20, 3, true, 8.0)
	problems.append(_got("Two presses", first["now"],
		[-10.0, -999.0, -999.0, -999.0, -999.0, -999.0, -999.0, 8.0]))
	var kept: Dictionary = first.duplicate(true)
	var next: Dictionary = UmbraCase.with_press(first, 22, 1, true, 24.0)
	problems.append(_got("A new pass clears", next["now"],
		[-999.0, -999.0, -999.0, 24.0, -999.0, -999.0, -999.0, -999.0]))
	problems.append(_got("Owners cleared", next.now_owner, ["", "", "", ""]))
	problems.append(_got("Its window", next["now_pass"], 22))
	problems.append(_got("The given presses stay", first, kept))
	problems.append(_got("The start stays", start, UmbraCase.clean()))
	problems.append(_got("Presses can be saved", UmbraCase.problem(next, NOW), ""))
	return _first(problems)


func test_a_guest_gets_the_state() -> String:
	var elapsed: float = GameClock.elapsed_days
	var speed: float = GameClock.seconds_per_day
	var paused: bool = GameClock.paused
	var open: bool = SaveGame.farm_open
	var host: GameStateScript = _farm()
	var guest: GameStateScript = _farm()
	var got: String = _guarded(func() -> String:
		GameClock.elapsed_days = NOW
		host.umbra_state = _full()
		var bytes: PackedByteArray = FarmSync.capture(host)
		var heard: Array = []
		guest.umbra_changed.connect(func() -> void: heard.append(guest.umbra_stage))
		# The guest's own clock is behind: the host's is the one the check must use.
		GameClock.elapsed_days = 0.0
		FarmCommands.guest = true
		var why: String = FarmSync.join(bytes, guest)
		if why != "" or guest.umbra_state != _full() or heard != ["dark"]:
			return "Joining gives %s, told %s (%s)." % [guest.umbra_state, heard, why]
		if guest.world_seed != host.world_seed or UmbraSky.strip(guest.world_seed, 22, 2) != UmbraSky.strip(host.world_seed, 22, 2):
			return "The guest reads another strip."
		# A change while playing, whole farm and then only what changed.
		FarmCommands.guest = false
		var sent: Dictionary = FarmSync.marks_of(FarmSync.snapshot(host))
		host.umbra_state = _with("stage", "sided")
		host.umbra_changed.emit()
		var whole: PackedByteArray = FarmSync.capture(host)
		var now_taken: Dictionary = FarmSync.snapshot(host)
		var part: PackedByteArray = FarmSync.part(now_taken, FarmSync.marks_of(now_taken), sent, [], host)
		for way: Array in [["whole", FarmSync.update, whole], ["part", FarmSync.update_part, part]]:
			guest.umbra_state = _full()
			heard.clear()
			FarmCommands.guest = true
			why = (way[1] as Callable).call(way[2], guest)
			if why != "" or guest.umbra_state != _with("stage", "sided") or heard != ["sided"]:
				return "The %s farm gives %s, told %s (%s)." % [way[0], guest.umbra_state, heard, why]
		# Meters put out this very moment, sent to a guest whose clock is a little behind; then keys
		# left out, as an older farm would.
		for behind: float in [0.0, SECOND, GameClock.MAX_AHEAD_DAYS]:
			FarmCommands.guest = false
			GameClock.elapsed_days = NOW + 0.5
			now_taken = FarmSync.snapshot(host)
			sent = FarmSync.marks_of(now_taken)
			host.umbra_state = _with("since", NOW + 0.5)
			if behind == SECOND:
				host.umbra_state.erase("by")
			now_taken = FarmSync.snapshot(host)
			part = FarmSync.part(now_taken, FarmSync.marks_of(now_taken), sent, [], host)
			GameClock.elapsed_days = NOW + 0.5 - behind
			FarmCommands.guest = true
			why = FarmSync.update_part(part, guest)
			var want: Dictionary = _with("since", NOW + 0.5)
			if behind == SECOND:
				want["by"] = []
			if why != "" or guest.umbra_state != want:
				return "A guest %s days behind has %s (%s)." % [behind, guest.umbra_state, why]
			host.umbra_state = _full()
		return "")
	GameClock.seconds_per_day = speed
	GameClock.paused = paused
	GameClock.elapsed_days = elapsed
	SaveGame.farm_open = open
	host.free()
	guest.free()
	return got
