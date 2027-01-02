class_name TradeRules
extends RefCounted
## The dome trader: buy, sell and barter. Every price, rate and cap is [PLACEHOLDER]
## (data/trade_rates.json). The Kestrel and Lin counters are separate and untouched.
##
## Prices are pure functions of trading level. Buy costs round up, sell pay and barter
## yield round down, so a trade never favours the player by rounding.

const MAX_LEVEL: int = 99
const KINDS: Array[String] = ["buy", "sell", "barter"]
## Used only when data/trade_rates.json has no curve [PLACEHOLDER].
const DEFAULT_CURVE: Dictionary = {
	"buy_start": 1.0, "buy_end": 0.8,
	"sell_start": 0.7, "sell_end": 0.95,
	"barter_start": 0.6, "barter_end": 0.9,
	"trades_per_line_day": 10, "max_units": 99,
	# This many units earn one deal's XP; only this many per line per day earn any.
	"xp_batch_units": 10, "xp_units_per_line_day": 100,
	# A purchase earns this share of its deal's XP. A sale or a swap earns all of it.
	"xp_buy_share": 0.5,
}


## Lowest share of value any factor may take, so bad data cannot pay credits or give goods free.
const FACTOR_MIN: float = 0.05


static func _curve(key: String) -> float:
	return clean_curve(key, DataManager.get_value(&"trade_rates", "curve/" + key, DEFAULT_CURVE[key]))


## A curve number made safe: factors are held to FACTOR_MIN..1.0 (buy only has the floor).
static func clean_curve(key: String, value: Variant) -> float:
	var number: float = float(value) if (value is float or value is int) else float(DEFAULT_CURVE[key])
	if not is_finite(number):
		number = float(DEFAULT_CURVE[key])
	if key.begins_with("sell_") or key.begins_with("barter_"):
		return clampf(number, FACTOR_MIN, 1.0)
	if key.begins_with("buy_"):
		return maxf(number, FACTOR_MIN)
	if key == "xp_buy_share":
		return clampf(number, 0.0, 1.0)
	return number


static func _lerp_level(start: float, finish: float, level: int) -> float:
	var t: float = clampf((float(level) - 1.0) / float(MAX_LEVEL - 1), 0.0, 1.0)
	return lerpf(start, finish, t)


## What the trader charges, as a share of a good's value. Falls with level.
static func buy_factor(level: int) -> float:
	return _lerp_level(_curve("buy_start"), _curve("buy_end"), level)


## What the trader pays, as a share of a good's value. Rises with level.
static func sell_factor(level: int) -> float:
	return _lerp_level(_curve("sell_start"), _curve("sell_end"), level)


## Value of the good you get per value of the good you give. Rises with level.
static func barter_rate(level: int) -> float:
	return _lerp_level(_curve("barter_start"), _curve("barter_end"), level)


static func trades_per_day() -> int:
	return maxi(1, int(_curve("trades_per_line_day")))


static func max_units() -> int:
	return maxi(1, int(_curve("max_units")))


static func xp_batch() -> int:
	return maxi(1, int(_curve("xp_batch_units")))


static func xp_units_per_day() -> int:
	return maxi(0, int(_curve("xp_units_per_line_day")))


## One deal's XP for a kind of trade, out of `xp` in data/skills.json. Bought goods
## count half, so buying a pile of ice is not the quick way up (Ryan, Jan 1).
static func deal_xp(kind: String, xp: float) -> float:
	return xp * _curve("xp_buy_share") if kind == "buy" else xp


## XP earned by a day's first `units` units of a line. Floored over the running total,
## so splitting a sale never changes the pay.
static func xp_for_units(units: int, per_deal: float, bonus: float) -> int:
	return floori(float(mini(units, xp_units_per_day())) * per_deal * bonus / float(xp_batch()) + 0.000001)


static func buy_cost(value: int, units: int, level: int) -> int:
	return ceili(float(value * units) * buy_factor(level) - 0.000001)


static func sell_pay(value: int, units: int, level: int) -> int:
	return floori(float(value * units) * sell_factor(level) + 0.000001)


static func barter_get(value_give: int, value_get: int, units: int, level: int) -> int:
	if value_get <= 0:
		return 0
	return floori(float(units * value_give) * barter_rate(level) / float(value_get) + 0.000001)


## A good the trader deals in: stone, crystal ore, or walk_collectibles/<id>.
static func good_ok(id: String) -> bool:
	return id in ["stone", "crystal_ore"] or (
		id.begins_with(FabRules.COLLECTIBLE_INPUT) and FabRules.input_ok(id))


static func good_problem(record: Dictionary) -> String:
	if not good_ok(str(record.get("id", ""))):
		return "is not a tradeable good."
	if not FabRules.positive_count(record.get("value")):
		return "has a bad value."
	return ""


static func line_problem(record: Dictionary) -> String:
	var kind: String = str(record.get("kind", ""))
	if not KINDS.has(kind):
		return "has kind '%s'." % kind
	if not FabRules.positive_count(record.get("min_level")):
		return "has a bad min_level."
	if not good_ok(str(record.get("good", ""))):
		return "has an unknown good."
	if kind == "barter" and not good_ok(str(record.get("get", ""))):
		return "has no good to get."
	if not record.get("source") is String or (record.get("source") as String) == "":
		return "has no xp source."
	return ""


static func value_of(good: String) -> int:
	return int(DataManager.get_record(&"trade_rates", good, "goods").get("value", 0))


static func good_name(good: String) -> String:
	var record: Dictionary = DataManager.get_record(&"trade_rates", good, "goods")
	return str(record.get("display_name", FabRules.material_name(good)))


static func stock(farm: Node, good: String) -> int:
	if not good_ok(good):
		return 0
	if good.begins_with(FabRules.COLLECTIBLE_INPUT):
		return int(farm.walk_collectibles.get(good.substr(FabRules.COLLECTIBLE_INPUT.length()), 0))
	return int(farm.get(good))


## "" or why `count` more of `good` cannot be held (the saved-farm limits).
static func room_problem(farm: Node, good: String, count: int) -> String:
	if good == "stone":
		if int(farm.stone) + count > StonePieces.MAX_STONE:
			return "The stone store is full."
	elif good == "crystal_ore":
		if int(farm.crystal_ore) + count > WalkAreaState.COUNT_MAX:
			return "The farm stores can't hold any more crystal ore. Use some to make room."
	elif good.begins_with(FabRules.COLLECTIBLE_INPUT):
		var item: String = good.substr(FabRules.COLLECTIBLE_INPUT.length())
		if int(farm.walk_collectibles.get(item, 0)) + count > WalkAreaState.COUNT_MAX:
			return "The farm stores can't hold any more %s. Use some to make room." % good_name(good)
		if not farm.walk_collectibles.has(item) and farm.walk_collectibles.size() >= WalkAreaState.COLLECTIBLES_MAX:
			return "The farm stores have no room for another kind of item. Use up one kind to make room."
	return ""


## All player gains of stone and ore go through here. Forage leaves the player
## out until it has counted the pickup, then checks the cards itself.
static func _add(farm: Node, good: String, count: int, player_id: String = "") -> void:
	if good.begins_with(FabRules.COLLECTIBLE_INPUT):
		var item: String = good.substr(FabRules.COLLECTIBLE_INPUT.length())
		farm.walk_collectibles[item] = int(farm.walk_collectibles.get(item, 0)) + count
	else:
		farm.set(good, int(farm.get(good)) + count)
		if good in ["stone", "crystal_ore"] and count > 0 and player_id != "":
			farm.offer_first(player_id)


static func _announce(farm: Node, good: String) -> void:
	if good == "stone":
		farm.stone_changed.emit()
	elif good == "crystal_ore":
		farm.ore_changed.emit(farm.crystal_ore)


static func traded_today(farm: Node, player_id: String, line_id: String, day: int) -> int:
	if int(farm.trade_day) != day:
		return 0
	var mine: Variant = farm.trade_log.get(player_id, {})
	return int((mine as Dictionary).get(line_id, 0)) if mine is Dictionary else 0


## Why a trade cannot happen, or "". Shared by the UI and the command.
static func problem(farm: Node, line: Dictionary, kind: String, units: int, player_id: String, day: int) -> String:
	if line.is_empty() or str(line.get("kind", "")) != kind:
		return "The trader has no such offer."
	if units < 1 or units > max_units():
		return "Choose 1 to %d." % max_units()
	var level: int = farm.skill_level("trading", player_id)
	if level < int(line.min_level):
		return "Requires Trading %d." % int(line.min_level)
	if traded_today(farm, player_id, str(line.id), day) >= trades_per_day():
		return "The trader is done with this offer today."
	var good: String = line.good
	var value: int = value_of(good)
	if value <= 0:
		return "The trader does not deal in that."
	match kind:
		"buy":
			var cost: int = buy_cost(value, units, level)
			if int(farm.credits) < cost:
				return "Costs %s CR." % SP811.integer(cost)
			var full: String = room_problem(farm, good, units)
			if full != "":
				return full
		"sell":
			if stock(farm, good) < units:
				return "You do not have %d %s." % [units, good_name(good)]
			if sell_pay(value, units, level) < 1:
				return "Too little to sell."
		"barter":
			if stock(farm, good) < units:
				return "You do not have %d %s." % [units, good_name(good)]
			var get_value: int = value_of(str(line.get("get", "")))
			if get_value <= 0:
				return "The trader does not deal in that."
			var swap: int = barter_get(value, get_value, units, level)
			if swap < 1:
				return "Too little for a swap."
			var swap_full: String = room_problem(farm, str(line.get("get", "")), swap)
			if swap_full != "":
				return swap_full
	return ""


## Counts the deal and its units; returns the units traded on this line before it today.
static func _log(farm: Node, player_id: String, line_id: String, units: int, day: int) -> int:
	if int(farm.trade_day) != day:
		farm.trade_log = {}
		farm.trade_day = day
	var mine: Dictionary = farm.trade_log.get(player_id, {})
	mine[line_id] = int(mine.get(line_id, 0)) + 1
	var before: int = int(mine.get("units:" + line_id, 0))
	mine["units:" + line_id] = before + units
	farm.trade_log[player_id] = mine
	return before


## A one-unit sale rounds down separately from a batch.
static func sell_quote(farm: Node, line_id: String, player_id: String) -> String:
	var line: Dictionary = DataManager.get_record(&"trade_rates", line_id, "lines")
	if line.get("kind") != "sell":
		return ""
	var rate := sell_pay(value_of(line.good), 1, farm.skill_level("trading", player_id))
	return "Trader pays %s CR for one." % SP811.integer(rate)


static func execute(farm: Node, line_id: String, kind: String, units: int, player_id: String, day: int = -1) -> String:
	if day < 0:
		day = GameClock.get_day_index()
	var line: Dictionary = DataManager.get_record(&"trade_rates", line_id, "lines")
	var refusal: String = problem(farm, line, kind, units, player_id, day)
	if refusal != "":
		if kind == "sell":
			return (refusal + " " + sell_quote(farm, line_id, player_id)).strip_edges()
		return refusal
	var level: int = farm.skill_level("trading", player_id)
	var good: String = line.good
	var value: int = value_of(good)
	var touched: Array[String] = []
	match kind:
		"buy":
			farm.add_credits(-buy_cost(value, units, level))
			_add(farm, good, units, player_id)
			touched.append(good)
		"sell":
			_add(farm, good, -units)
			var paid := sell_pay(value, units, level)
			farm.add_credits(paid)
			farm.post_phone("Sold %d %s for %s CR. %s" % [units, good_name(good), SP811.integer(paid), sell_quote(farm, line_id, player_id)])
			touched.append(good)
		"barter":
			var target: String = line.get("get")
			var gained: int = barter_get(value, value_of(target), units, level)
			_add(farm, good, -units)
			_add(farm, target, gained, player_id)
			touched.append(good)
			touched.append(target)
	var before := _log(farm, player_id, line_id, units, day)
	var source := DataManager.get_record(&"skills", line.source, "xp_sources")
	var bonus := SkillPaths.xp(farm, source, player_id)
	var per_deal := deal_xp(kind, float(source.xp))
	var earned := xp_for_units(before + units, per_deal, bonus) - xp_for_units(before, per_deal, bonus)
	if earned > 0:
		farm.add_skill_xp(player_id, "trading", earned, line.source)
	else:
		farm._count_quest_action(player_id, line.source)  # past the day's XP, still a trade
	for each: String in touched:
		_announce(farm, each)
	farm.trade_changed.emit()
	return ""


## Whole non-negative counts, JSON floats included.
static func clean_log(value: Variant) -> Dictionary:
	var out: Dictionary = {}
	if not value is Dictionary:
		return out
	for player: Variant in value:
		var lines: Variant = value[player]
		if not player is String or not lines is Dictionary:
			continue
		var fixed: Dictionary = {}
		for id: Variant in lines:
			var count: Variant = lines[id]
			if id is String and typeof(count) != TYPE_BOOL and (count is int or count is float):
				fixed[id] = int(count)
		out[player] = fixed
	return out


## Shape only. A line id that is not in the current data still loads.
static func saved_problem(data: Dictionary) -> String:
	var day: Variant = data.get("trade_day", 0)
	if typeof(day) == TYPE_BOOL or not WalkAreaState.is_count(day):
		return "Invalid trade day."
	var held: Variant = data.get("trade_log", {})
	if not held is Dictionary:
		return "Invalid trade log."
	for player: Variant in held:
		var lines: Variant = held[player]
		if not player is String or not lines is Dictionary:
			return "Invalid trade log."
		for id: Variant in lines:
			var count: Variant = lines[id]
			if not id is String or typeof(count) == TYPE_BOOL or not WalkAreaState.is_count(count):
				return "Invalid trade log."
	return ""
