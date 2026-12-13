class_name Fishing
extends RefCounted
## Slice 326 fishing, just for fun (no leaderboards). Static catch rolls, grading,
## value, the per-player fish bag and catch log. All numbers are [PLACEHOLDER]s in
## data/fish.json and here. Functions that touch a player take `gs` (the GameState
## node) so tests can use their own instance.
##
## Real play rolls with a fresh RandomNumberGenerator; tests pass a seeded one.

const TABLE: StringName = &"fish"
const SKILL: String = "fishing"
const MAX_STARS: int = 10
## Most fish of one species kept in a bag; past this the worst one is dropped.
const BAG_CAP: int = 40
## Quality counts this much of the grade; size position counts the rest.
const QUALITY_WEIGHT: float = 0.4
const STAR_STEP: float = 0.06

## Where each crawl's pool is: area id -> [spot id, floor cell]. WalkArea reads this.
const AREA_SPOT_CELLS: Dictionary = {
	"aquifer_crawl": ["aquifer_pool", Vector2i(4, 3)],
	"ice_crawl": ["ice_hole", Vector2i(4, 5)],
	"lava_crawl": ["lava_pool", Vector2i(4, 7)],
	"mine_crawl": ["cave_pool", Vector2i(3, 5)],
}


# --- Data ---------------------------------------------------------------------

static func species_ids() -> Array[StringName]:
	return DataManager.get_ids(TABLE, "species")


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


## Species that can be caught at `spot_id` by someone at `level`.
static func eligible(spot_id: String, level: int) -> Array[String]:
	var out: Array[String] = []
	if level < int(spot(spot_id).get("min_level", 1)):
		return out
	for id: StringName in species_ids():
		var rec: Dictionary = species(String(id))
		if spot_id in (rec.get("spots", []) as Array) and level >= level_needed(String(id), spot_id):
			out.append(String(id))
	return out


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


## Rarity-weighted pick among the eligible species; "" if none.
static func pick_species(spot_id: String, level: int, rng: RandomNumberGenerator) -> String:
	var ids: Array[String] = eligible(spot_id, level)
	if ids.is_empty():
		return ""
	var total: float = 0.0
	for id: String in ids:
		total += rarity_weight(str(species(id).get("rarity", "common")))
	var roll: float = rng.randf() * total
	for id: String in ids:
		roll -= rarity_weight(str(species(id).get("rarity", "common")))
		if roll <= 0.0:
			return id
	return ids[ids.size() - 1]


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
static func value_of(species_id: String, size_pos: float, stars: int) -> int:
	var base: float = float(species(species_id).get("value", 1))
	return maxi(1, roundi(base * size_factor(size_pos) * star_multiplier(stars)))


## Where a length falls in the species' range, 0..1.
static func size_pos_of(species_id: String, length_cm: float) -> float:
	var span: Array = species(species_id).get("length_cm", [1, 2])
	var low: float = float(span[0])
	var high: float = float(span[1])
	return 0.5 if high <= low else clampf((length_cm - low) / (high - low), 0.0, 1.0)


## One catch: { species, length_cm, weight_kg, size_pos, stars, value, quality }.
static func roll_catch(species_id: String, quality: float, level: int, rng: RandomNumberGenerator) -> Dictionary:
	var rec: Dictionary = species(species_id)
	if rec.is_empty():
		return {}
	var span: Array = rec.get("length_cm", [1, 2])
	var size_pos: float = roll_size(level, rng)
	var length: float = snappedf(lerpf(float(span[0]), float(span[1]), size_pos), 0.1)
	var weight: float = snappedf(length * float(rec.get("weight_per_cm", 0.01)) * rng.randf_range(0.85, 1.15), 0.001)
	var stars: int = grade_stars(size_pos, quality)
	return {
		"species": species_id, "length_cm": length, "weight_kg": weight, "size_pos": size_pos,
		"stars": stars, "value": value_of(species_id, size_pos, stars), "quality": clampf(quality, 0.0, 1.0),
	}


# --- Host: bite and reel ---------------------------------------------------------

## Host: a bite for `player` at `spot_id`.
static func bite(gs: Node, player: String, spot_id: String) -> Dictionary:
	var level: int = gs.skill_level(SKILL, player)
	var why: String = gate_reason(spot_id, level)
	if why != "":
		return { "ok": false, "reason": why }
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var id: String = pick_species(spot_id, level, rng)
	if id == "":
		return { "ok": false, "reason": "Nothing bites here yet." }
	var rec: Dictionary = species(id)
	return { "ok": true, "spot": spot_id, "species": id, "name": str(rec.get("name", id)),
		"difficulty": float(rec.get("difficulty", 0.5)), "level": level }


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
	var level: int = gs.skill_level(SKILL, player)
	var got: Dictionary = roll_catch(str(the_bite["species"]), clampf(float(quality_pm) / 1000.0, 0.0, 1.0), level, roller)
	if got.is_empty():
		return { "ok": false, "reason": "Nothing on the line." }
	var spot_id: String = str(the_bite.get("spot", ""))
	var is_new: bool = record_catch(gs, player, got)
	var sources: Array[String] = xp_sources_for(gs, player, got, spot_id, is_new)
	var xp: int = 0
	for source: String in sources:
		var amount: int = int(DataManager.get_record(&"skills", StringName(source), "xp_sources").get("xp", 0))
		xp += amount
		gs.add_skill_xp(player, SKILL, amount, source)
	got["ok"] = true
	got["new"] = is_new
	got["xp"] = xp
	got["spot"] = spot_id
	got["name"] = str(species(str(got["species"])).get("name", got["species"]))
	return got


## The xp_sources a catch earns (only ones that exist in skills.json). Call after record_catch.
static func xp_sources_for(gs: Node, player: String, got: Dictionary, spot_id: String, is_new: bool) -> Array[String]:
	var wanted: Array[String] = [str(spot(spot_id).get("xp_source", ""))]
	var id: String = str(got["species"])
	var rarity: String = str(species(id).get("rarity", "common"))
	if rarity != "common":
		wanted.append("fish_" + rarity)
	if rarity == "rare":
		wanted.append("fish_rare_" + spot_id)
	if rarity == "legendary":
		wanted.append("fish_legend_" + id)
		if int(got["stars"]) >= 9:
			wanted.append("fish_legend_grade")
	if is_new:
		wanted.append("fish_new_species")
	if int(got["stars"]) >= 8:
		wanted.append("fish_top_grade")
	if int(got["stars"]) >= MAX_STARS:
		wanted.append("fish_ten_star")
	if float(got.get("quality", 0.0)) >= 0.9:
		wanted.append("fish_perfect_reel")
	if float(got["size_pos"]) >= 0.9:
		wanted.append("fish_big_one")
	if float(got["size_pos"]) >= 0.98:
		wanted.append("fish_record_size")
	if is_new:
		var found: int = species_found(gs, player)
		var total: int = species_ids().size()
		if found == 20:
			wanted.append("fish_log_half")
		if found == 30:
			wanted.append("fish_log_most")
		if found == total:
			wanted.append("fish_log_complete")
		if legendaries_found(gs, player) == legendary_ids().size() and rarity == "legendary":
			wanted.append("fish_grand_slam")
	var out: Array[String] = []
	for source: String in wanted:
		if source != "" and not DataManager.get_record(&"skills", StringName(source), "xp_sources").is_empty():
			out.append(source)
	return out


# --- Bag, log, selling ------------------------------------------------------------
# HOOKS: cooking (slice 330) reads fish_items/take_fish to turn a fish into a dish;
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


static func species_found(gs: Node, player: String) -> int:
	return (gs.fish_log.get(player, {}) as Dictionary).size()


static func legendaries_found(gs: Node, player: String) -> int:
	var n: int = 0
	for id: String in legendary_ids():
		if not log_entry(gs, player, id).is_empty():
			n += 1
	return n


## Adds a catch to the player's bag and log. Returns true if the species is new to them.
static func record_catch(gs: Node, player: String, got: Dictionary) -> bool:
	var id: String = str(got["species"])
	var log_of: Dictionary = _log_of(gs, player)
	var is_new: bool = not log_of.has(id)
	var entry: Dictionary = log_of.get_or_add(id, { "count": 0, "best_cm": 0.0, "best_kg": 0.0, "best_stars": 0 })
	entry["count"] = int(entry["count"]) + 1
	entry["best_cm"] = maxf(float(entry["best_cm"]), float(got["length_cm"]))
	entry["best_kg"] = maxf(float(entry["best_kg"]), float(got["weight_kg"]))
	entry["best_stars"] = maxi(int(entry["best_stars"]), int(got["stars"]))
	var bag: Array = ((gs.fish_bags.get_or_add(player, {}) as Dictionary).get_or_add(id, []) as Array)
	bag.append([float(got["length_cm"]), float(got["weight_kg"]), int(got["stars"])])
	if bag.size() > BAG_CAP:
		var worst: int = 0
		for i: int in bag.size():
			if _fish_rank(bag[i]) < _fish_rank(bag[worst]):
				worst = i
		bag.remove_at(worst)
	return is_new


static func _fish_rank(fish: Array) -> float:
	return float(fish[2]) * 10000.0 + float(fish[0])


## The player's fish, one row per fish, best first: { id, species, name, length_cm, weight_kg, stars, value }.
## A fish's id is "species:index" and is what take_fish takes.
static func fish_items(gs: Node, player: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var bags: Dictionary = gs.fish_bags.get(player, {})
	for species_id: String in bags:
		var bag: Array = bags[species_id]
		for i: int in bag.size():
			var fish: Array = bag[i]
			out.append({
				"id": "%s:%d" % [species_id, i], "species": species_id,
				"name": str(species(species_id).get("name", species_id)),
				"length_cm": float(fish[0]), "weight_kg": float(fish[1]), "stars": int(fish[2]),
				"value": fish_value(species_id, float(fish[0]), int(fish[2])),
			})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["value"]) > int(b["value"]))
	return out


## Removes the fish `id` (from fish_items) from the bag and returns it ({} if absent).
static func take_fish(gs: Node, player: String, id: String) -> Dictionary:
	var parts: PackedStringArray = id.split(":")
	if parts.size() != 2 or not parts[1].is_valid_int():
		return {}
	var bag: Array = (gs.fish_bags.get(player, {}) as Dictionary).get(parts[0], [])
	var index: int = int(parts[1])
	if index < 0 or index >= bag.size():
		return {}
	var fish: Array = bag[index]
	bag.remove_at(index)
	return {
		"species": parts[0], "length_cm": float(fish[0]), "weight_kg": float(fish[1]), "stars": int(fish[2]),
		"value": fish_value(parts[0], float(fish[0]), int(fish[2])),
	}


## Sell value of a kept fish from its length and stars.
static func fish_value(species_id: String, length_cm: float, stars: int) -> int:
	return value_of(species_id, size_pos_of(species_id, length_cm), stars)


static func bag_value(gs: Node, player: String) -> int:
	var total: int = 0
	for fish: Dictionary in fish_items(gs, player):
		total += int(fish["value"])
	return total


## Log rows for the panel, in data order: { id, known, name, text }. Unknown ones read "???".
static func log_lines(gs: Node, player: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: StringName in species_ids():
		var entry: Dictionary = log_entry(gs, player, String(id))
		if entry.is_empty():
			out.append({ "id": String(id), "known": false, "name": "???", "text": "???" })
			continue
		out.append({
			"id": String(id), "known": true, "name": str(species(String(id)).get("name", id)),
			"text": "caught %s  best %s cm  %s kg  %s stars" % [
				SP811.integer(int(entry["count"])), SP811.number(float(entry["best_cm"]), 1),
				SP811.number(float(entry["best_kg"]), 2), SP811.integer(int(entry["best_stars"]))],
		})
	return out


# --- Save check -------------------------------------------------------------------

## Why a saved farm's fish_log / fish_bags are unusable, or "".
static func saved_problem(data: Dictionary) -> String:
	var log_of: Variant = data.get("fish_log", {})
	if not log_of is Dictionary:
		return "fish_log must be a dictionary"
	for player: Variant in (log_of as Dictionary):
		if not player is String or not (log_of[player] is Dictionary):
			return "fish_log has a bad player entry"
		for id: Variant in (log_of[player] as Dictionary):
			var entry: Variant = (log_of[player] as Dictionary)[id]
			if not id is String or not entry is Dictionary:
				return "fish_log has a bad species entry"
			for key: String in ["count", "best_cm", "best_kg", "best_stars"]:
				var value: Variant = (entry as Dictionary).get(key)
				if not (value is int or value is float) or not is_finite(float(value)) or float(value) < 0.0:
					return "fish_log has a bad %s" % key
	var bags: Variant = data.get("fish_bags", {})
	if not bags is Dictionary:
		return "fish_bags must be a dictionary"
	for player: Variant in (bags as Dictionary):
		if not player is String or not (bags[player] is Dictionary):
			return "fish_bags has a bad player entry"
		for id: Variant in (bags[player] as Dictionary):
			var list: Variant = (bags[player] as Dictionary)[id]
			if not id is String or not list is Array or (list as Array).size() > BAG_CAP:
				return "fish_bags has a bad species entry"
			for fish: Variant in list as Array:
				if not fish is Array or (fish as Array).size() != 3:
					return "fish_bags has a bad fish"
				for n: Variant in fish as Array:
					if not (n is int or n is float) or not is_finite(float(n)) or float(n) < 0.0:
						return "fish_bags has a bad number"
	return ""
