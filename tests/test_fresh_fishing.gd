extends RefCounted

const State: GDScript = preload("res://scripts/autoload/GameState.gd")
const Helper: GDScript = preload("res://tests/test_fishing.gd")
const ME: String = "player_1"
const TANK: String = "farm_tank"
const GAMES: Array[String] = ["steady", "double", "turner", "long", "easy", "special"]


func test_unlocks_and_every_species_lean() -> String:
	for level: int in range(1, 17):
		var expected: Array[String] = GAMES.slice(0, 1 + int(level >= 5) + int(level >= 10) + int(level >= 15))
		if Fishing.styles(level) != expected:
			return "Wrong styles at %d" % level
	var rng := RandomNumberGenerator.new()
	rng.seed = 789
	for id: StringName in Fishing.all_species_ids():
		var rec: Dictionary = Fishing.species(id)
		if not rec.get("lean") is Array or rec.lean.size() not in [1, 2]:
			return "Missing lean for " + String(id)
		for kind: String in rec.lean:
			if not kind in Fishing.styles(15):
				return "Bad lean for " + String(id)
		for level: int in [1, 5, 10, 15, 99]:
			var memory: Dictionary = {}
			var last: Array[String] = []
			for i: int in 50:
				var kind: String = Fishing.choose_style(rec, level, memory, rng)
				if kind == "easy":
					if rec.rarity != "common" or level < rec.min_fishing_level + 10:
						return "Easy too early"
				elif kind not in Fishing.styles(level):
					return "Locked style"
				if level >= 5 and last == [kind, kind]:
					return "Third " + kind
				last.append(kind)
				if last.size() > 2:
					last.pop_front()
	return ""


func test_seeded_tiers_and_streak_cap() -> String:
	var rng := RandomNumberGenerator.new()
	var tiers: Dictionary = {"common": [], "uncommon": [], "rare": [], "legendary": []}
	for streak: int in [0, 100]:
		rng.seed = 789
		var counts: Dictionary = {"rare": 0, "legendary": 0}
		for cast: int in 50000:
			var tier: String = Fishing.roll_tier(tiers, streak, rng)
			if counts.has(tier):
				counts[tier] += 1
		print("Streak ", streak, " in 50000: ", counts)
		if absf(counts.rare / 500.0 - (12 if streak == 0 else 15)) > 0.6 or absf(counts.legendary / 500.0 - (3 if streak == 0 else 5)) > 0.4:
			return "Unexpected tier odds"
	return ""


## Aim one frame ahead at 120 Hz, with up to two frames of reaction delay.
func _play(bar: FishingBar, rng: RandomNumberGenerator) -> float:
	var delay: int = -1
	for frame: int in 3000:
		var press: bool = bar.off or (bar.tug() and not bar.reeling)
		if bar.hint_left <= 0 and not bar.steering() and not press:
			var gap: float = (bar.center - bar.marker) * bar.direction
			if delay < 0 and gap <= (0.55 if bar.tug() else bar.speed) / 120.0 and gap >= -0.003:
				delay = rng.randi_range(0, 2)
			press = delay == 0
			delay -= 1
		var event: FishingBar.Event = bar.step(1.0 / 120.0, press, false, bar.turn if bar.steering() else 0)
		if event != FishingBar.Event.NONE:
			delay = -1
		if bar.finished:
			return bar.result().quality * 100.0
	return -1000.0


func test_simulated_angler_each_setting() -> String:
	var rng := RandomNumberGenerator.new()
	for mode: int in MinigameSettings.Mode.values():
		var means: Dictionary = {}
		for kind: String in GAMES:
			rng.seed = 789
			var total: float = 0.0
			for i: int in 100:
				total += _play(FishingBar.new(20, 0.5, rng, kind, kind == "special", mode), rng)
			means[kind] = total / 100.0
		print("Fishing mode ", mode, " means ", means)
		for kind: String in GAMES:
			if means[kind] < 50 or absf(means[kind] - means.steady) > 10 or (mode == MinigameSettings.Mode.OFF and means[kind] != 75):
				return "Quality drift in " + kind
	return ""


func test_tugs_and_missed_rare_steps() -> String:
	var bar := FishingBar.new(15, 0.5, null, "long")
	bar.step(0, true)
	bar.step(1.236, false, true)
	if bar.qualities.size() != 1 or bar.qualities[0] < 0.9:
		return "Release did not reel"
	for hit: int in [-1, 0, 1, 2]:
		bar = FishingBar.new(15, 0.5, null, "steady", true)
		bar.step(1.5, true)
		if bar.reeling or not bar.tug():
			return "Hint ate a press"
		bar.step(0, true)
		bar.step(1.236 if hit == 0 else 0.3, true)
		bar.step(0, false, false, bar.turn if hit == 1 else -bar.turn)
		bar.marker = bar.center if hit == 2 else 0.0
		bar.step(0, true)
		if not bar.finished or bar.result().caught != (hit >= 0) or bar.result().quality > 0.34:
			return "Wrong rare miss rule"
	return ""


func test_junk_notes_no_pay_and_no_repeats() -> String:
	var helper: Helper = Helper.new()
	var farm: State = helper._state()
	var rng: RandomNumberGenerator = helper._rng(789)
	var credits: int = farm.credits
	var why: String = ""
	for cycle: int in 2:
		var notes: Dictionary = {}
		for i: int in 12:
			notes[Fishing.junk(farm, ME, 2, rng).junk] = true
		if notes.size() != 12:
			why = "Repeated note"
	for i: int in 60:
		var got: Dictionary = Fishing.reel(farm, ME, {"ok": true, "style": "junk"}, 750, rng)
		if not got.has("junk") or got.has("value") or got.has("xp"):
			why = "Paid junk"
	if farm.credits != credits or not farm.fish_bags.is_empty() or not farm.fish_log.is_empty() or farm.skill_xp("fishing", ME) != 0:
		why = "Junk changed the farm"
	if Fishing.saved_problem({"fish_paid": {ME: {"note_12": true}}}) == "" or Fishing.saved_problem({"fish_paid": farm.fish_paid}) != "":
		why = "Bad note validation"
	helper._done(farm)
	return why


func test_host_privacy_streak_and_rejected_reels() -> String:
	var helper: Helper = Helper.new()
	var farm: State = helper._state()
	helper._in_dome(farm, ME)
	farm.player_skill_xp[ME] = {"fishing": farm.xp_for_level(60)}
	var why: String = ""
	var seen: bool = false
	for i: int in 100:
		var bite: Dictionary = Fishing.bite(farm, ME, TANK)
		var public: Dictionary = Fishing.public_bite(bite)
		if public.special:
			seen = true
			if public.has("species") or public.has("name") or Fishing.species(bite.species).rarity not in ["rare", "legendary"]:
				why = "Private bite leaked"
	if not seen:
		why = "No special bite"
	farm._angling.clear()
	for i: int in 4:
		farm._fish_last_bite.clear()
		farm.fish_bite(TANK, ME)
		farm._fish_bites[ME].t -= 4000
		var got: Dictionary = farm.fish_reel(800 if i < 3 else 0, ME)
		if got.get("hot") != (i == 2) or farm.fish_reel(800, ME).ok:
			why = "Streak or duplicate reel"
	for attempt: Array in [[0, 600, "steady"], [FishingBar.MAX_MSEC + 1, 600, "long"], [3000, 1001, "easy"], [3000, -1, "steady"], [3000, 500, "old"]]:
		farm._fish_last_bite.clear()
		farm.fish_bite(TANK, ME)
		farm._fish_bites[ME].t -= attempt[0]
		farm._fish_bites[ME].style = attempt[2]
		if farm.fish_reel(attempt[1], ME).ok or farm._fish_bites.has(ME):
			why = "Accepted invalid reel " + str(attempt)
	helper._done(farm)
	return why
