extends RefCounted

const Farm: GDScript = preload("res://scripts/autoload/GameState.gd")
const Pantry: GDScript = preload("res://tests/test_cooking.gd")
const Cook: GDScript = preload("res://tests/helpers/cook.gd")
const Click: GDScript = preload("res://tests/helpers/click.gd")
const ME: String = "player_1"
const DISH: String = "reed_porridge"


func test_unlocks_leans_and_bag() -> String:
	var unlocks: Dictionary = {1: ["stir"], 7: ["stir"], 8: ["stir", "season"], 19: ["stir", "season"], 20: ["stir", "season", "flip"],
		34: ["stir", "season", "flip"], 35: ["stir", "season", "flip", "simmer"], 99: ["stir", "season", "flip", "simmer"]}
	for level: int in unlocks:
		var open: Array[String] = CookingBar.styles(level)
		if open != unlocks[level]:
			return "Wrong styles at %d." % level
		var memory: Dictionary = {}
		for turn: int in 50:
			if CookingBar.choose(Cooking.recipe("fish_fry"), level, memory) not in open or (level >= 8 and memory.run > 2):
				return "Locked or repeated style."
	var lean: Dictionary = {"fish_fry": ["flip"], "lantern_toast": ["flip"], "reed_stew": ["simmer", "stir"],
		"nominal_salad": ["season"], "red_planet_ketchup": ["season"], "pickled_turnip": ["season"]}
	for id: String in lean:
		var hits: int = 0
		for turn: int in 600:
			hits += int(CookingBar.choose(Cooking.recipe(id), 40, {}) in lean[id])
		if hits < 200 * lean[id].size():
			return "Missing lean for " + id
	var bag: Dictionary = {}
	var seen: Dictionary = {}
	for turn: int in CookingBar.SURPRISES.size():
		seen[MiningBar.surprise(bag, CookingBar.SURPRISES)] = true
	return "" if seen.size() >= 8 and seen.size() == CookingBar.SURPRISES.size() else "Repeated surprise."


## What a poor and a great turn pay for each recipe, from the host's own finish.
func _pay(farm: Farm) -> Dictionary:
	var pay: Dictionary = {}
	farm.add_skill_xp(ME, "cooking", farm.xp_for_level(99))
	for id: String in Cooking.recipe_ids():
		farm.recipes_known.get_or_add(ME, {})[id] = 1
		pay[id] = []
		for score: int in [0, 850]:
			Cooking.fishing_override = Pantry.new()._fake_fishing(["fish_carp", "fish_carp", "fish_carp"], false)
			for part: String in Cooking.recipe(id).ingredients:
				if Cooking.ingredient(part).get("source") == "crop":
					Pantry.new()._crops(farm, part, Cooking.recipe(id).ingredients[part])
				elif part != Cooking.FISH_TAG:
					farm.walk_collectibles[part] = Cooking.recipe(id).ingredients[part]
			var start: Dictionary = farm.cook_start(id, 0, ME)
			var answer: Dictionary = _finish(farm, score) if start.ok else start
			if not answer.ok:
				Cooking.fishing_override = null
				return {"why": "%s: %s" % [id, answer.text]}
			pay[id].append(answer.xp)
	Cooking.fishing_override = null
	return pay


func test_calendar_and_pay() -> String:
	var pay: Dictionary = {}
	var why: String = _case(func(farm: Farm) -> String:
		pay.assign(_pay(farm))
		return pay.get("why", ""))
	if why != "":
		return why
	var days: int = 1700
	var count: int = 0
	for level: int in [5, 20, 40, 60, 99]:
		var ids: Array[String] = []
		var base: int = 0
		var bonus: float = 0
		for id: String in Cooking.recipe_ids():
			var r: Dictionary = Cooking.recipe(id)
			if r.min_level <= level and (level == 99 or r.how_learned == "start"):
				ids.append(id)
				base += pay[id][0]
				bonus += (pay[id][1] - pay[id][0]) * 0.9
		var met: int = 0
		count = 0
		for world: int in 10:
			var dry: int = 0
			for day: int in 170:
				var before: int = count
				for id: String in ids:
					count += int(CookingBar.special(world, day, id))
				met += int(count > before)
				dry = dry + 1 if count == before else 0
				if dry > 2:
					return "Beginner missed three days."
		var share: float = float(count) / (days * ids.size())
		print("Cooking ", level, " recipes ", ids.size(), " days ", float(met) / days, " share ", share,
			" extra servings ", float(count) / days, " XP ", bonus, " of ", base)
		if absf(share - 0.06) > 0.005 or bonus >= base * 0.1:
			return "Orders or XP out of range."
	return ""


## Read the visible mark every few frames. The player never knows the next mark.
func _play(kind: String, mode: int, delay: int) -> float:
	if mode == MinigameSettings.Mode.OFF:
		return CookingBar.OFF_SCORE / 10.0
	var bar := CookingBar.new(kind, mode)
	# Cycle through every placement without relying on the session shuffle.
	bar.spots.sort()
	for turn: int in delay % 3:
		bar.spots.push_back(bar.spots.pop_front())
	var held: bool = false
	for frame: int in 481:
		var tap: int = -1
		if frame % delay == 0:
			held = bar.marker <= bar.target
			if bar.task() == "simmer":
				if bar.marker >= bar.target + 0.065:
					tap = 0
			elif bar.marker >= bar.target:
				tap = bar.ticket[bar.index] if kind == "season" else 0
		bar.step(1.0 / 60, held, tap)
		if bar.finished:
			if frame < 179 or frame >= 480 or not CookingBar.in_time(kind, roundi((frame + 1) * 1000.0 / 60), mode):
				return -10000
			return bar.result() / 10.0
	return -10000


func test_simulated_chef() -> String:
	for mode: int in MinigameSettings.Mode.values():
		var means: Dictionary = {}
		for kind: String in CookingBar.BEATS:
			var total: float = 0
			for trial: int in 30:
				total += _play(kind, mode, 2 + trial % 4)
			means[kind] = total / 30
		print("Cooking mode ", mode, " ", means)
		for kind: String in means:
			if means[kind] < 60 or absf(means[kind] - means.stir) > 10:
				return "Cooking quality drift %s." % means
	for mode: int in [MinigameSettings.Mode.STANDARD, MinigameSettings.Mode.RELAXED]:
		var bar := CookingBar.new("season", mode)
		var share: float = 2 * bar.band()
		if share < 0.35 or share > [0.5, 0.65][mode]:
			return "Season band is %s of the track." % share
		bar.step(0.1 / bar.pace, false, -1)
		bar.step(0, true, bar.ticket[0])
		if bar.scores != [0.0]:
			return "Season needs no timing."
	var idle := CookingBar.new("simmer")
	idle.step(5.1, false)
	if not idle.boiled or idle.result() >= 700:
		return "Boiled over and still paid."
	var miss := CookingBar.new("special")
	miss.step(6, false)
	return "" if miss.finished and miss.result() < 700 else "Cannot miss the order."


func _case(check: Callable, special: bool = false) -> String:
	var farm: Farm = Pantry.new()._state()
	var previous: Node = FarmCommands.state
	var guest: bool = FarmCommands.guest
	var day: float = GameClock.elapsed_days
	FarmCommands.guest = false
	FarmCommands.state = farm
	farm.player_skill_xp.clear()
	farm.player_places[ME] = [ZonePresence.DOME, 0]
	Pantry.new()._crops(farm, "biscuit_reed", 24)
	GameClock.elapsed_days = 0
	while CookingBar.special(farm.world_seed, GameClock.get_day_index(), DISH) != special:
		GameClock.elapsed_days += 1
	var why: String = check.call(farm)
	GameClock.elapsed_days = day
	FarmCommands.state = previous
	FarmCommands.guest = guest
	farm.free()
	return why


func _start() -> Dictionary:
	return FarmCommands.execute(ME, &"cook_start", [DISH, 0])


func _finish(farm: Farm, quality: int, age: int = 5700) -> Dictionary:
	var play: Dictionary = farm._cooking[ME]
	play.started = Time.get_ticks_msec() - age
	return FarmCommands.execute(ME, &"cook_finish", [play.ticket, quality])


func test_payment_and_mastery() -> String:
	return _case(func(farm: Farm) -> String:
		var base: Dictionary = Cook.cook(farm, DISH, ME)
		if not base.ok or base.xp != 10:
			return "Plain cooking changed."
		for score: int in [0, 700, 849, 850]:
			var first: Dictionary = _start()
			if not first.ok or not _finish(farm, score).ok or farm.cook_finish(first.ticket, score, ME).ok:
				return "Missing or double payment."
		if farm.dishes_held[ME][DISH] != 5 or farm.skill_xp("cooking", ME) != 51 or farm.harvest_bin.size() != 14:
			return "Wrong great threshold, dish count or XP."
		farm.recipes_known[ME][DISH] = 10
		if Cooking.mastered(farm, ME, DISH):
			return "Level gate missing."
		farm.add_skill_xp(ME, "cooking", farm.xp_for_level(11))
		return "" if Cooking.mastered(farm, ME, DISH) and _start().ok else "Mastery or optional game missing.")


func test_special_once() -> String:
	return _case(func(farm: Farm) -> String:
		var claimed: String = " You already had today's extra helping."
		for score: int in [699, 700, 850]:
			if _start().style != "special" or farm.cook_cancel(ME) != "" or _start().style != "special":
				return "Order changed."
			var text: String = _finish(farm, score).text
			var words: String = {699: " One helping, still delicious. Your first one!", 700: " Two helpings!", 850: claimed + " Great work! 10 % more XP."}[score]
			if text != "You cook %s.%s" % [Cooking.recipe(DISH).name, words]:
				return "Wrong words at %d: %s" % [score, text]
			if farm.dishes_held[ME][DISH] != {699: 1, 700: 3, 850: 4}[score]:
				return "Wrong second serving."
		GameClock.elapsed_days += 17
		if not _start().ok or not _finish(farm, 700).ok or farm.dishes_held[ME][DISH] != 6 or Cooking.cooked_count(farm, ME, DISH) != 4:
			return "Next day blocked or extra quest credit."
		return "", true)


func test_one_press_only_for_a_mastered_dish_at_the_stove() -> String:
	return _case(func(farm: Farm) -> String:
		var press: Callable = func() -> Dictionary: return FarmCommands.execute(ME, &"cook_dish", [DISH])
		var no: Dictionary = press.call()
		if no.ok or not no.text.contains("mastered"):
			return "One press cooked a new dish."
		farm.recipes_known[ME] = {DISH: 10}
		if press.call().ok:
			return "One press below the level."
		farm.add_skill_xp(ME, "cooking", farm.xp_for_level(11))
		farm.player_places.erase(ME)
		no = press.call()
		if no.ok or not no.text.contains("dome"):
			return "One press away from the stove."
		farm.player_places[ME] = [ZonePresence.DOME, 0]
		var today: float = GameClock.elapsed_days
		while not CookingBar.special(farm.world_seed, GameClock.get_day_index(), DISH):
			GameClock.elapsed_days += 1
		no = press.call()
		if no.ok or not no.text.contains("special order") or farm.harvest_bin.size() != 24 or not farm.dishes_held.is_empty():
			return "One press took the special order."
		GameClock.elapsed_days = today
		var yes: Dictionary = press.call()
		return "" if yes.ok and farm.dishes_held[ME][DISH] == 1 and farm.harvest_bin.size() == 22 else "A mastered dish was refused: %s" % yes)


func test_a_turn_ends_with_the_day_and_the_visit() -> String:
	return _case(func(farm: Farm) -> String:
		if not _start().ok:
			return "No start."
		GameClock.elapsed_days += 1
		if _finish(farm, 850).ok or farm.harvest_bin.size() != 24 or not farm.dishes_held.is_empty():
			return "Finished yesterday's dish."
		var turn: Dictionary = _start()
		for args: Array in [["missing", 0], [DISH, 8], ["turnip_soup", 0]]:
			if FarmCommands.execute(ME, &"cook_start", args).ok or farm._cooking.get(ME, {}).get("ticket") != turn.ticket:
				return "A refused start ended the turn."
		FarmCommands.guest = true
		var said: String = farm.cook_cancel(ME)
		FarmCommands.guest = false
		if said == "" or not farm._cooking.has(ME):
			return "A guest's own copy ended a turn."
		farm._cooking["player_2"] = farm._cooking[ME].duplicate()
		farm._clear_visits(ME)
		if farm._cooking.keys() != [ME]:
			return "A visit's turn stayed."
		farm._clear_visits()
		return "" if farm._cooking.is_empty() else "A turn outlived the session.")


func test_reservations_and_forgeries() -> String:
	return _case(func(farm: Farm) -> String:
		for args: Array in [[DISH, "0"], ["missing", 0], ["berry_broth", 0], ["turnip_soup", 0], [DISH, 8], [3, 0]]:
			if FarmCommands.execute(ME, &"cook_start", args).ok:
				return "Invalid start."
		if FarmCommands.execute("", &"cook_start", [DISH, 0]).ok or farm.cook_finish(1, 750, ME).ok:
			return "Unknown cook or missing start."
		var old: Dictionary = _start()
		if not old.ok or not _start().ok or farm.cook_finish(old.ticket, 900, ME).ok or farm.cook_dish(DISH, ME).ok:
			return "Replaced ticket or plain bypass."
		farm.player_places.erase(ME)
		if _finish(farm, 850).ok:
			return "Finished outside the kitchen."
		farm.player_places[ME] = [ZonePresence.DOME, 0]
		if not _start().ok or _finish(farm, 850, 0).ok or not _start().ok or _finish(farm, 850, 20000).ok:
			return "Clock bypass."
		for score: Variant in ["850", -1, 1001, true]:
			var start: Dictionary = _start()
			farm._cooking[ME].started -= 5000
			if FarmCommands.execute(ME, &"cook_finish", [start.ticket, score]).ok:
				return "Forged score."
		if not _start().ok:
			return "Restart refused."
		farm._cooking[ME].style = "fake"
		if _finish(farm, 900).ok or not _start().ok or farm.cook_cancel(ME) != "" or farm.harvest_bin.size() != 24:
			return "Bad style or cancellation charged."
		var off: Dictionary = farm.cook_start(DISH, MinigameSettings.Mode.OFF, ME)
		if farm.cook_finish(off.ticket, 850, ME).ok or not _start().ok:
			return "Great score with game off."
		farm.harvest_bin.resize(1)
		var lost: Dictionary = _finish(farm, 900)
		if lost.ok or lost.text == "" or farm.harvest_bin.size() != 1 or _start().ok or not farm.dishes_held.is_empty():
			return "Missing ingredients charged."
		return "")


const Pages: GDScript = preload("res://tests/test_planboard_kestrel_ui.gd")

## Hold the packet until the test delivers it through the normal answer path.
class KitchenSession extends "res://scripts/autoload/CoopSession.gd":
	func _send(_to: int, _message: Array) -> bool:
		return true


func test_closing_before_the_eat_answer_keeps_the_meal() -> String:
	return await _meal_reply("close")


func test_leaving_the_dome_before_the_eat_answer_keeps_the_meal() -> String:
	return await _meal_reply("free")


func test_eating_after_timeout_applies_the_meal_once() -> String:
	return await _meal_reply("timeout")


func test_reopening_the_kitchen_cannot_eat_the_same_plate_twice() -> String:
	return await _meal_reply("reopen")


func _meal_reply(after: String) -> String:
	return await Pages.new()._with_state(func() -> String:
		var saved: Callable = FarmCommands.remote
		var buffs: Dictionary = MealBuffs._active
		MealBuffs._active = {}
		var guest := KitchenSession.new()
		guest._accepted = true
		guest.late_answer.connect(CoopSession.late_answer.emit)
		FarmCommands.guest = true
		FarmCommands.remote = guest._ask
		# Clear each grant as it lands so a second one cannot hide by replacing it.
		var meals: Array[bool] = []
		var count: Callable = func(action: StringName, _args: Array, answer: Variant) -> void:
			if action == &"eat_dish" and answer is String and answer == "":
				meals.append(MealBuffs.remaining(GameState.local_player_id, MealBuffs.STAMINA) > 0)
				MealBuffs.clear()
		FarmCommands.answered.connect(count)
		CoopSession.late_answer.connect(count)
		var page := CookingUI.new()
		GameState.get_tree().root.add_child(page)
		page.open()
		page._eat(DISH)
		var packet := var_to_bytes([CoopSession.ANSWER, guest._last_number, ""])
		match after:
			"close": page.hide()
			"free": page.free()
			"timeout": guest._expire(Time.get_ticks_msec() + guest.answer_timeout_ms + 1)
			"reopen":
				page.hide()
				page.open()
				page._eat(DISH)
		var waited := after != "timeout" or page._note.text == FarmCommands.MAYBE_DONE_TEXT
		var early := not MealBuffs._active.is_empty() or not meals.is_empty()
		guest._guest_read(packet)
		guest._guest_read(packet)
		var once := meals == [true] and MealBuffs._active.is_empty() and guest._asks.is_empty()
		if is_instance_valid(page):
			page.free()
		FarmCommands.answered.disconnect(count)
		CoopSession.late_answer.disconnect(count)
		guest.free()
		MealBuffs._active = buffs
		FarmCommands.remote = saved
		return "" if waited and once and not early else "Expected one meal on the host's answer after %s, got %s." % [after, meals])


func test_kitchen_screen() -> String:
	return await Pages.new()._with_state(_screen)


func _screen() -> String:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var size: Vector2i = root.size
	var scale: float = root.content_scale_factor
	var units: Vector2i = root.content_scale_size
	var saved: Callable = FarmCommands.remote
	var mode: int = MinigameSettings.mode()
	var away: bool = GameSettings.put_away()
	if away:
		GameSettings.toggle_phone()
	MinigameSettings.set_mode(0)
	# A 1280x720 window with the largest text (GameSettings sets the units): the page is 1024x576.
	root.size = Vector2i(1280, 720)
	root.content_scale_size = Vector2i(1280, 720)
	root.content_scale_factor = 1.25
	var phone: FieldPhoneHUD = preload("res://ui/field_phone_hud.tscn").instantiate()
	root.add_child(phone)
	var blocked: bool = RoverController.input_blocked
	var page := CookingUI.new()
	root.add_child(page)
	page.set_process(false)
	var station := CookingStation.new()
	root.add_child(station)
	station.follow(page)
	var why: String = await _check_screen(root, page, phone)
	if why == "":
		why = await _close_by_mouse(root, page)
	page.free()
	station.free()
	phone.free()
	if RoverController.input_blocked != blocked:
		why = "Kitchen kept the controls."
	if away:
		GameSettings.toggle_phone()
	MinigameSettings.set_mode(mode)
	FarmCommands.remote = saved
	root.size = size
	root.content_scale_factor = scale
	root.content_scale_size = units
	return why


const LONG: String = "You cook Red Planet Ketchup. You already had today's extra helping. Great work! 10 % more XP. Your first one!"


## CLOSE takes a real click during a turn at the stove, also with a key held down.
func _close_by_mouse(root: Window, page: CookingUI) -> String:
	MinigameSettings.set_mode(MinigameSettings.Mode.STANDARD)
	FarmCommands.remote = func(action: StringName, _args: Array) -> Variant:
		return {"ok": true, "ticket": 2, "style": CookingBar.BEATS.keys()[0]} if action == &"cook_start" else ""
	for held: bool in [false, true]:
		page.hide()
		page.open()
		page._cook(DISH, true)
		for frame: int in 3:
			await root.get_tree().process_frame
		if page._bar == null or not page._track.has_focus():
			return "No turn to close, key held %s." % held
		var track: Vector2 = page._track.get_global_rect().get_center()
		Click.half(track, true)
		if not page._held:
			return "The stove missed a press, key held %s." % held
		Click.half(track, false)
		if page._held:
			return "The stove missed a release, key held %s." % held
		var key: InputEventKey = preload("res://tests/test_claim_world.gd").new()._press(KEY_E)
		if held:
			root.push_input(key)
			if not page._held:
				return "The key did nothing at the stove."
		Click.on(page._close_button)
		if page.visible:
			return "CLOSE did nothing, key held %s." % held
		key.pressed = false
		root.push_input(key)
	return ""


## Everything a round shows, measured on the screen. "" or what is cut off.
func _cut(root: Window, page: CookingUI) -> String:
	for frame: int in 5:
		await root.get_tree().process_frame
	var panel: Rect2 = page._shell.panel.get_global_rect()
	var room: Rect2 = page._scroll.get_global_rect()
	if not page.get_global_rect().encloses(panel) or not panel.encloses(room):
		return "Panel %s, list %s." % [panel, room]
	if not page._game.visible:
		return "" if panel.encloses(page._note.get_global_rect()) and _whole(page._note) else "Note cut off."
	for part: Control in [page._hint, page._track, page._view]:
		if not room.encloses(part.get_global_rect()):
			return "%s outside %s." % [part.get_global_rect(), room]
	if page._scroll.scroll_vertical != 0 or page._track.size.y < 100 or page._view.size.y < 100:
		return "Stove %s, page %s, panel %s, list %s, words %s %d lines, sep %d." % [page._view.size, page.size, panel, room, page._hint.size, page._hint.get_line_count(), page._game.get_theme_constant(&"separation")]
	return "" if _whole(page._hint) else "Words cut off."


func _whole(label: Label) -> bool:
	return label.get_visible_line_count() == label.get_line_count() and label.size.y >= label.get_minimum_size().y


func _check_screen(root: Window, page: CookingUI, phone: FieldPhoneHUD) -> String:
	var who: String = GameState.local_player_id
	GameState.player_places[who] = [ZonePresence.DOME, 0]
	GameState.harvest_bin.clear()
	Pantry.new()._crops(GameState, "biscuit_reed", 12)
	FarmCommands.guest = true
	var calls: Array[StringName] = []
	var reply: Dictionary = {}
	FarmCommands.remote = func(action: StringName, _args: Array) -> Variant:
		calls.append(action)
		return reply.get(action)
	page.open()
	if page.size != Vector2(1024, 576):
		return "Page is %s." % page.size
	page._cook(DISH)
	if calls != [&"cook_start", &"cook_cancel"] or page._busy or not page._note.text.contains("No reply"):
		return "Lost start."
	for style: String in CookingBar.BEATS:
		reply[&"cook_start"] = {"ok": true, "ticket": 2, "style": style}
		for device: String in ["key", "mouse", "pad"]:
			calls.clear()
			page._cook(DISH)
			var bar: CookingBar = page._bar
			for frame: int in 3:
				await root.get_tree().process_frame
			var rect: Rect2 = page._shell.panel.get_global_rect()
			if rect.intersects(phone.get_global_rect()) or not page.get_global_rect().encloses(rect) or phone.put_away:
				return "Kitchen %s beside phone %s." % [rect, phone.get_global_rect()]
			if bar == null or not page._track.has_focus():
				return "Game missing."
			if device == "key":
				page._recipe = "red_planet_ketchup"
				page._lesson = CookingUI.LESSONS[style]
				page._cue()
				var cut: String = await _cut(root, page)
				if cut != "":
					return "%s: %s" % [style, cut]
			bar.ticket.assign([0, 1, 2])
			bar.marker = bar.target
			_tap(page, device, true)
			if not page._held:
				return "Ignored " + device
			page._process(0.05)
			if device == "mouse":
				_tap(page, device, false, Vector2(4, 4))  # Let go away from the track.
			_tap(page, device, false)
			if page._held or (style in ["season", "flip"] and bar.scores != [1.0]):
				return "Missed " + device
			page._process(8)
			if calls != [&"cook_start", &"cook_finish", &"cook_cancel"] or page._busy or not page._note.text.contains("No reply"):
				return "Lost finish."
	reply[&"cook_finish"] = {"ok": true, "text": LONG, "dish": DISH, "xp": 10}
	for button: String in ["key", "pad"]:
		calls.clear()
		page._cook(DISH)
		page._process(8)
		page._words = LONG + " " + CookingBar.SURPRISES[1]
		page._hint.text = page._words
		var shown: String = await _cut(root, page)
		if shown != "":
			return "Result: " + shown
		var esc: InputEvent
		if button == "pad":
			esc = InputEventJoypadButton.new()
			esc.button_index = JOY_BUTTON_B
		else:
			esc = InputEventKey.new()
			esc.keycode = KEY_ESCAPE
			esc.physical_keycode = KEY_ESCAPE
		esc.pressed = true
		page._input(esc)
		if not page.visible or page._game.visible or page._note.text != LONG + " " + CookingBar.SURPRISES[1] or calls != [&"cook_start", &"cook_finish"]:
			return "Back on a result: %s." % [calls]
		shown = await _cut(root, page)
		if shown != "":
			return "Result in the list: " + shown
	reply.erase(&"cook_finish")
	# The list leaves the stick alone. A game takes it.
	var moved: Array[int] = [0]
	var count: Callable = func(event: InputEvent) -> void: moved[0] += int(event is InputEventJoypadMotion)
	var stick := InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_RIGHT_Y
	stick.axis_value = 0.4
	page._tab_buttons[1].grab_focus()
	page._tab_buttons[1].gui_input.connect(count)
	root.push_input(stick)
	page._tab_buttons[1].gui_input.disconnect(count)
	if moved[0] != 1:
		return "The list took the stick."
	page._cook(DISH)
	page._track.gui_input.connect(count)
	root.push_input(stick)
	page._track.gui_input.disconnect(count)
	if moved[0] != 1:
		return "The game left the stick alone."
	page.hide()
	for exit: String in ["tab", "close", "leave", "load"]:
		for phase: int in 5:
			page.open()
			page._show_tab(0)
			page._cook(DISH)
			for beat: int in phase:
				page._process(page._bar.duration() - page._bar.elapsed + 0.001)
			match exit:
				"tab": page._show_tab(1)
				"close": page._close_button.pressed.emit()
				"leave":
					GameState.player_places.erase(who)
					page._process(0)
					GameState.player_places[who] = [ZonePresence.DOME, 0]
				"load": GameState.farm_loaded.emit()
			if page._busy or page._held or page._bar != null or calls.back() != &"cook_cancel" or page.visible != (exit == "tab"):
				return "%s left a round at beat %d." % [exit, phase]
	for pending: StringName in [&"cook_start", &"cook_finish"]:
		page.open()
		FarmCommands.remote = func(action: StringName, _args: Array) -> Variant:
			if action == pending:
				await root.get_tree().process_frame
			return reply.get(action, {"ok": true, "text": "Done."})
		page._cook(DISH)
		if pending == &"cook_finish":
			page._process(7)
		if not page._waiting:
			return "Missing wait."
		var back := InputEventJoypadButton.new()
		back.button_index = JOY_BUTTON_B
		back.pressed = true
		page._input(back)
		if page.visible:
			return "Back did not close during " + pending
		page.open()
		await root.get_tree().process_frame
		if page._busy or page._game.visible or page._note.text != "":
			return "Old reply changed a new page."
		page.hide()
	FarmCommands.guest = false
	GameState.player_skill_xp[who] = {"cooking": GameState.xp_for_level(40)}
	GameState.recipes_known[who] = {DISH: 10}
	while CookingBar.special(GameState.world_seed, GameClock.get_day_index(), DISH):
		GameClock.elapsed_days += 1
	page.open()
	FarmCommands.guest = true  # A guest's clock only follows the host's.
	for special: bool in [true, false]:
		(Pages.new()._find_meta(page, PadPlace.KEY, "cook " + DISH) as Button).grab_focus()
		for frame: int in 3:
			await root.get_tree().process_frame
		page._scroll.scroll_vertical = 40
		while CookingBar.special(GameState.world_seed, GameClock.get_day_index(), DISH) != special:
			GameClock.elapsed_days += 1
		page._process(0)
		for frame: int in 3:
			await root.get_tree().process_frame
		var row: Node = Pages.new()._find_meta(page, PadPlace.KEY, "cook " + DISH).get_parent()
		if (row.get_child(0).get_child(0).text == "Special order today") != special:
			return "Old ribbon after 06:00."
		if page._scroll.scroll_vertical != 40 or root.gui_get_focus_owner().get_meta(PadPlace.KEY, "") != "cook " + DISH:
			return "The new day moved the page to %d." % page._scroll.scroll_vertical
	FarmCommands.guest = false
	var key: Button = Pages.new()._find_meta(page, PadPlace.KEY, "cook " + DISH)
	if key == null or Pages.new()._find_meta(page, PadPlace.KEY, "play " + DISH) == null:
		return "Mastered row missing."
	key.grab_focus()
	key.pressed.emit()
	if Cooking.cooked_count(GameState, who, DISH) != 11 or page._busy:
		return "One press failed."
	while not CookingBar.special(GameState.world_seed, GameClock.get_day_index(), DISH):
		GameClock.elapsed_days += 1
	page._refresh()
	MinigameSettings.set_mode(MinigameSettings.Mode.OFF)
	key = Pages.new()._find_meta(page, PadPlace.KEY, "cook " + DISH)
	key.grab_focus()
	await root.get_tree().process_frame
	var scroll: int = page._scroll.scroll_vertical
	key.pressed.emit()
	if not page._fancy or page._bar != null or Cooking.cooked_count(GameState, who, DISH) != 12:
		return "Off did not serve the special."
	_tap(page, "key", true)
	_tap(page, "key", false)
	if not page._busy:
		return "Skipped the lid too soon."
	page._process(1.1)
	_tap(page, "key", true)
	_tap(page, "key", false)
	if page._busy:
		return "Could not skip the lid."
	for frame: int in 3:
		await root.get_tree().process_frame
	if page._scroll.scroll_vertical != scroll or root.gui_get_focus_owner().get_meta(PadPlace.KEY, "") != "cook " + DISH:
		return "Lost the dish."
	page._show_tab(1)
	page._add_to_pot("dust_turnip")
	page._try()
	if page._pot.is_empty() or not page._note.text.contains("do not have"):
		return "Refused pot lost."
	page._pot.assign(["biscuit_reed"])
	page._try()
	if not page._failed or not page._hint.text.contains(Cooking.fail_name(["biscuit_reed"])):
		return "Missing puff or name."
	page._process(3)
	Pantry.new()._crops(GameState, "lensberry", 2)
	Pantry.new()._crops(GameState, "bubble_pods", 1)
	page._pot.assign(["lensberry", "lensberry", "bubble_pods"])
	page._try()
	if page._failed or not page._fancy or page._bar != null or not page._pot.is_empty():
		return "Discovery did not lift the lid."
	return ""


func _tap(page: CookingUI, device: String, pressed: bool, at := Vector2.INF) -> void:
	var event: InputEvent
	if device == "mouse":
		var mouse := InputEventMouseButton.new()
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.position = page._track.global_position + page._track.size * Vector2(0.16, 0.5) if at == Vector2.INF else at
		event = mouse
	elif device == "pad":
		var pad := InputEventJoypadButton.new()
		pad.button_index = JOY_BUTTON_A
		event = pad
	else:
		var key := InputEventKey.new()
		key.keycode = KEY_E
		key.physical_keycode = KEY_E
		event = key
	event.set("pressed", pressed)
	page._input(event)


func test_two_cooks_same_order_and_save() -> String:
	var net: RefCounted = preload("res://tests/test_pucker_coop.gd").new()
	return net._play(func(farm: Farm, guest: Node) -> String:
		var friend: String = guest.commands.state.local_player_id
		while not CookingBar.special(farm.world_seed, GameClock.get_day_index(), DISH):
			GameClock.elapsed_days += 1
		Pantry.new()._crops(farm, "biscuit_reed", 8)
		var args: Array = [DISH, MinigameSettings.Mode.OFF]
		if net._send(guest, &"cook_start", args).ok:
			return "Cooked outside the dome."
		for who: String in [ME, friend]:
			farm.player_places[who] = [ZonePresence.DOME, 0]
		var host: Dictionary = net._host_end.commands.execute(ME, &"cook_start", args)
		var start: Dictionary = net._send(guest, &"cook_start", args)
		if not start.ok or not host.ok or start.style != "special" or start.style != host.style:
			return "Different orders."
		if net._send(guest, &"cook_finish", [host.ticket, 750]).ok:
			return "Guest used the host's ticket."
		if not net._send(guest, &"cook_finish", [start.ticket, 750]).ok or not farm.cook_finish(host.ticket, 750, ME).ok:
			return "One cook took another's order."
		if farm.dishes_held[ME][DISH] != 2 or farm.dishes_held[friend][DISH] != 2:
			return "Missing second plate."
		farm.harvest_bin.resize(2)
		host = farm.cook_start(DISH, 3, ME)
		start = net._send(guest, &"cook_start", args)
		if not host.ok or not start.ok or not farm.cook_finish(host.ticket, 750, ME).ok:
			return "Shared reeds refused."
		if net._send(guest, &"cook_finish", [start.ticket, 750]).ok or not farm.harvest_bin.is_empty() or farm.dishes_held[friend][DISH] != 2:
			return "Two dishes from two reeds."
		Pantry.new()._crops(farm, "biscuit_reed", 4)
		if not net._send(guest, &"cook_start", args).ok:
			return "Friend could not start again."
		farm._end_visit(friend)
		if farm._cooking.has(friend) or farm.harvest_bin.size() != 4:
			return "A friend's turn stayed."
		if not farm.cook_start(DISH, 0, ME).ok or farm.farm_from_dict(farm.farm_to_dict()) != "" or not farm._cooking.is_empty():
			return "Load kept a turn."
		farm.player_places[ME] = [ZonePresence.DOME, 0]
		host = farm.cook_start(DISH, 3, ME)
		if not host.ok or not farm.cook_finish(host.ticket, 750, ME).ok or farm.dishes_held[ME][DISH] != 4:
			return "Reload paid twice."
		return "")


func test_local_chef_and_still_picture() -> String:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var before: bool = GameSettings.reduced_effects()
	var station := CookingStation.new()
	root.add_child(station)
	var why: String = ""
	for still: bool in [false, true]:
		GameSettings.set_reduced_effects(still)
		station.pose("flip")
		station._process(0.1)
		var arm: Transform3D = station._chef._arms[1].transform
		var steam: Vector3 = station._steam.position
		station._process(0.35)
		if not station._stage.visible or still != arm.is_equal_approx(station._chef._arms[1].transform) or still != steam.is_equal_approx(station._steam.position):
			why = "Wrong cooking motion."
		station.pose("")
		if station._stage.visible or station.is_processing():
			why = "Stove still on."
	station.free()
	GameSettings.set_reduced_effects(before)
	return why
