class_name Fishing
extends RefCounted
## Slice 326 fishing, just for fun (no leaderboards). Static catch rolls, grading,
## value, the per-player fish bag and catch log. All numbers are [PLACEHOLDER]s in
## data/fish.json and here. Functions that touch a player take `gs` (the GameState
## node) so tests can use their own instance.
##
## Bites follow the farm seed. Reels use fresh rolls unless a test passes a seeded one.

const TABLE: StringName = &"fish"
const SKILL: String = "fishing"
const MAX_STARS: int = 10
## Old saves kept 40 per kind. Allow returned trophies and outstanding catches too.
const SAVED_PER_KIND: int = 1024
## Quality counts this much of the grade; size position counts the rest.
const QUALITY_WEIGHT: float = 0.4
## Slice 388: the West River's spot, and how far from its edge a line reaches [PLACEHOLDER].
const WEST_RIVER: String = "west_river"
const PUCKER_LAKE: String = "pucker_lake"
const DINER := Vector2(13, 33)
## Where the counter stands in an older save that has something built or dug on its own spot.
const FALLBACK := Vector2(0.8, 33.4)
## Half the width and depth of the counter's solid on the ground.
const COUNTER_HALF := Vector2(0.7, 0.9)
const COUNTER_CLEAR := "Leave room for The Second Helping."
const COUNTER_REACH: float = 2.2
## The fish that always go back. Save checks use this fixed list, not the data's `release` flag.
const RELEASED: Array[String] = ["pucker_dace", "rustwhisker_mudminnow", "grumble_tetra", "dribble_goby", "pickle_eel"]
const FORD_POOL: String = "ford_pool"
const OUTDOORS: Array[String] = [WEST_RIVER, PUCKER_LAKE, "frost_hole", FORD_POOL]
const RACK := Vector2(-40.5, 18.6)
const RACK_REACH_M: float = 1.8
const BENCH := Vector2(-37.0, 18.6)
const BENCH_REACH_M: float = 1.6
## The bench top, as RiverLook draws it (width and depth in metres).
const BENCH_SIZE := Vector2(1.6, 0.8)
const BENCH_FOOT := Rect2(BENCH - BENCH_SIZE * 0.5, BENCH_SIZE)
const BENCH_REFUSAL: String = "Leave the ground by the rod bench clear."
const STEADY: Array[int] = [0, 10, 20, 30]
const SMOOTH: Array[int] = [0, 4, 8, 12]
const PARTS: Array[String] = ["rod", "drag", "rings"]
const PAINT: Dictionary = {"berry": "#c34b63", "lake": "#347bad", "fern": "#398263", "honey": "#e7a434", "plum": "#8059a0"}
## How long the host keeps a started part. Walking away frees it sooner.
const STEP_LIMIT_MS: int = 600000
const STEP_RAN_OUT: String = "That took too long, so the try wasn't saved. Nothing was used."
const NEED_POLE: String = "You need a fishing pole. There are spares in the rack by the river."
const GET_OUT: String = "Get out first to fish"
const RIVER_REACH_M: float = 2.5
## How close to Rick a player sells to them: far enough to reach the bank by the pump house [PLACEHOLDER].
const RICK_BUYS_M: float = 8.0
const STAR_STEP: float = 0.06
## The soonest a reel may follow its bite: three presses of half a second [PLACEHOLDER].
const MIN_REEL_MSEC: int = 1500
## The wait between one player's bites [PLACEHOLDER].
const BITE_COOLDOWN_MSEC: int = 2000
const QUICK_MSEC: int = 550
## The rod bench as a landmark: scatter, digging and building keep off it.
static func landmark_footprints() -> Dictionary[String, Rect2]:
	return {"RodBench": BENCH_FOOT}


static func on_bench(cell: Vector2i) -> bool:
	return Rect2(Vector2(cell) * Terrain.CELL_M, Vector2.ONE * Terrain.CELL_M).intersects(BENCH_FOOT)


## Whether something this wide at `at` would touch the bench.
static func covers_bench(at: Vector2, radius: float) -> bool:
	return at.distance_to(at.clamp(BENCH_FOOT.position, BENCH_FOOT.end)) <= radius


## Most a saved log count may be.
const MOST_COUNT: float = 1.0e9
## Log sizes that pay a once-only XP source.
const MILESTONES: Dictionary = { "fish_log_half": 20, "fish_log_most": 30 }

## These pools need a cast within reach of their own cell.
const LOCAL_POOLS: Array[String] = ["gallery_pool", "seep_pool", "drill_well", "vent_pool"]
## WalkArea reads each spot id and floor cell here.
const AREA_SPOT_CELLS: Dictionary = {
	"aquifer_crawl": ["aquifer_pool", Vector2i(4, 3)],
	"ice_crawl": ["ice_hole", Vector2i(4, 5)],
	"lava_crawl": ["lava_pool", Vector2i(4, 7)],
	"lower_gallery": ["gallery_pool", Vector2i(13, 9)],  # [PLACEHOLDER] Off the slide path.
	"valles_crawl": ["seep_pool", Vector2i(11, 7)],
	"polar_crawl": ["drill_well", Vector2i(20, 6)],
	"olympus_crawl": ["vent_pool", Vector2i(24, 8)],
	"mine_crawl": ["cave_pool", Vector2i(3, 5)],
}


# --- Data ---------------------------------------------------------------------

## The original catch log and its milestones exclude separate notebook pages.
static func species_ids() -> Array[StringName]:
	return page_ids("")


static func all_species_ids() -> Array[StringName]:
	return DataManager.get_ids(TABLE, "species")


static func page_ids(page: String) -> Array[StringName]:
	var out: Array[StringName] = []
	for rec: Dictionary in DataManager.get_records(TABLE, "species"):
		if rec.get("page", "") == page:
			out.append(StringName(rec["id"]))
	return out


static func species(id: String) -> Dictionary:
	return DataManager.get_record(TABLE, StringName(id), "species")


static func spot_ids() -> Array[StringName]:
	return DataManager.get_ids(TABLE, "spots")


static func spot(id: String) -> Dictionary:
	return DataManager.get_record(TABLE, StringName(id), "spots")


## The spot kind a walk area has, or "".
static func spot_for_area(area_id: String) -> String:
	for spot_id: StringName in spot_ids():
		if area_id in (spot(String(spot_id)).get("areas", []) as Array):
			return String(spot_id)
	return ""


static func spot_name(spot_id: String) -> String:
	return str(spot(spot_id).get("name", spot_id))


# --- Eligibility and the roll --------------------------------------------------

## The Fishing level a species needs at a spot: its own, or the spot's gate if higher.
static func level_needed(species_id: String, spot_id: String) -> int:
	return maxi(int(species(species_id).get("min_fishing_level", 1)), int(spot(spot_id).get("min_level", 1)))


## Species that set the tier weights, or the fry that share them.
## A missing water condition allows any hour, place or weather.
static func eligible(spot_id: String, level: int, water_now: Dictionary = {}, fry: bool = false) -> Array[String]:
	var out: Array[String] = []
	if level < int(spot(spot_id).get("min_level", 1)):
		return out
	for id: StringName in (page_ids("fry") if fry else all_species_ids()):
		var rec: Dictionary = species(String(id))
		if (rec.get("page") == "fry") != fry or not spot_id in (rec.get("spots", []) as Array) or level < int(rec.get("min_fishing_level", 1)):
			continue
		if bool(rec.get("night", false)) and not bool(water_now.get("night", true)):
			continue
		if bool(rec.get("lake", false)) and not bool(water_now.get("lake", true)):
			continue
		if bool(rec.get("storm", false)) and not bool(water_now.get("storm", true)):
			continue
		if not in_season(rec, str(water_now.get("season", ""))):
			continue
		if not rec.has("bites") or _bites(rec["bites"], water_now):
			out.append(String(id))
	return out


## Each window stands on its own. Stage counts the marks already reached.
static func _bites(windows: Array, here: Dictionary) -> bool:
	for window: Dictionary in windows:
		if here.has("side") and here["side"] != window["side"]:
			continue
		if window.get("mouth", false) and not here.get("mouth", true):
			continue
		if here.has("stage"):
			var stage: int = int(here["stage"])
			if window.has("from_mark") and stage < PuckerCase.QUEST_MARKS.find(window["from_mark"]) + 1:
				continue
			if window.has("until_mark") and stage >= PuckerCase.QUEST_MARKS.find(window["until_mark"]) + 1:
				continue
		return true
	return false


## Whether a species' record bites in `season` ("" is any season). One with no seasons always does.
static func in_season(rec: Dictionary, season: String) -> bool:
	var seasons: Array = rec.get("seasons", [])
	return season == "" or seasons.is_empty() or season in seasons


## The season of today, for the river: every client works it out from the day.
static func season_now() -> String:
	return String(Weather.season_for_day(GameClock.get_day_index()))


## Whether a dust storm blows today, from the farm's seed and the day.
static func storm_now(gs: Node) -> bool:
	return Weather.storm_on(int(gs.world_seed), GameClock.get_day_index())


## Why `level` can't fish at `spot_id`, or "".
static func gate_reason(spot_id: String, level: int) -> String:
	var rec: Dictionary = spot(spot_id)
	if rec.is_empty():
		return "No fish here."
	if level < int(rec.get("min_level", 1)):
		return "%s needs Fishing level %s." % [str(rec.get("name", spot_id)), SP811.integer(int(rec.get("min_level", 1)))]
	return ""


static func rarity_weight(rarity: String) -> float:
	return float(DataManager.get_record(TABLE, StringName(rarity), "rarity").get("weight", 1.0))


## One roll per tier; a tier weighs what its species here weigh together, so a second legendary adds to its odds.
static func pick_species(spot_id: String, level: int, rng: RandomNumberGenerator, water_now: Dictionary = {}, streak: int = 0) -> String:
	var id: String = base_pick(spot_id, level, rng, water_now, streak)
	return with_fry(id, spot_id, level, water_now, rng, false)


static func base_pick(spot_id: String, level: int, rng: RandomNumberGenerator, water_now: Dictionary, streak: int) -> String:
	var tiers: Dictionary = {}
	for id: String in eligible(spot_id, level, water_now):
		tiers.get_or_add(species(id).rarity, []).append(id)
	if tiers.is_empty():
		return ""
	var tier: String = roll_tier(tiers, level, streak, rng)
	var pool: Array = tiers[tier]
	return pool[rng.randi_range(0, pool.size() - 1)]


## Split only the common share. A new fry never adds weight to a water.
static func with_fry(id: String, spot_id: String, level: int, here: Dictionary, rng: RandomNumberGenerator, promised: bool) -> String:
	if promised or id == "" or species(id).rarity != "common":
		return id
	# Where almost everything is common, leave more of the better earners alone.
	var share: float = 0.28
	if spot_id in ["farm_tank", WEST_RIVER]:
		var price: int = int(species(id).value)
		if price < 10:
			share = 0.42
		elif price >= 18:
			share = 0.12
		if level < 4 and price >= 10:
			share = 0.10
	elif spot_id in ["aquifer_pool", PUCKER_LAKE]:
		share = 0.22 if level < 4 else 0.26
	if rng.randf() >= share:
		return id
	var fry: Array[String] = eligible(spot_id, level, here, true)
	return id if fry.is_empty() else fry[rng.randi_range(0, fry.size() - 1)]


## The first river report, Odile's sample, the market order and the catch log's hints.
static func promised_bite(gs: Node, player: String, id: String, spot_id: String, level: int) -> bool:
	if spot_id == PUCKER_LAKE:
		return gs.pucker_state.get("mark") == "met"
	if spot_id == WEST_RIVER:
		if not DownstreamCase.has_mark(gs, "fish"):
			return true
		if log_entry(gs, player, id).is_empty() and _unknown_text(id, level, river_catches(gs, player)) != "???":
			return true
	return not species(id).has("page") and landed_today(gs, player, ORDER_COUNT) < ORDER_LIMIT and id == todays_order(gs, player)


## The most Fishing level and a hot streak can lift the rare and legendary share: half again.
const SPECIAL_LIFT_MAX: float = 0.5
const SPECIAL_LIFT_LEVEL: int = 60
const SPECIAL_LIFT_SHARE: float = 0.5


## The chance of each tier at this water, from `tiers` (tier: species list or count).
## The base is the water's own per-species weights, as before slice 789. Level and a streak
## lift rare and legendary together by up to SPECIAL_LIFT_MAX of their base, taking it from the rest.
static func tier_odds(tiers: Dictionary, level: int, streak: int) -> Dictionary:
	var odds: Dictionary = {}
	var total: float = 0.0
	for tier: String in tiers:
		var count: int = (tiers[tier] as Array).size() if tiers[tier] is Array else int(tiers[tier])
		odds[tier] = rarity_weight(tier) * float(count)
		total += odds[tier]
	if total <= 0.0:
		return {}
	var lift: float = SPECIAL_LIFT_MAX * (SPECIAL_LIFT_SHARE * clampf(float(level) / float(SPECIAL_LIFT_LEVEL), 0.0, 1.0)
			+ (1.0 - SPECIAL_LIFT_SHARE) * float(clampi(streak - 2, 0, 5)) / 5.0)
	var special: float = 0.0
	var plain: float = 0.0
	for tier: String in odds:
		odds[tier] /= total
		if tier in ["rare", "legendary"]:
			special += odds[tier]
		else:
			plain += odds[tier]
	var extra: float = minf(special * lift, plain)
	for tier: String in odds:
		if tier in ["rare", "legendary"]:
			odds[tier] *= 1.0 + extra / special
		else:
			odds[tier] *= 1.0 - extra / plain
	return odds


static func roll_tier(tiers: Dictionary, level: int, streak: int, rng: RandomNumberGenerator) -> String:
	var odds: Dictionary = tier_odds(tiers, level, streak)
	var roll: float = rng.randf()
	var last: String = ""
	for tier: String in ["common", "uncommon", "rare", "legendary"]:
		if odds.has(tier):
			last = tier
			roll -= float(odds[tier])
			if roll < 0.0:
				return tier
	return last


static func styles(level: int) -> Array[String]:
	var open: Array[String] = ["steady"]
	if level >= 5:
		open.append("double")
	if level >= 10:
		open.append("turner")
	if level >= 15:
		open.append("long")
	return open


## Prefer familiar moves, with an occasional change even for a one-style fish.
static func choose_style(rec: Dictionary, level: int, memory: Dictionary, rng: RandomNumberGenerator) -> String:
	var choices: Array[String] = styles(level)
	if rec.rarity == "common" and level >= int(rec.min_fishing_level) + 10:
		choices.append("easy")
	if choices.size() > 1 and memory.get("run", 0) >= 2:
		choices.erase(memory.last)
	var preferred: Array[String] = []
	for kind: String in rec.lean:
		if kind in choices:
			preferred.append(kind)
	if "easy" in choices:
		choices = ["easy"]
	elif not preferred.is_empty() and rng.randf() < 0.8:
		choices = preferred
	var pick: String = choices[rng.randi_range(0, choices.size() - 1)]
	memory.run = int(memory.get("run", 0)) + 1 if memory.get("last") == pick else 1
	memory.last = pick
	return pick


const NOTES: Array[String] = [
	"I put this bottle back. It knows the way.",
	"Please water my rock. It likes the attention.",
	"The fish voted. More crumbs.",
	"I measured this pond. It is one pond wide.",
	"Dear fish, the worm has plans.",
	"My other sock is out here somewhere.",
	"The cork is the captain.",
	"Do bubbles ever get homesick?",
	"I taught a fish to sit. It sank a bit.",
	"Please send a smaller bottle. I have less to say.",
	"I can see my lunch from here.",
	"If you find my boot, it answers to Left.",
]


static func junk(gs: Node, player: String, kind: int, rng: RandomNumberGenerator) -> Dictionary:
	var line: String = "You caught an old boot. It's just your size."
	if kind == 1:
		line = "The hook came up empty. Whatever bit it got away."
	elif kind == 2:
		var paid: Dictionary = gs.fish_paid.get_or_add(player, {})
		var left: Array[int] = []
		for i: int in NOTES.size():
			if not paid.has("read_%d" % i):
				left.append(i)
		if left.is_empty():
			for i: int in NOTES.size():
				paid.erase("read_%d" % i)
				left.append(i)
		var index: int = left[rng.randi_range(0, left.size() - 1)]
		paid["read_%d" % index] = true
		paid["note_%d" % index] = true
		gs.fish_paid_changed.emit()
		line = "Bottle note: " + NOTES[index]
	return {"ok": true, "junk": line}


## 0..1 where in the species' size range this fish falls; higher levels skew bigger.
static func roll_size(level: int, rng: RandomNumberGenerator) -> float:
	var exponent: float = maxf(0.6, 1.5 - 0.008 * float(level - 1))
	return clampf(pow(rng.randf(), exponent), 0.0, 1.0)


static func star_multiplier(stars: int) -> float:
	return 1.0 + STAR_STEP * float(clampi(stars, 1, MAX_STARS) - 1)


static func size_factor(size_pos: float) -> float:
	return 0.6 + 0.8 * clampf(size_pos, 0.0, 1.0)


## 1 to 10 stars from where the size falls and how well the minigame went (0..1).
static func grade_stars(size_pos: float, quality: float) -> int:
	var score: float = (1.0 - QUALITY_WEIGHT) * clampf(size_pos, 0.0, 1.0) + QUALITY_WEIGHT * clampf(quality, 0.0, 1.0)
	return clampi(ceili(score * float(MAX_STARS)), 1, MAX_STARS)


## Credits for a fish: base value x size factor x star multiplier.
## Apart from small fry, kept fish rise by at least 1 credit with every star.
static func value_of(species_id: String, size_pos: float, stars: int) -> int:
	var rec: Dictionary = species(species_id)
	if rec.get("release", false):
		return 0
	var base: float = float(rec.get("value", 1)) * size_factor(size_pos)
	if rec.get("page") == "fry":
		return clampi(roundi(base * star_multiplier(stars)), 2, 6)
	var value: int = maxi(1, roundi(base * star_multiplier(1)))
	for star: int in range(2, clampi(stars, 1, MAX_STARS) + 1):
		value = maxi(roundi(base * star_multiplier(star)), value + 1)
	return value


## Where a length falls in the species' range, 0..1.
static func size_pos_of(species_id: String, length_cm: float) -> float:
	var span: Array = species(species_id).get("length_cm", [1, 2])
	var low: float = float(span[0])
	var high: float = float(span[1])
	return 0.5 if high <= low else clampf((length_cm - low) / (high - low), 0.0, 1.0)


## One catch: { species, length_cm, weight_kg, size_pos, stars, value, quality }.
static func roll_catch(species_id: String, quality: float, level: int, rng: RandomNumberGenerator, lift: int = 0) -> Dictionary:
	var rec: Dictionary = species(species_id)
	if rec.is_empty():
		return {}
	var span: Array = rec.get("length_cm", [1, 2])
	var size_pos: float = minf(1.0, roll_size(level, rng) * (1.0 + lift / 100.0))
	var length: float = snappedf(lerpf(float(span[0]), float(span[1]), size_pos), 0.1)
	var weight: float = snappedf(length * float(rec.get("weight_per_cm", 0.01)) * rng.randf_range(0.85, 1.15), 0.001)
	var stars: int = grade_stars(size_pos, quality)
	return {
		"species": species_id, "length_cm": length, "weight_kg": weight, "size_pos": size_pos,
		"stars": stars, "value": fish_value(species_id, length, stars), "quality": clampf(quality, 0.0, 1.0),
	}


## Whether this weight reads in grams: small fish on the separate pages.
static func in_grams(species_id: String, kg: float) -> bool:
	return species(species_id).get("page", "") in ["pucker", "deep", "fry"] and kg < 0.1


## A fish's weight for the screen, never "0.00 kg" for a small lake fish.
static func weight_text(species_id: String, kg: float) -> String:
	if in_grams(species_id, kg):
		return "%s g" % SP811.integer(maxi(1, roundi(kg * 1000.0)))
	return "%s kg" % SP811.number(kg, 2)


# --- Host: bite and reel ---------------------------------------------------------

## `slack_m` is for a pose that may be a step behind (the host's copy of a guest's).
static func by_local_pool(area_id: String, at: Vector3, slack_m: float = 0.0) -> bool:
	var pool: Array = AREA_SPOT_CELLS.get(area_id, [])
	if pool.is_empty() or pool[0] not in LOCAL_POOLS:
		return false
	var gap: Vector3 = WalkArea.get_area(area_id).cell_to_world(pool[1]) - at
	return Vector2(gap.x, gap.z).length() <= WalkArea.REACH_M + slack_m


## Choose the landing once at cast time. Near the bridge the line clears the road.
static func float_at(gs: Node, who: String, spot_id: String) -> Vector3:
	var foot: Vector3 = gs.standing_at(who)
	var at := Vector2(foot.x, foot.z)
	if spot_id == PUCKER_LAKE:
		return PuckerLook.on_water(at.move_toward(PuckerLake.CENTER, 4.0))
	if spot_id == "frost_hole":
		var shape: Vector4 = FrostDressing.pool_near(at, RIVER_REACH_M, gs.world_seed).shape
		var center := Vector2(shape.x, shape.y)
		return Vector3(center.x, RoadSurface.ground_m(center, gs.dug, {}) + FrostDressing.POOL_RINGS[0].y, center.y)
	if spot_id == FORD_POOL:
		var deep := at
		var gap: float = INF
		for block: Rect2 in Ford.blocks():
			var near: Vector2 = at.clamp(block.position, block.end)
			if at.distance_to(near) < gap:
				gap = at.distance_to(near)
				deep = near
		deep = deep.move_toward(Terrain.WASH_AT, 1.0)
		return Vector3(deep.x, Terrain.WASH_LEVEL_M + RiverLook.WATER_LIFT_M, deep.y)
	var best := at
	var depth: float = INF
	for radius: float in [4.0, 6.0, 8.0]:
		for i: int in 24:
			var point := at + Vector2.from_angle(i * TAU / 24.0) * radius
			var shore := WestRiver.shore_m(point)
			if shore < depth and not WestRiver.on_bridge(point, 0.6):
				best = point
				depth = shore
		if depth < -1.0:
			break
	return Vector3(best.x, WestRiver.level_m(best) + RiverLook.WATER_LIFT_M, best.y)


static func at_rack(gs: Node, who: String) -> bool:
	return _near(gs, who, RACK, RACK_REACH_M)


static func at_bench(gs: Node, who: String) -> bool:
	return _near(gs, who, BENCH, BENCH_REACH_M)


static func _near(gs: Node, who: String, point: Vector2, reach: float) -> bool:
	var walkers: Node = gs._walkers()
	if gs.place_of(who) != ZonePresence.FARM or not walkers.is_out_on_farm(who) or walkers.is_riding(who) or walkers.is_in_area(who):
		return false
	var at: Variant = gs.standing_at(who)
	return at is Vector3 and Vector2(at.x, at.z).distance_to(point) <= reach


## Stone and crystal ore. A refit always uses just one stone.
static func cost(part: String, pole: Dictionary) -> Vector2i:
	if pole.get("parts", {}).has(part):
		return Vector2i(1, 0)
	return Vector2i(1, 1) if part == "drag" else Vector2i(2 if part == "rod" else 1, 0)


static func missing(gs: Node, price: Vector2i) -> String:
	if gs.stone < price.x:
		return "Need %d stone." % price.x
	return "Need 1 crystal ore." if gs.crystal_ore < price.y else ""


static func standard(gs: Node, part: String) -> Dictionary:
	if part == "rings":
		if gs.gauge_pieces().is_empty():
			return {"cap": 94, "hint": "A ruler reaches Fine. Find a gauge block for Reference."}
		return {"cap": 100, "hint": "Use a gauge block to space the rings."}
	var rod: bool = part == "rod"
	var id: String = "rotary_table" if rod else "reference_mass_set"
	var tool: String = "rotary table" if rod else "mass set"
	var why: String = ""
	if gs.at_oirm.has(id):
		why = "at the lab"
	elif not gs.owned_standards.has(id):  # The mass set is certified before the first scale quest.
		why = "missing"
	else:
		match gs.standard_problem(id):
			"": return {"cap": 100, "hint": "The rotary table shows how far to bend the rod." if rod else "The mass set shows when the reel should slip."}
			"suspect": why = "marked suspect"
			_: why = "due for calibration"
	return {"cap": 79, "hint": "The %s is %s. The best fit is Good." % [tool, why]}


static func rank_of(score: int) -> int:
	for i: int in MinigameScore.GRADES.size():
		if score >= int(MinigameScore.GRADES[i].from):
			return MinigameScore.GRADES.size() - i
	return 0


## [PLACEHOLDER] Whole percentages. The size lift stays on the host.
static func bonuses(pole: Dictionary) -> Vector3i:
	if pole.get("kind") != "own":
		return Vector3i.ZERO
	return Vector3i(STEADY[rank_of(pole.parts.rod)], SMOOTH[rank_of(pole.parts.drag)], 2 * rank_of(pole.parts.rings))


static func cast_reason(spot_id: String) -> String:
	return cast_problem(GameState, GameState.local_player_id, spot_id)


static func cast_problem(farm: Node, who: String, spot_id: String) -> String:
	if not farm.fishing_poles.has(who):
		return NEED_POLE
	return gate_reason(spot_id, farm.skill_level(SKILL, who))


## Whether a point on the farm is close enough to the West River to fish it.
static func by_river(at: Vector2) -> bool:
	return WestRiver.shore_m(at) <= RIVER_REACH_M


static func by_pucker(at: Vector2) -> bool:
	return PuckerLake.shore_m(at) <= RIVER_REACH_M


static func by_ford(at: Vector2) -> bool:
	return Ford.gap_m(at) <= RIVER_REACH_M


## Whether the night fish are out.
static func is_dark() -> bool:
	return LabExterior.is_night(GameClock.get_hour(), DataManager.get_number(&"day_night", "dawn_hour", 4.5),
		DataManager.get_number(&"day_night", "dusk_hour", 19.5))


## Host: the hour, the water where `player` stands and today's weather.
static func water(gs: Node, player: String, spot_id: String) -> Dictionary:
	var at: Variant = gs.standing_at(player) if spot_id in [WEST_RIVER, PUCKER_LAKE] else null
	var bank := Vector2(at.x, at.z) if at is Vector3 else Vector2.ZERO
	var here: Dictionary = {
		"night": is_dark(),
		"lake": spot_id == WEST_RIVER and at is Vector3 and WestRiver.is_lake(bank),
		"season": season_now(),
		"storm": storm_now(gs),
	}
	if spot_id == PUCKER_LAKE:
		var stage: int = PuckerCase.stage(gs.pucker_state)
		here["stage"] = stage
		here["side"] = PuckerLake.side_at(bank, stage, PuckerCase.refuge_of(gs.pucker_state)) if at is Vector3 else "open"
		here["mouth"] = at is Vector3 and PuckerLake.at_mouth(bank)
	return here


## What the fishing panel says of the river or Pucker Lake today. [PLACEHOLDER] words.
## Next to Rick, their line for it follows. It names no fish, so a guest may read it too.
static func water_text(gs: Node, player: String, spot_id: String) -> String:
	if spot_id == PUCKER_LAKE:
		var here: Dictionary = water(gs, player, spot_id)
		if here["side"] == "refuge":
			if PuckerCase.refuge_of(gs.pucker_state) == "drip":
				return "The water under the old drain's roof is still red and sour."
			return "The water inside the floats is still red and sour."
		match here["stage"]:
			0, 1:
				return "The open water is sour."
			2, 3, 4:
				return "The open water is less sour than it was."
			5:
				return "The open water is cloudy."
			6:
				return "The open water is clear at the mouth." if here["mouth"] else "The open water is clearing up."
			7:
				return "The open water is clear to the bottom."
	if spot_id != WEST_RIVER:
		return ""
	var season: String = season_now()
	var storm: bool = storm_now(gs)
	var text: String = "%s water.%s" % [season.capitalize(), " Dust storm." if storm else ""]  # [PLACEHOLDER]
	var rick: String = str(DataManager.get_value(TABLE, "river/rick_says/" + ("storm" if storm else season), ""))
	if rick != "" and rick_buys(gs, player):
		text += "\nRick: \"%s\"" % rick
	return text


## When a species bites, for one that does not always: "in winter, after dark", or "". [PLACEHOLDER] words.
static func when_text(species_id: String) -> String:
	var rec: Dictionary = species(species_id)
	var parts: PackedStringArray = []
	if not (rec.get("seasons", []) as Array).is_empty():
		parts.append("in " + " or ".join(PackedStringArray(rec["seasons"])))
	if bool(rec.get("storm", false)):
		parts.append("in a dust storm")
	if bool(rec.get("night", false)):
		parts.append("after dark")
	if bool(rec.get("lake", false)):
		parts.append("in the lake")
	return ", ".join(parts)


## Whether `player` is at the water of `spot_id`: in its walk area, in the dome
## for the tank, on the farm for the Frost Flats pool (as WalkPuzzles.AREA_ACTIONS checks
## the area), or on the bank of the West River or Pucker Lake.
static func at_spot(gs: Node, player: String, spot_id: String) -> bool:
	var areas: Array = spot(spot_id).get("areas", [])
	if not areas.is_empty():
		var walkers: Node = gs._walkers()
		for area_id: String in areas:
			if walkers.is_in_area(player, area_id):
				var cell: Vector2i = AREA_SPOT_CELLS[area_id][1]
				var gap: Vector3 = WalkArea.get_area(area_id).cell_to_world(cell) - walkers.spot(walkers.in_area[player].pose)
				return Vector2(gap.x, gap.z).length() <= WalkArea.REACH_M + walkers.AREA_SLACK_M
		return false
	var place: String = ZonePresence.DOME if spot_id == "farm_tank" else ZonePresence.FARM
	if gs.place_of(player) != place or gs._walkers().is_in_area(player):
		return false
	if place == ZonePresence.DOME:
		return true
	if not gs._walkers().is_out_on_farm(player) or gs._walkers().is_riding(player):
		return false
	var at: Variant = gs.standing_at(player)
	if not at is Vector3:
		return false
	var bank := Vector2(at.x, at.z)
	if spot_id == "frost_hole":
		return not FrostDressing.pool_near(bank, RIVER_REACH_M, gs.world_seed).is_empty()
	if spot_id == FORD_POOL:
		return by_ford(bank)
	return by_pucker(bank) if spot_id == PUCKER_LAKE else by_river(bank)


## What a client may know of a bite before the reel: not the species.
static func public_bite(the_bite: Dictionary) -> Dictionary:
	if not bool(the_bite.get("ok", false)):
		return the_bite
	# The special fight follows the listed difficulty, squeezed and rounded so it names no fish.
	# Its style is the same for all: the screen plays the fixed tire, turn and land steps.
	var special: bool = bool(the_bite.special)
	return {"ok": true, "difficulty": special_difficulty(float(the_bite.difficulty)) if special else the_bite.difficulty,
		"steady": the_bite.get("steady", 0), "smooth": the_bite.get("smooth", 0),
		"level": the_bite.level, "style": "steady" if special else the_bite.style, "special": special, "hot": the_bite.hot}


## A rare or legendary fight's difficulty from the listed one, in steps of 0.05. The number can hint at the fish; the page never shows it.
static func special_difficulty(listed: float) -> float:
	return snappedf(lerpf(0.40, 0.75, clampf(listed, 0.0, 1.0)), 0.05)


const SLIPS: Array[String] = [
	"It winked and left.",
	"It had a bus to catch.",
	"It took one look at the sky and ducked.",
	"It forgot to turn off the tap.",
	"It went back for its other fin.",
	"It left a bubble as a tip.",
	"It has a date with a pebble.",
	"It waved all the way down.",
]


const RESTING: String = "This water is resting until dawn."

## Six quiet casts plus an average wait of eight more make fourteen.
static func slip_line(seed_value: int, player: String, day: int, cast: int, last: int, mode: int,
		rarity: String, known: bool, promised: bool) -> String:
	if promised or not known or rarity not in ["common", "uncommon"] or cast <= 5 or (last > 0 and cast - last <= 6):
		return ""
	var wait: int = 22 if mode in [MinigameSettings.Mode.OFF, MinigameSettings.Mode.RELAXED] else 8
	var roll: int = ZoneDepth.stream(seed_value, "slip_" + player, cast, day)
	return SLIPS[ZoneDepth.draw(roll, 1, SLIPS.size())] if roll % wait == 0 else ""


static func basket_limit(level: int) -> int:
	var basket: Dictionary = DataManager.get_value(TABLE, "basket", {})
	var limit: int = int(basket.base)
	for step: Variant in basket.levels:
		if level >= int(step):
			limit += int(basket.extra)
	return limit


static func basket_count(gs: Node, player: String) -> int:
	var count: int = 0
	for bag: Array in gs.fish_bags.get(player, {}).values():
		count += bag.size()
	return count


## Host: a bite for `player` at `spot_id`.
static func bite(gs: Node, player: String, spot_id: String) -> Dictionary:
	var level: int = gs.skill_level(SKILL, player)
	var why: String = gate_reason(spot_id, level)
	if why != "":
		return { "ok": false, "reason": why }
	var here: Dictionary = water(gs, player, spot_id)
	var old_one: bool = spot_id == WEST_RIVER and bool(here["lake"]) and DownstreamCase.old_one_bites(gs)
	var promised := old_one
	var count: int = basket_count(gs, player)
	var limit: int = basket_limit(level)
	var full: bool = count >= limit
	if full and not promised and spot_id != PUCKER_LAKE:
		return {"ok": false, "reason": "Your fish basket is full (%d of %d). Sell or cook a few first." % [count, limit]}
	var cast: int = gs.action_count("fish_cast", player) + 1
	var rng := RandomNumberGenerator.new()
	var seen: Dictionary = gs._angling.get(player, {})
	var key: String = water_key(spot_id, here)
	var day: int = GameClock.get_day_index()
	# Refused casts at a resting water that still has a promised fish do not move the cast number,
	# so a host-only count of them (never saved) changes the roll. It counts only for the same water on
	# the same day, and only while it rests: a new day, a clock put back, another water or a quest that
	# opens this one again casts with the plain seed. fish_cancel leaves the count alone, which is right.
	var rests: bool = resting(gs, player, spot_id, key)
	var refused: int = int(seen.get("refused", 0)) if rests and seen.get("refused_key") == key and seen.get("refused_day") == day else 0
	# The species and junk checks also decide whether the line can slip.
	rng.seed = ZoneDepth.stream(gs.world_seed, "bite_" + player + ("_retry%d" % refused if refused > 0 else ""), cast, day)
	var streak: int = int(seen.get("streak", 0)) if seen.get("spot") == spot_id else 0
	var id: String = base_pick(spot_id, level, rng, here, streak)
	# Slice 391: while its quest is open, the Old One takes any line cast in the lake.
	if promised:
		id = DownstreamCase.OLD_ONE
	if id == "":
		return { "ok": false, "reason": "Nothing bites here yet." }
	promised = promised or promised_bite(gs, player, id, spot_id, level)
	# A resting water changes nothing: no cast number, no streak, no bait.
	if not promised and rests:
		if not promised_open(gs, player, spot_id):
			return { "ok": false, "resting": true, "reason": RESTING }
		# Casting stayed open for a promised fish. The next cast rolls anew, and the 8th in a row brings it.
		if refused < RETRIES_BEFORE_PROMISED:
			var kept: Dictionary = gs._angling.get_or_add(player, {"spot": spot_id})
			kept["refused_key"] = key
			kept["refused_day"] = day
			kept["refused"] = refused + 1
			return { "ok": false, "resting": true, "reason": RESTING }
		for want: String in eligible(spot_id, level, here):
			if promised_bite(gs, player, want, spot_id, level):
				id = want
				promised = true
				break
		if not promised:
			return { "ok": false, "resting": true, "reason": RESTING }
	var memory: Dictionary = gs._angling.get_or_add(player, {})
	memory.erase("refused")
	memory.erase("refused_key")
	memory.erase("refused_day")
	memory.spot = spot_id
	memory.streak = streak
	memory.casts = int(memory.get("casts", 0)) + 1
	if memory.casts > 3:
		id = with_fry(id, spot_id, level, here, rng, promised)
	var rec: Dictionary = species(id)
	var counts: Dictionary = gs.action_counts.get_or_add(player, {})
	counts["fish_cast"] = {"count": cast, "xp": 0}
	var special: bool = rec.rarity in ["rare", "legendary"]
	var style: String
	# Teach fishing first. Leave special and quest bites alone.
	if memory.casts > 3 and not promised and not special and memory.get("last") != "junk" and rng.randi_range(1, 21) == 1:
		style = "junk"
		memory.last = style
		memory.run = 1
	elif rec.get("page") == "fry":
		style = "easy"
		memory.last = style
		memory.run = 1
	else:
		style = choose_style(rec, level, memory, rng)
	var boost: Vector3i = bonuses(gs.fishing_poles.get(player, {}))
	return { "ok": true, "let_go": full and spot_id == PUCKER_LAKE and not rec.get("release", false), "steady": boost.x, "smooth": boost.y, "spot": spot_id, "water": key, "species": id, "name": str(rec.get("name", id)),
		"style": style, "special": special, "promised": promised, "old_one": old_one, "hot": memory.streak >= 3,
		"difficulty": float(rec.get("difficulty", 0.5)), "level": level }


## The command takes one string. Older callers send just the spot.
static func cast_request(spot_id: String, mode: int) -> String:
	return "%s:%d" % [spot_id, mode]


## Only the host accepting a cast can settle a slip. Nothing is left to reel.
static func settle_slip(gs: Node, player: String, rolled: Dictionary, mode: int = MinigameSettings.mode()) -> Dictionary:
	if not rolled.ok or rolled.style == "junk":
		return {}
	var cast: int = gs.action_count("fish_cast", player)
	var line: String = slip_line(gs.world_seed, player, GameClock.get_day_index(), cast,
			gs.action_count("fish_last_escape", player), mode, species(rolled.species).rarity,
			not log_entry(gs, player, rolled.species).is_empty(), rolled.promised)
	if line.is_empty():
		return {}
	gs.action_counts[player]["fish_last_escape"] = {"count": cast, "xp": 0}
	gs._angling[player].quick = rolled.spot
	gs.add_skill_xp(player, SKILL, 1, "fish_slip")
	return {"ok": false, "escaped": true, "slip": true, "reason": line, "xp": 1, "hot": rolled.hot}


## Host: finishes a bite. quality_pm is 0 to 1000; 0 means the fish got away.
static func reel(gs: Node, player: String, the_bite: Dictionary, quality_pm: int, rng: RandomNumberGenerator = null) -> Dictionary:
	if the_bite.is_empty() or not bool(the_bite.get("ok", false)):
		return { "ok": false, "reason": "Nothing on the line." }
	if quality_pm <= 0:
		return { "ok": false, "escaped": true, "reason": "It got away." }
	var roller: RandomNumberGenerator = rng
	if roller == null:
		roller = RandomNumberGenerator.new()
		roller.randomize()
	if the_bite.get("style") == "junk":
		return junk(gs, player, roller.randi_range(0, 2), roller)
	var level: int = gs.skill_level(SKILL, player)
	var id: String = str(the_bite["species"])
	# Two lines can hook the quest fish. A canal king caught normally still counts.
	var already_landed: bool = the_bite.get("old_one", false) and not DownstreamCase.old_one_bites(gs)
	if already_landed:
		id = "canal_chub"
	var got: Dictionary = roll_catch(id, clampf(float(quality_pm) / 1000.0, 0.0, 1.0), level, roller, bonuses(gs.fishing_poles.get(player, {})).z)
	if got.is_empty():
		return { "ok": false, "reason": "Nothing on the line." }
	var spot_id: String = str(the_bite.get("spot", ""))
	if the_bite.get("let_go", false) or (already_landed and basket_count(gs, player) >= basket_limit(level)):
		got["let_go"] = true
	var ordered: bool = id == todays_order(gs, player)
	var is_new: bool = record_catch(gs, player, got)
	_river_kind_at_pool(gs, player, spot_id, str(got["species"]))
	var species_id: String = str(got["species"])
	var sources: Array[String] = xp_sources_for(gs, player, got, spot_id, is_new, str(the_bite.get("style", "")))
	var key: String = str(the_bite.get("water", spot_id))
	var pct: int = tired_pct(landed_today(gs, player, key))
	_note_landed(gs, player, key, ordered)
	var xp: int = 0
	for source: String in sources:
		var amount: int = int(DataManager.get_record(&"skills", StringName(source), "xp_sources").get("xp", 0))
		# Each row keeps at least 1, so quest counters still count the catch.
		if pct < 100 and not once_only(source):
			amount = maxi(1, roundi(amount * pct / 100.0))
		xp += amount
		gs.add_skill_xp(player, SKILL, amount, source)
	got["ok"] = true
	got["new"] = is_new
	got["xp"] = xp
	got["spot"] = spot_id
	got["water"] = key
	got["tired"] = [GameClock.get_day_index(), landed_today(gs, player, key)]
	if spot_id == WEST_RIVER:
		gs._angling.get_or_add(player, {"spot": WEST_RIVER, "streak": 0})["caught_day"] = GameClock.get_day_index()
		got["caught_day"] = GameClock.get_day_index()
	# Only told here: the roe itself is in the farm's store, which a guest gets with the farm.
	got["roe"] = DownstreamCase.give_roe(gs, species_id)
	got["name"] = str(species(species_id).get("name", species_id))
	# The guest keeps its own copy of the log entry and the bag of this species.
	got["log"] = log_entry(gs, player, species_id).duplicate()
	if got.get("let_go", false) or species(species_id).get("release", false):
		got["released"] = true
		got["bag"] = []
	else:
		got["bag"] = ((gs.fish_bags.get(player, {}) as Dictionary).get(species_id, []) as Array).duplicate(true)
	gs.offer_first(player)
	return got


## Guest: stores the log entry and bag a reel's answer carried, for `player`.
static func apply_reply(gs: Node, player: String, got: Dictionary) -> void:
	var id: String = str(got.get("species", ""))
	if not bool(got.get("ok", false)) or species(id).is_empty() or not got.get("log") is Dictionary or not got.get("bag") is Array:
		return
	if got.get("spot") == WEST_RIVER:
		gs._angling.get_or_add(player, {"spot": WEST_RIVER, "streak": 0})["caught_day"] = int(got.get("caught_day", GameClock.get_day_index()))
	# The host's count, so the card reads right before the synced table arrives.
	var tired: Variant = got.get("tired")
	if tired is Array and tired.size() == 2:
		var key: String = str(got.get("water", got.get("spot", "")))
		if int(tired[0]) == GameClock.get_day_index() and int(tired[1]) > landed_today(gs, player, key):
			_set_landed(gs, player, key, int(tired[0]), int(tired[1]))
	_log_of(gs, player)[id] = got["log"]
	if not got.get("released", false):
		(gs.fish_bags.get_or_add(player, {}) as Dictionary)[id] = got["bag"]


## A river kind landed in the ford pool counts once for the river's quest counter, with no XP of its own.
## Nothing else about the West River (the fished day, the streak) is touched.
static func _river_kind_at_pool(gs: Node, player: String, spot_id: String, species_id: String) -> void:
	# Small fry pay their own count at the river, so they add nothing here either.
	if spot_id != FORD_POOL or species(species_id).get("page") == "fry" or not WEST_RIVER in (species(species_id).get("spots", []) as Array):
		return
	var row: Dictionary = (gs.action_counts.get_or_add(player, {}) as Dictionary).get_or_add("fish_west_river", { "count": 0, "xp": 0 })
	row["count"] = int(row["count"]) + 1


## The xp_sources a catch earns (only ones that exist in skills.json). Call after record_catch.
static func xp_sources_for(gs: Node, player: String, got: Dictionary, spot_id: String, is_new: bool, style: String = "") -> Array[String]:
	var wanted: Array[String] = [str(spot(spot_id).get("xp_source", ""))]
	var id: String = str(got["species"])
	if species(id).get("page") == "fry":
		wanted[0] = "fish_small_fry"
	var rarity: String = str(species(id).get("rarity", "common"))
	if rarity != "common" and rarity != "legendary":
		wanted.append("fish_" + rarity)
	if rarity == "uncommon":
		wanted.append("fish_uncommon_" + spot_id)
	if rarity == "rare":
		wanted.append("fish_rare_" + spot_id)
	# Per-species training (only species with a fish_species_<id> source, e.g. clear_icefish).
	wanted.append("fish_species_" + id)
	# Legendary and new-species sources pay once per species: on the first catch of it.
	if rarity == "legendary":
		if is_new:
			wanted.append("fish_legendary")
			wanted.append("fish_legend_" + id)
		if int(got["stars"]) >= 9 and int(got.get("prev_best_stars", 0)) < 9:
			wanted.append("fish_legend_grade")
	if is_new:
		wanted.append("fish_new_species")
	if int(got["stars"]) >= 8:
		wanted.append("fish_top_grade")
	if int(got["stars"]) >= MAX_STARS:
		wanted.append("fish_ten_star")
	# One press on a wide mark is not a perfect reel.
	if float(got.get("quality", 0.0)) >= 0.9 and style != "easy":
		wanted.append("fish_perfect_reel")
	if float(got["size_pos"]) >= 0.9:
		wanted.append("fish_big_one")
	if float(got["size_pos"]) >= 0.98:
		wanted.append("fish_record_size")
	if species(id).get("page") == "deep" and (gs.fish_log[player] as Dictionary).has_all(page_ids("deep")):
		wanted.append("fish_deep_complete")
	if is_new and not species(id).has("page"):
		var found: int = species_found(gs, player)
		var total: int = species_ids().size()
		for source: String in MILESTONES:
			if found >= int(MILESTONES[source]):
				wanted.append(source)
		if found >= total:
			wanted.append("fish_log_complete")
		if legendaries_found(gs, player) >= legendary_ids().size():
			wanted.append("fish_grand_slam")
	var out: Array[String] = []
	for source: String in wanted:
		if source == "" or DataManager.get_record(&"skills", StringName(source), "xp_sources").is_empty():
			continue
		var once: bool = source in MILESTONES or source in ["fish_log_complete", "fish_grand_slam", "fish_deep_complete"]
		if once and not _claim(gs, player, source):
			continue
		out.append(source)
	return out


## Marks a once-only source paid for `player`; false if it was already paid.
static func _claim(gs: Node, player: String, source: String) -> bool:
	var paid: Dictionary = gs.fish_paid.get_or_add(player, {})
	if paid.has(source):
		return false
	paid[source] = true
	return true


# --- Bag, log, selling ------------------------------------------------------------
# HOOKS: cooking (slice 330) reads hook_ids/hook_take to turn a fish into a dish;
# trophies (slice 331) reads the log's bests and take_fish to mount a fish.

static func legendary_ids() -> Array[String]:
	var out: Array[String] = []
	for id: StringName in species_ids():
		if str(species(String(id)).get("rarity", "")) == "legendary":
			out.append(String(id))
	return out


static func _log_of(gs: Node, player: String) -> Dictionary:
	return gs.fish_log.get_or_add(player, {})


static func log_entry(gs: Node, player: String, species_id: String) -> Dictionary:
	return (gs.fish_log.get(player, {}) as Dictionary).get(species_id, {})


static func knows_deep_water(gs: Node, player: String) -> bool:
	if gs.fish_paid.get(player, {}).has("deep_seen"):
		return true
	for id: StringName in page_ids("deep"):
		if not log_entry(gs, player, String(id)).is_empty():
			return true
	return false


static func species_found(gs: Node, player: String) -> int:
	var n: int = 0
	for id: StringName in species_ids():
		if not log_entry(gs, player, String(id)).is_empty():
			n += 1
	return n


static func legendaries_found(gs: Node, player: String) -> int:
	var n: int = 0
	for id: String in legendary_ids():
		if not log_entry(gs, player, id).is_empty():
			n += 1
	return n


## Logs a catch and bags it if kept. Returns true if the species is new to this player.
static func record_catch(gs: Node, player: String, got: Dictionary) -> bool:
	var id: String = str(got["species"])
	var log_of: Dictionary = _log_of(gs, player)
	var is_new: bool = not log_of.has(id)
	var entry: Dictionary = log_of.get_or_add(id, { "count": 0, "best_cm": 0.0, "best_kg": 0.0, "best_stars": 0 })
	got["prev_best_stars"] = int(entry["best_stars"])
	entry["count"] = int(entry["count"]) + 1
	entry["best_cm"] = maxf(float(entry["best_cm"]), float(got["length_cm"]))
	entry["best_kg"] = maxf(float(entry["best_kg"]), float(got["weight_kg"]))
	entry["best_stars"] = maxi(int(entry["best_stars"]), int(got["stars"]))
	if got.get("let_go", false) or species(id).get("release", false):
		return is_new
	var bag: Array = ((gs.fish_bags.get_or_add(player, {}) as Dictionary).get_or_add(id, []) as Array)
	gs.fish_next_id += 1
	bag.append([float(got["length_cm"]), float(got["weight_kg"]), int(got["stars"]), gs.fish_next_id])
	return is_new


## The player's fish, one row per fish, best first: { id, species, name, length_cm, weight_kg, stars, value }.
## A fish's id is "f<number>", kept with the fish for good (not its place in the bag, which
## shifts when another is taken): what take_fish takes and what cooking (330) and trophies (331) hold on to.
static func fish_items(gs: Node, player: String, only_kind: String = "") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var bags: Dictionary = gs.fish_bags.get(player, {})
	for species_id: String in bags:
		if only_kind != "" and species_id != only_kind:
			continue
		var bag: Array = bags[species_id]
		for i: int in bag.size():
			var fish: Array = bag[i]
			out.append({
				"id": "f%d" % int(fish[3]), "species": species_id,
				"name": str(species(species_id).get("name", species_id)),
				"length_cm": float(fish[0]), "weight_kg": float(fish[1]), "stars": int(fish[2]),
				"value": fish_value(species_id, float(fish[0]), int(fish[2])),
			})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["value"]) > int(b["value"]))
	return out


## Removes the fish `id` (from fish_items) from the bag and returns it ({} if absent).
static func take_fish(gs: Node, player: String, id: String) -> Dictionary:
	if not id.begins_with("f") or not id.substr(1).is_valid_int():
		return {}
	var uid: int = int(id.substr(1))
	var bags: Dictionary = gs.fish_bags.get(player, {})
	for species_id: String in bags:
		var bag: Array = bags[species_id]
		for i: int in bag.size():
			var fish: Array = bag[i]
			if int(fish[3]) != uid:
				continue
			bag.remove_at(i)
			return {
				"id": id, "species": species_id, "length_cm": float(fish[0]), "weight_kg": float(fish[1]), "stars": int(fish[2]),
				"value": fish_value(species_id, float(fish[0]), int(fish[2])),
			}
	return {}


## Cooking hook (slice 330): one species id per fish the player may cook, best first.
static func hook_ids(player: String) -> Array:
	var out: Array = []
	for row: Dictionary in fish_items(GameState, player):
		if sale_hold(GameState, row["id"]) == "":
			out.append(str(row["species"]))
	return out


## Cooking hook: takes the lowest-value fish of `species` (the best ones stay for trophies); false if none.
static func hook_take(player: String, species: String) -> bool:
	var pick: String = ""
	var best: int = 1 << 30
	for row: Dictionary in fish_items(GameState, player):
		if str(row["species"]) == species and int(row["value"]) < best and sale_hold(GameState, row["id"]) == "":
			best = int(row["value"])
			pick = str(row["id"])
	return pick != "" and not take_fish(GameState, player, pick).is_empty()


## Sell value of a kept fish from its length and stars.
static func fish_value(species_id: String, length_cm: float, stars: int) -> int:
	return value_of(species_id, size_pos_of(species_id, length_cm), stars)


static func bag_value(gs: Node, player: String) -> int:
	var total: int = 0
	for fish: Dictionary in fish_items(gs, player):
		total += int(fish["value"])
	return total


# --- The market: Sell Your Catch ----------------------------------------------------
# The dome trader buys fish by phone, and Rick Stewart buys river fish at the pump house.
# Each fish of a kind a player sells in a day lowers the price of their next one, back to
# full at dawn, and one kind a day (today's order) pays more. Rules in fish.json "market".

## Whole percent of the price for the next fish of a kind after `sold` of it today.
static func repeat_pct(sold: int) -> int:
	var steps: Variant = DataManager.get_value(TABLE, "market/repeat_pct", [])
	if not steps is Array or (steps as Array).is_empty():
		return 100
	return clampi(int(steps[clampi(sold, 0, (steps as Array).size() - 1)]), 1, 100)


## Whole percent of the everyday XP for the next fish at a water after `landed` there today.
static func tired_pct(landed: int) -> int:
	var steps: Variant = DataManager.get_value(TABLE, "tired/xp_pct", [])
	if not steps is Array or (steps as Array).is_empty():
		return 100
	return clampi(int(steps[clampi(landed, 0, (steps as Array).size() - 1)]), 1, 100)


static func rest_after() -> int:
	return int(DataManager.get_number(TABLE, "tired/rest_after", 15.0))


## Firsts and once-only rows never shrink.
static func once_only(source: String) -> bool:
	return source.begins_with("fish_legend") or source in MILESTONES \
		or source in ["fish_new_species", "fish_log_complete", "fish_grand_slam", "fish_deep_complete"]


## The water a catch counts for: the West River's lake is its own.
static func water_key(spot_id: String, here: Dictionary) -> String:
	return "west_river_lake" if spot_id == WEST_RIVER and bool(here.get("lake", false)) else spot_id


## Fish `player` has landed at the water `key` today. Another day's count, earlier or later, is nothing.
static func landed_today(gs: Node, player: String, key: String) -> int:
	if int(gs.fish_tired.get("day", -1)) != GameClock.get_day_index():
		return 0
	return int(((gs.fish_tired.get("landed", {}) as Dictionary).get(player, {}) as Dictionary).get(key, 0))


## Count the day's order across all waters, even if a level changes the order.
## After three catches it can still bite normally and keeps its sale price.
const ORDER_COUNT: String = "order"
const ORDER_LIMIT: int = 3


static func _note_landed(gs: Node, player: String, key: String, ordered: bool = false) -> void:
	_set_landed(gs, player, key, GameClock.get_day_index(), landed_today(gs, player, key) + 1, ordered)


static func _set_landed(gs: Node, player: String, key: String, day: int, count: int, ordered: bool = false) -> void:
	if int(gs.fish_tired.get("day", -1)) != day:
		gs.fish_tired = { "day": day, "landed": {} }
	var mine: Dictionary = gs.fish_tired["landed"].get_or_add(player, {})
	mine[key] = count
	if ordered:
		mine[ORDER_COUNT] = int(mine.get(ORDER_COUNT, 0)) + 1
	gs.fish_tired_changed.emit()


## Whether the water `key` takes no ordinary bite from `player` until dawn.
static func resting(gs: Node, player: String, spot_id: String, key: String) -> bool:
	return landed_today(gs, player, key) >= rest_after() and not still_wanted(gs, player, spot_id, key)


## Refused ordinary bites in a row, at a resting water whose promised fish is still open, before that fish comes.
const RETRIES_BEFORE_PROMISED: int = 7
const OPEN_REASON: String = "Today's order and a fish you are hoping to meet can still bite, so you may cast."


## Whether a bite that is promised (today's order, a hinted river kind) can still come at this water.
## The host lets those through a resting water; the page asks the same thing so both agree.
static func promised_open(gs: Node, player: String, spot_id: String) -> bool:
	var level: int = gs.skill_level(SKILL, player)
	for id: String in eligible(spot_id, level, water(gs, player, spot_id)):
		if promised_bite(gs, player, id, spot_id, level):
			return true
	return false


## True when a cast here would be refused: the water rests and no promised bite is left.
static func shut(gs: Node, player: String, spot_id: String, key: String) -> bool:
	return resting(gs, player, spot_id, key) and not promised_open(gs, player, spot_id)


## A story or an open ask still needs a fish from this water.
static func still_wanted(gs: Node, player: String, spot_id: String, key: String) -> bool:
	if key == "west_river_lake" and DownstreamCase.old_one_bites(gs):
		return true
	if spot_id == WEST_RIVER and not DownstreamCase.has_mark(gs, "fish"):
		return true
	if spot_id == PUCKER_LAKE and str(gs.pucker_state.get("mark", "")) == "met":
		return true
	var source: String = str(spot(spot_id).get("xp_source", ""))
	for row: Dictionary in QuestLog.of(gs, player).open:
		var quest: Dictionary = DataManager.get_record(&"quests", row.id, "quests")
		var own: bool = quest.get("scope") == QuestEngine.SCOPE_PLAYER
		var entry: Dictionary = gs.player_quest_state[player][row.id] if own else gs.quest_state[row.id]
		var step: Dictionary = QuestLog.open_step(quest, entry)
		if step.get("check") == "counter" and step.get("counter") == source \
				and (not QuestEngine.is_daily(quest) or int(entry.accepted) == GameClock.get_day_index()):
			return true
	return false


## The water `player` would fish now from `spot_id`.
static func water_here(gs: Node, player: String, spot_id: String) -> String:
	return water_key(spot_id, water(gs, player, spot_id))


## How the water feels before the cast, or "" while it is fresh.
static func tired_line(gs: Node, player: String, spot_id: String) -> String:
	var key: String = water_here(gs, player, spot_id)
	var landed: int = landed_today(gs, player, key)
	if resting(gs, player, spot_id, key):
		if promised_open(gs, player, spot_id):
			return RESTING + " " + OPEN_REASON
		var other: String = lively_water(gs, player, key)
		return RESTING + " " + ("%s is still lively." % other if other != "" else "They'll be back in the morning.")
	var left: int = rest_after() - landed
	if left > 0 and left <= 3:
		return "Nearly quiet here. %s more before this water rests." % SP811.integer(left)
	if tired_pct(landed) < 100:
		return "The fish here are getting wary. Less practice from each one."
	return ""


## The nearest other surface water on the farm map that `player` can fish now, or "".
static func lively_water(gs: Node, player: String, from: String) -> String:
	var waters: Array = [
		["farm_tank", "farm_tank", "The tank", PlaceLabels.DOME_AT],
		["west_river", WEST_RIVER, "The West River", WestRiver.bridge_at()],
		["west_river_lake", WEST_RIVER, "The lake", Vector2(WestRiver.LINE[-1].x, WestRiver.LINE[-1].y)],
		[FORD_POOL, FORD_POOL, "The ford pool", Terrain.WASH_AT],
		[PUCKER_LAKE, PUCKER_LAKE, "Pucker Lake", PuckerLake.CENTER],
	]
	var here: Vector2 = PlaceLabels.DOME_AT
	for row: Array in waters:
		if row[0] == from:
			here = row[3]
	var at: Variant = gs.standing_at(player) if from in OUTDOORS or from == "west_river_lake" else null
	if at is Vector3:
		here = Vector2(at.x, at.z)
	waters.sort_custom(func(a: Array, b: Array) -> bool: return here.distance_squared_to(a[3]) < here.distance_squared_to(b[3]))
	for row: Array in waters:
		if row[0] == from or cast_problem(gs, player, row[1]) != "" or resting(gs, player, row[1], row[0]):
			continue
		# Pucker Lake is named only to someone who has heard of it.
		if row[1] == PUCKER_LAKE and str(gs.pucker_state.get("mark", "none")) == "none" and pucker_catches(gs, player) == 0:
			continue
		return row[2]
	return ""


## Some species share the same daily price steps.
static func sold_key(species_id: String) -> String:
	return str(species(species_id).get("sold_as", species_id))


## What `player` has sold today, { sold_key: count }. Yesterday's sales count for nothing.
static func sold_today(gs: Node, player: String) -> Dictionary:
	return market_today(gs).get("sold", {}).get(player, {})


static func market_today(gs: Node) -> Dictionary:
	return gs.fish_market if int(gs.fish_market.get("day", -1)) == GameClock.get_day_index() else {}


static func open_market(gs: Node) -> Dictionary:
	if market_today(gs).is_empty():
		gs.fish_market = {"day": GameClock.get_day_index(), "sold": {}}
	return gs.fish_market


static func _note_sold(gs: Node, player: String, species_id: String) -> void:
	var mine: Dictionary = open_market(gs).sold.get_or_add(player, {})
	var key: String = sold_key(species_id)
	mine[key] = int(mine.get(key, 0)) + 1


## Whether today's order may ask `player` for this kind: common or uncommon, within their
## level, in season today, and at a water on the surface. One that lives only in the crawls must be
## in their log, and one that waits for a dust storm is never asked for.
static func can_be_ordered(gs: Node, player: String, species_id: String) -> bool:
	var rec: Dictionary = species(species_id)
	if rec.has("page"):
		return false
	if not str(rec.get("rarity", "")) in ["common", "uncommon"] or bool(rec.get("storm", false)) or not in_season(rec, season_now()):
		return false
	var level: int = gs.skill_level(SKILL, player)
	for spot_id: String in rec.get("spots", []):
		if level < level_needed(species_id, spot_id):
			continue
		if (spot(spot_id).get("areas", []) as Array).is_empty() or not log_entry(gs, player, species_id).is_empty():
			return true
	return false


## The species wanted today by the farm's seed and the day, or "". Every kind draws a number
## and the lowest one the player can catch wins, so a new level seldom moves the order.
static func todays_order(gs: Node, player: String) -> String:
	var today: int = ZoneDepth.stream(gs.world_seed, "fish_order", 0, GameClock.get_day_index())
	var pick: String = ""
	var lowest: int = 0
	for id: StringName in species_ids():
		var drawn: int = ZoneDepth.mix(today, String(id).hash())
		if (pick == "" or drawn < lowest) and can_be_ordered(gs, player, String(id)):
			pick = String(id)
			lowest = drawn
	return pick


static func counter(gs: Node) -> Vector2:
	var cell: Vector2i = Terrain.cell_at(DINER)
	return FALLBACK if cell in gs.stone_pieces or cell in gs.dug or Structures.covers_cell(cell, gs.structures) else DINER


static func counter_box(at: Vector2) -> Rect2:
	return Rect2(at - COUNTER_HALF, COUNTER_HALF * 2.0)


## Whether something this wide at `at` would touch either spot of the counter.
static func covers_counter(at: Vector2, radius: float) -> bool:
	return [DINER, FALLBACK].any(func(spot: Vector2) -> bool:
		var box: Rect2 = counter_box(spot)
		return at.distance_to(at.clamp(box.position, box.end)) <= radius)


## Every cell under a counter that stands at `at`.
static func counter_cells(at: Vector2) -> Array[Vector2i]:
	var box: Rect2 = counter_box(at)
	var first: Vector2i = Terrain.cell_at(box.position)
	var last: Vector2i = Terrain.cell_at(box.end)
	var out: Array[Vector2i] = []
	for z: int in range(first.y, last.y + 1):
		for x: int in range(first.x, last.x + 1):
			out.append(Vector2i(x, z))
	return out


## Whether the counter stands on `cell` on this farm now. The other of its two spots is free ground.
static func on_counter(gs: Node, cell: Vector2i) -> bool:
	return cell in counter_cells(counter(gs))


static func plate(gs: Node, player: String) -> Dictionary:
	var today: int = ZoneDepth.stream(gs.world_seed, "plate_" + player, 0, GameClock.get_day_index())
	var phone: String = todays_order(gs, player)
	var kind: String = market_today(gs).get("plate", {}).get(player, "")
	var done: bool = kind != ""
	if not done:
		var lowest: int = 0
		for id: StringName in species_ids():
			var drawn: int = ZoneDepth.mix(today, String(id).hash())
			if id != phone and (kind == "" or drawn < lowest) and can_be_ordered(gs, player, id):
				kind = id
				lowest = drawn
	if kind == "":
		return {}
	var rec: Dictionary = species(kind)
	var rules: Dictionary = DataManager.get_value(TABLE, "buyers/diner", {})
	var sizes: Array = rules[rec.rarity]
	var count: int = int(sizes[ZoneDepth.draw(today, 1, sizes.size())])
	return {"kind": kind, "count": count, "done": done,
		"credits": mini(int(rules.cap), roundi(count * float(rec.value) * float(rules.plate_pct) / 100.0))}


static func counter_pct(buyer: String, sold: int) -> int:
	if buyer == "truck":
		var steps: Array = DataManager.get_value(TABLE, "buyers/truck/repeat_pct", [])
		return int(steps[mini(sold, steps.size() - 1)])
	return repeat_pct(sold)


## A row names a kind, never the individual fish. The host selects the cheapest first.
static func counter_quote(gs: Node, player: String, buyer: String, thing: String) -> Dictionary:
	if buyer in ["truck", "diner"] and thing.begins_with("dish:"):
		return Cooking.dish_quote(gs, player, buyer, thing.trim_prefix("dish:"))
	var kind: String = thing.get_slice(":", 1)
	var batch: bool = thing == "plate:" + kind and buyer == "diner"
	if buyer not in ["truck", "diner"] or (not batch and thing != "fish:" + kind):
		return _no_sale("That is not on the menu.")
	if species(kind).is_empty():
		return _no_sale("You do not have that kind.")
	if species(kind).get("rarity") == "legendary":
		return _no_sale("Sell that one by phone.")
	var rows: Array[Dictionary] = []
	for row: Dictionary in fish_items(gs, player, kind):
		if not is_old_one(gs, row.id):
			rows.append(row)
	var before: int = int(sold_today(gs, player).get(sold_key(kind), 0))
	var pct: int = counter_pct(buyer, before)
	var count: int = 1
	var credits: int = 0
	if batch:
		var order: Dictionary = plate(gs, player)
		if order.get("kind") != kind or order.done:
			return _no_sale("That plate is no longer needed.")
		count = order.count
		credits = order.credits
	if rows.size() < count:
		return _no_sale("You need %d more." % (count - rows.size()))
	if not batch:
		credits = maxi(1, roundi(rows.back().value * pct / 100.0))
	var ids: Array = []
	for i: int in count:
		ids.append(rows.pop_back().id)
	return {"ok": true, "sold": ids, "credits": credits, "held": rows.size() + count,
		"before": before, "kind": kind, "plate": batch, "pct": pct, "day": GameClock.get_day_index()}


## Whether `player` stands close enough to the pump house for Rick to buy river fish.
static func rick_buys(gs: Node, player: String) -> bool:
	if gs.place_of(player) != ZonePresence.FARM or gs._walkers().is_in_area(player):
		return false
	var at: Variant = gs.standing_at(player)
	return at is Vector3 and Vector2((at as Vector3).x, (at as Vector3).z).distance_to(DownstreamCase.RILL_AT) <= RICK_BUYS_M


## Rick pays more for the river's fish, but not for a legendary one.
static func rick_wants(species_id: String) -> bool:
	var rec: Dictionary = species(species_id)
	return WEST_RIVER in (rec.get("spots", []) as Array) and str(rec.get("rarity", "")) != "legendary"


## Credits for one fish worth `value`, after `sold` of its kind today.
static func price(species_id: String, value: int, sold: int, order: String, at_rick: bool) -> int:
	var pay: float = float(value) * float(repeat_pct(sold)) / 100.0
	if species_id == order:
		pay *= DataManager.get_number(TABLE, "market/order_pct", 100.0) / 100.0
	if at_rick and rick_wants(species_id):
		pay *= DataManager.get_number(TABLE, "market/rick_pct", 100.0) / 100.0
	return maxi(1, roundi(pay))


## Whether the fish `fish_id` is the Old One of Rick's last quest: it is only ever sold by itself.
static func is_old_one(gs: Node, fish_id: String) -> bool:
	return DownstreamCase.has_mark(gs, "old_one") and str(gs.downstream_state.old_one.get("fish", "")) == fish_id


## Why the fish `fish_id` can't be sold now, or "": the Old One waits for its catcher's choice.
static func sale_hold(gs: Node, fish_id: String) -> String:
	if is_old_one(gs, fish_id) and not DownstreamCase.has_mark(gs, "ending"):
		return "Settle the Old One with Rick before you sell it."  # [PLACEHOLDER]
	return ""


## What `player` would be paid now for one fish of `species_id`, or with no `fish_id` for every
## one of that kind but the best, the Old One left out: { ok, reason, credits, sold }. All or
## nothing, the best fish first. Changes nothing. The words may be a guest's, so nothing about them is taken on trust.
static func quote(gs: Node, player: String, species_id: String, fish_id: String = "") -> Dictionary:
	var rows: Array[Dictionary] = []
	for row: Dictionary in fish_items(gs, player, species_id):
		if row["species"] == species_id and (row["id"] == fish_id or (fish_id == "" and not is_old_one(gs, row["id"]))):
			rows.append(row)
	if fish_id == "":
		rows = rows.slice(1)
	if rows.size() > 1 and species(species_id).get("rarity") == "legendary":
		return _no_sale("Sell legendary fish one at a time.")
	if rows.is_empty():
		return _no_sale("You do not have that fish." if fish_id != "" else "You have no spare fish of that kind.")  # [PLACEHOLDER]
	var hold: String = sale_hold(gs, fish_id)
	if hold != "":
		return _no_sale(hold)
	var before: int = int(sold_today(gs, player).get(sold_key(species_id), 0))
	var order: String = todays_order(gs, player)
	var at_rick: bool = rick_buys(gs, player)
	var total: int = 0
	var sold: Array = []
	for row: Dictionary in rows:
		total += price(species_id, int(row["value"]), before + sold.size(), order, at_rick)
		sold.append(row["id"])
	return { "ok": true, "reason": "", "credits": total, "sold": sold }


static func _no_sale(reason: String) -> Dictionary:
	return { "ok": false, "reason": reason, "credits": 0, "sold": [] }


## Host: sells from `player`'s own bag what quote() priced, if that is the `expected` number of
## fish. Pays no XP, so selling can't be farmed.
static func sell(gs: Node, player: String, species_id: String, fish_id: String, expected: int) -> Dictionary:
	var deal: Dictionary = quote(gs, player, species_id, fish_id)
	if not bool(deal["ok"]):
		return deal
	if (deal["sold"] as Array).size() != expected:
		return _no_sale("Your fish bag changed. Look again before you sell.")  # [PLACEHOLDER]
	return pay(gs, player, deal)


static func pay(gs: Node, player: String, deal: Dictionary) -> Dictionary:
	apply_sale(gs, player, deal)
	if not deal.get("dish", false):
		gs._count_quest_action(player, "sell_fish")
	gs.add_credits(int(deal["credits"]))
	gs.fish_market_changed.emit()
	return deal


## Guest: takes the sold fish out of its own copy. A fish the host's farm already took out
## came with its count, so it is not counted twice.
static func apply_sale(gs: Node, player: String, deal: Dictionary) -> void:
	if not bool(deal.get("ok", false)) or not deal.get("sold") is Array:
		return
	if deal.has("day") and int(deal.day) != GameClock.get_day_index():
		return
	if deal.get("dish", false):
		Cooking.apply_dish_sale(gs, player, deal)
		return
	if deal.get("plate", false):
		open_market(gs).get_or_add("plate", {})[player] = deal.kind
	for id: Variant in deal["sold"]:
		var fish: Dictionary = take_fish(gs, player, str(id))
		if not fish.is_empty():
			_note_sold(gs, player, str(fish["species"]))


## Odile counts every release, even those before the player met her.
static func pucker_catches(gs: Node, player: String) -> int:
	var total: int = 0
	for id: StringName in page_ids("pucker"):
		if species(String(id)).get("release", false):
			total += int(log_entry(gs, player, String(id)).get("count", 0))
	return total


## How many West River fish `player` has landed, of every kind.
static func river_catches(gs: Node, player: String) -> int:
	var total: int = 0
	for id: StringName in species_ids() + page_ids("fry"):
		if WEST_RIVER in (species(String(id)).get("spots", []) as Array):
			total += int(log_entry(gs, player, String(id)).get("count", 0))
	return total


## What the log says of a kind not found yet: "???", or when it bites if it is one of the river's
## seasonal kinds, within the player's level, and they have landed enough river fish to wonder.
static func _unknown_text(species_id: String, level: int, landed: int) -> String:
	var rec: Dictionary = species(species_id)
	var seasonal: bool = bool(rec.get("storm", false)) or not (rec.get("seasons", []) as Array).is_empty()
	if not seasonal or landed < int(DataManager.get_number(TABLE, "river/hint_after", 10.0)) or level < level_needed(species_id, WEST_RIVER):
		return "???"
	return "something in the West River bites only %s" % when_text(species_id)  # [PLACEHOLDER]


## Log rows for the panel, in data order: { id, known, name, text }. Unknown ones read "???".
static func log_lines(gs: Node, player: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var level: int = gs.skill_level(SKILL, player)
	var landed: int = river_catches(gs, player)
	for id: StringName in species_ids():
		var entry: Dictionary = log_entry(gs, player, String(id))
		if entry.is_empty():
			out.append({ "id": String(id), "known": false, "name": "???", "text": _unknown_text(String(id), level, landed) })
			continue
		var bites: String = when_text(String(id))
		if FORD_POOL in species(id).spots:
			bites += (", " if bites != "" else "") + spot_name(FORD_POOL)
		out.append({
			"id": String(id), "known": true, "name": str(species(String(id)).get("name", id)),
			"text": "caught %s  best %s cm  %s kg  %s stars%s" % [
				SP811.integer(int(entry["count"])), SP811.number(float(entry["best_cm"]), 1),
				SP811.number(float(entry["best_kg"]), 2), SP811.integer(int(entry["best_stars"])),
				"  bites " + bites if bites != "" else ""],
		})
	return out


# --- Save check -------------------------------------------------------------------

static func _is_count(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value) >= 0.0 and float(value) <= MOST_COUNT


## Why the saved `poles` can't be used by the host and these `guests`, or "".
static func poles_problem(poles: Variant, guests: Array) -> String:
	if not poles is Dictionary or poles.size() > GameState.MAX_KNOWN_GUESTS + 1:
		return "Invalid fishing pole list."
	for owner: Variant in poles:
		if not owner is String or (owner != GameState.HOST_PLAYER_ID and owner not in guests) \
				or not _valid_pole(poles[owner]):
			return "Invalid fishing pole."
	return ""


static func _valid_pole(pole: Variant) -> bool:
	if not pole is Dictionary or not pole.get("kind") is String:
		return false
	if pole == {"kind": "spare"}:
		return true
	var parts: Variant = pole.get("parts")
	if not parts is Dictionary or parts.is_empty() or parts.size() > PARTS.size():
		return false
	for part: Variant in parts:
		var score: Variant = parts[part]
		if not part is String or part not in PARTS or not (score is int or score is float) \
				or not is_finite(score) or score < 0 or score > 100 or score != int(score):
			return false
	if parts.size() < PARTS.size():
		return pole.kind == "spare" and pole.size() == 2
	return pole.kind == "own" and pole.size() == 3 and pole.get("color") is String and PAINT.has(pole.color)


## Why a saved farm's fish_log / fish_bags / fish_market are unusable, or "".
static func saved_problem(data: Dictionary) -> String:
	var log_of: Variant = data.get("fish_log", {})
	if not log_of is Dictionary:
		return "fish_log must be a dictionary"
	for player: Variant in (log_of as Dictionary):
		if not player is String or not (log_of[player] is Dictionary):
			return "fish_log has a bad player entry"
		for id: Variant in (log_of[player] as Dictionary):
			var entry: Variant = (log_of[player] as Dictionary)[id]
			if not id is String or not entry is Dictionary or species(id).is_empty():
				return "fish_log has a bad species entry"
			for key: String in ["count", "best_cm", "best_kg", "best_stars"]:
				var value: Variant = (entry as Dictionary).get(key)
				if not (value is int or value is float) or not is_finite(float(value)) or float(value) < 0.0 or float(value) > MOST_COUNT:
					return "fish_log has a bad %s" % key
			if float((entry as Dictionary)["best_stars"]) > float(MAX_STARS):
				return "fish_log has a bad best_stars"
	var bags: Variant = data.get("fish_bags", {})
	if not bags is Dictionary:
		return "fish_bags must be a dictionary"
	var next_id: Variant = data.get("fish_next_id", 0)
	if not (next_id is int or next_id is float) or float(next_id) < 0.0 or float(next_id) > MOST_COUNT:
		return "fish_next_id is not a count"
	var seen: Dictionary = {}
	for player: Variant in (bags as Dictionary):
		if not player is String or not (bags[player] is Dictionary):
			return "fish_bags has a bad player entry"
		for id: Variant in (bags[player] as Dictionary):
			var list: Variant = (bags[player] as Dictionary)[id]
			if not id is String or species(id).is_empty() or not list is Array or (list as Array).size() > SAVED_PER_KIND:
				return "fish_bags has a bad species entry"
			if id in RELEASED:
				return "fish_bags has a released fish"
			for fish: Variant in list as Array:
				if not fish is Array or (fish as Array).size() != 4:
					return "fish_bags has a bad fish"
				for n: Variant in fish as Array:
					if not (n is int or n is float) or not is_finite(float(n)) or float(n) < 0.0 or float(n) > MOST_COUNT:
						return "fish_bags has a bad number"
				if float(fish[2]) > float(MAX_STARS) or float(fish[3]) < 1.0 or float(fish[3]) > float(next_id):
					return "fish_bags has a bad star count or fish id"
				if seen.has(int(fish[3])):
					return "fish_bags has a repeated fish id"
				seen[int(fish[3])] = true
	var market: Variant = data.get("fish_market", {})
	if not market is Dictionary:
		return "fish_market must be a dictionary"
	# Empty before the first sale; after it, both the day and its sales.
	if not (market as Dictionary).is_empty() and (not _is_count((market as Dictionary).get("day")) or not (market as Dictionary).get("sold") is Dictionary):
		return "fish_market is not a day's sales"
	for player: Variant in (market as Dictionary).get("sold", {}):
		var mine: Variant = market["sold"][player]
		if not player is String or not mine is Dictionary:
			return "fish_market has a bad player entry"
		for id: Variant in mine:
			if not id is String or not _is_count(mine[id]):
				return "fish_market has a bad count"
	var dishes: Variant = market.get("dishes", {})
	if Cooking.dishes_problem(dishes) != "":
		return "fish_market has bad dishes"
	for counts: Dictionary in dishes.values():
		if counts.size() > Cooking.dish_limit() or Cooking.dish_count(counts) > Cooking.dish_limit():
			return "fish_market has too many dishes"
		for id: String in counts:
			if Cooking.recipe(id).is_empty() or counts[id] < 1:
				return "fish_market has a bad dish"
	var plates: Variant = market.get("plate", {})
	if not plates is Dictionary or plates.size() > Cooking.MAX_PLAYERS_SAVED:
		return "fish_market has bad plates"
	for player: Variant in plates:
		if not player is String or not plates[player] is String or species(plates[player]).get("rarity") not in ["common", "uncommon"]:
			return "fish_market has a bad plate"
	var tired: Variant = data.get("fish_tired", {})
	if not tired is Dictionary:
		return "fish_tired must be a dictionary"
	if not (tired as Dictionary).is_empty() and (tired.size() != 2 or not _is_count(tired.get("day")) \
			or float(tired.day) != floorf(float(tired.day)) or not tired.get("landed") is Dictionary):
		return "fish_tired is not a day's catch"
	var keys: Array[StringName] = spot_ids()
	keys.append(&"west_river_lake")
	keys.append(StringName(ORDER_COUNT))
	var landed: Dictionary = tired.get("landed", {})
	if landed.size() > GameState.MAX_KNOWN_GUESTS + 1:
		return "fish_tired has too many players"
	for player: Variant in landed:
		var mine: Variant = landed[player]
		if not player is String or not mine is Dictionary or mine.size() > keys.size():
			return "fish_tired has a bad player entry"
		for id: Variant in mine:
			if not id is String or id not in keys or not _is_count(mine[id]) or float(mine[id]) != floorf(float(mine[id])):
				return "fish_tired has a bad count"
	var paid: Variant = data.get("fish_paid", {})
	if not paid is Dictionary:
		return "fish_paid must be a dictionary"
	for player: Variant in (paid as Dictionary):
		if not player is String or not (paid[player] is Dictionary):
			return "fish_paid has a bad player entry"
		for key: Variant in paid[player]:
			if key is String and key.begins_with("mine_"):
				if not MiningBar.NOTES.has(key.trim_prefix("mine_")) or not is_same(paid[player][key], true):
					return "Invalid deposit note."
			if key is String and (key.begins_with("note_") or key.begins_with("read_")):
				var index: int = int(key.substr(5))
				if index < 0 or index >= NOTES.size() or str(index) != key.substr(5) or not is_same(paid[player][key], true):
					return "Invalid bottle note."
		for key: String in ["deep_seen", "fish_deep_complete"]:
			if paid[player].has(key) and not is_same(paid[player][key], true):
				return "fish_paid has a bad deep water entry"
	return ""
