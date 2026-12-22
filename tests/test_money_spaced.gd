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
	var problem: String = check.call()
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
		return _at_price(&"trade_rates", "goods", good, "value", func() -> String:
			trader._refresh()
			return "" if RegEx.create_from_string("\\d{5}").search(trader._quote.text) == null else "The trader's pay: %s" % trader._quote.text))


func test_taming_a_pet() -> String:
	return await PanelPad.new()._on_a_farm(func(holder: Node) -> String:
		var panel := PetsUI.new()
		holder.add_child(panel)
		panel._nearby_species = func() -> String: return "goat"
		return _at_price(Pets.TABLE, "species", "goat", "cost", func() -> String:
			panel._refresh()
			for button: Node in panel._rows.get_children():
				if button is Button and (button as Button).text.begins_with("Tame "):
					return _spaced("Pets", (button as Button).text)
			return "The panel should offer to tame a goat."))


func test_lins_quotes() -> String:
	var farm: Node = (load("res://scripts/autoload/GameState.gd") as GDScript).new()
	farm.build_registry()
	var problem: String = _at_price(farm.CROPS_TABLE, "", "dust_turnip", "base_sell_credits", func() -> String:
		var price: String = SP811.integer(farm.lin_pays({ "crop_id": "dust_turnip", "in_spec": true }))
		farm.harvest_bin.assign([{ "crop_id": "dust_turnip", "in_spec": true, "advance": 10500 }])
		for line: String in [farm.lin_crop_quote("dust_turnip"), farm.lin_base_quote("dust_turnip"), farm.lin_bin_quote()]:
			if RegEx.create_from_string("\\d{5}").search(line) != null:
				return "Lin runs the figures together: %s" % line
		return "" if price in farm.lin_crop_quote("dust_turnip") and SP811.integer(10500) in farm.lin_bin_quote() \
				else "Lin should say %s: %s" % [price, farm.lin_crop_quote("dust_turnip")])
	farm.free()
	return problem
