extends RefCounted
## Slice 482. Fixed waters and named catches, independent of the species roll.

const State: GDScript = preload("res://scripts/autoload/GameState.gd")
const Walkers: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")
const StateHelper: GDScript = preload("res://tests/test_planboard_kestrel_ui.gd")
const ME: String = GameState.HOST_PLAYER_ID
const LAKE: String = "pucker_lake"
const IDS: Array[String] = PuckerFish.IDS
const LEVELS: Array[int] = [1, 1, 3, 8, 18, 1, 4, 9, 18, 22]
const VALUES: Array[int] = [0, 0, 0, 0, 0, 12, 18, 50, 90, 100]


func _farm() -> State:
	var gs: State = State.new()
	gs.build_registry()
	gs.set_world_seed(482)
	gs.local_player_id = ME
	return gs


func _fish(id: String) -> Dictionary:
	var span: Array = Fishing.species(id)["length_cm"]
	var cm: float = (float(span[0]) + float(span[1])) / 2.0
	return {"species": id, "length_cm": cm, "weight_kg": cm * 0.01, "stars": 1, "size_pos": 0.5}


func test_the_ten_have_pictures_levels_and_shared_difficulties() -> String:
	var page: Array[StringName] = Fishing.page_ids("pucker")
	if Fishing.all_species_ids() != Fishing.species_ids() + page + Fishing.page_ids("deep") + Fishing.page_ids("fry") or page.size() != 10 or Fishing.eligible(LAKE, 99) != IDS:
		return "The Register must follow the old log in file order."
	var difficulty: Dictionary = {"common": 0.3, "uncommon": 0.45, "rare": 0.6}
	for i: int in IDS.size():
		var id: String = IDS[i]
		var row: Dictionary = Fishing.species(id)
		if String(page[i]) != id or PuckerFish.picture(id) == null or row["spots"] != [LAKE]:
			return "Wrong Register row or missing picture at %s." % id
		if not is_equal_approx(float(row["difficulty"]), float(difficulty.get(row["rarity"], -1.0))):
			return "Unexpected difficulty for %s." % id
		if id in Fishing.eligible(LAKE, LEVELS[i] - 1) or not id in Fishing.eligible(LAKE, LEVELS[i]):
			return "Wrong level for %s." % id
		if int(row["value"]) != VALUES[i] or bool(row.get("release", false)) != (i < 5):
			return "Wrong catch value or release rule for %s." % id
	return ""


func _expected(stage: int, side: String, mouth: bool, night: bool) -> Array[String]:
	if side == "refuge":
		return IDS.slice(0, 5 if stage >= 5 else 0)
	if stage == 7:
		var ids: Array[String] = IDS.slice(0, 1)
		ids.append_array(IDS.slice(5, 10 if night else 9))
		return ids
	if stage == 6 and mouth:
		return [IDS[0], IDS[5]]
	return IDS.slice(0, [2, 3, 4, 4, 5, 1, 1][stage])


func test_every_window_including_the_trickle_and_the_night() -> String:
	for stage: int in 8:
		for side: String in ["open", "refuge"]:
			for mouth: bool in [false, true]:
				for night: bool in [false, true]:
					var here: Dictionary = {"stage": stage, "side": side, "mouth": mouth, "night": night}
					var got: Array[String] = Fishing.eligible(LAKE, 99, here)
					if got != _expected(stage, side, mouth, night):
						return "Wrong fish in %s: %s." % [here, got]
					if side == "open" and not IDS[0] in Fishing.eligible(LAKE, 1, here):
						return "No Dace at level one in %s." % here
	if Fishing.eligible(LAKE, 99, {"stage": 6, "side": "open"}) != [IDS[0], IDS[5]]:
		return "Leaving out mouth restricted the search."
	if Fishing.eligible(LAKE, 99, {"stage": 7}) != IDS:
		return "Leaving out side or night restricted the search."
	return ""


func test_the_dock_stays_open_and_only_the_west_floats_make_a_refuge() -> String:
	for stage: int in 8:
		for at: Vector2 in [PuckerLook.DOCK_AT, PuckerLook.NORTH_MOUTH, PuckerLook.REFUGE_AT + Vector2.LEFT * 3.6]:
			if PuckerLake.side_at(at, stage) != "open":
				return "No refuge at %s in stage %d." % [at, stage]
		for at: Vector2 in [PuckerLook.REFUGE_AT, PuckerLook.REFUGE_AT + Vector2.LEFT * 3.4]:
			if PuckerLake.side_at(at, stage) != ("refuge" if stage >= 5 else "open"):
				return "Wrong side at %s in stage %d." % [at, stage]
	if not PuckerLake.at_mouth(PuckerLook.NORTH_MOUTH + Vector2.RIGHT * 5.9) or PuckerLake.at_mouth(PuckerLook.NORTH_MOUTH + Vector2.RIGHT * 6.1):
		return "The mouth must reach six meters."
	return ""


func test_the_drip_has_its_own_bank() -> String:
	for stage: int in 8:
		for distance: float in [0.0, 3.4, 3.5, 3.6]:
			var at: Vector2 = PuckerLook.DRIP_AT + Vector2.UP * distance
			var want: String = "refuge" if stage >= 5 and distance <= 3.5 else "open"
			if PuckerLake.side_at(at, stage, "drip") != want or PuckerLake.side_at(at, stage) != "open":
				return "At %s in stage %d only The Drip should give %s." % [at, stage, want]
		for at: Vector2 in [PuckerLook.REFUGE_AT, PuckerLook.NORTH_MOUTH, PuckerLook.DOCK_AT]:
			if PuckerLake.side_at(at, stage, "drip") != "open":
				return "The Drip reached %s in stage %d." % [at, stage]
	return ""


func test_water_uses_the_bank_and_names_no_fish() -> String:
	var gs: State = _farm()
	var walkers: Node = Walkers.new()
	gs.walkers_node = walkers
	walkers.farm = gs
	var problems: Array[String] = []
	for stage: int in 8:
		gs.pucker_state["mark"] = "none" if stage == 0 else PuckerCase.QUEST_MARKS[stage - 1]
		for at: Vector2 in [PuckerLook.DOCK_AT, PuckerLook.REFUGE_AT, PuckerLook.NORTH_MOUTH]:
			walkers.stand(ME, Vector3(at.x, 0, at.y))
			var here: Dictionary = Fishing.water(gs, ME, LAKE)
			var side: String = PuckerLake.side_at(at, stage)
			if not Fishing.at_spot(gs, ME, LAKE) or here.get("stage") != stage or here.get("side") != side or here.get("mouth") != PuckerLake.at_mouth(at):
				problems.append("Wrong bank at %s: %s." % [at, here])
			var said: String = Fishing.water_text(gs, ME, LAKE).to_lower()
			if not said.begins_with("the water inside the floats is" if side == "refuge" else "the open water is"):
				problems.append("Unclear water at %s: %s." % [at, said])
			for id: StringName in Fishing.all_species_ids():
				if str(Fishing.species(String(id))["name"]).to_lower() in said or String(id) in said:
					problems.append("The water names %s." % id)
	for distance: float in [2.4, 2.6, 50.0]:
		var bank: Vector2 = PuckerLook.NORTH_MOUTH + Vector2.UP * distance
		walkers.stand(ME, Vector3(bank.x, 0, bank.y))
		if Fishing.at_spot(gs, ME, LAKE) != (distance <= Fishing.RIVER_REACH_M):
			problems.append("Wrong reach at %s." % bank)
	walkers.in_zone[ME] = {"zone": "away"}
	var unknown: Dictionary = Fishing.water(gs, ME, LAKE)
	if unknown.get("side") != "open" or unknown.get("mouth") != false or Fishing.at_spot(gs, ME, LAKE):
		problems.append("Unknown position gave %s." % [unknown])
	walkers.free()
	gs.free()
	return "\n".join(problems)


func test_releases_pay_xp_and_count_without_ever_entering_the_bag() -> String:
	var gs: State = _farm()
	var before: Dictionary = gs.pucker_state.duplicate()
	var credits: int = gs.credits
	var problems: Array[String] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 482
	for n: int in 2:
		var bags: Dictionary = gs.fish_bags.duplicate(true)
		var next: int = gs.fish_next_id
		gs.fish_tired = {}  # a rested lake: this pins the full XP
		for id: String in IDS.slice(0, 5):
			var xp: int = gs.skill_xp("fishing", ME)
			var got: Dictionary = Fishing.reel(gs, ME, {"ok": true, "species": id, "spot": LAKE}, 700, rng)
			if not got.get("released", false) or got.get("value") != 0 or got.get("bag") != [] or Fishing.value_of(id, 1.0, 10) != 0:
				problems.append("Bad release for %s: %s." % [id, got])
			if gs.fish_bags != bags or gs.fish_next_id != next or gs.credits != credits or Fishing.sell(gs, ME, id, "f1", 1)["ok"]:
				problems.append("Kept or paid credits for %s." % id)
			if gs.skill_xp("fishing", ME) <= xp or int(got.get("xp", 0)) < 8 or got.get("new") != (n == 0):
				problems.append("Bad XP or discovery for %s." % id)
			if Fishing.log_entry(gs, ME, id).get("count") != n + 1:
				problems.append("Lost a release of %s." % id)
		for id: String in IDS.slice(5):
			Fishing.record_catch(gs, ME, _fish(id))
	Fishing.record_catch(gs, ME, _fish("tilapia"))
	Fishing.record_catch(gs, "player_2", _fish(IDS[0]))
	if Fishing.pucker_catches(gs, ME) != 10 or Fishing.pucker_catches(gs, "player_2") != 1 or gs.pucker_state != before:
		problems.append("Only personal releases count, with no mark change.")
	gs.free()
	return "\n".join(problems)


func test_the_old_log_completes_alone_and_the_register_cannot_pay_it_again() -> String:
	var gs: State = _farm()
	var problems: Array[String] = []
	var slam: Dictionary = DataManager.get_record(&"skills", &"fish_grand_slam", "xp_sources")
	if "every legendary fish in the main log" not in slam.how:
		problems.append("The grand slam needs every legendary fish on the main page.")
	var old: Array[StringName] = Fishing.species_ids()
	if old.size() != 55:
		gs.free()
		return "The old log has %d fish." % old.size()
	for i: int in old.size():
		var fish: Dictionary = _fish(String(old[i]))
		var fresh: bool = Fishing.record_catch(gs, ME, fish)
		var earned: Array[String] = Fishing.xp_sources_for(gs, ME, fish, Fishing.species(fish["species"])["spots"][0], fresh)
		if gs.fish_paid.get(ME, {}).has("fish_grand_slam") != (Fishing.legendaries_found(gs, ME) == Fishing.legendary_ids().size()):
			problems.append("Wrong grand slam at fish %d." % (i + 1))
		if earned.has("fish_log_complete") != (i == 54):
			problems.append("Wrong completion at fish %d." % (i + 1))
	for id: String in IDS:
		# Leave all awards unclaimed, so a mistaken attempt to pay cannot hide.
		gs.fish_paid.clear()
		var fish: Dictionary = _fish(id)
		var fresh: bool = Fishing.record_catch(gs, ME, fish)
		var earned: Array[String] = Fishing.xp_sources_for(gs, ME, fish, LAKE, fresh)
		if not "fish_new_species" in earned or not "fish_pucker_lake" in earned or not gs.fish_paid.is_empty():
			problems.append("%s paid %s." % [id, earned])
		for source: String in ["fish_log_half", "fish_log_most", "fish_log_complete", "fish_grand_slam"]:
			if source in earned:
				problems.append("%s paid %s." % [id, source])
		if Fishing.species_found(gs, ME) != 55 or Fishing.log_lines(gs, ME).size() != 55:
			problems.append("%s changed the old log." % id)
	gs.free()
	return "\n".join(problems)


func test_one_daily_price_for_all_five_no_order_and_no_rick_bonus() -> String:
	var gs: State = _farm()
	var clock: float = GameClock.elapsed_days
	gs.player_skill_xp[ME] = {"fishing": gs.xp_for_level(99)}
	var problems: Array[String] = []
	for day: int in range(1, 29):
		GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 12.0)
		if Fishing.todays_order(gs, ME) in IDS:
			problems.append("Day %d ordered a lake fish." % day)
	for i: int in IDS.size():
		var id: String = IDS[i]
		Fishing.record_catch(gs, ME, _fish(id))
		if Fishing.can_be_ordered(gs, ME, id) or Fishing.rick_wants(id) or Fishing.price(id, 100, 0, "", true) != 100:
			problems.append("An order or Rick bonus for %s." % id)
		if i < 5:
			continue
		var uid: String = "f%d" % gs.fish_next_id
		var expected: int = roundi(VALUES[i] * Fishing.repeat_pct(i - 5) / 100.0)
		var deal: Dictionary = gs.sell_fish(id, uid, 1, ME)
		if deal.get("credits") != expected or Fishing.sold_today(gs, ME) != {"pucker": i - 4}:
			problems.append("Sale of %s should pay %d: %s." % [id, expected, deal])
	GameClock.elapsed_days = clock
	gs.free()
	return "\n".join(problems)


func test_old_farm_and_new_log_bags_and_market_round_trip() -> String:
	var clock: float = GameClock.elapsed_days
	var gs: State = _farm()
	var loaded: State = _farm()
	Fishing.record_catch(gs, ME, _fish("tilapia"))
	var old: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
	old.erase("pucker_state")
	var why: String = loaded.farm_from_dict(old)
	var problems: Array[String] = []
	if why != "" or loaded.fish_log != gs.fish_log or loaded.fish_bags != gs.fish_bags:
		problems.append("Lost the old catch: %s." % why)
	for id: String in IDS:
		Fishing.record_catch(gs, ME, _fish(id))
	var sold: Dictionary = gs.sell_fish(IDS[-1], "f%d" % gs.fish_next_id, 1, ME)
	var data: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
	why = loaded.farm_from_dict(data)
	if why != "" or loaded.fish_log != gs.fish_log or loaded.fish_bags != gs.fish_bags or loaded.fish_next_id != gs.fish_next_id:
		problems.append("Lost a new catch: %s." % why)
	if not sold["ok"] or loaded.fish_market != gs.fish_market or Fishing.sold_today(loaded, ME) != {"pucker": 1}:
		problems.append("Lost the lake's sale.")
	for id: String in IDS.slice(0, 5):
		var bad: Dictionary = data.duplicate(true)
		bad["fish_bags"][ME][id] = bad["fish_bags"][ME].get("tilapia")
		bad["fish_bags"][ME].erase("tilapia")
		if gs.farm_dict_problem(bad) == "":
			problems.append("Loaded a bag holding %s." % id)
	gs.free()
	loaded.free()
	GameClock.elapsed_days = clock
	return "\n".join(problems)


func test_only_kept_fish_can_be_cooked_or_mounted() -> String:
	return await StateHelper.new()._with_state(func() -> String:
		GameState.new_farm()
		GameState.player_skill_xp[ME] = {"cooking": GameState.xp_for_level(40), "decorating": GameState.xp_for_level(40)}
		GameState.player_places[ME] = [ZonePresence.DOME, 0]
		GameState.credits = 5000
		for i: int in IDS.size():
			var id: String = IDS[i]
			GameState.harvest_bin.append({"crop_id": "biscuit_reed", "in_spec": true})
			Fishing.record_catch(GameState, ME, _fish(id))
			var cooked: Dictionary = preload("res://tests/helpers/cook.gd").cook(GameState, "fish_fry", ME)
			if cooked["ok"] != (i >= 5) or not Fishing.fish_items(GameState, ME).is_empty():
				return "Wrong cooking result for %s: %s." % [id, cooked]
			var why: String = GameState.buy_decor("decor_trophy_mount", ME)
			if why != "":
				return why
			var uid: String = "f%d" % (GameState.fish_next_id + 1)
			Fishing.record_catch(GameState, ME, _fish(id))
			why = GameState.mount_trophy(uid, "decor_trophy_mount", Vector3i.ZERO, 0, ME)
			if why.is_empty() != (i >= 5) or not Fishing.fish_items(GameState, ME).is_empty():
				return "Wrong trophy result for %s: %s." % [id, why]
			if i >= 5:
				if GameState.house_state["pieces"][-1]["extra"]["species"] != id:
					return "Wrong trophy on the wall for %s." % id
				GameState.house_state["pieces"].clear()
		return "")


func test_the_register_hides_unseen_fish_and_shows_personal_bests() -> String:
	var gs: State = _farm()
	var dace: Dictionary = _fish(IDS[0])
	dace["length_cm"] = 14.2
	Fishing.record_catch(gs, ME, dace)
	Fishing.record_catch(gs, ME, _fish(IDS[0]))
	Fishing.record_catch(gs, "player_2", _fish(IDS[1]))
	var sections: Array[Dictionary] = Notebook.sections(Notebook.REGISTER, gs, ME)
	gs.free()
	if sections.size() != 1 or sections[0]["title"] != "ODILE'S REGISTER" or sections[0]["whose"] != Notebook.YOURS or Notebook.tally(sections) != [1, 10]:
		return "Wrong Register section or tally."
	for i: int in IDS.size():
		var row: Dictionary = sections[0]["rows"][i]
		var fish: Dictionary = Fishing.species(IDS[i])
		var want: String = "Best %s cm. %s" % [SP811.number(14.2, 1), fish["card"]] if i == 0 else fish["hint"]
		if row["id"] != IDS[i] or row["found"] != (i == 0) or row["name"] != (fish["name"] if i == 0 else "???") or row["text"] != want:
			return "Wrong Register row: %s." % [row]
	return ""


func test_register_art_and_all_nine_tabs_fit_at_each_text_size() -> String:
	return await StateHelper.new()._with_state(func() -> String:
		GameState.new_farm()
		var root: Window = (Engine.get_main_loop() as SceneTree).root
		var prior: float = root.content_scale_factor
		var problems: Array[String] = []
		for scale: float in GameSettings.TEXT_SIZES:
			root.content_scale_factor = scale
			GameState.fish_log.clear()
			Fishing.record_catch(GameState, ME, _fish(IDS[0]))
			var book := NotebookUI.new()
			root.add_child(book)
			book.open()
			book._tab_buttons[Notebook.REGISTER].pressed.emit()
			await root.get_tree().process_frame
			if not book.is_inside_tree():
				problems.append("Notebook closed early.")
				book.free()
				break
			var tabs: Array[Button] = book._tab_buttons.values()
			if tabs.size() != 9 or tabs[1].text.to_upper() != "REGISTER" or tabs[0] != book._tab_buttons[Notebook.FISH]:
				problems.append("Register should be the tab after Fish.")
			for tab: Button in tabs:
				if not book._paper.get_global_rect().encloses(tab.get_global_rect()) or tab.size.x < tab.get_combined_minimum_size().x:
					problems.append("Tab %s does not fit at %s." % [tab.text, scale])
			for i: int in book._rows.size():
				var line: Control = book._rows[i]
				var badge := line.get_child(0) as NotebookSticker
				var art := line.find_children("*", "TextureRect", false, false)
				if badge == null or badge._found != (i == 0) or art.size() != 1:
					problems.append("Wrong sticker or picture for %s." % IDS[i])
				elif i == 0:
					var picture := art[0] as TextureRect
					if picture.texture != PuckerFish.picture(IDS[0]) or picture.get_rect() != badge.get_rect() or picture.stretch_mode != TextureRect.STRETCH_KEEP_ASPECT_CENTERED:
						problems.append("The Dace should fit the sticker.")
				elif badge.visible or (art[0] as TextureRect).texture != FishPictures.OUTLINE:
					problems.append("An unseen fish needs just the outline.")
			# The hints first, then the ten cards.
			for full: bool in [false, true]:
				if full:
					for id: String in IDS:
						Fishing.record_catch(GameState, ME, _fish(id))
					book._refresh()
				for line: Control in book._rows:
					var words := line.get_node("Text") as Label
					if words.get_rect().end.x > line.size.x:
						problems.append("Words run off the page at %s, %s wide: %s." % [scale, words.size.x, words.text])
					if words.get_line_count() > 2 or words.position.y + words.get_combined_minimum_size().y > line.size.y + 2.0:
						problems.append("Words run off the line at %s, %s high: %s." % [scale, words.get_combined_minimum_size().y, words.text])
			book.close()
			book.free()
		root.content_scale_factor = prior
		return "\n".join(problems))


func test_shore_prompt_leaves_the_chair_to_odile_and_riders_alone() -> String:
	var farm: Node = (load("res://scripts/main_farm.gd") as GDScript).new()
	var lake := PuckerLake.new()
	lake.odile = NpcFigure.make(PuckerCase.NPC)
	(Engine.get_main_loop() as SceneTree).root.add_child(lake.odile)
	farm._pucker_lake = lake
	var player: String = GameState.local_player_id
	var out: Dictionary = CoopWalkers.out.duplicate(true)
	var riders: Dictionary = CoopWalkers.riding.duplicate(true)
	CoopWalkers.riding.erase(player)
	var chair: Vector2 = PuckerCase.ODILE_AT + Vector2.UP * 2.0
	CoopWalkers.out[player] = [chair.x, 0.0, chair.y, 0.0, 0.0]
	var talk: Dictionary = farm._frost_pool_or_npc()
	var mouth: Vector2 = PuckerLook.NORTH_MOUTH
	CoopWalkers.out[player] = [mouth.x, 0.0, mouth.y, 0.0, 0.0]
	var fish: Dictionary = farm._frost_pool_in_reach()
	CoopWalkers.riding[player] = GameState.ROVER
	var ride: Dictionary = farm._frost_pool_target()
	CoopWalkers.riding = riders
	CoopWalkers.out = out
	lake.odile.free()
	lake.free()
	farm.free()
	if not Fishing.by_pucker(chair) or talk.get("npc") != PuckerCase.NPC or not ride.is_empty():
		return "Fishing displaced Odile or appeared for a rider."
	if fish.get("spot") != LAKE or fish.get("verb") != "Fish" or not fish.has("away_m"):
		return "No shore fishing prompt: %s." % [fish]
	return ""


func test_the_bag_shows_the_combined_price_until_the_last_lake_fish_goes() -> String:
	return await StateHelper.new()._with_state(func() -> String:
		GameState.new_farm()
		var player: String = GameState.local_player_id
		Fishing.record_catch(GameState, player, _fish(IDS[5]))
		var first: String = "f%d" % GameState.fish_next_id
		Fishing.record_catch(GameState, player, _fish(IDS[8]))
		var second: String = "f%d" % GameState.fish_next_id
		GameState.sell_fish(IDS[5], first, 1, player)
		var ui: FishingUI = FishingUI.open_bag((Engine.get_main_loop() as SceneTree).root)
		var expected: int = Fishing.quote(GameState, player, IDS[8], second)["credits"]
		var price: String = ui._sellers[second].text
		var explained: bool = "Pucker Lake" in ui._info.text
		GameState.sell_fish(IDS[8], second, 1, player)
		var still_shown: bool = "Pucker Lake" in ui._info.text
		ui.free()
		if not explained or still_shown or not SP811.integer(expected) in price:
			return "The Pucker Lake count or the sale price is missing: %s." % price
		return "")


func _caught(id: String, kg: float) -> Dictionary:
	var released: bool = Fishing.species(id).get("release", false)
	var catch: Dictionary = {"ok": true, "species": id, "name": Fishing.species(id)["name"], "new": true, "length_cm": 88.8, "weight_kg": kg, "stars": 10, "value": 0 if released else 188}
	if released:
		catch["released"] = true
	return catch


func test_the_lake_panel_shows_each_catch_and_fits_at_each_text_size() -> String:
	return await StateHelper.new()._with_state(func() -> String:
		GameState.new_farm()
		var root: Window = (Engine.get_main_loop() as SceneTree).root
		var prior: float = root.content_scale_factor
		var problems: Array[String] = []
		for scale: float in GameSettings.TEXT_SIZES:
			root.content_scale_factor = scale
			var ui: FishingUI = FishingUI.open_fishing(root, LAKE)
			await root.get_tree().process_frame
			if ui._picture.visible:
				problems.append("A picture before any catch.")
			for id: String in IDS:
				ui._show_catch(_caught(id, 0.004))
				ui._again.show()
				for i: int in 3:
					await root.get_tree().process_frame
				if not ui._picture.is_visible_in_tree() or ui._picture.texture != PuckerFish.picture(id) or ui._picture.size.y < 96.0:
					problems.append("No readable picture of %s." % id)
				var panel := ui._title.get_parent().get_parent().get_parent() as Control
				var room := Rect2(panel.global_position, panel.size)
				if panel.size.x > 1536.0 or panel.size.y > 864.0:
					problems.append("The panel is too big at %s: %s." % [scale, panel.size])
				if ui._picture.get_global_rect().intersects(ui._info.get_global_rect()) or ui._info.get_visible_line_count() < ui._info.get_line_count():
					problems.append("The words of %s are covered or cut at %s." % [id, scale])
				var shown: Array[Node] = ui.find_children("*", "Button", true, false)
				if shown.size() != 4:
					problems.append("The panel has %s buttons." % shown.size())
				for part: Control in shown + ([ui._picture, ui._info] as Array[Node]):
					if not part.is_visible_in_tree() or not room.encloses(part.get_global_rect()):
						problems.append("%s is outside the panel at %s." % [part, scale])
			ui._cast()
			if ui._picture.visible:
				problems.append("The last catch stays up while the line is out.")
			ui.free()
		root.content_scale_factor = prior
		var river: FishingUI = FishingUI.open_fishing(root, "west_river")
		river._show_catch(_caught("tilapia", 0.004))
		if not river._picture.visible or river._picture.texture != FishPictures.picture("tilapia") or river._picture.get_parent() != river._info.get_parent():
			problems.append("The river needs the tilapia beside its name.")
		river.free()
		return "\n".join(problems))


func test_small_lake_fish_read_in_grams_and_river_fish_do_not() -> String:
	var wing: Node = (load("res://scripts/dome/house_wing.gd") as GDScript).new()
	var out: String = ""
	for row: Array in [[IDS[2], 0.0, "1 g"], [IDS[2], 0.0004, "1 g"], [IDS[2], 0.004, "4 g"], [IDS[6], 0.099, "99 g"], [IDS[6], 0.1, "0.10 kg"], ["tilapia", 0.004, "0.00 kg"]]:
		if Fishing.weight_text(row[0], row[1]) != row[2]:
			out = "%s of %s reads %s." % [row[1], row[0], Fishing.weight_text(row[0], row[1])]
	var ui := FishingUI.new()
	ui._info = Label.new()
	ui._show_catch(_caught(IDS[2], 0.004))
	if not ", 4 g, " in ui._info.text or " kg" in ui._info.text:
		out = "The panel says: %s" % ui._info.text
	ui._info.free()
	ui.free()
	var small: Dictionary = {"species": IDS[6], "length_cm": 9.0, "weight_kg": 0.009, "stars": 3}
	if not ", 9 g, " in HouseUI._fish_text(small) or not ", 9 g, " in wing._title({}, small):
		out = "A mounted lake fish must read in grams."
	small["species"] = "tilapia"
	if not ", 0.01 kg, " in HouseUI._fish_text(small) or not ", 0.009 kg, " in wing._title({}, small):
		out = "A mounted river fish must read as before."
	wing.free()
	return out


func test_catch_log_opens_the_register_at_the_lake_and_the_log_at_the_river() -> String:
	return await StateHelper.new()._with_state(func() -> String:
		GameState.new_farm()
		var root: Window = (Engine.get_main_loop() as SceneTree).root
		var blocked: bool = RoverController.input_blocked
		var problems: Array[String] = []
		for spot: String in [LAKE, "west_river"]:
			var ui: FishingUI = FishingUI.open_fishing(root, spot)
			await root.get_tree().process_frame
			ui._again.show()
			for button: Button in ui.find_children("*", "Button", true, false):
				if button.text == "CATCH LOG":
					button.pressed.emit()
			var page: Control = ui._over
			if spot == LAKE:
				var book := page as NotebookUI
				if book == null or not book.visible or book.current_page() != Notebook.REGISTER or not book._tab_buttons[Notebook.REGISTER].button_pressed or book.get_index() < ui.get_index():
					problems.append("The lake's log should be the Register, over the panel.")
			elif not page is FishingUI or not (page as FishingUI)._log_mode:
				problems.append("The river keeps its catch log.")
			if page != null:
				var esc := InputEventAction.new()
				esc.action = &"ui_cancel"
				esc.pressed = true
				page._unhandled_input(esc)
			for i: int in 2:
				await root.get_tree().process_frame
			if is_instance_valid(page) or ui._over != null or not ui.is_inside_tree() or root.gui_get_focus_owner() != ui._again or RoverController.input_blocked != blocked:
				problems.append("Closing the log at %s should lead back to the panel." % spot)
			ui.free()
		return "\n".join(problems))


func test_the_fixed_released_list_is_what_the_data_releases() -> String:
	var flagged: Array[String] = []
	for id: StringName in Fishing.all_species_ids():
		if Fishing.species(String(id)).get("release", false):
			flagged.append(String(id))
	return "" if flagged == Fishing.RELEASED else "The data releases %s, the save checks %s." % [flagged, Fishing.RELEASED]


func test_a_saved_trophy_must_be_a_fish_that_is_kept() -> String:
	var clock: float = GameClock.elapsed_days
	var gs: State = _farm()
	var problems: Array[String] = []
	var saved: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
	for id: String in IDS:
		for named: bool in [true, false]:  # An older trophy has no catch id.
			var extra: Dictionary = {"species": id, "length_cm": 20.0, "weight_kg": 0.2, "stars": 2}
			if named:
				extra["fish_id"] = "f1"
			var data: Dictionary = saved.duplicate(true)
			data["house_state"]["pieces"] = [{"piece": "decor_trophy_mount", "cell": Vector2i.ZERO, "rot": 0, "floor": 0, "by": ME, "extra": extra}]
			var loaded: State = _farm()
			var why: String = loaded.farm_from_dict(data)
			var pieces: int = (loaded.house_state["pieces"] as Array).size()
			if id in Fishing.RELEASED and (why == "" or pieces != 0):
				problems.append("Loaded a trophy of %s." % id)
			if not id in Fishing.RELEASED and (why != "" or pieces != 1):
				problems.append("Refused a trophy of %s: %s." % [id, why])
			loaded.free()
	gs.free()
	GameClock.elapsed_days = clock
	return "\n".join(problems)


func test_uncommon_and_rare_lake_fish_pay_their_own_xp() -> String:
	var problems: Array[String] = []
	for want: Array in [["waterwing_sunfish", "fish_uncommon_pucker_lake", 14], ["parasol_char", "fish_rare_pucker_lake", 50],
			["blue_hour_trout", "fish_rare_pucker_lake", 50], ["towel_stripe_darter", "", 0]]:
		var gs: State = _farm()
		var rng := RandomNumberGenerator.new()
		rng.seed = 482
		var got: Dictionary = Fishing.reel(gs, ME, {"ok": true, "species": want[0], "spot": LAKE}, 500, rng)
		var paid: Array[String] = Fishing.xp_sources_for(gs, ME, got, LAKE, true)
		var total: int = 0
		for source: String in paid:
			total += int(DataManager.get_record(&"skills", StringName(source), "xp_sources")["xp"])
		for source: String in ["fish_uncommon_pucker_lake", "fish_rare_pucker_lake"]:
			if paid.count(source) != int(source == want[1]):
				problems.append("%s pays %s." % [want[0], paid])
		if want[1] != "" and int(DataManager.get_record(&"skills", StringName(want[1]), "xp_sources")["xp"]) != want[2]:
			problems.append("%s is not worth %d." % [want[1], want[2]])
		if got["xp"] != total or gs.skill_xp("fishing", ME) != total:
			problems.append("%s paid %s, not %d." % [want[0], got["xp"], total])
		gs.free()
	return "\n".join(problems)


func test_the_fish_on_the_line_stays_when_the_lake_changes() -> String:
	return await StateHelper.new()._with_state(func() -> String:
		var gs: State = _farm()
		var walkers: Walkers = Walkers.new()
		gs.walkers_node = walkers
		walkers.farm = gs
		gs.fishing_poles[ME] = {"kind": "spare"}
		walkers.stand(ME, Vector3(PuckerLook.DOCK_AT.x, 0, PuckerLook.DOCK_AT.y))
		var problems: Array[String] = []
		# Cast as the last fish leave open water, reel after, and the other way round.
		for marks: Array in [["q4", "q5"], ["q4", "q7"], ["q7", "q4"]]:
			gs.pucker_state["mark"] = marks[0]
			gs._fish_last_bite.clear()
			var bite: Dictionary = gs.fish_bite(LAKE, ME)
			if not bite.get("ok", false):
				problems.append("No bite at %s: %s." % [marks[0], bite])
				continue
			# Whatever was rolled, put a fish on that only the first stage has.
			var id: String = "bathing_cap_bream" if marks[0] == "q7" else "rustwhisker_mudminnow"
			if not id in Fishing.eligible(LAKE, 99, Fishing.water(gs, ME, LAKE)):
				problems.append("%s should bite at %s." % [id, marks[0]])
			var rolled: String = gs._fish_bites[ME]["species"]
			for forced: bool in [false, true]:
				var fish: String = id if forced else rolled
				# On the line before the lake changes. The rolled fish keeps its own bite.
				if forced:
					gs.pucker_state["mark"] = marks[0]
					gs._fish_bites[ME] = {"ok": true, "spot": LAKE, "species": id, "t": Time.get_ticks_msec()}
				gs.pucker_state["mark"] = marks[1]
				gs.pucker_changed.emit()
				if forced and id in Fishing.eligible(LAKE, 99, Fishing.water(gs, ME, LAKE)):
					problems.append("%s should not bite at %s." % [id, marks[1]])
				var before: int = int(Fishing.log_entry(gs, ME, fish).get("count", 0))
				if not gs._fish_bites.has(ME):
					problems.append("%s left the line when %s became %s." % [fish, marks[0], marks[1]])
					continue
				gs._fish_bites[ME]["t"] -= Fishing.MIN_REEL_MSEC
				var got: Dictionary = gs.fish_reel(700, ME)
				if not got.get("ok", false) or got.get("species") != fish or got["xp"] <= 0 or gs._fish_bites.has(ME):
					problems.append("Cast %s at %s, reeled at %s: %s." % [fish, marks[0], marks[1], got])
				if int(Fishing.log_entry(gs, ME, fish).get("count", 0)) != before + 1 or gs.pucker_state["mark"] != marks[1]:
					problems.append("The log or the mark is wrong after %s." % fish)
			if gs.farm_dict_problem(gs.farm_to_dict()) != "":
				problems.append("The farm no longer saves.")
		walkers.free()
		gs.free()
		return "\n".join(problems))
