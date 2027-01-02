extends RefCounted
## The pages a player seldom opens stand on paper too (slice 1259): the saved farms, The Long Recal,
## Kestrel's list with its pages, the curio bench, Form T-4 and the water plant.

const Paper := preload("res://tests/test_paper_pages.gd")
const PC := Vector2i(1920, 1080)


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


func _frames(count: int) -> void:
	for i: int in count:
		await (Engine.get_main_loop() as SceneTree).process_frame


func _helper(name: String) -> RefCounted:
	return (load("res://tests/test_%s.gd" % name) as GDScript).new()


## "" when `page` is one paper sheet with a picture in sight and every word on it reads well.
func _on_paper(page: Node, name: String) -> String:
	var sheets: int = 0
	for panel: Node in page.find_children("*", "PanelContainer", true, false):
		if (panel as Control).is_visible_in_tree() and (panel as Control).theme_type_variation == ScopeTheme.SHELL:
			sheets += int(((panel as Control).get_theme_stylebox(&"panel") as StyleBoxFlat).bg_color == NotebookPaper.PAPER)
	if sheets != 1:
		return "%s has %d paper sheets." % [name, sheets]
	if page.find_children("*", "", true, false).filter(func(node: Node) -> bool: return node is PaperSticker and (node as Control).is_visible_in_tree()).is_empty():
		return "%s has no picture." % name
	for word: Node in page.find_children("*", "Label", true, false) + page.find_children("*", "Button", true, false):
		var shown := word as Control
		if not shown.is_visible_in_tree() or str(word.get("text")).strip_edges() == "":
			continue
		var off: bool = word is Button and (word as Button).disabled
		var ink: Color = shown.get_theme_color(&"font_disabled_color" if off else &"font_color")
		var reads: float = Paper._contrast(ink, _behind(shown, off))
		if reads < Paper.READS:
			return "On %s, '%s' reads at %.1f to 1." % [name, word.get("text"), reads]
	return ""


## The color the words of `word` stand on: its own box, or the nearest one around it.
func _behind(word: Control, off: bool) -> Color:
	var at: Node = word
	while at is Control:
		if at is ColorRect:
			return (at as ColorRect).color
		var kind: StringName = &"panel" if at is PanelContainer or at is Panel else &"disabled" if off and at == word else &"normal"
		var box := (at as Control).get_theme_stylebox(kind) as StyleBoxFlat if at is PanelContainer or at is Panel or at is Button or at is Label else null
		if box != null and box.draw_center and box.bg_color.a > 0.9:
			return box.bg_color
		at = at.get_parent()
	return Color.BLACK


func test_the_saved_farms_stand_on_paper() -> String:
	var shelf: RefCounted = _helper("farm_shelf")
	return shelf._on_a_shelf(func() -> String:
		shelf._start(4)
		shelf._put_text(shelf.TWO, "damaged")
		DirAccess.remove_absolute(shelf.TWO + ".bak")
		var page := FarmShelfUI.new()
		_root().add_child(page)
		var problem: String = _on_paper(page, "The saved farms")
		shelf._press(page, "REMOVE", 0)
		if problem == "":
			problem = _on_paper(page, "The question before a farm goes")
		for label: Node in page.find_children("*", "Label", true, false):
			if (label as Label).text.contains("user://"):
				problem = "A farm that won't open shows its file's path: '%s'." % (label as Label).text
		page.free()
		return problem)


func test_the_long_recal_stands_on_paper() -> String:
	return await _helper("long_recal_ui")._at_bench(func(bench: CalBenchUI) -> String:
		var page: LongRecalUI = bench._recal
		page.open()
		await _frames(2)
		var problem: String = _on_paper(page, "The offer")
		GameState.recal_start([])
		page.open()
		await _frames(2)
		if problem == "":
			problem = _on_paper(page, "The recal")
		page.close()
		return problem)


func test_kestrels_pages_stand_on_paper() -> String:
	var problem: String = await _helper("long_list_ui")._open(func(list: LongListUI) -> String:
		list.pick("fountain")
		return _on_paper(list, "The yard's page"))
	if problem == "":
		problem = await _helper("long_list_gifts")._open(func(list: LongListUI, page: LongListGifts) -> String:
			page.pick("market_clock")
			return _on_paper(list, "The station's page"))
	if problem == "":
		problem = await _helper("pets_page")._open(func(list: LongListUI, page: PetsPage) -> String:
			page.pick("tortoise")
			return _on_paper(list, "The pets' page"))
	return problem


## The jar may hold more than the moon costs. Its fill still stops at the top of the jar.
func test_the_moons_page_stands_on_paper_with_a_full_jar() -> String:
	return await _helper("own_moon_ui")._open({"jar": OwnMoon.price() * 2}, func(page: LotsPage, list: LongListUI) -> String:
		await _frames(2)
		if page._fill.size.x > page._bar.size.x + 0.5 or page._fill.size.x < page._bar.size.x * 0.9:
			return "The jar is %.0f wide and its fill %.0f." % [page._bar.size.x, page._fill.size.x]
		return _on_paper(list, "The moon's page"))


func test_the_curio_bench_stands_on_paper() -> String:
	var bench: RefCounted = _helper("curio_bench_ui")
	var seen: Array[String] = [""]
	var problem: String = await bench._run(func() -> void:
		var piece: Dictionary = bench._pieces()[0]
		GameState.curios = CurioCase.with_carried(GameState.curios, piece.curio, GameState.local_player_id)
		bench._open()
		for press: String in ["", piece.curio, CurioCase.shown(bench.SEED, piece.curio).test]:
			if press != "":
				bench._press(press)
			await _frames(1)
			if seen[0] == "":
				seen[0] = _on_paper(_page(CurioBenchUI), "The curio bench after '%s'" % press))
	return problem if problem != "" else seen[0]


func test_form_t4_stands_on_paper_and_spells_out_its_units() -> String:
	var form: RefCounted = _helper("form_t4_ui")
	var seen: Array[String] = [""]
	var problem: String = await form._run(func() -> void:
		var from := Node.new()
		_root().add_child(from)
		GameState.transfer_state = TransferCase.begin()
		TransferUI.open_for(from)
		await _frames(1)
		seen[0] = _on_paper(form._screen(), "Form T-4")
		await form._press("sign")
		form._go("case")
		await _frames(1)
		if seen[0] == "":
			seen[0] = _on_paper(form._screen(), "The case")
		var keys: Array = form._screen().find_children("*", "Button", true, false).filter(func(key: Button) -> bool: return key.text.contains("ice bath"))
		if seen[0] == "" and (keys.size() != 1 or not (keys[0] as Button).text.contains("30 minutes")):
			seen[0] = "The ice bath's key does not say it takes 30 minutes."
		from.free())
	return problem if problem != "" else seen[0]


## The panel was left many screens tall when its words were first laid out in a narrow column.
func test_the_water_plant_stands_on_paper_and_fits_the_screen() -> String:
	var plant: RefCounted = _helper("water_plant_ui")
	var root: Window = _root()
	var held: Array = [root.size, root.content_scale_size]
	var seen: Array[String] = [""]
	var problem: String = await plant._run(func() -> void:
		for spot: String in WaterPlantUI.SPOTS:
			root.size = Vector2i(844, 390)
			root.content_scale_size = GameSettings.units_for(root.size)
			plant._open(WaterPlantUI.spot_at(spot))
			root.size = PC
			root.content_scale_size = GameSettings.units_for(PC)
			await _frames(8)
			var page := _page(WaterPlantUI) as WaterPlantUI
			var panel: Rect2 = page._panel.get_global_rect()
			if seen[0] == "":
				seen[0] = _on_paper(page, "The water plant's " + spot)
			if seen[0] == "" and (panel.size.y > page._wanted().y + 1.0 or not panel.encloses(page._body.get_global_rect())):
				seen[0] = "At the %s the panel is %s and its rows %s." % [spot, panel, page._body.get_global_rect()])
	root.size = held[0]
	root.content_scale_size = held[1]
	return problem if problem != "" else seen[0]


## The page of `kind` that is open now.
func _page(kind: GDScript) -> Node:
	var open: Array = _root().find_children("*", "", true, false).filter(func(node: Node) -> bool:
		return is_instance_of(node, kind) and not node.is_queued_for_deletion())
	return open.back() if not open.is_empty() else null
