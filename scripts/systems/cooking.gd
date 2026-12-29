class_name Cooking
extends RefCounted
## Slice 330: the Cooking skill's recipes. Pure and static: data/recipes.json and
## data/ingredients.json in, the farm (GameState or a test's copy of it) as an argument.
## A dish is cooked from exactly the recipe's ingredients (no extras: what you put in is
## what the recipe wants, so an experiment either is a recipe or it is not).
## Every number and text is a [PLACEHOLDER].

const RECIPES_PATH: String = "res://data/recipes.json"
const INGREDIENTS_PATH: String = "res://data/ingredients.json"
const SKILL: String = "cooking"
## An experiment holds at most this many ingredients (a recipe may use fewer).
const MAX_PICKS: int = 8
## A save holds no more players' books or dishes than this. Every friend the farm knows can have
## one, and an older save may still hold some of friends it has forgotten.
const MAX_PLAYERS_SAVED: int = GameState.MAX_KNOWN_GUESTS * 2
const FAIL_SOURCE: String = "cook_fail"
const EXPERIMENT_SOURCE: String = "cook_experiment"
const CARD_SOURCE: String = "cook_card"
const TOPPING_SOURCE: String = "cook_topping"
const FISH_TAG: String = "fish_any"
## Quest counter for any dish or pot that used a fish, whatever XP its recipe pays.
const FISH_USED: String = "fish_in_pot"
## What a failed experiment is called [PLACEHOLDER].
const FAIL_DISHES: Array[String] = [
	"Suspicious Slurry", "Regret Casserole", "Beige Surprise", "Dust Pudding", "Gravity Gruel",
	"Mystery Mush", "Questionable Crumble", "Out-of-Tolerance Stew", "Unspecified Paste", "Burnt Optimism"]

static var _loaded: bool = false
static var _tiers: Dictionary = {}
static var _recipes: Dictionary = {}
static var _order: Array[String] = []
static var _ingredients: Dictionary = {}
## Tests only: a stand-in for the Fishing script.
static var fishing_override: Script = null


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(RECIPES_PATH))
	if raw is Dictionary:
		_tiers = (raw as Dictionary).get("tiers", {})
		for item: Variant in (raw as Dictionary).get("recipes", []):
			var entry: Dictionary = (item as Dictionary).duplicate(true)
			var tier: Dictionary = _tiers.get(str(entry.get("tier", "")), {})
			entry["source"] = str(tier.get("source", "cook_basic"))
			entry["xp"] = int(tier.get("xp", 0))
			var buff: Dictionary = entry.get("buff", {})
			buff["magnitude"] = float(tier.get("magnitude", 0.04))
			buff["duration_s"] = float(tier.get("duration_s", 120))
			entry["buff"] = buff
			_recipes[str(entry["id"])] = entry
			_order.append(str(entry["id"]))
	var ing: Variant = JSON.parse_string(FileAccess.get_file_as_string(INGREDIENTS_PATH))
	if ing is Dictionary:
		for item: Variant in (ing as Dictionary).get("ingredients", []):
			_ingredients[str((item as Dictionary)["id"])] = item


static func recipe_ids() -> Array[String]:
	_load()
	return _order


## The recipe with its tier's xp, source and buff numbers filled in, or {}.
static func recipe(id: String) -> Dictionary:
	_load()
	return _recipes.get(id, {})


static func ingredient(id: String) -> Dictionary:
	_load()
	return _ingredients.get(id, {})


## Every ingredient the player holds at least one of, for the experiment bench: the data's
## ingredients (the fish tag aside) and each kind of fish in the catch.
static func held_ingredients(farm: Node, pid: String) -> Array[String]:
	_load()
	var out: Array[String] = []
	for id: String in _ingredients:
		if id != FISH_TAG and (have(farm, pid, id) > 0 or owed(farm, id) > 0):
			out.append(id)
	for fish_id: String in fish_ingredients(pid):
		if not out.has(fish_id):
			out.append(fish_id)
	return out


static func ingredient_name(id: String) -> String:
	var found: Dictionary = ingredient(id)
	if not found.is_empty():
		return str(found["name"])
	return id.trim_prefix("fish_").replace("_", " ").capitalize() if id.begins_with("fish_") else id.replace("_", " ").capitalize()


static func is_fish(id: String) -> bool:
	return id.begins_with("fish_")


## True when ingredient `id` can fill the recipe slot `slot`.
static func fits(slot: String, id: String) -> bool:
	return slot == id or (slot == FISH_TAG and is_fish(id))


## A recipe's slots, one entry per unit: { a: 2, b: 1 } -> [a, a, b].
static func slots(r: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var wanted: Dictionary = r.get("ingredients", {})
	for id: Variant in wanted:
		for n: int in int(wanted[id]):
			out.append(str(id))
	return out


static func _assign(open_slots: Array[String], ids: Array) -> bool:
	if open_slots.is_empty():
		return ids.is_empty()
	if open_slots.size() != ids.size():
		return false
	var slot: String = open_slots[0]
	var rest: Array[String] = open_slots.slice(1)
	for index: int in ids.size():
		if fits(slot, str(ids[index])):
			var left: Array = ids.duplicate()
			left.remove_at(index)
			if _assign(rest, left):
				return true
	return false


## The recipe an ingredient multiset (a list of ids, any order) makes, or {}.
static func resolve(ids: Array) -> Dictionary:
	_load()
	if ids.is_empty() or ids.size() > MAX_PICKS:
		return {}
	for id: String in _order:
		var r: Dictionary = _recipes[id]
		var open_slots: Array[String] = slots(r)
		# Plain slots first: a fish tag must not take what a named slot needs.
		open_slots.sort_custom(func(a: String, b: String) -> bool: return a != FISH_TAG and b == FISH_TAG)
		if _assign(open_slots, ids):
			return r
	return {}


# --- What a player knows and holds ------------------------------------------------

static func level(farm: Node, pid: String) -> int:
	return farm.skill_level(SKILL, pid)


## True when `pid` can cook `id`: a start recipe once the level allows it, or one learned (a card, an experiment, a quest).
static func is_known(farm: Node, pid: String, id: String) -> bool:
	var r: Dictionary = recipe(id)
	if r.is_empty():
		return false
	if (farm.recipes_known.get(pid, {}) as Dictionary).has(id):
		return true
	return str(r["how_learned"]) == "start" and level(farm, pid) >= int(r["min_level"])


## The recipes a cache's reward teaches. A card comes as "recipes" or, in the colony ruin, as
## an item ("recipe_card_<recipe id>").
static func reward_recipes(reward: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for id: Variant in reward.get("recipes", []):
		out.append(str(id))
	for item_id: Variant in reward.get("items", {}):
		if str(item_id).begins_with(GameState.RECIPE_CARD_PREFIX):
			out.append(str(item_id).trim_prefix(GameState.RECIPE_CARD_PREFIX))
	return out


## The recipe cards in every cache this farm has opened, from its saved walk areas. An area or
## a cache this build no longer has is skipped.
static func found_recipes(farm: Node) -> Array[String]:
	var out: Array[String] = []
	for area_id: String in farm.walk_areas:
		var area: WalkArea = WalkArea.get_area(area_id)
		if area == null:
			continue
		for cache_id: Variant in (farm.walk_areas[area_id] as Dictionary).get("looted", []):
			for id: String in reward_recipes(area.cache_in(str(cache_id)).get("reward", {})):
				if not id in out:
					out.append(id)
	return out


## Everybody on the farm reads the same phone, so the line has to be true for all of them [PLACEHOLDER].
static func caught_up_line(count: int) -> String:
	return "COOKBOOK: %s %s this farm found earlier, now shared with the friend who just came in." % [
		SP811.integer(count), "recipe" if count == 1 else "recipes"]


## "known", "locked" (known or start-recipe, but the level is short) or "unknown".
static func status(farm: Node, pid: String, id: String) -> String:
	var r: Dictionary = recipe(id)
	if r.is_empty():
		return "unknown"
	var learned: bool = (farm.recipes_known.get(pid, {}) as Dictionary).has(id) or str(r["how_learned"]) == "start"
	if not learned:
		return "unknown"
	return "known" if level(farm, pid) >= int(r["min_level"]) else "locked"


static func cooked_count(farm: Node, pid: String, id: String) -> int:
	return int((farm.recipes_known.get(pid, {}) as Dictionary).get(id, 0))


## The fishing hook. Slice 326's Fishing class does not exist until it merges: then its
## static hook_ids(player) (an Array of species ids, or a Dictionary id -> count) and
## hook_take(player, id) are called. Nothing here depends on it being there.
static func fishing_script() -> Script:
	if fishing_override != null:
		return fishing_override
	for entry: Dictionary in ProjectSettings.get_global_class_list():
		if str(entry.get("class", "")) == "Fishing" and ResourceLoader.exists(str(entry.get("path", ""))):
			return load(str(entry["path"])) as Script
	return null


## The fish ids exactly as Fishing.fish_items gave them, one per fish.
static func _raw_fish(pid: String) -> Array[String]:
	var out: Array[String] = []
	var script: Script = fishing_script()
	if script == null or not script.has_method(&"hook_ids"):
		return out
	var held: Variant = script.call(&"hook_ids", pid)
	if held is Dictionary:
		for id: Variant in held:
			for n: int in int(held[id]):
				out.append(str(id))
	elif held is Array:
		for id: Variant in held:
			out.append(str(id))
	return out


static func _fish_ingredient_id(raw: String) -> String:
	return raw if is_fish(raw) else "fish_" + raw


## Every fish the player holds, one id per fish (empty without the fishing slice).
static func fish_ingredients(pid: String) -> Array[String]:
	var out: Array[String] = []
	for raw: String in _raw_fish(pid):
		out.append(_fish_ingredient_id(raw))
	return out


## Takes one fish out of the player's catch; false when there is no fishing slice or no such fish.
## The id Fishing gets is the one it listed (fish_ingredients adds a "fish_" prefix only when missing).
static func take_fish(pid: String, id: String) -> bool:
	var script: Script = fishing_script()
	if script == null or not script.has_method(&"hook_take") or id == FISH_TAG:
		return false
	for raw: String in _raw_fish(pid):
		if _fish_ingredient_id(raw) == id:
			return bool(script.call(&"hook_take", pid, raw))
	return false


## How many of ingredient `id` the player can use now.
static func have(farm: Node, pid: String, id: String) -> int:
	var src: String = str(ingredient(id).get("source", ""))
	if id == FISH_TAG:
		return fish_ingredients(pid).size()
	if is_fish(id):
		return fish_ingredients(pid).count(id)
	if src == "crop":
		var n: int = 0
		for entry: Dictionary in farm.harvest_bin:
			if str(entry.get("crop_id", "")) == id and int(entry.get("advance", 0)) <= 0:
				n += 1
		return n
	return int(farm.walk_collectibles.get(id, 0))


## How many of crop `id` in the bin still owe Lin for their seed, so cannot be cooked.
static func owed(farm: Node, id: String) -> int:
	var n: int = 0
	for entry: Dictionary in farm.harvest_bin:
		if str(entry.get("crop_id", "")) == id and int(entry.get("advance", 0)) > 0:
			n += 1
	return n


static func _owed_line(farm: Node, id: String) -> String:
	if owed(farm, id) == 0:
		return ""
	return " Some %s still owes Lin for seed. Sell it to Lin first." % ingredient_name(id)


## What the player would put in the pot for `r`: { concrete id: count }, or {} when something is short.
static func plan(farm: Node, pid: String, r: Dictionary) -> Dictionary:
	var picks: Dictionary = {}
	var fish: Array[String] = fish_ingredients(pid)
	fish.reverse()  # Fishing lists the best first: an any-fish slot takes the cheapest
	var wanted: Dictionary = r.get("ingredients", {})
	for id: Variant in wanted:
		var need: int = int(wanted[id])
		if str(id) == FISH_TAG:
			var taken: int = 0
			for fish_id: String in fish:
				if taken < need:
					picks[fish_id] = int(picks.get(fish_id, 0)) + 1
					taken += 1
			if taken < need:
				return {}
		elif have(farm, pid, str(id)) < need:
			return {}
		else:
			picks[str(id)] = need
	return picks


## "Needs 2 Dust Turnip, 1 Ice Salt" for what is short, "" when all is there.
static func shortage(farm: Node, pid: String, r: Dictionary) -> String:
	var bits: Array[String] = []
	var debts: String = ""
	var wanted: Dictionary = r.get("ingredients", {})
	for id: Variant in wanted:
		var short: int = int(wanted[id]) - have(farm, pid, str(id))
		if short > 0:
			bits.append("%d %s" % [short, ingredient_name(str(id))])
			debts += _owed_line(farm, str(id))
	return "" if bits.is_empty() else "Short of " + ", ".join(bits) + "." + debts


## Takes the picks out of the farm: crops from the harvest bin (out-of-spec ones first, they sell worst), the rest from the walk finds, fish from the catch.
## Fish go first, and if one cannot be taken the fish already taken are given back (when Fishing can
## take them back) and nothing else is touched. False then: the caller must refuse, with no dish.
static func consume(farm: Node, pid: String, picks: Dictionary) -> bool:
	var fish := fish_ingredients(pid)
	for id: Variant in picks:
		if is_fish(str(id)) and fish.count(str(id)) < int(picks[id]):
			return false
	var taken: Array[String] = []
	for id: Variant in picks:
		if not is_fish(str(id)):
			continue
		for n: int in int(picks[id]):
			var raw: String = ""
			for candidate: String in _raw_fish(pid):
				if _fish_ingredient_id(candidate) == str(id):
					raw = candidate
					break
			if raw != "" and take_fish(pid, str(id)):
				taken.append(raw)
				continue
			var script: Script = fishing_script()
			if script != null and script.has_method(&"give_fish"):
				for back: String in taken:
					script.call(&"give_fish", pid, back)
			return false
	for id: Variant in picks:
		var count: int = int(picks[id])
		var src: String = str(ingredient(str(id)).get("source", ""))
		if is_fish(str(id)):
			continue
		elif src == "crop":
			for n: int in count:
				var best: int = -1
				var worst: int = -1
				for index: int in farm.harvest_bin.size():
					var entry: Dictionary = farm.harvest_bin[index]
					# The one Lin pays least for goes first: square, then off spec, then picked under the Compliance Zone sign, then in spec.
					var bad: int = 3 if entry.get("square", false) else 2 if not bool(entry.get("in_spec", true)) else 1 if entry.get("zone", false) else 0
					if str(entry.get("crop_id", "")) == str(id) and int(entry.get("advance", 0)) <= 0 and bad > worst:
						best = index
						worst = bad
				if best >= 0:
					farm.harvest_bin.remove_at(best)
		else:
			var left: int = int(farm.walk_collectibles.get(str(id), 0)) - count
			if left > 0:
				farm.walk_collectibles[str(id)] = left
			else:
				farm.walk_collectibles.erase(str(id))
	if not taken.is_empty():
		farm._count_quest_action(pid, FISH_USED)
	return true


static func _uses_rare(picks: Dictionary) -> bool:
	for id: Variant in picks:
		if (ingredient(str(id)).get("tags", []) as Array).has("rare"):
			return true
	return false


static func _add_dish(farm: Node, pid: String, id: String) -> void:
	var held: Dictionary = farm.dishes_held.get_or_add(pid, {})
	held[id] = int(held.get(id, 0)) + 1


static func mastered(farm: Node, pid: String, id: String) -> bool:
	return cooked_count(farm, pid, id) >= 10 and level(farm, pid) >= int(recipe(id).min_level) + 10 \
		and not CookingBar.special(farm.world_seed, GameClock.get_day_index(), id)


static func _at_stove(farm: Node, pid: String) -> bool:
	return not FarmCommands.guest and pid != "" and pid in farm.players_present() and pid != GameState.MANAGER_ID and not farm.robots.has(pid) \
		and farm.place_of(pid) == ZonePresence.DOME and not farm._in_transit.has(pid)


## The number of the last turn at a stove. A new turn never gets an old number.
static var _ticket: int = 0


static func start(farm: Node, pid: String, id: String, mode: int) -> Dictionary:
	if not _at_stove(farm, pid):
		return {"ok": false, "text": "Use the kitchen in the dome."}
	if mode not in MinigameSettings.Mode.values() or status(farm, pid, id) != "known":
		return {"ok": false, "text": "That recipe is not ready yet."}
	var r: Dictionary = recipe(id)
	if plan(farm, pid, r).is_empty():
		return {"ok": false, "text": shortage(farm, pid, r)}
	var day: int = GameClock.get_day_index()
	var style: String = "special" if CookingBar.special(farm.world_seed, day, id) else CookingBar.choose(
		r, level(farm, pid), farm._chefs.get_or_add(pid, {}))
	_ticket += 1
	farm._cooking[pid] = {"id": id, "day": day, "mode": mode, "style": style, "started": Time.get_ticks_msec(), "ticket": _ticket}
	return {"ok": true, "style": style, "ticket": _ticket}


static func finish(farm: Node, pid: String, ticket: int, quality: int) -> Dictionary:
	var play: Dictionary = farm._cooking.get(pid, {})
	var expired: Dictionary = {"ok": false, "text": "That turn at the stove is over."}
	if play.is_empty() or play.ticket != ticket:
		return expired
	farm._cooking.erase(pid)
	if not _at_stove(farm, pid) or play.day != GameClock.get_day_index() or quality < 0 or quality > 1000:
		return expired
	if not play.style is String or not play.id is String or not play.mode is int \
			or not CookingBar.in_time(play.style, Time.get_ticks_msec() - play.started, play.mode):
		return expired
	if play.mode == MinigameSettings.Mode.OFF and quality != CookingBar.OFF_SCORE:
		return expired
	var special: bool = play.style == "special"
	if special != CookingBar.special(farm.world_seed, play.day, play.id):
		return expired
	return _serve(farm, pid, play.id, quality, special)


## Cooks a mastered `recipe_id` for `pid` in one press: takes the ingredients, adds a dish and pays XP.
## Every other dish goes through start and finish, also with the cooking games off.
## Returns { "ok": bool, "text": String, ... }.
static func cook(farm: Node, pid: String, recipe_id: String) -> Dictionary:
	if not _at_stove(farm, pid):
		return {"ok": false, "text": "Use the kitchen in the dome."}
	if status(farm, pid, recipe_id) == "known":
		if CookingBar.special(farm.world_seed, GameClock.get_day_index(), recipe_id):
			return {"ok": false, "text": "That is today's special order. Cook it by hand."}
		if not mastered(farm, pid, recipe_id):
			return {"ok": false, "text": "You have not mastered that dish yet. Cook it by hand."}
	var play: Dictionary = farm._cooking.get(pid, {})
	if not play.is_empty():
		if Time.get_ticks_msec() - play.started <= 10000:
			return {"ok": false, "text": "You already have a dish on the stove."}
		farm._cooking.erase(pid)
	return _serve(farm, pid, recipe_id, -1, false)


static func _serve(farm: Node, pid: String, recipe_id: String, quality: int, special: bool) -> Dictionary:
	var r: Dictionary = recipe(recipe_id)
	if r.is_empty():
		return { "ok": false, "text": "There is no such recipe." }
	match status(farm, pid, recipe_id):
		"unknown":
			return { "ok": false, "text": "You do not know that recipe yet." }
		"locked":
			return { "ok": false, "text": "Needs Cooking level %d." % int(r["min_level"]) }
	var picks: Dictionary = plan(farm, pid, r)
	if picks.is_empty():
		return { "ok": false, "text": shortage(farm, pid, r) if shortage(farm, pid, r) != "" else "You have no fish." }
	if not consume(farm, pid, picks):
		return { "ok": false, "text": "Could not take the fish out of your catch." }
	_add_dish(farm, pid, recipe_id)
	var stamp: String = "today:order:" + recipe_id
	var day: int = GameClock.get_day_index()
	var extra: bool = special and quality >= 700 and farm.action_count(stamp, pid) != day
	if extra:
		# Count the day like substrate beds. Only one cook counts toward quests.
		farm.action_counts.get_or_add(pid, {})[stamp] = {"count": day, "xp": 0}
		_add_dish(farm, pid, recipe_id)
	var xp: int = roundi(int(r["xp"]) * (1.1 if quality >= 850 else 1.0))
	farm.add_skill_xp(pid, SKILL, xp, str(r["source"]))
	var first: bool = cooked_count(farm, pid, recipe_id) == 0
	if first and str(r["how_learned"]) == "card":
		farm.add_skill_xp(pid, SKILL, source_xp(CARD_SOURCE), CARD_SOURCE)
		xp += source_xp(CARD_SOURCE)
	if _uses_rare(picks):
		farm.add_skill_xp(pid, SKILL, source_xp(TOPPING_SOURCE), TOPPING_SOURCE)
		xp += source_xp(TOPPING_SOURCE)
	var book: Dictionary = farm.recipes_known.get_or_add(pid, {})
	book[recipe_id] = int(book.get(recipe_id, 0)) + 1
	farm.cooking_changed.emit()
	farm.crops_changed.emit()
	var answer: Dictionary = {"ok": true, "text": "You cook %s." % str(r["name"]), "dish": recipe_id, "xp": xp}
	if quality >= 0:
		answer.celebrate = special or _uses_rare(picks)
		if extra:
			answer.text += " Two helpings!"
		elif special and quality < 700:
			answer.text += " One helping, still delicious."
		elif special:
			answer.text += " You already had today's extra helping."
		if quality >= 850:
			answer.text += " Great work! 10 % more XP."
		if first:
			answer.text += " Your first one!"
	return answer


## Tries `ids` (a list of ingredient ids, repeats for counts) at the experiment bench. A match
## with an undiscovered experiment recipe the level allows is discovered and cooked; anything
## else is a failure with a silly name, which uses the ingredients up and pays a little XP.
## Asking for a recipe you already know takes nothing.
static func experiment(farm: Node, pid: String, ids: Array) -> Dictionary:
	if not _at_stove(farm, pid):
		return { "ok": false, "result": "refused", "text": "Use the kitchen in the dome." }
	if ids.is_empty() or ids.size() > MAX_PICKS:
		return { "ok": false, "result": "refused", "text": "Pick between 1 and %d ingredients." % MAX_PICKS }
	var picks: Dictionary = {}
	for id: Variant in ids:
		var pick: String = str(id)
		if pick == FISH_TAG or (ingredient(pick).is_empty() and not is_fish(pick)):
			return { "ok": false, "result": "refused", "text": "That is not something you can cook with." }
		picks[pick] = int(picks.get(pick, 0)) + 1
	for id: Variant in picks:
		if have(farm, pid, str(id)) < int(picks[id]):
			return { "ok": false, "result": "refused", "text": "You do not have %d %s." % [int(picks[id]), ingredient_name(str(id))] + _owed_line(farm, str(id)) }
	var found: Dictionary = resolve(ids)
	if not found.is_empty() and is_known(farm, pid, str(found["id"])):
		return { "ok": false, "result": "known", "text": "That is %s: you already know it. Cook it from the COOK tab." % str(found["name"]) }
	if not found.is_empty():
		if level(farm, pid) < int(found["min_level"]):
			return { "ok": false, "result": "refused", "text": "That is a real recipe, but it needs Cooking level %d." % int(found["min_level"]) }
		if str(found["how_learned"]) == "quest":
			return { "ok": false, "result": "refused", "text": "That is a real recipe: you learn it from a quest." }
		if str(found["how_learned"]) not in ["experiment", "start"]:
			return { "ok": false, "result": "refused", "text": "That is a real recipe: you need the recipe card first." }
	if not consume(farm, pid, picks):
		return { "ok": false, "result": "refused", "text": "Could not take the fish out of your catch." }
	if not found.is_empty() and str(found["how_learned"]) == "experiment" and level(farm, pid) >= int(found["min_level"]):
		var book: Dictionary = farm.recipes_known.get_or_add(pid, {})
		book[str(found["id"])] = 1
		_add_dish(farm, pid, str(found["id"]))
		var xp: int = int(found["xp"]) + source_xp(EXPERIMENT_SOURCE)
		farm.add_skill_xp(pid, SKILL, int(found["xp"]), str(found["source"]))
		farm.add_skill_xp(pid, SKILL, source_xp(EXPERIMENT_SOURCE), EXPERIMENT_SOURCE)
		if _uses_rare(picks):
			farm.add_skill_xp(pid, SKILL, source_xp(TOPPING_SOURCE), TOPPING_SOURCE)
		farm.cooking_changed.emit()
		farm.crops_changed.emit()
		return { "ok": true, "result": "discovered", "dish": str(found["id"]), "xp": xp,
			"text": "It works! You have discovered %s." % str(found["name"]) }
	var failed: String = fail_name(ids)
	farm.add_skill_xp(pid, SKILL, source_xp(FAIL_SOURCE), FAIL_SOURCE)
	farm.cooking_changed.emit()
	farm.crops_changed.emit()
	return { "ok": true, "result": "failed", "name": failed, "xp": source_xp(FAIL_SOURCE),
		"text": "You made %s. Nobody will eat it." % failed }


## The XP an xp_sources entry pays (data/skills.json).
static func source_xp(source: String) -> int:
	return int(DataManager.get_record(&"skills", StringName(source), "xp_sources").get("xp", 0))


## The silly name a set of ingredients makes: the same set always makes the same dish.
static func fail_name(ids: Array) -> String:
	var sorted: Array[String] = []
	for id: Variant in ids:
		sorted.append(str(id))
	sorted.sort()
	return FAIL_DISHES[absi(",".join(sorted).hash()) % FAIL_DISHES.size()]


# --- Dishes ------------------------------------------------------------------------

## A held dish knows its recipe alone. Price a fish slot the same even for a prize catch.
static func dish_price(id: String, buyer: String, sold: int) -> int:
	var r: Dictionary = recipe(id)
	var total: int = 0
	for item: String in slots(r):
		if is_fish(item):
			total += 10
		elif ingredient(item).get("source") == "crop":
			total += int(DataManager.get_record(&"crops", item).base_sell_credits)
		else:
			total += int(DataManager.get_record(&"trade_rates", "walk_collectibles/" + item, "goods").get("value", 15))
	var rules: Dictionary = DataManager.get_value(&"fish", "buyers/dishes", {})
	var base: int = roundi(total * float(rules.price_pct) / 100.0)
	var pct: int = 100
	if buyer == "truck":
		pct = int(rules.treat_pct if r.tier in ["bake", "sweet"] else rules.truck_pct)
	var steps: Array = rules.repeat_pct
	return roundi(base * pct * float(steps[mini(sold, steps.size() - 1)]) / 10000.0)


static func dish_limit() -> int:
	return int(DataManager.get_number(&"fish", "buyers/dishes/limit", 6))


static func dish_count(counts: Dictionary) -> int:
	var total: int = 0
	for n: Variant in counts.values():
		total += int(n)
	return total


static func dish_quote(gs: Node, player: String, buyer: String, id: String) -> Dictionary:
	var held: int = int(gs.dishes_held.get(player, {}).get(id, 0))
	if held < 1 or recipe(id).is_empty():
		return Fishing._no_sale("You have no more of that dish.")
	var counts: Dictionary = Fishing.market_today(gs).get("dishes", {}).get(player, {})
	if dish_count(counts) >= dish_limit():
		return Fishing._no_sale("All six dishes sold. Come back tomorrow.")
	var before: int = int(counts.get(id, 0))
	return {"ok": true, "kind": id, "dish": true, "held": held, "before": before, "sold": [],
		"credits": dish_price(id, buyer, before), "day": GameClock.get_day_index()}


static func apply_dish_sale(gs: Node, player: String, deal: Dictionary) -> void:
	var counts: Dictionary = Fishing.open_market(gs).get_or_add("dishes", {}).get_or_add(player, {})
	if int(counts.get(deal.kind, 0)) == deal.before and int(gs.dishes_held.get(player, {}).get(deal.kind, 0)) == deal.held:
		gs._take_dish(deal.kind, player)
		counts[deal.kind] = deal.before + 1
		gs.cooking_changed.emit()


static func dish_name(id: String) -> String:
	return str(recipe(id).get("name", id))


## What `pid` holds to eat or show off: [{ "id", "name", "count" }], by name. Slice 331's home
## decor reads this (GameState.dish_displayed carries a dish chosen for display).
static func displayable_dishes(farm: Node, pid: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var held: Dictionary = farm.dishes_held.get(pid, {})
	for id: Variant in held:
		if int(held[id]) > 0 and not recipe(str(id)).is_empty():
			out.append({ "id": str(id), "name": dish_name(str(id)), "count": int(held[id]) })
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a["name"]) < str(b["name"]))
	return out


## The buff a dish gives: { kind, magnitude, duration_s }.
static func dish_buff(id: String) -> Dictionary:
	return (recipe(id).get("buff", {}) as Dictionary).duplicate()


# --- Saved data --------------------------------------------------------------------

## "" or what is wrong with a saved recipes_known ({ player: { recipe id: times cooked } }).
static func known_problem(raw: Variant) -> String:
	return _nested_problem(raw, "recipes_known")


## "" or what is wrong with a saved dishes_held ({ player: { recipe id: count } }).
static func dishes_problem(raw: Variant) -> String:
	return _nested_problem(raw, "dishes_held")


static func _nested_problem(raw: Variant, label: String) -> String:
	if not raw is Dictionary or (raw as Dictionary).size() > MAX_PLAYERS_SAVED:
		return "'%s' is not a small dictionary." % label
	for pid: Variant in raw:
		if not pid is String or not raw[pid] is Dictionary or (raw[pid] as Dictionary).size() > 200:
			return "'%s' holds a bad player entry." % label
		for id: Variant in raw[pid]:
			var count: Variant = raw[pid][id]
			if not id is String or not (count is int or (count is float and count == floorf(count))) or count < 0 or count > 100000:
				return "'%s' holds a bad entry." % label
	return ""


## JSON gives whole floats: the same nested dictionary with whole numbers.
static func clean_counts(raw: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for pid: Variant in raw:
		var inner: Dictionary = {}
		for id: Variant in raw[pid]:
			inner[str(id)] = int(raw[pid][id])
		out[str(pid)] = inner
	return out
