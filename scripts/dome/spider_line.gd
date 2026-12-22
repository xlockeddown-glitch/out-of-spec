class_name SpiderLine
extends RefCounted
## A line of your own, and the Standard-Bearer: one species, bred true (data/line.json).
##
## The pairing tank is unchanged. This keeps a card for each spider of the line: its parents,
## its generation (bought is 0) and what the players have measured of its thread. The first
## clutch that hatches starts the line with its mother as the founder; six of each later
## clutch of that species stay and get cards. A planned pair of the players' own goes into the
## tank in place of the founder and the male on loan.
##
## Every spider has a true thread diameter that only the host holds (`line_secret`). It never
## reaches a guest, a page, a hint or a log: players see readings, which scatter and share
## the comparator's own small error. More readings shrink the scatter and never the shared part.
##
## No spider is culled or harmed. Extra ones go to other keepers with a copy of their card.

const TABLE: StringName = &"line"
const QUESTS: Array[String] = ["standard_bearer"]
const KEYS: Array[String] = ["species", "next", "spiders", "plan", "cur", "grown", "bearer", "day", "by", "gone"]
## g generation, x sex, d dam, s sire (0: none on a card), b day born (-1: came grown),
## n readings, m their mean in µm, by who read last, h here (false: with another keeper).
const CARD_KEYS: Array[String] = ["g", "x", "d", "s", "b", "n", "m", "by", "h"]
const FEMALE: String = "f"
const MALE: String = "m"
const FOUNDER: int = 1
const INSIDE: String = "inside"
const UNSURE: String = "unsure"
const OUTSIDE: String = "outside"
const SIBLINGS: String = "siblings"
const PARENT: String = "parent"
const DAY_MAX: float = 1.0e6
const ID_MAX: int = 1000000


static func line(key: String) -> String:
	return str(DataManager.get_value(TABLE, key, ""))


static func num(key: String) -> float:
	return DataManager.get_number(TABLE, "model/" + key, 0.0)


static func hours_for(job: String) -> float:
	return DataManager.get_number(TABLE, "hours/" + job, 0.25)


static func clean() -> Dictionary:
	return { "species": "", "next": 1, "spiders": {}, "plan": [0, 0], "cur": [], "grown": 0, "bearer": 0, "day": -1, "by": "", "gone": 0 }


# --- The trait and the gauge (pure) ---------------------------------------------------

## A bought spider's true thread: a draw from the whole species.
static func bought_um(dice: RandomNumberGenerator) -> float:
	return _in_limits(num("middle_um") + dice.randfn() * num("bought_sd_um"))


## A youngster's true thread: the middle of its parents, pulled a little to the species'
## middle, plus chance. Unlike parents throw an uneven clutch.
static func child_um(dam_um: float, sire_um: float, dice: RandomNumberGenerator) -> float:
	var middle: float = num("middle_um")
	var mid: float = (dam_um + sire_um) * 0.5
	var chance: float = num("chance_um") + num("unlike") * absf(dam_um - sire_um)
	return _in_limits(middle + num("pull") * (mid - middle) + dice.randfn() * chance)


static func _in_limits(value: float) -> float:
	return clampf(value, num("middle_um") - num("limit_um"), num("middle_um") + num("limit_um"))


## One reading: the truth, the gauge's own error (the same every time) and scatter.
static func reading_um(true_um: float, bias_um: float, dice: RandomNumberGenerator, scatter_um: float = -1.0) -> float:
	return true_um + bias_um + dice.randfn() * (scatter_um if scatter_um >= 0.0 else num("scatter_um"))


## The part of the doubt that readings shrink (standard, not expanded).
static func scatter_part(readings: int) -> float:
	return num("scatter_um") / sqrt(float(maxi(readings, 1)))


## Expanded uncertainty of a mean of `readings`, k = 2. The gauge's part never shrinks.
static func expanded_u(readings: int) -> float:
	return num("k") * sqrt(pow(scatter_part(readings), 2.0) + pow(num("gauge_u_um"), 2.0))


## The guard-banded call: inside only if the error and all of the doubt fit in the window.
static func decide(mean_um: float, u_um: float) -> String:
	var off: float = absf(mean_um - num("middle_um"))
	if off + u_um <= num("window_um"):
		return INSIDE
	return OUTSIDE if off - u_um > num("window_um") else UNSURE


# --- Reading the cards ----------------------------------------------------------------

static func card(state: Dictionary, id: int) -> Dictionary:
	var found: Variant = (state["spiders"] as Dictionary).get(str(id))
	return found if found is Dictionary else {}


static func ids(state: Dictionary) -> Array[int]:
	var out: Array[int] = []
	for key: Variant in state["spiders"]:
		out.append(int(str(key)))
	out.sort()
	return out


static func is_adult(a_card: Dictionary, now: float) -> bool:
	return not a_card.is_empty() and (float(a_card["b"]) < 0.0 or now + 1.0e-6 >= float(a_card["b"]) + num("grow_days"))


## The grown ones on the shelf, of one sex ("" for both), newest generation first.
static func adults(state: Dictionary, sex: String, now: float) -> Array[int]:
	var out: Array[int] = []
	for id: int in ids(state):
		var a_card: Dictionary = card(state, id)
		if a_card["h"] and is_adult(a_card, now) and (sex == "" or a_card["x"] == sex):
			out.append(id)
	out.sort_custom(func(a: int, b: int) -> bool:
		var ga: int = card(state, a)["g"]
		var gb: int = card(state, b)["g"]
		return ga > gb if ga != gb else a < b)
	return out


## Every grown one with a card, on the shelf or with another keeper, newest generation first.
static func grown(state: Dictionary, now: float) -> Array[int]:
	var out: Array[int] = []
	for id: int in ids(state):
		if is_adult(card(state, id), now):
			out.append(id)
	out.sort_custom(func(a: int, b: int) -> bool:
		var ga: int = card(state, a)["g"]
		var gb: int = card(state, b)["g"]
		return ga > gb if ga != gb else a < b)
	return out


static func name_of(state: Dictionary, id: int) -> String:
	if id <= 0:
		return line("loan_name")
	return "No. %s" % SP811.integer(id) if not card(state, id).is_empty() else line("binder_name")


static func sex_word(a_card: Dictionary, now: float) -> String:
	if not is_adult(a_card, now):
		return line("growing")
	return line("female") if a_card["x"] == FEMALE else line("male")


## "(4.12 ± 0.16) µm"
static func say_reading(mean_um: float, readings: int) -> String:
	return "(%s ± %s) µm" % [SP811.number(mean_um, 2), SP811.number(expanded_u(readings), 2)]


static func reading_of(a_card: Dictionary) -> String:
	return say_reading(float(a_card["m"]), int(a_card["n"])) if int(a_card["n"]) > 0 else ""


## How two of the line are related, if closely: SIBLINGS, PARENT or "".
static func kin(state: Dictionary, dam: int, sire: int) -> String:
	var a: Dictionary = card(state, dam)
	var b: Dictionary = card(state, sire)
	if a.is_empty() or b.is_empty():
		return ""
	if int(a["d"]) == sire or int(a["s"]) == sire or int(b["d"]) == dam or int(b["s"]) == dam:
		return PARENT
	if (int(a["d"]) > 0 and int(a["d"]) == int(b["d"])) or (int(a["s"]) > 0 and int(a["s"]) == int(b["s"])):
		return SIBLINGS
	return ""


## A spider and every card behind it that is still in the binder, nearest first.
static func family(state: Dictionary, id: int) -> Array[int]:
	var out: Array[int] = []
	var queue: Array[int] = [id]
	while not queue.is_empty():
		var at: int = queue.pop_front()
		if at <= 0 or at in out or card(state, at).is_empty():
			continue
		out.append(at)
		queue.append(int(card(state, at)["d"]))
		queue.append(int(card(state, at)["s"]))
	return out


## The first card in a spider's family with too few readings, or 0.
static func unmeasured_in(state: Dictionary, id: int) -> int:
	for at: int in family(state, id):
		if int(card(state, at)["n"]) < int(num("min_readings")):
			return at
	return 0


## The family tree, one card a line, in the style of a traceability chain.
static func tree_lines(state: Dictionary, id: int, most: int = 8) -> Array[String]:
	var out: Array[String] = []
	for at: int in family(state, id):
		if out.size() >= most:
			break
		var a_card: Dictionary = card(state, at)
		var who: String = "%s %s" % [name_of(state, at), reading_of(a_card) if int(a_card["n"]) > 0 else line("ui_tree_none")]
		if int(a_card["g"]) == 0:
			out.append("%s <- %s" % [who, line("founder_note")])
		else:
			out.append(line("ui_parents") % [who, name_of(state, int(a_card["d"])), name_of(state, int(a_card["s"]))])
	return out


## Each generation's count, how many were measured, and their mean, spread and how sure.
## `u` is the expanded uncertainty of the mean of the measured ones: their scatter averages
## down, the gauge's own part does not.
static func generations(state: Dictionary) -> Array[Dictionary]:
	var by_gen: Dictionary = {}
	for id: int in ids(state):
		var a_card: Dictionary = card(state, id)
		var row: Dictionary = by_gen.get_or_add(int(a_card["g"]), { "g": int(a_card["g"]), "count": 0, "means": [], "var": 0.0 })
		row["count"] += 1
		if int(a_card["n"]) > 0:
			row["means"].append(float(a_card["m"]))
			row["var"] += pow(scatter_part(int(a_card["n"])), 2.0)
	var gens: Array = by_gen.keys()
	gens.sort()
	var out: Array[Dictionary] = []
	for gen: int in gens:
		var row: Dictionary = by_gen[gen]
		var means: Array = row["means"]
		var measured: int = means.size()
		var mean: float = 0.0
		var spread: float = 0.0
		for value: float in means:
			mean += value / measured
		for value: float in means:
			spread += pow(value - mean, 2.0) / maxi(measured - 1, 1)
		out.append({ "g": gen, "count": row["count"], "measured": measured, "mean": mean, "spread": sqrt(spread),
			"u": num("k") * sqrt(row["var"] / maxf(measured * measured, 1.0) + pow(num("gauge_u_um"), 2.0)) })
	return out


static func gen_line(row: Dictionary) -> String:
	if int(row["measured"]) == 0:
		return line("ui_gen") % [SP811.integer(row["g"]), SP811.integer(0), SP811.integer(row["count"])]
	if int(row["measured"]) == 1:
		return line("ui_gen_one") % [SP811.integer(row["g"]), SP811.integer(1), SP811.integer(row["count"]), "(%s ± %s) µm" % [SP811.number(row["mean"], 2), SP811.number(row["u"], 2)]]
	return line("ui_gen_stats") % [SP811.integer(row["g"]), SP811.integer(row["measured"]), SP811.integer(row["count"]),
		"(%s ± %s) µm" % [SP811.number(row["mean"], 2), SP811.number(row["u"], 2)], SP811.number(row["spread"], 2)]


## Where the quest is: "" until one of the players' own has grown up, then "raised",
## "measured", "second", "third" and "done".
static func stage_of(farm: Node) -> String:
	var state: Dictionary = farm.line_state
	if int(state["bearer"]) > 0:
		return "done"
	var now: float = GameClock.elapsed_days
	var best: String = ""
	for id: int in ids(state):
		var a_card: Dictionary = card(state, id)
		var gen: int = a_card["g"]
		if gen >= int(num("bearer_generation")) and is_adult(a_card, now):
			return "third"
		if gen >= 2:
			best = "second"
		elif gen == 1 and is_adult(a_card, now) and best != "second":
			if int(a_card["n"]) >= int(num("min_readings")):
				best = "measured"
			elif best == "":
				best = "raised"
	return best


## The pair that goes in when this species is started: [dam, sire], sire 0 for the male on loan.
## [] when the species is not the line's.
static func pair_for(state: Dictionary, mother: String, now: float) -> Array:
	if state["species"] == "" or state["species"] != mother:
		return []
	var dam: int = state["plan"][0]
	var sire: int = state["plan"][1]
	if dam <= 0 or not dam in adults(state, FEMALE, now):
		return [FOUNDER, 0]
	return [dam, sire if sire in adults(state, MALE, now) else 0]


static func pair_text(state: Dictionary, pair: Array) -> String:
	if pair.is_empty():
		return ""
	return "%s × %s" % [name_of(state, pair[0]), name_of(state, pair[1])]


## The certificate for the dome's wall, or {} (CertificateWall.earned_from).
static func wall(farm: Node) -> Dictionary:
	var state: Dictionary = farm.line_state
	if int(state["bearer"]) <= 0:
		return {}
	return { "title": line("wall_title") % SP811.integer(int(state["day"])), "day": int(state["day"]) }


## "from a proven line" for this species' spools once the Standard-Bearer is named, or "".
static func spool_note(farm: Node, species: String) -> String:
	var state: Dictionary = farm.line_state
	return line("spool_note") if int(state["bearer"]) > 0 and state["species"] == species and species != "" else ""


# --- The host's hidden truths ---------------------------------------------------------

## The host draws its salt the first time it is needed. A guest never has one.
static func ensure_secret(farm: Node) -> Dictionary:
	if FarmCommands.guest:
		return {}
	if (farm.line_secret as Dictionary).is_empty():
		farm.line_secret = { "salt": ClaimCase.host_salted(farm.world_seed), "t": {} }
	return farm.line_secret


static func _dice(secret: Dictionary, what: Array) -> RandomNumberGenerator:
	var dice := RandomNumberGenerator.new()
	dice.seed = hash([int(secret["salt"])] + what)
	return dice


## The comparator's own error on this farm: small, unknown, the same every time.
static func _bias(secret: Dictionary) -> float:
	return _dice(secret, ["bias"]).randf_range(-num("bias_max_um"), num("bias_max_um"))


## Host: a spider's true thread, drawn once and kept. A card with no truth yet (the founder,
## or one from a damaged save) gets one now: from its parents if they have cards, else bought.
static func _true_um(farm: Node, id: int) -> float:
	var secret: Dictionary = ensure_secret(farm)
	var truths: Dictionary = secret["t"]
	if truths.has(str(id)):
		return float(truths[str(id)])
	var a_card: Dictionary = card(farm.line_state, id)
	var value: float
	if a_card.is_empty() or int(a_card["g"]) == 0 or id <= 0:
		value = bought_um(_dice(secret, ["bought", id]))
	else:
		value = child_um(_parent_um(farm, int(a_card["d"]), a_card), _parent_um(farm, int(a_card["s"]), a_card), _dice(secret, ["child", id]))
	truths[str(id)] = value
	return value


## A parent's truth. One with no card (the male on loan, or a card long gone) is a bought draw,
## the same for the whole clutch.
static func _parent_um(farm: Node, parent: int, child: Dictionary) -> float:
	if parent > 0 and not card(farm.line_state, parent).is_empty():
		return _true_um(farm, parent)
	return bought_um(_dice(ensure_secret(farm), ["loan", parent, int(child["d"]), int(child["s"]), child["b"]]))


# --- What the pairing tank tells the line (host) --------------------------------------

## A pairing of `mother` has started. Returns the phone's words when both are the players' own, else "".
static func pairing_started(farm: Node, mother: String) -> String:
	var state: Dictionary = farm.line_state
	var pair: Array = pair_for(state, mother, GameClock.elapsed_days)
	if pair == state["cur"]:
		return ""
	state["cur"] = pair
	farm.line_changed.emit()
	if pair.is_empty() or int(pair[1]) <= 0:
		return ""
	return line("pairing_own") % [name_of(state, pair[0]), name_of(state, pair[1]), SP811.number(Pairing.num("court_days") * 24.0, 0)]


## The pairing ended with no clutch. Nobody is hurt; the plan stands.
static func pairing_lost(farm: Node) -> void:
	if not (farm.line_state["cur"] as Array).is_empty():
		farm.line_state["cur"] = []
		farm.line_changed.emit()


## A clutch of `mother` hatched at `at`. The first one starts the line; later ones of the
## line's species add their kept youngsters.
static func hatched(farm: Node, mother: String, at: float) -> void:
	var state: Dictionary = farm.line_state
	if state["species"] == "":
		state["species"] = mother
		state["spiders"][str(FOUNDER)] = _new_card(0, FEMALE, 0, 0, -1.0)
		state["next"] = FOUNDER + 1
		state["cur"] = [FOUNDER, 0]
		farm.post_phone(line("phone_begun"))
	elif state["species"] != mother:
		return
	var pair: Array = state["cur"] if (state["cur"] as Array).size() == 2 else [FOUNDER, 0]
	state["cur"] = []
	if card(state, int(pair[0])).is_empty():
		farm.line_changed.emit()
		return
	var sire_gen: int = card(state, int(pair[1]))["g"] if not card(state, int(pair[1])).is_empty() else 0
	var gen: int = maxi(int(card(state, int(pair[0]))["g"]), sire_gen) + 1
	var keep: int = int(num("keep"))
	var first: int = state["next"]
	var sexes: Array[String] = []
	for i: int in keep:
		sexes.append(FEMALE if i % 2 == 0 else MALE)
	var secret: Dictionary = ensure_secret(farm)
	var dice: RandomNumberGenerator = _dice(secret, ["sexes", first])
	for i: int in range(keep - 1, 0, -1):
		var j: int = dice.randi_range(0, i)
		var held: String = sexes[i]
		sexes[i] = sexes[j]
		sexes[j] = held
	for i: int in keep:
		var id: int = first + i
		state["spiders"][str(id)] = _new_card(gen, sexes[i], int(pair[0]), int(pair[1]), snappedf(at, 0.001))
		_true_um(farm, id)
	state["next"] = first + keep
	farm.post_phone(line("phone_kept") % [SP811.integer(keep), name_of(state, first), name_of(state, first + keep - 1),
		SP811.integer(gen), SP811.number(num("grow_days"), 0)])
	var left: Array[int] = _make_room(farm)
	if not left.is_empty():
		farm.post_phone(line("phone_rehomed") % ", ".join(left.map(func(id: int) -> String: return "No. %s" % SP811.integer(id))))
	farm.line_changed.emit()
	farm.line_quests()


static func _new_card(gen: int, sex: String, dam: int, sire: int, born: float) -> Dictionary:
	return { "g": gen, "x": sex, "d": dam, "s": sire, "b": born, "n": 0, "m": 0.0, "by": "", "h": true }


## Keeps the shelf and the binder small. Extra spiders go to other keepers, oldest generation
## first; the founder, the Standard-Bearer and the pairs in the plan and the tank always stay.
## Returns who left the shelf.
static func _make_room(farm: Node) -> Array[int]:
	var state: Dictionary = farm.line_state
	var stay: Array = [FOUNDER, int(state["bearer"])] + (state["plan"] as Array) + (state["cur"] as Array)
	var here: Array[int] = []
	for id: int in ids(state):
		if card(state, id)["h"] and int(card(state, id)["g"]) > 0:
			here.append(id)
	here.sort_custom(func(a: int, b: int) -> bool:
		var ga: int = card(state, a)["g"]
		var gb: int = card(state, b)["g"]
		return ga < gb if ga != gb else a < b)
	var left: Array[int] = []
	var over: int = here.size() - int(num("living"))
	for id: int in here:
		if over <= 0:
			break
		if id in stay:
			continue
		card(state, id)["h"] = false
		left.append(id)
		over -= 1
	# The binder: cards of spiders long gone leave first, those behind nobody on the shelf before the rest.
	var needed: Array[int] = []
	for id: int in ids(state):
		if card(state, id)["h"]:
			for at: int in family(state, id):
				if not at in needed:
					needed.append(at)
	for only_spare: bool in [true, false]:
		for id: int in ids(state):
			if (state["spiders"] as Dictionary).size() <= int(num("cards")):
				return left
			if card(state, id)["h"] or id in stay or (only_spare and id in needed):
				continue
			state["spiders"].erase(str(id))
			(ensure_secret(farm)["t"] as Dictionary).erase(str(id))
			state["gone"] = int(state["gone"]) + 1
	return left


## Each day's step: tells the phone and the quest when youngsters have grown up.
static func tick(farm: Node) -> void:
	if FarmCommands.guest:
		return
	var state: Dictionary = farm.line_state
	if state["species"] == "":
		return
	var now: float = GameClock.elapsed_days
	var grown: int = int(state["gone"])
	for id: int in ids(state):
		if int(card(state, id)["g"]) > 0 and is_adult(card(state, id), now):
			grown += 1
	if grown <= int(state["grown"]):
		return
	farm.post_phone(line("phone_grown") % SP811.integer(grown - int(state["grown"])))
	state["grown"] = grown
	farm.line_changed.emit()
	farm.line_quests()


# --- What the players do (host) -------------------------------------------------------

static func _reply(ok: bool, said: String) -> Dictionary:
	return { "ok": ok, "line": said }


static func _guard(farm: Node, who: String) -> String:
	if FarmCommands.guest:
		return line("not_host")
	if who == farm.MANAGER_ID or farm.robots.has(who) or who not in farm.players_present():
		return line("players_only")
	return line("no_line") if farm.line_state["species"] == "" else ""


static func _done(farm: Node, said: String) -> Dictionary:
	farm.line_changed.emit()
	farm.line_quests()
	return _reply(true, said)


static func _days(job: String, times: int = 1) -> float:
	return hours_for(job) * times / GameClock.HOURS_PER_DAY


## A wrong call costs a little time and a kind hint, and can be tried again.
static func _wrong(farm: Node, hint: String) -> Dictionary:
	if GameClock.waits_within(_days("wrong")):
		return _reply(false, farm.NO_TIME_TONIGHT)
	GameClock.advance(_days("wrong"))
	return _reply(false, hint)


## Takes `count` readings of a grown spider's thread and adds them to its card. One that lives
## with another keeper now can still be read: its keeper sends a wound sample.
static func measure(farm: Node, who: String, id: int, count: int) -> Dictionary:
	var why: String = _guard(farm, who)
	if why != "":
		return _reply(false, why)
	var state: Dictionary = farm.line_state
	var a_card: Dictionary = card(state, id)
	if a_card.is_empty():
		return _reply(false, line("no_card"))
	if not is_adult(a_card, GameClock.elapsed_days):
		return _reply(false, line("too_young") % name_of(state, id))
	if count < 1 or count > int(num("most_at_once")):
		return _reply(false, line("bad_count") % SP811.integer(int(num("most_at_once"))))
	var had: int = a_card["n"]
	if had + count > int(num("max_readings")):
		return _reply(false, line("plenty") % [name_of(state, id), SP811.integer(had)])
	if GameClock.waits_within(_days("reading", count)):
		return _reply(false, farm.NO_TIME_TONIGHT)
	GameClock.advance(_days("reading", count))
	var secret: Dictionary = ensure_secret(farm)
	var truth: float = _true_um(farm, id)
	var total: float = float(a_card["m"]) * had
	for k: int in range(had + 1, had + count + 1):
		total += reading_um(truth, _bias(secret), _dice(secret, ["reading", id, k]))
	a_card["n"] = had + count
	a_card["m"] = snappedf(total / (had + count), 0.0001)
	a_card["by"] = who
	return _done(farm, line("measured") % [name_of(state, id), reading_of(a_card), SP811.integer(had + count),
		SP811.number(num("k") * scatter_part(had + count), 2), SP811.number(num("k") * num("gauge_u_um"), 2)])


## Plans the next pair of the line: a grown female, and a grown male or 0 for a male on loan.
## 0 and 0 clears the plan.
static func plan(farm: Node, who: String, dam: int, sire: int) -> Dictionary:
	var why: String = _guard(farm, who)
	if why != "":
		return _reply(false, why)
	var state: Dictionary = farm.line_state
	var now: float = GameClock.elapsed_days
	if dam == 0 and sire == 0:
		state["plan"] = [0, 0]
		return _done(farm, line("plan_clear"))
	if not dam in adults(state, FEMALE, now):
		return _reply(false, line("plan_dam"))
	if sire != 0 and not sire in adults(state, MALE, now):
		return _reply(false, line("plan_sire"))
	state["plan"] = [dam, sire]
	if sire == 0:
		return _done(farm, line("plan_loan") % name_of(state, dam))
	var said: String = line("plan_set") % [name_of(state, dam), name_of(state, sire)]
	var related: String = kin(state, dam, sire)
	return _done(farm, said if related == "" else "%s %s" % [line("kin_" + related), said])


## Why this spider can't be named the Standard-Bearer yet, as a kind hint, or "".
static func name_problem(state: Dictionary, id: int) -> String:
	var a_card: Dictionary = card(state, id)
	var who: String = name_of(state, id)
	var wanted: int = int(num("bearer_generation"))
	if int(a_card["g"]) < wanted:
		return line("name_young") % [who, SP811.integer(a_card["g"]), SP811.integer(wanted)]
	var missing: int = unmeasured_in(state, id)
	if missing > 0:
		return line("name_unmeasured") % [name_of(state, missing), SP811.integer(int(num("min_readings")))]
	var call: String = decide(float(a_card["m"]), expanded_u(int(a_card["n"])))
	if call == UNSURE:
		return line("name_unsure") % [who, reading_of(a_card), SP811.number(absf(float(a_card["m"]) - num("middle_um")), 2), SP811.number(num("window_um"), 2)]
	if call == OUTSIDE:
		return line("name_outside") % [who, reading_of(a_card), SP811.number(num("window_um"), 2)]
	return ""


## Names a grown spider of generation 3 or later the Standard-Bearer, if its whole recorded
## line was measured and its thread is inside the window with the doubt counted against it.
static func name_it(farm: Node, who: String, id: int) -> Dictionary:
	var why: String = _guard(farm, who)
	if why != "":
		return _reply(false, why)
	var state: Dictionary = farm.line_state
	if int(state["bearer"]) > 0:
		return _reply(true, line("name_done") % name_of(state, int(state["bearer"])))
	var a_card: Dictionary = card(state, id)
	if a_card.is_empty() or not a_card["h"]:
		return _reply(false, line("no_card"))
	if not is_adult(a_card, GameClock.elapsed_days):
		return _reply(false, line("too_young") % name_of(state, id))
	var hint: String = name_problem(state, id)
	if hint != "":
		return _wrong(farm, hint)
	state["bearer"] = id
	state["day"] = GameClock.get_day_index()
	state["by"] = who
	farm.post_phone(line("phone_named"))
	return _done(farm, line("named") % [name_of(state, id), reading_of(a_card), SP811.number(num("middle_um"), 2), SP811.number(num("window_um"), 2)])


# --- Saves and sync -------------------------------------------------------------------

static func _real(value: Variant, low: float, high: float) -> bool:
	return (value is float or value is int) and is_finite(float(value)) and float(value) >= low and float(value) <= high


static func _whole(value: Variant, low: int, high: int) -> bool:
	return value is int and value >= low and value <= high


static func _pair_ok(raw: Variant, spiders: Dictionary) -> bool:
	if not raw is Array or raw.size() != 2 or not _whole(raw[0], 0, ID_MAX) or not _whole(raw[1], 0, ID_MAX):
		return false
	return (raw[0] == 0 or spiders.has(str(raw[0]))) and (raw[1] == 0 or spiders.has(str(raw[1])))


## Why a saved or synced state can't be used, or "".
static func problem(raw: Variant) -> String:
	const BAD: String = "'line_state' is not valid."
	if not raw is Dictionary or raw.size() != KEYS.size() or not raw.has_all(KEYS):
		return BAD
	if not raw["species"] is String or not raw["spiders"] is Dictionary or not raw["by"] is String or not _whole(raw["next"], 1, ID_MAX) \
			or not _whole(raw["grown"], 0, ID_MAX) or not _whole(raw["bearer"], 0, ID_MAX) or not _whole(raw["day"], -1, int(DAY_MAX)) \
			or not _whole(raw["gone"], 0, ID_MAX) or not raw["cur"] is Array:
		return BAD
	var spiders: Dictionary = raw["spiders"]
	if spiders.size() > int(num("cards")) + int(num("keep")) or (raw["species"] == "") != spiders.is_empty():
		return BAD
	for key: Variant in spiders:
		var a_card: Variant = spiders[key]
		if not key is String or not key.is_valid_int() or int(key) < 1 or int(key) >= raw["next"] or str(int(key)) != key \
				or not a_card is Dictionary or a_card.size() != CARD_KEYS.size() or not a_card.has_all(CARD_KEYS):
			return BAD
		if not _whole(a_card["g"], 0, ID_MAX) or not a_card["x"] in [FEMALE, MALE] or not _whole(a_card["d"], 0, int(key) - 1) \
				or not _whole(a_card["s"], 0, int(key) - 1) or not _real(a_card["b"], -1.0, DAY_MAX) or not _whole(a_card["n"], 0, int(num("max_readings"))) \
				or not _real(a_card["m"], 0.0, 1000.0) or not a_card["by"] is String or not a_card["h"] is bool:
			return BAD
		if (a_card["g"] == 0) != (a_card["d"] == 0):
			return BAD
	if not _pair_ok(raw["plan"], spiders) or (not raw["cur"].is_empty() and not _pair_ok(raw["cur"], spiders)):
		return BAD
	if raw["bearer"] == 0:
		return "" if raw["day"] == -1 and raw["by"] == "" else BAD
	return "" if spiders.has(str(raw["bearer"])) and raw["day"] >= 0 and raw["by"] != "" else BAD


## Why a saved secret can't be used, or "". A bad one is dropped and drawn again, not refused.
static func secret_problem(raw: Variant) -> String:
	const BAD: String = "'line_secret' is not valid."
	if not raw is Dictionary:
		return BAD
	if raw.is_empty():
		return ""
	if raw.size() != 2 or not raw.get("salt") is int or not raw.get("t") is Dictionary:
		return BAD
	for key: Variant in raw["t"]:
		if not key is String or not _real(raw["t"][key], 0.0, 1000.0):
			return BAD
	return ""
