extends RefCounted
## R-1 Reads Light: how it opens, the two-pass measurement, the calls, saves and the secret.

const First: GDScript = preload("res://tests/test_claim_case.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const OTHER: Dictionary = { "worn": "within", "within": "worn" }

var _first: First = First.new()


## Puts what the ruin gives on `farm`, as a looted and read farm has it.
static func found(farm: Node, items: Array = OldStandards.ITEMS, logs: Array = ["lab_terminal"]) -> void:
	for item: String in items:
		farm.walk_collectibles["old_standard_" + { "mass": "mass", "block": "gauge_block", "thermometer": "thermometer" }[item]] = 1
	var lower: WalkAreaState = farm.walk_area_state(ColonyRuin.ID)
	var upper: WalkAreaState = farm.walk_area_state(ColonyRuin.UPPER_ID)
	for log_id: String in logs:
		(upper if lower.area.log_in(log_id).is_empty() else lower).logs.append(log_id)
	farm.save_walk_area(ColonyRuin.ID, lower)
	farm.save_walk_area(ColonyRuin.UPPER_ID, upper)


## The verdict the evidence supports, from the secret alone.
static func truth(farm: Node, item: String) -> String:
	return "worn" if absf(farm.old_std_secret[item].error) > OldStandards.spec(item, "limit") else "within"


## Both passes and the right call on `item`: "" or what was refused.
static func settle(farm: Node, item: String) -> String:
	for answer: Dictionary in [farm.old_std_run(item, "a"), farm.old_std_run(item, "b"), farm.old_std_call(item, truth(farm, item))]:
		if not answer.ok:
			return "%s: %s" % [item, answer.line]
	return ""


func _with_farm(body: Callable) -> String:
	return _first._with_farm(func(farm: Node, _walkers: Node) -> String: return body.call(farm))


func _reload(farm: Node) -> String:
	return farm.farm_from_dict(bytes_to_var(var_to_bytes(farm.farm_to_dict())))


# --- Opening ------------------------------------------------------------------------

func test_it_opens_on_the_mass_and_the_terminal() -> String:
	return _with_farm(func(farm: Node) -> String:
		if farm.old_std_stage != "" or farm.old_std_hear().ok:
			return "Nothing found, nothing to ask."
		farm.walk_collectibles["old_standard"] = 1  # Another cave's old standard is not one of these.
		found(farm, ["block", "thermometer"])
		if farm.old_std_stage != "":
			return "It should wait for the mass."
		farm.walk_collectibles.clear()
		farm.walk_areas.clear()
		found(farm, ["mass"], ["command_last"])
		if farm.old_std_stage != "":
			return "It should wait for the lab terminal."
		found(farm, ["mass"])
		return "" if farm.old_std_stage == "ready" else "The mass and the terminal should open it.")


## Played through the ruin's own commands: the quest is offered as soon as both are had.
func test_the_ruin_itself_offers_the_quest() -> String:
	return _with_farm(func(farm: Node) -> String:
		for step: Array in [["throw_walk_breaker", "hab"], ["throw_walk_breaker", "lab"], ["read_walk_log", "lab_terminal"]]:
			var why: String = farm.call(step[0], ColonyRuin.ID, step[1])
			if why != "":
				return "%s: %s" % [step, why]
		if farm.quest_state.has("r1_reads_light"):
			return "The terminal alone should not offer it."
		var heard: Array = []
		farm.old_std_changed.connect(func() -> void: heard.append(1))
		if farm.loot_walk_cache(ColonyRuin.ID, "c_lab") != "":
			return "The lab cache should open."
		return "" if farm.quest_state.has("r1_reads_light") and not heard.is_empty() else "The mass should offer the quest at once.")


func test_an_older_farm_that_has_it_all_gets_the_quest_on_load() -> String:
	return _with_farm(func(farm: Node) -> String:
		for ready: bool in [false, true]:
			if ready:
				found(farm, OldStandards.ITEMS, ["lab_terminal", "command_last"])
			var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
			saved.erase("old_std_state")
			saved.erase("old_std_secret")
			saved.quest_state.erase("r1_reads_light")
			saved.quests_known.erase("r1_reads_light")  # a save that never knew it: only then does a load offer it
			var why: String = farm.farm_from_dict(saved)
			farm.update_quests_on_load()
			if why != "" or farm.quest_state.has("r1_reads_light") != ready or farm.old_std_state != OldStandards.clean():
				return "Ready %s, but the quest says otherwise. %s" % [ready, why]
		return "")


# --- The measurement ----------------------------------------------------------------

## A light mass makes the good one read heavy on a balance set by it. Don't turn this round.
func test_r1_reads_light_from_both_directions() -> String:
	for seed_value: int in range(1, 201):
		var hidden: Dictionary = OldStandards.draw_secret(seed_value).mass
		if hidden.error != -0.3:
			return "R-1 is 0.3 g light, as the terminal says."
		var a: float = OldStandards.display("mass", "a", hidden)
		var b: float = OldStandards.display("mass", "b", hidden)
		if a >= 0.0 or b <= 0.0:
			return "R-1 must read light and Bram's weight heavy: %s, %s." % [a, b]
		var state: Dictionary = OldStandards.clean()
		var one: Array = []
		for row: Array in [["a", a], ["b", b]]:
			state.runs.mass = { row[0]: row[1] }
			var single: Dictionary = OldStandards.result(state, "mass")
			if absf(single.off + 0.3) > single.u:
				return "Seed %d: pass %s misses R-1 by more than its uncertainty." % [seed_value, row[0]]
			one.append(single.off)
		if signf(one[0] + 0.3) == signf(one[1] + 0.3):
			return "Seed %d: the creep should push the two passes opposite ways." % seed_value
		state.runs.mass = { "a": a, "b": b }
		var both: Dictionary = OldStandards.result(state, "mass")
		if absf(both.off + 0.3) > both.u or absf((1000.0 + both.off) / 1000.0 - 0.9997) > 0.00005:
			return "Seed %d: R-1 should come out at 0.9997 kg, not %s g." % [seed_value, 1000.0 + both.off]
	return ""


## The budget and the decision are the bench's own. Worked by hand for R-1.
func test_the_uncertainty_is_the_benchs_own() -> String:
	var both: Dictionary = OldStandards.budget("mass", true)
	var by_hand: float = 2.0 * sqrt(pow(0.01 / 2.0, 2.0) + pow(0.0005 / sqrt(3.0), 2.0) + pow(0.05 * 0.05, 2.0))
	if not is_equal_approx(both.expanded_uncertainty, by_hand) or both.k != 2.0:
		return "U should be %s, not %s." % [by_hand, both.expanded_uncertainty]
	if not is_equal_approx(both.acceptance_limit, CalUncertainty.acceptance_limit(0.05, by_hand)):
		return "The acceptance limit should be CalUncertainty's."
	var one: Dictionary = OldStandards.budget("mass", false)
	var with_creep: float = 2.0 * sqrt(pow(by_hand / 2.0, 2.0) + pow(0.06, 2.0) / 3.0)
	if not is_equal_approx(one.expanded_uncertainty, with_creep):
		return "One pass should carry the creep: %s, not %s." % [with_creep, one.expanded_uncertainty]
	for item: String in OldStandards.ITEMS:
		if not OldStandards.budget(item, true).clean or not OldStandards.budget(item, false).refused:
			return "%s: two passes should make 4:1 and one should miss the bench's floor." % item
	return ""


func test_every_draw_can_be_settled_and_one_of_two_is_good() -> String:
	var good: Dictionary = { "block": 0, "thermometer": 0 }
	for seed_value: int in range(1, 401):
		var secret: Dictionary = OldStandards.draw_secret(seed_value)
		if OldStandards.secret_problem(secret) != "" or secret != OldStandards.draw_secret(seed_value):
			return "Seed %d drew a bad secret." % seed_value
		var state: Dictionary = OldStandards.clean()
		for item: String in OldStandards.ITEMS:
			for pass_id: String in OldStandards.PASSES:
				state.runs[item][pass_id] = OldStandards.display(item, pass_id, secret[item])
			var found_out: Dictionary = OldStandards.result(state, item)
			var is_worn: bool = absf(secret[item].error) > OldStandards.spec(item, "limit")
			if found_out.verdict != ("worn" if is_worn else "within"):
				return "Seed %d: %s says '%s' for %s." % [seed_value, item, found_out.verdict, secret[item]]
			if absf(found_out.off - secret[item].error) > found_out.u:
				return "Seed %d: %s is out by more than its uncertainty." % [seed_value, item]
			if item != "mass" and not is_worn:
				good[item] += 1
		if secret.thermometer.creep <= 0.0:
			return "A thermometer lags toward where it came from."
	return "" if good.block + good.thermometer == 400 and mini(good.block, good.thermometer) > 100 else "One of the two should be good, either one: %s" % good


# --- Playing it ---------------------------------------------------------------------

func test_one_pass_settles_nothing() -> String:
	return _with_farm(func(farm: Node) -> String:
		found(farm)
		if farm.old_std_run("mass", "a").ok:
			return "Ask Bram first."
		farm.old_std_hear()
		if farm.old_std_call("mass", "worn").ok or farm.old_std_call("mass", "worn").line != OldStandards.line("need_pass"):
			return "No pass, no call."
		var start: float = GameClock.elapsed_days
		for pass_id: String in ["b", "b"]:  # Asking twice is one pass.
			if not farm.old_std_run("mass", pass_id).ok:
				return "The pass was refused."
		if absf((GameClock.elapsed_days - start) * 24.0 - OldStandards.hours_for("run")) > 1e-6:
			return "One pass takes one pass's time."
		var said: Dictionary = farm.old_std_call("mass", "worn")
		if said.ok or not farm.old_std_state.calls.is_empty() or not said.line.contains("TUR"):
			return "One pass should not be enough to call it: %s" % said
		return "" if farm.old_std_run("mass", "a").ok and farm.old_std_call("mass", "worn").ok else "Two passes should be.")


func test_wrong_calls_cost_time_and_can_be_done_again() -> String:
	return _with_farm(func(farm: Node) -> String:
		found(farm)
		farm.old_std_hear()
		for item: String in OldStandards.ITEMS:
			farm.old_std_run(item, "a")
			farm.old_std_run(item, "b")
			var right: String = truth(farm, item)
			var start: float = GameClock.elapsed_days
			var said: Dictionary = farm.old_std_call(item, OTHER[right])
			if said.ok or farm.old_std_state.calls.has(item) or GameClock.elapsed_days <= start or not said.line.contains("±"):
				return "%s: a wrong call should cost time and say why: %s" % [item, said]
			said = farm.old_std_call(item, right)
			if not said.ok or farm.old_std_state.calls[item] != right or farm.old_std_call(item, right).ok:
				return "%s: the right call should hold, once: %s" % [item, said]
			if (right == "within") != said.line.contains(OldStandards.line("never")):
				return "%s: one that passes still isn't a reference." % item
		return "" if farm.old_std_stage == "judged" else "All three are called.")


func test_all_the_way_with_the_quest_and_no_credits() -> String:
	return _with_farm(func(farm: Node) -> String:
		found(farm, ["mass", "block"])
		farm.old_std_quests()
		var credits: int = farm.credits
		var xp: float = farm.lab_xp
		farm.old_std_hear()
		if settle(farm, "mass") != "" or farm.old_std_stage != "mass" or settle(farm, "block") != "":
			return "The mass and the block should settle."
		if farm.old_std_run("thermometer", "a").line != OldStandards.line("not_held") or farm.old_std_effect("heavy").ok or farm.old_std_file().ok:
			return "The thermometer is still in the hab."
		found(farm, ["thermometer"], ["greenhouse_terminal", "greenhouse_blight"])
		if settle(farm, "thermometer") != "" or farm.old_std_file().ok:
			return "R-1's effect comes before its record."
		for wrong: String in ["light", "same"]:
			var said: Dictionary = farm.old_std_effect(wrong)
			if said.ok or not said.line.contains("1000."):
				return "'%s' is wrong, and their own reading says so: %s" % [wrong, said]
		if not farm.old_std_effect("heavy").line.contains("0.03 %") or OldStandards.reads_on_r1(farm.old_std_state).to_float() < 1000.28:
			return "A scale set on a light kilogram reads heavy."
		if not farm.old_std_file().ok or farm.old_std_stage != "done" or farm.old_std_file().ok:
			return "The record is written once."
		if farm.quest_state.r1_reads_light.steps_done.size() != 5 or farm.quest_state.r1_reads_light.done < 0:
			return "The quest should be done: %s" % farm.quest_state.r1_reads_light
		var record: String = OldStandards.record_line(farm.old_std_state)
		if not record.contains("± 0.011) g") or not record.contains("k = 2"):
			return "The record states its uncertainty and k: " + record
		if OldStandards.line("odd") not in OldStandards.effect_lines(farm):
			return "With the greenhouse logs read, the feed is explained."
		return "" if farm.credits == credits and farm.lab_xp > xp else "It pays lab XP and no credits.")


func test_it_waits_when_the_night_is_too_short() -> String:
	return _with_farm(func(farm: Node) -> String:
		found(farm)
		farm.old_std_hear()
		GameClock.elapsed_days = 7.0 - 0.001
		GameClock.morning_waits = true
		var said: Dictionary = farm.old_std_run("mass", "a")
		return "" if not said.ok and said.line == farm.NO_TIME_TONIGHT and farm.old_std_state.runs.mass.is_empty() else "A pass can't run past 06:00.")


# --- Saves and the secret -----------------------------------------------------------

func test_save_and_load_at_every_step() -> String:
	return _with_farm(func(farm: Node) -> String:
		found(farm)
		farm.old_std_quests()
		var steps: Array = [func() -> Dictionary: return farm.old_std_hear()]
		for item: String in OldStandards.ITEMS:
			for pass_id: String in OldStandards.PASSES:
				steps.append(func() -> Dictionary: return farm.old_std_run(item, pass_id))
			steps.append(func() -> Dictionary: return farm.old_std_call(item, truth(farm, item)))
		steps.append(func() -> Dictionary: return farm.old_std_effect("heavy"))
		steps.append(func() -> Dictionary: return farm.old_std_file())
		for i: int in steps.size():
			var said: Dictionary = steps[i].call()
			var state: Dictionary = farm.old_std_state.duplicate(true)
			var secret: Dictionary = farm.old_std_secret.duplicate(true)
			var why: String = _reload(farm)
			if not said.ok or why != "" or farm.old_std_state != state or farm.old_std_secret != secret:
				return "Step %d didn't last: %s %s" % [i, said, why]
		return "" if farm.quest_state.r1_reads_light.done >= 0 else "The quest should be done.")


func test_bad_states_are_refused() -> String:
	return _with_farm(func(farm: Node) -> String:
		found(farm)
		farm.old_std_hear()
		settle(farm, "mass")
		var good: Dictionary = farm.farm_to_dict()
		if farm.farm_dict_problem(good) != "":
			return "The good one should load."
		for bad: Dictionary in [{ "heard": false }, { "heard": 1 }, { "effect": true }, { "filed": 3 }, { "by": "host" }, { "filed": 3, "by": "host" },
				{ "runs": {} }, { "calls": { "mass": "fine" } }, { "calls": { "block": "worn" } }, { "calls": { "kilo": "worn" } },
				{ "runs": { "mass": { "a": NAN, "b": 0.3 }, "block": {}, "thermometer": {} } },
				{ "runs": { "mass": { "a": "x", "b": 0.3 }, "block": {}, "thermometer": {} } },
				{ "runs": { "mass": { "c": 0.1 }, "block": {}, "thermometer": {} } }, { "extra": 1 }]:
			var saved: Dictionary = good.duplicate(true)
			saved.old_std_state.merge(bad, true)
			if farm.farm_dict_problem(saved) == "":
				return "Should be refused: %s" % bad
		return "")


func test_a_damaged_secret_is_dropped_and_drawn_again_not_refused() -> String:
	return _with_farm(func(farm: Node) -> String:
		found(farm)
		farm.old_std_hear()
		OldStandards.ensure_secret(farm)
		var good: Dictionary = farm.farm_to_dict()
		for damage: Callable in [
				func(secret: Dictionary) -> void: secret.mass.error = NAN,
				func(secret: Dictionary) -> void: secret.block.noise = [1, 2, 3],
				func(secret: Dictionary) -> void: secret.thermometer.creep = "x"]:
			var saved: Dictionary = good.duplicate(true)
			damage.call(saved.old_std_secret)
			var why: String = farm.farm_dict_problem(saved)
			if why != "":
				return "A damaged secret should be dropped, not refuse the save: %s" % why
			farm.old_std_secret = {}
			farm.farm_from_dict(saved)
			if not farm.old_std_secret.is_empty():
				return "The damaged secret should be dropped."
			if OldStandards.secret_problem(OldStandards.ensure_secret(farm)) != "":
				return "A new secret should be drawn."
		return "")


func test_the_draw_is_salted_and_a_lost_one_is_done_again() -> String:
	return _with_farm(func(farm: Node) -> String:
		var seen: Dictionary = {}
		for i: int in 8:
			farm.old_std_secret = {}
			seen[var_to_str(OldStandards.ensure_secret(farm))] = true
		if seen.size() != 8:
			return "The world seed goes to guests, so it can't be the whole draw."
		found(farm)
		farm.old_std_hear()
		settle(farm, "mass")
		farm.old_std_run("block", "a")
		farm.old_std_secret = {}
		farm.old_std_run("block", "b")
		if farm.old_std_state.runs.block.size() != 1 or farm.old_std_state.runs.mass.size() != 2:
			return "A lost draw redoes the open work and keeps what is called."
		return settle(farm, "block"))


func test_a_guest_is_sent_nothing_of_the_secret() -> String:
	return _with_farm(func(farm: Node) -> String:
		found(farm)
		farm.old_std_hear()
		farm.old_std_run("mass", "a")
		var first: Dictionary = SaveGame.from_bytes(FarmSync.capture(farm), "sync").data.farm
		farm.old_std_secret = OldStandards.draw_secret(12345)
		var second: Dictionary = SaveGame.from_bytes(FarmSync.capture(farm), "sync").data.farm
		if first.has("old_std_secret") or var_to_bytes(first) != var_to_bytes(second):
			return "What a guest gets should not depend on the secret."
		for field: Array in FarmSync.SHOWN_BY.values():
			if "old_std_secret" in field:
				return "No sync list names the secret."
		FarmCommands.guest = true
		farm.old_std_secret = {}
		var drawn: Dictionary = OldStandards.ensure_secret(farm)
		var said: Dictionary = farm.old_std_run("mass", "b")
		FarmCommands.guest = false
		return "" if drawn.is_empty() and farm.old_std_secret.is_empty() and not said.ok else "A guest must not draw or measure alone.")


func test_every_line_is_there() -> String:
	var table: Dictionary = DataManager.get_value(OldStandards.TABLE, "text", {})
	for item: String in OldStandards.ITEMS:
		for key: String in ["tab", "name", "against", "scope", "a", "b", "read_a", "read_b", "creep", "result", "within", "worn"]:
			if str(table.get(item, {}).get(key, "")) == "" and not (item == "mass" and key == "within"):  # R-1 never is.
				return "%s has no '%s' line." % [item, key]
	for item: String in OldStandards.ITEMS:
		if DataManager.get_value(&"items", "%s/display_name" % DataManager.get_value(OldStandards.TABLE, "items/%s/held" % item, ""), "") == "":
			return "%s is not a real item." % item
	return ""
