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
	var audit: Dictionary = by_id.get("warmly_dispatch", {})
	if by_id.size() != 2 or paid.get("pay") != "25 CR" or not "25 CR" in QuestLog.title_text(paid):
		return "A paying quest shows its credits: %s" % [QuestLog.title_text(paid)]
	if audit.get("pay") != "100 lab XP, 1 quest point" or not "100 lab XP, 1 quest point" in QuestLog.title_text(audit):
		return "The audit shows its XP and point: %s" % [QuestLog.title_text(audit)]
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


func test_fronted_seed_quote_is_what_is_paid() -> String:
	var gs: GameStateScript = GameStateScript.new()
	gs.harvest_bin.append({ "crop_id": "dust_turnip", "in_spec": true, "advance": 9 })
	var quote := gs.lin_bin_quote()
	var value := gs.harvest_bin_value()
	gs.harvest_bin.append({ "crop_id": "dust_turnip", "in_spec": true })
	var mixed := gs.lin_bin_quote()
	gs.harvest_bin.pop_back()
	var before := gs.credits
	var paid := gs.sell_harvest_to_lin()
	var credited := gs.credits - before
	gs.free()
	if value != 27 or paid != 27 or credited != 27:
		return "A fronted turnip pays 27 CR: %d / %d / %d" % [value, paid, credited]
	if not "Dust Turnip 27 CR each after the 9 CR seed advance" in quote or "36 CR" in quote:
		return "The quote must be net of the advance: %s" % quote
	if not "27 CR each after" in mixed or not "Dust Turnip 36 CR each" in mixed:
		return "Fronted and paid-up turnips need separate quotes: %s" % mixed
	return ""


func test_a_mixed_bin_pays_each_turnip_its_own_price() -> String:
	var fronted: Dictionary = { "crop_id": "dust_turnip", "in_spec": true, "advance": 9 }
	var owned: Dictionary = { "crop_id": "dust_turnip", "in_spec": true }
	for pair: Array in [[fronted, owned], [owned, fronted]]:
		var gs: GameStateScript = GameStateScript.new()
		for entry: Dictionary in pair:
			gs.harvest_bin.append(entry.duplicate())
		var value: int = gs.harvest_bin_value()
		var before: int = gs.credits
		var paid: int = gs.sell_harvest_to_lin()
		var again: int = gs.sell_harvest_to_lin()
		var credited: int = gs.credits - before
		var left: int = gs.harvest_bin.size()
		gs.free()
		if value != 63 or paid != 63 or again != 0 or credited != 63 or left != 0:
			return "A fronted and an owned turnip pay 27 and 36 CR once: %d / %d / %d / %d, %d left" % [value, paid, again, credited, left]
	return ""


func test_trader_batch_is_not_unit_times_count() -> String:
	var gs: GameStateScript = GameStateScript.new()
	gs.walk_collectibles["hydro_greens"] = 10
	var level := gs.skill_level("trading")
	var value := TradeRules.value_of("walk_collectibles/hydro_greens")
	var quote := TradeRules.sell_quote(gs, "sell_greens", gs.local_player_id)
	var before := gs.credits
	var refused := gs.trade_sell("sell_greens", 10)
	var got := gs.credits - before
	var receipt: String = "\n".join(gs.phone_log)
	gs.free()
	# Numbers pinned independently of TradeRules: at level 1, one green pays 2 CR, ten pay 21 CR.
	if level != 1 or refused != "" or got != 21 or got != TradeRules.sell_pay(value, 10, level):
		return "Ten greens at level %d must pay 21 CR: got %d (%s)" % [level, got, refused]
	if not "Sold 10 " in receipt or not "for 21 CR" in receipt or not "Trader pays 2 CR for one." in receipt:
		return "The receipt must show 10 sold for 21 CR and the 2 CR unit quote: " + receipt
	return "" if quote == "Trader pays 2 CR for one." else "Unit quote wrong: " + quote


func test_gift_quote_uses_gift_name() -> String:
	var gs: GameStateScript = GameStateScript.new()
	gs.harvest_bin.append({ "gift_id": "hen_egg", "group_id": "dome_hen", "gift_price": 12 })
	var quote := gs.lin_bin_quote()
	gs.free()
	if not "Egg 12 CR" in quote or "Hen Egg" in quote:
		return "A hen gift is named from animals.json: %s" % quote
	return ""


func test_guest_sell_shows_refusal_not_a_quote() -> String:
	var was_guest: bool = FarmCommands.guest
	var was_remote: Callable = FarmCommands.remote
	FarmCommands.guest = true
	FarmCommands.remote = Callable()
	var why: String = FarmCommands.local_refusal(&"sell_harvest_to_lin")
	var paid: Variant = await FarmCommands.request(&"sell_harvest_to_lin")
	var local_text: String = FarmCommands.nothing_sold_text(why, "player_1")
	# A host answer of plain 0 carries no reason: no 'empty' claim, quote stays true.
	var host_text: String = FarmCommands.nothing_sold_text("", "player_1")
	FarmCommands.guest = was_guest
	FarmCommands.remote = was_remote
	if paid != 0 or why == "":
		return "An unreachable host must refuse locally with 0, got %s / '%s'" % [paid, why]
	if not why in local_text or "empty" in local_text:
		return "A local refusal must be shown as is: " + local_text
	if "empty" in host_text or "bay" in host_text or "bin" in host_text or not "No sale confirmed." in host_text or not " CR for a Dust Turnip (in spec)" in host_text:
		return "A host 0 needs a neutral line without an empty claim: " + host_text
	return ""


func test_bench_job_quest_shows_its_pay() -> String:
	var state := { "certified_in_three_fonts": { "steps_done": [], "done": -1 } }
	var rows: Array = QuestLog.build(QuestEngine.quests(), state, state)[QuestLog.OPEN]
	for row: Dictionary in rows:
		if str(row.get("id", "")) == "certified_in_three_fonts":
			return "" if "1 quest point (bench job: 200 CR)" in QuestLog.title_text(row) else "Got: " + QuestLog.title_text(row)
	return "The quest was not listed."


signal stall()


func test_guest_sale_timeout_is_not_a_refusal() -> String:
	var was_guest: bool = FarmCommands.guest
	var was_remote: Callable = FarmCommands.remote
	FarmCommands.guest = true
	FarmCommands.remote = func(_action: StringName, _arguments: Array) -> Variant: return null
	var paid: Variant = await FarmCommands.request(&"sell_harvest_to_lin")
	var stalled: String = FarmCommands.nothing_sold_text("", "player_1")
	FarmCommands.remote = func(_action: StringName, _arguments: Array) -> Variant: return 0
	var refused: Variant = await FarmCommands.request(&"sell_harvest_to_lin")
	var refused_text: String = FarmCommands.nothing_sold_text("", "player_1")
	# A stalled side request must not turn a later host 0 into a timeout.
	FarmCommands.remote = func(_action: StringName, _arguments: Array) -> Variant: return null
	var side: Variant = await FarmCommands.request(&"report_place", ["dome", 0])
	var side_text: String = FarmCommands.nothing_sold_text("", "player_1")
	var local_text: String = FarmCommands.nothing_sold_text("The host is far.", "player_1")
	# A stalled sale whose wait was cancelled must not taint the next sale's 0.
	FarmCommands.remote = func(_action: StringName, _arguments: Array) -> Variant:
		await stall
		return null
	var first: Callable = func() -> void: await FarmCommands.request(&"sell_harvest_to_lin")
	first.call()
	FarmCommands.cancel_wait()
	FarmCommands.remote = func(_action: StringName, _arguments: Array) -> Variant: return 0
	await FarmCommands.request(&"sell_harvest_to_lin")
	stall.emit()
	var stale_text: String = FarmCommands.nothing_sold_text("", "player_1")
	# A second press while the host stalls is refused locally and must not hide the timeout.
	FarmCommands.remote = func(_action: StringName, _arguments: Array) -> Variant:
		await stall
		return null
	var third: Callable = func() -> void: await FarmCommands.request(&"sell_harvest_to_lin")
	third.call()
	var pressed: Variant = await FarmCommands.request(&"sell_harvest_to_lin")
	stall.emit()
	var double_text: String = FarmCommands.nothing_sold_text("", "player_1")
	FarmCommands.guest = was_guest
	FarmCommands.remote = was_remote
	if paid != 0 or refused != 0:
		return "Both must still read as 0: %s / %s" % [paid, refused]
	if stalled != FarmCommands.NO_ANSWER_SALE_TEXT:
		return "A timeout must say so: " + stalled
	if side != "The host gave no answer." or "No answer" in stale_text:
		return "The side request must have timed out (%s), and a stale reply must not taint a sale: %s" % [side, stale_text]
	if pressed != 0 or double_text != FarmCommands.NO_ANSWER_SALE_TEXT:
		return "A refused second press must leave the timeout visible: %s / %s" % [pressed, double_text]
	if "No answer" in side_text or not "The host is far." in local_text:
		return "A side request must not set the sale timeout, and a local reason must win: %s / %s" % [side_text, local_text]
	if "No answer" in refused_text or not "No sale confirmed." in refused_text:
		return "A host 0 must stay a plain no-sale line, and clear the timeout: " + refused_text
	return ""
