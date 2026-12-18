extends "res://tests/coop_net.gd"

const Beds = preload("res://scripts/autoload/CoopBeds.gd")
const Clock = preload("res://scripts/autoload/GameClock.gd")


func test_story_and_paid_rows() -> String:
	var state := {}
	for id: String in ["first_water", "warmly_dispatch"]:
		state[id] = { "steps_done": [], "done": -1 }
	var rows: Array = QuestLog.build(QuestEngine.quests(), state, state)[QuestLog.OPEN]
	var by_id := {}
	for row: Dictionary in rows:
		by_id[str(row.get("id", ""))] = row
	var paid: Dictionary = by_id.get("first_water", {})
	var unpaid: Dictionary = by_id.get("warmly_dispatch", {})
	if by_id.size() != 2 or paid.get("pay") != "25 CR" or not "25 CR" in QuestLog.title_text(paid):
		return "A paying quest shows its credits: %s" % [QuestLog.title_text(paid)]
	if unpaid.get("pay") != "no pay" or not "no pay" in QuestLog.title_text(unpaid):
		return "A zero-credit quest shows no pay: %s" % [QuestLog.title_text(unpaid)]
	return ""


func test_lin_and_trader_unit_quotes() -> String:
	var gs: GameStateScript = GameStateScript.new()
	var empty := gs.lin_bin_quote()
	var off := gs.lin_pays({ "crop_id": "dust_turnip", "in_spec": false })
	var refused := gs.trade_sell("sell_greens", 1)
	gs.harvest_bin.append({ "crop_id": "dust_turnip", "in_spec": true })
	var paid := gs.sell_harvest_to_lin()
	var line: String = gs.phone_log.back()
	gs.free()
	if not ("%d CR each in spec, %d CR off spec" % [paid, off]) in empty or not ("%d CR each" % paid) in line:
		return "Missing Lin prices: %s / %s" % [empty, line]
	return "" if "CR for one" in refused else "Missing trader quote: " + refused


func test_trader_receipt_and_trust_are_not_replayed() -> String:
	var gs: GameStateScript = GameStateScript.new()
	gs.walk_collectibles["hydro_greens"] = 10
	var refused := gs.trade_sell("sell_greens", 10)
	gs.change_credibility(2, "job done")
	var first := gs.phone_replay_lines(6)
	var second := gs.phone_replay_lines(6)
	gs.free()
	if refused != "" or not "Sold 10" in "\n".join(first) or not "CR for one" in "\n".join(first):
		return "Missing batch receipt: %s" % [first]
	if not first.has("Trust +2: job done") or not second.is_empty():
		return "Sale and trust should appear once: %s / %s" % [first, second]
	return ""


func test_total_starts_at_zero() -> String:
	var gs: GameStateScript = GameStateScript.new()
	var title := SkillsUI.total_level_text(gs)
	var total := QuestEngine.total_level(gs, "player_1")
	gs.free()
	return "" if title == "Total level 0" and total == 0 else title


func test_sleep_with_expired_hygrometer_preserves_trust() -> String:
	var host := _host()
	var clock := Clock.new()
	var beds := Beds.new()
	var gs: GameStateScript = GameStateScript.new()
	gs._set_up_farm(351)
	beds.start(host, clock)
	clock.day_started.connect(gs._on_day_started)
	var before := gs.credibility
	var why := beds.go_to_bed("player_1")
	var ok := why == "" and clock.get_day_index() == 2 and gs.credibility == before
	gs.free()
	beds.free()
	clock.free()
	return _finish("" if ok else "An idle sleep must reach day two with unchanged trust.")


func test_trust_reason_reports_actual_loss() -> String:
	var gs: GameStateScript = GameStateScript.new()
	gs.credibility = 2
	gs._credibility_after_calibration({ "instrument_id": "hygrometer", "standard_overdue": true })
	var ok := gs.credibility == 0 and "Trust −2: used an overdue standard" in gs.phone_log
	gs.free()
	return "" if ok else "Expected the reason and clamped trust loss."
