extends RefCounted

const P := preload("res://scripts/quest/patch_quests.gd")
const N := preload("res://scripts/world/number_nought.gd")
const First := preload("res://tests/test_barrel_case.gd")
const Offers := preload("res://tests/test_load_offers.gd")
const Host: String = GameState.HOST_PLAYER_ID

static func stand(farm: Node, who: String, place: String) -> void:
	var w: Node = farm._walkers()
	if place in ["mark", "tip"]:
		var at: Vector3 = WalkArea.get_area(N.ID).cell_to_world(N.CELLS[place])
		w.enter_area(who, N.ID, [at.x, at.y, at.z, 0.0, 0.0])
	else:
		w.in_area.erase(who)
		var spot: Vector2 = {"stake": P.stake_at(farm), "gauge": P.gauge_at(farm), "hatch": P.HATCH_AT}[place]
		w.stand(who, ClaimPatch.ground(spot))

static func deeds(pick: String) -> Array:
	return [["stake", "step", "talk", "asked"], ["gauge", "read", 0, "asked"], ["gauge", "read", 1, "asked"],
		["gauge", "read", 2, "asked"], ["gauge", "read", 3, "asked"], ["gauge", "answer", 7.7, "summed"],
		["gauge", "answer", 3.0, "unsure"], ["hatch", "step", "open", "open"], ["mark", "read", 4, "open"],
		["tip", "read", 5, "open"], ["tip", "answer", 8.10, "measured"], ["stake", "step", "talk", "told"],
		["stake", "choose", pick, "settled"]]

func test_both_endings() -> String:
	for pick: String in ["share", "back"]:
		var why: String = First.new()._with_farm(_play.bind(pick))
		if why != "": return why
	return ""

func _play(farm: Node, _w: Node, pick: String) -> String:
	farm.side_quests()
	if farm.quest_state.has(P.ID): return "Early offer."
	Offers._before_patch(farm)
	farm.side_quests()
	if not P.offered(farm): return "No offer."
	var before: Array = [farm.credits, farm.lab_xp]
	for deed: Array in deeds(pick):
		stand(farm, Host, deed[0])
		if deed[1] != "choose" and farm.side_choose(P.ID, pick).ok: return "Early choice."
		var reply: Dictionary = farm.call("side_" + deed[1], P.ID, deed[2])
		if not reply.ok or farm.side_state[P.ID].stage != deed[3]: return "%s got %s" % [deed, reply]
		if deed[3] == "open" and P.hint("open", 3.0) in P.card(farm.side_state[P.ID], "tip").lines: return "Old hint."
	if farm.side_choose(P.ID, "back").ok or farm.side_state[P.ID].pick != pick: return "Choice changed."
	if not QuestEngine.is_done(farm, P.ID) or [farm.credits, farm.lab_xp] != [before[0], before[1] + 80]: return "Wrong reward."
	return reload(farm)

static func reload(farm: Node, hint: String = "") -> String:
	var copy: Node = Offers.new()._farm()
	var why: String = copy.farm_from_dict(Offers.new()._saved(farm))
	var row: Dictionary = copy.side_state[P.ID]
	if row != farm.side_state[P.ID] or (hint != "" and hint not in P.card(row, "tip").lines): why += " Lost hint or progress."
	copy.free()
	return why

func test_sums_and_limits() -> String:
	if not P.offset().is_equal_approx(Vector2(7.7, 28.7)) or P.error_m() != 0.5 or P.paint() != "7.7": return "Wrong lean."
	if not is_equal_approx(P.END - P.START, 8.10): return "Lost tape."
	for pair: Array in [["asked", 7.6, 7.8], ["open", 8.08, 8.12]]:
		for value: float in [pair[1], pair[2], pair[1] - 0.001, pair[2] + 0.001]:
			if P.new().judge(GameState, {"stage": pair[0]}, value).right != (value in pair): return "Wrong limit %s" % value
	return ""

func test_hints_and_hours() -> String:
	return First.new()._with_farm(func(farm: Node, _w: Node) -> String:
		Offers._before_patch(farm)
		farm.side_quests()
		var start: float = GameClock.elapsed_days
		for group: Array in [["asked", "gauge", {15.0: "end", 5.2: "ends", 10.15: "ends", 28.7: "down", 0.0: "middle"}],
				["summed", "gauge", {1.0: "range", 2.0: "range"}], ["open", "tip", {8.4: "zero", 8.7: "add", 7.0: "compare"}]]:
			stand(farm, Host, group[1])
			farm.side_state[P.ID].stage = group[0]
			farm.side_state[P.ID].found = 0
			if farm.side_answer(P.ID, 1.0).ok or GameClock.elapsed_days != start: return "Early answer charged."
			farm.side_state[P.ID].found = 63 if group[0] == "open" else 15
			for v: float in group[2]:
				var reply: Dictionary = farm.side_answer(P.ID, v)
				var hint: String = P.hint(group[0], v)
				if reply.ok or not reply.line.ends_with(hint) or not hint.begins_with(P.line(group[2][v]).split("%")[0]): return "Wrong hint %s" % reply
				if absf((GameClock.elapsed_days - start) * 1440 - 60) > 1e-6: return "Wrong hour %s" % v
				var why: String = reload(farm, hint)
				if why != "": return why
				GameClock.elapsed_days = start
		return "")

func test_day_zero_old_save_and_no_well() -> String:
	return First.new()._with_farm(func(farm: Node, _w: Node) -> String:
		GameClock.elapsed_days = 0.0
		var saved: Dictionary = Offers.new()._saved(farm)
		saved.side_state.erase(P.ID)
		var why: String = farm.farm_from_dict(saved)
		Offers._done(farm, "door_grease")
		farm.side_quests()
		return why if farm.side_state[P.ID] == SideCase.EMPTY and not P.offered(farm) and not farm.side_step(P.ID, "talk").ok else "Missing well.")

func test_every_barrel_pays_the_same() -> String:
	var base: Array = []
	for stage: String in ["before", ""] + P.STAGES + ["back"]:
		var why: String = First.new()._with_farm(_sell.bind(stage, base))
		if why != "": return why
	return ""

func _sell(farm: Node, w: Node, stage: String, base: Array) -> String:
	var batch := preload("res://tests/test_marmalade_run.gd").new()
	if stage != "before":
		Offers._done(farm, "door_grease")
		farm.side_quests()
		farm.side_state[P.ID].stage = "settled" if stage == "back" else stage
		farm.side_state[P.ID].pick = {"settled": "share", "back": "back"}.get(stage, "")
	var pad: Vector3 = batch._sold(farm, w)
	var roz: int = farm.barrel_state.paid
	farm.marmalade_next()
	farm.marmalade_secret.settle = 0
	farm.marmalade_valve(8)
	batch._full(farm)
	var rid: String = farm.ensure_player_rover(Host)
	farm.park_rover(rid, Transform3D(Basis.IDENTITY, pad))
	farm.marmalade_seal()
	farm.marmalade_load()
	farm.park_rover(rid, Transform3D(Basis.IDENTITY, RoverAutopilot.stop_position("bram_bay")))
	w.out.erase(Host)
	var cr: int = farm.credits
	if not farm.marmalade_sell(1, rid).ok or roz <= 0: return "Sale failed at " + stage
	if base.is_empty(): base.assign([roz, farm.credits - cr])
	return "" if base == [roz, farm.credits - cr] else "Pay changed at " + stage
