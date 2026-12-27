extends RefCounted
## Every panel writes 24 953 CR with the space, as SP811.integer does, never 24953 CR.

const PanelPad: GDScript = preload("res://tests/test_panel_pad.gd")
const RICH: int = 24953


## "" if `text` has the amount with its space, and no figure of five digits in a row.
func _spaced(what: String, text: String) -> String:
	if RegEx.create_from_string("\\d{5}").search(text) != null:
		return "%s runs the figures together: %s" % [what, text]
	return "" if SP811.integer(RICH) in text else "%s should show %s: %s" % [what, SP811.integer(RICH), text]


## Runs `check` while that record's `field` is RICH, and puts the shipped table back.
func _at_price(table: StringName, list: String, id: String, field: String, check: Callable) -> String:
	var records: Dictionary = DataManager._records[table]
	var shipped: Dictionary = records[list]
	var dear: Dictionary = shipped.duplicate()
	dear[StringName(id)] = (shipped[StringName(id)] as Dictionary).duplicate(true)
	dear[StringName(id)][field] = RICH
	records[list] = dear
	var problem: String = await check.call()
	records[list] = shipped
	return problem


func test_the_fabrication_bench_and_the_trader() -> String:
	return await PanelPad.new()._on_a_farm(func(holder: Node) -> String:
		GameState.credits = RICH
		var bench := FabBenchUI.new()
		holder.add_child(bench)
		bench.open()
		for job: int in bench._jobs.item_count:
			bench._jobs.select(job)
			bench._refresh()
			var problem: String = _spaced("The bench", " ".join(bench._cost.get_children().map(func(cell: Label) -> String: return cell.text)))
			if problem != "":
				return problem
		bench.close()
		var trader := TraderUI.new()
		holder.add_child(trader)
		trader.open()
		var kinds: Array[String] = []
		for line: int in trader._lines.item_count:
			trader._lines.select(line)
			trader._refresh()
			var kind: String = trader._lines.get_selected_metadata().kind
			kinds.append(kind)
			if kind == "buy":
				var problem: String = _spaced("The trader", trader._quote.text + " " + trader._held.text)
				if problem != "":
					return problem
		var row: int = kinds.find("sell")
		if not "buy" in kinds or row < 0:
			return "The trader should buy and sell: %s" % [kinds]
		trader._lines.select(row)
		var good: String = trader._lines.get_selected_metadata().good
		trader._units.value = trader._units.max_value
		return await _at_price(&"trade_rates", "goods", good, "value", func() -> String:
			trader._refresh()
			return "" if RegEx.create_from_string("\\d{5}").search(trader._quote.text) == null else "The trader's pay: %s" % trader._quote.text))


func test_taming_a_pet() -> String:
	return await PanelPad.new()._on_a_farm(func(holder: Node) -> String:
		var panel := PetsUI.new()
		holder.add_child(panel)
		panel._nearby_species = func() -> String: return "goat"
		GameState.credits = RICH
		GameState.give_skill_xp("taming", GameState.xp_for_level(21), GameState.local_player_id)
		GameState._ensure_animal_state("dome_goat").trust = 3
		GameState.player_places[GameState.local_player_id] = [ZonePresence.FARM, 0]
		GameState.rover_transforms[GameState.ROVER] = Transform3D(Basis.IDENTITY, WildAnimals.HOME_SPOTS.plateau_rim)
		return await _at_price(Pets.TABLE, "species", "goat", "cost", func() -> String:
			panel._refresh()
			for button: Node in panel._rows.get_children():
				if button is Button and (button as Button).text.begins_with("Tame "):
					return _spaced("Pets", (button as Button).text)
			return "The panel should offer to tame a goat."))


func test_lins_quotes() -> String:
	var farm: Node = (load("res://scripts/autoload/GameState.gd") as GDScript).new()
	farm.build_registry()
	var problem: String = await _at_price(farm.CROPS_TABLE, "", "dust_turnip", "base_sell_credits", func() -> String:
		var price: String = SP811.integer(farm.lin_pays({ "crop_id": "dust_turnip", "in_spec": true }))
		farm.harvest_bin.assign([{ "crop_id": "dust_turnip", "in_spec": true, "advance": 10500 }])
		for line: String in [farm.lin_crop_quote("dust_turnip"), farm.lin_base_quote("dust_turnip"), farm.lin_bin_quote()]:
			if RegEx.create_from_string("\\d{5}").search(line) != null:
				return "Lin runs the figures together: %s" % line
		return "" if price in farm.lin_crop_quote("dust_turnip") and SP811.integer(10500) in farm.lin_bin_quote() \
				else "Lin should say %s: %s" % [price, farm.lin_crop_quote("dust_turnip")])
	farm.free()
	return problem


func test_the_wallet_says_it_cannot_pay() -> String:
	var farm: Node = (load("res://scripts/autoload/GameState.gd") as GDScript).new()
	farm.build_registry()
	farm.credits = RICH - 1
	var bed: String = Substrates.all()[0]["id"]
	var problem: String = await _at_price(&"substrates", "substrates", bed, "price", func() -> String:
		return _refusal("Lin's beds", farm.buy_substrate(bed)))
	var piece: String = str(House.pieces().filter(func(row: Dictionary) -> bool: return str(row.get("source", "")) == "shop")[0]["id"])
	if problem == "":
		problem = await _at_price(&"decor", "pieces", piece, "price", func() -> String:
			return _refusal("The house shop", farm.buy_decor(piece)))
	farm.free()
	return problem


## A refusal that names the price and what the wallet holds, both with their space.
func _refusal(what: String, text: String) -> String:
	var want: String = "Needs %s CR; the wallet holds %s." % [SP811.integer(RICH), SP811.integer(RICH - 1)]
	return "" if text == want else "%s should say '%s', not '%s'" % [what, want, text]


func test_the_trays() -> String:
	return await PanelPad.new()._on_a_farm(func(holder: Node) -> String:
		GameState.credits = RICH
		var crop: Dictionary = DataManager.get_records(&"hydro_crops", "crops").filter(func(row: Dictionary) -> bool: return not HydroRules.is_spice(row))[0]
		var problem: String = _spaced("What you have", HydroRules.planting_text(GameState, crop, 50))
		if problem != "":
			return problem
		var trays := HydroTrayUI.new()
		holder.add_child(trays)
		return await _at_price(&"hydro_crops", "crops", crop["id"], "solution_cost", func() -> String:
			var dear: Dictionary = DataManager.get_record(&"hydro_crops", crop["id"], "crops")
			GameState.credits = 0
			var row: String = _spaced("The tray's list", trays._crop_line(dear))
			return row if row != "" else _spaced("What it needs", HydroRules.planting_text(GameState, dear, 50))))


func test_the_traders_word() -> String:
	return await PanelPad.new()._on_a_farm(func(_holder: Node) -> String:
		var sale: Dictionary = DataManager.get_records(&"trade_rates", "lines").filter(func(line: Dictionary) -> bool: return line.get("kind") == "sell")[0]
		return await _at_price(&"trade_rates", "goods", str(sale["good"]), "value", func() -> String:
			var one: String = TradeRules.sell_quote(GameState, str(sale["id"]), GameState.local_player_id)
			var said: Array[String] = []
			var hear := func(text: String) -> void: said.append(text)
			GameState.phone_message.connect(hear)
			TradeRules._add(GameState, str(sale["good"]), 2)
			var refusal: String = TradeRules.execute(GameState, str(sale["id"]), "sell", 2, GameState.local_player_id)
			GameState.phone_message.disconnect(hear)
			for text: String in [one] + said:
				if RegEx.create_from_string("\\d{5}").search(text) != null:
					return "The trader runs the figures together: %s" % text
			return "" if said.size() == 1 and "Sold 2 " in said[0] and "CR for one." in one else "The trader should buy two: %s %s %s" % [refusal, one, said]))


func test_lins_beds() -> String:
	return await PanelPad.new()._on_a_farm(func(holder: Node) -> String:
		return await _at_price(&"substrates", "substrates", Substrates.all()[0]["id"], "price", func() -> String:
			var talk := ConversationUI.new()
			talk.npc_id = "lin"
			talk._character = NpcMoods.definition("lin")
			holder.add_child(talk)
			await (Engine.get_main_loop() as SceneTree).process_frame
			talk._path.assign([ConversationUI.BED])
			talk._refresh()
			var buys: Array[String] = []
			for button: Button in talk._choices:
				if button.text.contains(" CR"):
					buys.append(button.text)
			talk.free()
			return _spaced("Lin", " ".join(buys))))
