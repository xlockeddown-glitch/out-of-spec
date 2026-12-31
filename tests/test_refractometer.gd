extends "res://tests/coop_farm.gd"
## The gem refractometer: the data, the reading, naming a stone, its sale, co-op, the stand and the screen.

const ME := GameState.HOST_PLAYER_ID
const DOME_SCENE: PackedScene = preload("res://scenes/dome_interior.tscn")
const BuyerPage: GDScript = preload("res://scripts/ui/buyer_page.gd")
const FIGURES: Dictionary = {"ruby": [1.762, 1.770], "star_sapphire": [1.762, 1.770], "emerald": [1.571, 1.588],
	"opal": [1.440, 1.460], "alexandrite": [1.745, 1.754], "cats_eye": [1.745, 1.754],
	"watermelon_tourmaline": [1.624, 1.644], "peridot": [1.654, 1.690], "dustrose": [1.600, 1.608],
	"frostlight": [1.480, 1.490], "duskglass": [1.520, 1.530], "tidestone": [1.638, 1.648],
	"emberheart": [1.715, 1.725], "ringlight": [1.550, 1.560]}


func _stone(gem: String, carat_tenths: int = 24, clarity: int = 500, day: int = 3) -> Dictionary:
	return {"gem": gem, "carat_tenths": carat_tenths, "clarity": clarity, "place": "mine_crawl", "day": day}


## A stone of this kind with an index of at least `low` and at most `high`.
func _stone_between(gem: String, low: int, high: int) -> Dictionary:
	for clarity: int in 1001:
		var row: Dictionary = _stone(gem, 24, clarity)
		var index: int = Refractometer.index_of(row)
		if index >= low and index <= high:
			return row
	return {}


## Runs `body` on a farm of its own that owns the glass, with the host in the dome.
func _with(body: Callable, owned: bool = true) -> String:
	var held: Array = [GameClock.elapsed_days, FarmCommands.guest]
	GameClock.elapsed_days = GameClock.elapsed_at_hour(5, 8.0)
	FarmCommands.guest = false
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(2026)
	gs.reset_credibility()
	gs.credits = 5000
	gs.crystal_ore = 50
	gs.tier1_unlocked = true
	gs.lab_xp = gs.xp_for_level(20)
	gs.player_places[ME] = [ZonePresence.DOME, 0]
	var problem: String = gs.buy_standard(Refractometer.GLASS_ID) if owned else ""
	if problem == "":
		if owned:
			gs.calibrate(Refractometer.ID)
		problem = body.call(gs)
	gs.free()
	GameClock.elapsed_days = held[0]
	FarmCommands.guest = held[1]
	return problem


func _line(gs: GameStateScript, row: Dictionary) -> int:
	return roundi(Refractometer.edge(gs, Refractometer.index_of(row)))


func _hold(gs: GameStateScript, row: Dictionary, who: String = ME) -> Dictionary:
	gs.gem_state[who] = {"stones": [row]}
	return row


func _name(gs: GameStateScript, row: Dictionary, gem: String, line: int) -> String:
	return gs.name_gem(0, Gems.stamp(row), gem, line, ME)


# --- Data and the reading ---------------------------------------------------------

func test_data_is_sound() -> String:
	var gems: Dictionary = Gems.data().gems
	for id: String in gems:
		var span: Vector2i = Refractometer.span(id)
		if span.x >= span.y or span.x < Refractometer.num("scale_low") or span.y > Refractometer.num("scale_high"):
			return "%s has a bad range %s." % [id, span]
		if [gems[id].index_low, gems[id].index_high] != FIGURES.get(id, []):
			return "%s does not have the checked figures." % id
		var each: float = gems[id].named_per_carat
		if each < 14.0 or each > 40.0 or each < float(Gems.data().price_per_carat) * 1.3:
			return "A named %s must pay clearly more: %s" % [id, each]
		for other: String in Refractometer.lookalikes(id):
			var theirs: Vector2i = Refractometer.span(other)
			if other != id and mini(span.y, theirs.y) - maxi(span.x, theirs.x) + 2 * Refractometer.num("range_off") > Refractometer.num("overlap_max"):
				return "%s and %s look alike and their ranges overlap." % [id, other]
	for pair: Array in [["ruby", "star_sapphire"], ["alexandrite", "cats_eye"]]:
		if Refractometer.twin_text(pair[0]) == "" or Gems.rough(pair[0]) == Gems.rough(pair[1]):
			return "%s must be told apart by color." % [pair]
	if Gems.rough("tidestone") != Gems.rough("peridot"):
		return "Tidestone and peridot must look alike."
	return _with(func(gs: GameStateScript) -> String:
		var unit: DriftingSensor = gs.get_sensor(Refractometer.ID)
		var days: float = unit.mpe / unit.daily_drift_rate
		if unit.resolution != 0.001 or unit.mpe != 0.003 or unit.bench_minutes != 30.0 or days < 8.0 or days > 12.0:
			return "The refractometer's figures are wrong. It lasts %.1f days." % days
		return "" if unit.calibrated_by == Refractometer.GLASS_ID else "It has the wrong standard.")


func test_a_stones_index_is_steady_and_in_range() -> String:
	for gem: String in Gems.data().gems:
		var span: Vector2i = Refractometer.span(gem)
		var seen: Dictionary = {}
		for clarity: int in range(0, 1001, 5):
			var row: Dictionary = _stone(gem, 8 + clarity % 50, clarity)
			var index: int = Refractometer.index_of(row)
			var named: Dictionary = row.merged({"named": gem})
			if index < span.x or index > span.y or index != Refractometer.index_of(named):
				return "%s has a bad index %d." % [gem, index]
			seen[index] = true
		if seen.size() < (span.y - span.x) / 2:
			return "%s has only %d different indexes." % [gem, seen.size()]
	return ""


func test_a_fresh_calibration_names_every_gem_right() -> String:
	return _with(func(gs: GameStateScript) -> String:
		for gem: String in Gems.data().gems:
			for clarity: int in range(0, 1001, 50):
				var row: Dictionary = _hold(gs, _stone(gem, 24, clarity))
				var line: int = _line(gs, row)
				var fits: Array = Refractometer.lookalikes(gem).filter(func(id: String) -> bool: return Refractometer.fits(id, line))
				if fits != [gem]:
					return "A %s at %d fits %s." % [gem, line, fits]
				var said: String = _name(gs, row, gem, line)
				if said != "" or row.get("named") != gem or gs.sell_gem("diner", 0, "x", ME).ok:
					return "A %s was not named: '%s'" % [gem, said]
		return "")


func test_drift_misleads_and_calibrating_fixes_it() -> String:
	return _with(func(gs: GameStateScript) -> String:
		var unit: DriftingSensor = gs.get_sensor(Refractometer.ID)
		for case: Array in [["tidestone", "peridot", 1646, 1648, 0.0075], ["peridot", "tidestone", 1654, 1656, -0.0075]]:
			var row: Dictionary = _hold(gs, _stone_between(case[0], case[2], case[3]))
			unit.error = case[4]
			var line: int = _line(gs, row)
			if Refractometer.fits(case[0], line) or _name(gs, row, case[0], line) != Refractometer.NOT_IN_RANGE:
				return "A drifted reading must not fit a %s." % case[0]
			if _name(gs, row, case[1], line) != "" or row.named != case[1]:
				return "A drifted reading must point at a %s." % case[1]
			gs.calibrate(Refractometer.ID)
			line = _line(gs, row)
			if _name(gs, row, case[1], line) != Refractometer.NOT_IN_RANGE or row.named != case[1]:
				return "A calibrated reading must not fit the wrong gem."
			if _name(gs, row, case[0], line) != "" or row.named != case[0]:
				return "Calibrating did not fix the %s." % case[0]
		# The reading uses what the farm can know, never the true error.
		unit.error = 0.004
		unit.reference_offset = 0.001
		return "" if is_equal_approx(Refractometer.edge(gs, 1517), 1520.0) else "The reading shows the true error.")


# --- Naming ----------------------------------------------------------------------

func test_a_line_that_fits_no_gem_says_to_calibrate_whatever_is_pressed() -> String:
	return _with(func(gs: GameStateScript) -> String:
		var row: Dictionary = _hold(gs, _stone("ruby"))
		gs.get_sensor(Refractometer.ID).error = 0.009
		for gem: String in Refractometer.lookalikes("ruby"):
			var said: String = _name(gs, row, gem, _line(gs, row))
			if said != Refractometer.NO_MATCH or row.has("named"):
				return "Pressing %s was answered '%s'." % [gem, said]
		return "")


func test_named_stones_are_listed_by_the_given_name_alone() -> String:
	return _with(func(gs: GameStateScript) -> String:
		for order: Array in [["tidestone", "peridot"], ["peridot", "tidestone"]]:
			gs.gem_state = {ME: {"stones": [_stone(order[0]).merged({"named": "tidestone"}), _stone(order[1]).merged({"named": "tidestone"})]}}
			var rows: Array = Notebook.held(gs, ME).filter(func(item: Dictionary) -> bool: return item.id.begins_with("gem:"))
			if rows.size() != 1 or rows[0].name != "Tidestone" or rows[0].count != "2":
				return "Two stones named Tidestone are listed as %s." % [rows]
		return "")


func test_a_line_a_little_off_the_edge_is_not_the_instruments_fault() -> String:
	return _with(func(gs: GameStateScript) -> String:
		var row: Dictionary = _hold(gs, _stone_between("ruby", 1770, 1770))
		gs.get_sensor(Refractometer.ID).error = 0.0
		gs.get_sensor(Refractometer.ID).reference_offset = 0.0
		if _line(gs, row) != 1770:
			return "The ruby's edge is at %d." % _line(gs, row)
		for line: int in [1772, 1773]:
			var said: String = _name(gs, row, "ruby", line)
			if said != Refractometer.NOT_ON_EDGE or row.has("named"):
				return "A line at %d was answered '%s'." % [line, said]
		# Now the instrument is off, so a line on the edge fits no gem and a line past it is still misplaced.
		gs.get_sensor(Refractometer.ID).error = 0.004
		for case: Array in [[1773, Refractometer.NO_MATCH], [1774, Refractometer.NO_MATCH], [1775, Refractometer.NO_MATCH],
				[1772, Refractometer.NOT_ON_EDGE], [1776, Refractometer.NOT_ON_EDGE]]:
			var said: String = _name(gs, row, "ruby", case[0])
			if said != case[1] or row.has("named"):
				return "With the edge at 1774, a line at %d was answered '%s'." % [case[0], said]
		return "")


## The picture of the pouch's one stone on every screen that draws it.
func _pictures(row: Dictionary) -> Dictionary:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	GameState.gem_state = {GameState.local_player_id: {"stones": [row]}}
	var out: Dictionary = {}
	var buyer: Node = BuyerPage.new()
	buyer.buyer = "diner"
	root.add_child(buyer)
	buyer._turn(false, 0, true)
	await _wait(2)
	out["the buyer"] = _stone_art(buyer)
	buyer.free()
	var page: RefractometerUI = _open()
	await _wait(2)
	out["the refractometer"] = page._stones[0].icon
	page.free()
	var roll := ToolRollUI.new()
	for item: Dictionary in Notebook.held(GameState, GameState.local_player_id):
		if item.id.begins_with("gem:"):
			var node: Control = roll._icon_node(item)
			out["Finds"] = _stone_art(node)
			node.free()
	roll.free()
	Gems.show_notice("You found a stone.", root.get_tree())
	var notice: Node = root.get_tree().get_nodes_in_group(&"gem_notice").back()
	out["the notice"] = _stone_art(notice)
	notice.free()
	return out


## The one gem picture under `node`, or null if there is none or more than one.
func _stone_art(node: Node) -> Texture2D:
	var found: Array = node.find_children("*", "TextureRect", true, false).map(func(art: TextureRect) -> Texture2D: return art.texture) \
		.filter(func(art: Texture2D) -> bool: return art != null and art.resource_path.contains("/ui/gems/"))
	return found[0] if found.size() == 1 else null


func _picture_problem(row: Dictionary, path: String) -> String:
	var shown: Dictionary = await _pictures(row)
	if shown.size() != 4:
		return "Only these screens drew the stone: %s." % [shown.keys()]
	var wrong: Array[String] = []
	for place: String in shown:
		var seen: String = "nothing" if shown[place] == null else shown[place].resource_path
		if seen != path:
			wrong.append("%s shows %s" % [place, seen.get_file()])
	return "" if wrong.is_empty() else "A %s named '%s' must show %s, but %s." % [row.gem, row.get("named", ""), path.get_file(), ", ".join(wrong)]


func test_unnamed_stones_that_look_alike_share_one_picture_everywhere() -> String:
	return await _screens(func(root: Window, _who: String, device: String) -> String:
		# The size and the device change nothing about which picture is used.
		if device != "keyboard" or root.size.x != 1280:
			return ""
		var green: Array[String] = Refractometer.lookalikes("emerald")
		if green != ["emerald", "alexandrite", "peridot", "tidestone"]:
			return "The green stones are %s." % [green]
		var problems: Array[String] = []
		for gem: String in green + (["ruby"] as Array[String]):
			var path: String = "res://assets/ui/gems/rough_%s.png" % ("green" if gem in green else gem)
			problems.append(await _picture_problem(_stone(gem), path))
		return "\n".join(problems.filter(func(line: String) -> bool: return line != "")))


func test_a_named_stone_shows_its_given_names_picture_everywhere() -> String:
	return await _screens(func(root: Window, _who: String, device: String) -> String:
		if device != "keyboard" or root.size.x != 1280:
			return ""
		var problems: Array[String] = []
		for pair: Array in [["tidestone", "tidestone"], ["peridot", "tidestone"], ["emerald", "alexandrite"], ["ruby", "ruby"]]:
			problems.append(await _picture_problem(_stone(pair[0]).merged({"named": pair[1]}), Gems.data().gems[pair[1]].icon))
		return "\n".join(problems.filter(func(line: String) -> bool: return line != "")))


func test_shift_tab_goes_back_and_a_wrong_reading_keeps_its_advice() -> String:
	return await _screens(func(root: Window, who: String, device: String) -> String:
		if device != "keyboard":
			return ""
		var row: Dictionary = _stone("ruby")
		GameState.gem_state = {who: {"stones": [row]}}
		var page: RefractometerUI = _open()
		await _wait()
		var problem: String = ""
		page._view.grab_focus()
		for turn: Array in [[false, page._down], [true, page._view], [true, page._stones[0]]]:
			for down: bool in [true, false]:
				var event := InputEventKey.new()
				event.keycode = KEY_TAB
				event.physical_keycode = KEY_TAB
				event.shift_pressed = turn[0]
				event.pressed = down
				root.push_input(event)
			await _wait(1)
			if root.gui_get_focus_owner() != turn[1]:
				problem = "%s went to %s." % ["Shift+Tab" if turn[0] else "Tab", root.gui_get_focus_owner()]
		GameState.get_sensor(Refractometer.ID).error = 0.009
		page._view.set_line(roundi(Refractometer.edge(GameState, Refractometer.index_of(row))))
		page._view.moved.emit()
		page._gems["ruby"].pressed.emit()
		await _wait()
		if problem == "" and (not page._message.text.replace(char(0xa0), " ").contains("calibrating") or row.has("named")):
			problem = "Pressing a gem replaced the advice with: " + page._message.text
		page.free()
		return problem)


func test_the_glass_page_says_when_the_glass_is_away() -> String:
	var kept: Dictionary = GameState.at_oirm.duplicate(true)
	var out: String = await _screens(func(root: Window, who: String, _device: String) -> String:
		GameState.at_oirm.erase(Refractometer.GLASS_ID)
		GameState.gem_state = {who: {"stones": [_stone("ruby")]}}
		var page: RefractometerUI = _open()
		page._turn(true)
		page._view.set_line(1517)
		await _wait()
		# Sent away while the screen is open.
		GameState.at_oirm[Refractometer.GLASS_ID] = 9
		await _wait()
		var words: String = _words(page).replace(char(0xa0), " ")
		var problem: String = ""
		if not words.contains("away for calibration until day 9"):
			problem = "It does not say the glass is away: " + words
		elif page._view.edge >= 0.0 or words.contains("The line reads") or words.contains("Line at") or words.contains("is in the refractometer"):
			problem = "It still shows an edge or a reading: " + words
		GameState.at_oirm.erase(Refractometer.GLASS_ID)
		await _wait()
		if page._view.edge < 0.0 or not _words(page).replace(char(0xa0), " ").contains("is in the refractometer"):
			problem = "The glass did not come back on the screen."
		page.free()
		return problem)
	GameState.at_oirm = kept
	return out


# --- Naming by the rules -----------------------------------------------------------

func test_each_refusal_changes_nothing() -> String:
	var problem: String = _with(func(gs: GameStateScript) -> String:
		var row: Dictionary = _hold(gs, _stone("tidestone"))
		return "" if _name(gs, row, "tidestone", Refractometer.index_of(row)) == Refractometer.NOT_OWNED and not row.has("named") else "It worked before it was bought.", false)
	if problem != "":
		return problem
	return _with(func(gs: GameStateScript) -> String:
		var row: Dictionary = _hold(gs, _stone("tidestone"))
		var line: int = _line(gs, row)
		var card: String = Gems.stamp(row)
		var before: Dictionary = gs.gem_state.duplicate(true)
		var tries: Array = [[0, "x", "tidestone", line, Gems.STALE_TEXT], [1, card, "tidestone", line, Gems.STALE_TEXT],
			[-1, card, "tidestone", line, Gems.STALE_TEXT], [0, card, "ruby", line, Refractometer.NOT_LIKE],
			[0, card, "glass", line, Refractometer.NOT_LIKE], [0, card, "tidestone", line + 5, Refractometer.NOT_ON_EDGE],
			[0, card, "tidestone", line - 5, Refractometer.NOT_ON_EDGE], [0, card, "peridot", line, Refractometer.NOT_IN_RANGE]]
		for ask: Array in tries:
			var said: String = gs.name_gem(ask[0], ask[1], ask[2], ask[3], ME)
			if said != ask[4] or gs.gem_state != before:
				return "%s was answered '%s'." % [ask, said]
		gs.player_places[ME] = ["farm", 0]
		if _name(gs, row, "tidestone", line) != Refractometer.NOT_HERE:
			return "It worked from outside the dome."
		gs.player_places[ME] = [ZonePresence.DOME, 0]
		if gs.set_tag_out(Refractometer.ID, true) != "" or _name(gs, row, "tidestone", line) == "":
			return "A tagged refractometer was used."
		return "" if gs.gem_state == before else "A refusal changed the pouch.")


func test_a_named_stone_can_be_named_again_and_its_spot_pays_once() -> String:
	return _with(func(gs: GameStateScript) -> String:
		var spot: String = ""
		for i: int in 400:
			if not Gems.roll(gs.world_seed, "mine_crawl", "spot%d" % i, 5).is_empty():
				spot = "spot%d" % i
				break
		Gems.find(gs, "mine_crawl", spot, ME)
		var row: Dictionary = Gems.pouch(gs, ME)[0]
		var credits: int = gs.credits
		for turn: int in 2:
			var said: String = _name(gs, row, row.gem, _line(gs, row))
			if said != "" or gs.credits != credits:
				return "Naming %d failed: '%s'" % [turn, said]
		Gems.find(gs, "mine_crawl", spot, ME)
		return "" if Gems.pouch(gs, ME).size() == 1 else "The same spot paid a second stone after naming.")


func test_saves_keep_names_and_refuse_bad_ones() -> String:
	return _with(func(gs: GameStateScript) -> String:
		_hold(gs, _stone("tidestone").merged({"named": "peridot"}))
		var saved: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
		var problem: String = ""
		var other: GameStateScript = GameStateScript.new()
		other.build_registry()
		if other.farm_from_dict(saved.duplicate(true)) != "" or other.gem_state != gs.gem_state:
			problem = "A save lost the name."
		for bad: Variant in ["ruby", "glass", "", 3, null]:
			var data: Dictionary = saved.duplicate(true)
			data.gem_state[ME].stones[0]["named"] = bad
			if other.farm_from_dict(data) == "":
				problem = "A save with the name '%s' loaded." % bad
		var old: Dictionary = saved.duplicate(true)
		old.gem_state[ME].stones[0].erase("named")
		old.sensors.erase(Refractometer.ID)
		old.sensors.erase(Refractometer.GLASS_ID)
		old.owned_standards.erase(Refractometer.GLASS_ID)
		if other.farm_from_dict(old) != "" or other.is_in_service(Refractometer.ID) or Gems.pouch(other, ME)[0].has("named"):
			problem = "An older save did not load."
		other.free()
		return problem)


# --- Selling ----------------------------------------------------------------------

func test_the_buyer_pays_a_right_name_and_hands_back_a_wrong_one() -> String:
	return _with(func(gs: GameStateScript) -> String:
		var row: Dictionary = _hold(gs, _stone("tidestone"))
		var card: String = Gems.stamp(row)
		var plain: int = Gems.price(row)
		row["named"] = "peridot"
		var credits: int = gs.credits
		var score: float = gs.credibility
		if Gems.sell(gs, ME, 0, card).reason != Gems.STALE_TEXT:
			return "A card from before the naming still sold."
		var sale: Dictionary = Gems.sell(gs, ME, 0, Gems.stamp(row))
		if sale.ok or sale.reason != "I checked this one and it isn't a peridot. Measure it again and I'll take another look.":
			return "A wrong name got: %s" % [sale]
		if row.has("named") or Gems.pouch(gs, ME) != [row] or gs.credits != credits or gs.credibility != score:
			return "A wrong name must only take the name off."
		row["named"] = "tidestone"
		var worth: int = roundi(float(Gems.data().price_base) + 2.4 * float(Gems.data().gems.tidestone.named_per_carat))
		sale = Gems.sell(gs, ME, 0, Gems.stamp(row))
		if not sale.ok or sale.credits != worth or worth <= plain or gs.credits != credits + worth or not Gems.pouch(gs, ME).is_empty():
			return "A named sale paid %s, not %d." % [sale, worth]
		return "")


func test_a_guest_names_and_sells_only_their_own() -> String:
	return _play(func(gs: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		var friend: String = copy.local_player_id
		gs.credits = 5000
		gs.crystal_ore = 50
		gs.tier1_unlocked = true
		gs.lab_xp = gs.xp_for_level(20)
		var bought: String = gs.buy_standard(Refractometer.GLASS_ID)
		if bought != "":
			return "The glass was not sold: " + bought
		gs.calibrate(Refractometer.ID)
		var mine: Dictionary = _hold(gs, _stone("ruby"))
		var theirs: Dictionary = _hold(gs, _stone("tidestone"), friend)
		var ask: Array = [0, Gems.stamp(theirs), "tidestone", _line(gs, theirs)]
		gs.player_places[friend] = ["farm", 0]
		if _works(guest, &"name_gem", ask) != Refractometer.NOT_HERE or theirs.has("named"):
			return "A guest named a stone from outside the dome."
		gs.player_places[friend] = [ZonePresence.DOME, 0]
		if _works(guest, &"name_gem", [0, Gems.stamp(mine), "ruby", _line(gs, mine)]) != Gems.STALE_TEXT or mine.has("named"):
			return "A guest named the host's stone."
		var said: String = _works(guest, &"name_gem", ask)
		if said != "" or theirs.get("named") != "tidestone" or mine.has("named"):
			return "The guest's naming failed: '%s'" % said
		_now += 1000000
		_host_sync.tick(_now)
		if not _both(func() -> bool: return copy.gem_state == gs.gem_state):
			return "The name did not reach the guest."
		gs.player_places.erase(friend)  # Back on the farm, where the buyer is.
		_walk(friend, Fishing.DINER + Vector2.LEFT * 1.5)
		var credits: int = gs.credits
		if _ask(guest, &"sell_gem", ["diner", 0, Gems.stamp(mine)]).get("reason") != Gems.STALE_TEXT or gs.credits != credits:
			return "A guest sold the host's stone."
		said = _works(guest, &"sell_gem", ["diner", 0, Gems.stamp(theirs)])
		return "" if said == "" and gs.credits == credits + Gems.price(theirs) and Gems.pouch(gs, ME).size() == 1 else "The guest's sale failed: '%s'" % said)


func test_a_farm_without_it_has_no_new_chore() -> String:
	return _with(func(gs: GameStateScript) -> String:
		while GameClock.get_day_index() < 60:
			GameClock.elapsed_days += 1.0
			gs._on_time_advanced(1.0)
		if gs.is_in_service(Refractometer.ID) or Refractometer.GLASS_ID in gs.standard_ids():
			return "It came into service by itself."
		gs.audit_grace_used = true
		gs._run_audit(60)
		for line: Dictionary in gs.audit_log[-1]["lines"]:
			if line["instrument_id"] in [Refractometer.ID, Refractometer.GLASS_ID]:
				return "The audit looked at %s." % line["instrument_id"]
		for line: String in gs.phone_log:
			if line.containsn("refractometer") or line.containsn("reference glass"):
				return "The phone said: " + line
		return "", false)


# --- The stand and the screens ----------------------------------------------------

func test_the_stand_is_clear_of_everything_and_appears_when_bought() -> String:
	var owned: Dictionary = GameState.owned_standards.duplicate(true)
	GameState.owned_standards.erase(Refractometer.GLASS_ID)
	var dome: Node = DOME_SCENE.instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(dome)
	var stand: RefractometerStand = dome.get_node("RefractometerStand")
	var problem: String = "It shows before it is bought." if stand.visible or stand.click.enabled else ""
	GameState.owned_standards[Refractometer.GLASS_ID] = GameClock.get_day_index()
	GameState.upgrades_changed.emit()
	if not stand.visible or not stand.click.enabled or stand.click.verb == "":
		problem = "It does not show once it is bought."
	var size: Vector3 = RefractometerStand.TABLE_SIZE
	var own := Rect2(stand.position.x - size.x / 2.0, stand.position.z - size.z / 2.0, size.x, size.z)
	for other: Node in dome.find_children("*", "Clickable", true, false):
		if stand.is_ancestor_of(other):
			continue
		for shape: CollisionShape3D in other.find_children("*", "CollisionShape3D", true, false):
			if shape.shape is BoxShape3D:
				var at: Vector3 = shape.global_position
				var half: Vector3 = shape.shape.size / 2.0
				if own.intersects(Rect2(at.x - half.x, at.z - half.z, half.x * 2.0, half.z * 2.0)):
					problem = "It stands in %s." % dome.get_path_to(other)
	dome.free()
	GameState.owned_standards.assign(owned)
	GameState.upgrades_changed.emit()
	for id: String in NpcRounds.ids():
		var route: Array = NpcRounds.route_points(id)
		for i: int in route.size():
			var next: Dictionary = route[(i + 1) % route.size()]
			if route[i]["zone"] != NpcRounds.DOME or next["zone"] != NpcRounds.DOME:
				continue
			for step: int in 21:
				if own.grow(NpcDetours.BODY_M).has_point((route[i]["at"] as Vector2).lerp(next["at"], step / 20.0)):
					problem = "%s walks through it." % id
	return problem


## The meshes under `node` that are drawn now, each as a box in the room. Names are left out.
func _meshes(node: Node) -> Array[Array]:
	var out: Array[Array] = []
	for part: Node in node.find_children("*", "GeometryInstance3D", true, false):
		var drawn := part as GeometryInstance3D
		if not drawn is Label3D and drawn.is_visible_in_tree():
			out.append([drawn, drawn.global_transform * drawn.get_aabb()])
	return out


func test_a_walker_reaches_the_stand_and_it_touches_nothing() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var kept: Array = [GameState.owned_standards.duplicate(true), GameState.player_places.duplicate(true), RoverController.input_blocked]
	GameState.owned_standards[Refractometer.GLASS_ID] = GameClock.get_day_index()
	GameState.player_places[GameState.local_player_id] = [ZonePresence.DOME, 0]
	RoverController.input_blocked = false
	var dome: Node = DOME_SCENE.instantiate()
	tree.root.add_child(dome)
	for frame: int in 4:
		await tree.physics_frame
	await tree.process_frame
	var stand: RefractometerStand = dome.get_node("RefractometerStand")
	var walk: Node = dome.get_node("DomeWalk")
	var problem: String = ""
	var boxes: Array[Array] = _meshes(stand)
	if boxes.is_empty():
		problem = "The stand has no mesh."
	for mine: Array in boxes:
		var box: AABB = mine[1]
		# The room's inner walls stand at 6.85 to each side.
		if box.position.x < -6.85 or box.end.x > 6.85 or box.position.y < -0.01:
			problem = "It goes through the wall or floor: %s" % [box]
		for other: Array in _meshes(dome):
			var theirs: AABB = other[1]
			# The floor, and the dome's own shell and glass, which wrap the whole room.
			if stand.is_ancestor_of(other[0]) or theirs.end.y <= 0.02 or theirs.size.x > 10.0:
				continue
			if box.intersects(theirs):
				problem = "It goes into %s." % dome.get_path_to(other[0])
	var start := Vector2(walk.position.x, walk.position.z)
	var queue: Array[Vector2i] = [Vector2i.ZERO]
	var seen: Dictionary[Vector2i, bool] = {Vector2i.ZERO: true}
	var reached: bool = false
	for cell: Vector2i in queue:
		var here: Vector2 = start + Vector2(cell) * 0.1
		var at: Vector3 = walk.point(stand.click)
		var to := Vector2(at.x, at.z) - here
		if to.length() <= WalkArea.REACH_M and walk.nearest(here, Vector2.from_angle(snappedf(to.angle(), PI / 4.0))) == stand.click:
			reached = true
			break
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next: Vector2i = cell + step
			if not seen.has(next) and walk.clear_at(start + Vector2(next) * 0.1):
				queue.append(next)
			seen[next] = true
	if not reached:
		problem = "No walker can get to it."
	stand.click.clicked.emit()
	var page: Node = tree.get_first_node_in_group(RefractometerUI.GROUP)
	if page == null:
		problem = "Using it opens nothing."
	else:
		page.free()
	dome.free()
	Clickable.hovered = null
	GameState.owned_standards.assign(kept[0])
	GameState.player_places = kept[1]
	RoverController.input_blocked = kept[2]
	return problem


## Runs `body(tree, dim, device)` at both sizes with each device, on the real farm, and puts it all back.
func _screens(body: Callable) -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var root: Window = tree.root
	var who: String = GameState.local_player_id
	var kept: Array = [root.size, root.content_scale_size, GameState.gem_state.duplicate(true), GameState._gem_seen,
		GameState.owned_standards.duplicate(true), GameState.player_places.duplicate(true), GameState.credits,
		GameState.get_sensor(Refractometer.ID).to_dict(), CoopWalkers.out.duplicate(true), RoverController.input_blocked]
	GameState.owned_standards[Refractometer.GLASS_ID] = GameClock.get_day_index()
	GameState.player_places[who] = [ZonePresence.DOME, 0]
	var problem: String = ""
	for dim: Vector2i in [Vector2i(1280, 720), Vector2i(844, 390)]:
		for device: String in ["keyboard", "controller"]:
			if problem == "":
				root.size = dim
				root.content_scale_size = GameSettings.units_for(dim)
				GameState.get_sensor(Refractometer.ID).error = 0.0
				GameState.get_sensor(Refractometer.ID).reference_offset = 0.0
				problem = await body.call(root, who, device)
				if problem != "":
					problem = "%s at %s: %s" % [device, dim, problem]
	root.size = kept[0]
	root.content_scale_size = kept[1]
	GameState.gem_state = kept[2]
	GameState._gem_seen = kept[3]
	GameState.owned_standards.assign(kept[4])
	GameState.player_places = kept[5]
	GameState.credits = kept[6]
	GameState.get_sensor(Refractometer.ID).apply_dict(kept[7])
	CoopWalkers.out.assign(kept[8])
	RoverController.input_blocked = kept[9]
	return problem


func _wait(frames: int = 4) -> void:
	for frame: int in frames:
		await (Engine.get_main_loop() as SceneTree).process_frame


func _send(view: Viewport, key: int, pad: int, device: String) -> void:
	for down: bool in [true, false]:
		var event: InputEvent = InputEventKey.new() if device == "keyboard" else InputEventJoypadButton.new()
		if event is InputEventKey:
			event.keycode = key
		else:
			event.button_index = pad
		event.pressed = down
		view.push_input(event)


## Moves the focus with the arrow keys or the direction pad, one press at a time.
func _reach(view: Viewport, to: Control, device: String) -> bool:
	for step: int in 24:
		var on: Control = view.gui_get_focus_owner()
		if on == to:
			return true
		var gap: Vector2 = to.get_global_rect().get_center() - on.get_global_rect().get_center()
		var across: Array = [KEY_RIGHT, JOY_BUTTON_DPAD_RIGHT] if gap.x > 0.0 else [KEY_LEFT, JOY_BUTTON_DPAD_LEFT]
		var along: Array = [KEY_DOWN, JOY_BUTTON_DPAD_DOWN] if gap.y > 0.0 else [KEY_UP, JOY_BUTTON_DPAD_UP]
		var first: Array = across if absf(gap.x) > absf(gap.y) or on is RefractometerEyepiece else along
		for push: Array in [first, along if first == across else across]:
			_send(view, push[0], push[1], device)
			await _wait(1)
			if view.gui_get_focus_owner() != on:
				break
	return false


func _words(page: Node) -> String:
	var out: String = ""
	for part: Node in page.find_children("*", "Label", true, false) + page.find_children("*", "Button", true, false):
		out += part.text.replace(" ", " ") + "\n"
	return out


func _open() -> RefractometerUI:
	var tree := Engine.get_main_loop() as SceneTree
	if not RefractometerUI.open_for(tree.root.get_child(0)):
		return null
	return tree.get_first_node_in_group(RefractometerUI.GROUP)


func test_the_screen_names_a_stone_by_keyboard_and_controller_at_both_sizes() -> String:
	return await _screens(func(root: Window, who: String, device: String) -> String:
		var row: Dictionary = _stone("tidestone")
		var index: int = Refractometer.index_of(row)
		GameState.gem_state = {who: {"stones": [_stone("ruby", 11), row]}}
		var page: RefractometerUI = _open()
		if page == null:
			return "The screen did not open."
		await _wait()
		var problem: String = await _name_by_hand(root, page, row, index, device)
		if is_instance_valid(page) and not page.is_queued_for_deletion():
			page.free()
		await _wait(1)
		return problem)


func _name_by_hand(root: Window, page: RefractometerUI, row: Dictionary, index: int, device: String) -> String:
	if page._panel.get_combined_minimum_size().x > RefractometerUI.SHEET.x or page._panel.get_combined_minimum_size().y > RefractometerUI.SHEET.y:
		return "The sheet needs %s." % page._panel.get_combined_minimum_size()
	var view: Rect2 = root.get_visible_rect()
	var sheet := Rect2(page._panel.position, page._panel.size * page._panel.scale)
	var pixels: float = page._panel.scale.y * root.get_stretch_transform().get_scale().y
	if not view.encloses(sheet) or RefractometerUI.BODY * pixels < 13.0 or 20.0 * pixels < 12.0:
		return "The sheet is outside the window or too small to read: %s in %s, %.2f" % [sheet, view, pixels]
	if not await _reach(root, page._stones[1], device):
		return "The second stone can't be reached."
	_send(root, KEY_ENTER, JOY_BUTTON_A, device)
	if page._index != 1 or page._gems.keys() != Refractometer.lookalikes("tidestone"):
		return "Picking the stone did not draw its chart."
	if not await _reach(root, page._view, device):
		return "The eyepiece can't be reached."
	page._view.line = index - 20
	_send(root, KEY_ENTER, JOY_BUTTON_A, device)
	_send(root, KEY_ENTER, JOY_BUTTON_A, device)
	await _wait()
	if row.has("named"):
		return "A line far from the edge named the stone."
	if not await _reach(root, page._view, device):
		return "The eyepiece can't be reached again."
	for step: int in 20:
		_send(root, KEY_UP, JOY_BUTTON_DPAD_UP, device)
	if page._view.line != index or not _words(page).contains("The line is here"):
		return "The line is at %d, not %d, or the chart does not say so." % [page._view.line, index]
	for button: Button in page._stones + page._gems.values() + page._tabs + ([page._up, page._down, page._close] as Array[Button]):
		if not sheet.grow(1.0).encloses(button.get_global_transform() * Rect2(Vector2.ZERO, button.size)):
			return "'%s' leaves the sheet." % button.text
	_send(root, KEY_ENTER, JOY_BUTTON_A, device)
	if root.gui_get_focus_owner() != page._gems["tidestone"]:
		return "Accept did not go to the gem the line fits."
	_send(root, KEY_ENTER, JOY_BUTTON_A, device)
	await _wait()
	if row.get("named") != "tidestone" or not page._message.text.contains("a tidestone"):
		return "The stone was not named: " + page._message.text
	if not await _reach(root, page._tabs[1], device):
		return "Check the glass can't be reached."
	_send(root, KEY_ENTER, JOY_BUTTON_A, device)
	GameState.get_sensor(Refractometer.ID).error = 0.006
	page._view.set_line(1523)
	await _wait()
	if not page._glass or not _words(page).contains("0.006 too high") or not _words(page).contains("Calibrate it"):
		return "The glass page does not say how far off it is: " + _words(page)
	if page._panel.get_combined_minimum_size().y > RefractometerUI.SHEET.y:
		return "The glass page is too tall."
	_send(root, KEY_ESCAPE, JOY_BUTTON_B, device)
	return "" if page.is_queued_for_deletion() else "Back did not close it."


func test_the_line_moves_by_stick_and_drag_and_a_bad_reading_says_so() -> String:
	return await _screens(func(root: Window, who: String, _device: String) -> String:
		var row: Dictionary = _stone("ruby")
		GameState.gem_state = {who: {"stones": [row]}}
		var page: RefractometerUI = _open()
		await _wait()
		page._view.grab_focus()
		var from: int = page._view.line
		for push: float in [-1.0, 0.0, -1.0, 0.0]:
			var stick := InputEventJoypadMotion.new()
			stick.axis = JOY_AXIS_LEFT_Y
			stick.axis_value = push
			root.push_input(stick)
		var problem: String = "" if page._view.line == from + 2 else "Two stick pushes moved the line by %d." % (page._view.line - from)
		var press := InputEventMouseButton.new()
		press.button_index = MOUSE_BUTTON_LEFT
		press.pressed = true
		press.position = Vector2(RefractometerEyepiece.HUB.x, page._view.y_of(1700))
		page._view._gui_input(press)
		if absi(page._view.line - 1700) > 1:
			problem = "A press put the line at %d." % page._view.line
		var close_up := RefractometerEyepiece.CLOSE.get_center()
		press.position = close_up
		page._view._gui_input(press)
		var drag := InputEventMouseMotion.new()
		drag.position = close_up - Vector2(0, RefractometerEyepiece.CLOSE.size.y / (2.0 * RefractometerEyepiece.CLOSE_SPAN))
		var line: int = page._view.line
		page._view._gui_input(drag)
		if page._view.line != line + 1:
			problem = "One step in the close-up moved the line by %d." % (page._view.line - line)
		GameState.get_sensor(Refractometer.ID).error = 0.009
		page._view.set_line(roundi(Refractometer.edge(GameState, Refractometer.index_of(row))))
		page._view.moved.emit()
		if not _words(page).contains(Refractometer.NO_MATCH) or not _words(page).contains("calibrated"):
			problem = "A reading in no range got: " + page._message.text
		page.free()
		return problem)


func test_nothing_tells_the_true_gem_before_it_is_named() -> String:
	return await _screens(func(root: Window, who: String, _device: String) -> String:
		var rows: Array = [_stone("tidestone"), _stone("ruby")]
		GameState.gem_state = {who: {"stones": rows}}
		var shown: Array[String] = []
		for gem: String in ["tidestone", "peridot"]:
			rows[0].gem = gem
			var page: RefractometerUI = _open()
			page._view.set_line(1500)
			await _wait()
			shown.append(_words(page))
			page.free()
			await _wait(1)
		if shown[0] != shown[1]:
			return "The screen differs between two stones that look alike."
		var seen: String = str(Notebook.held(GameState, who).map(func(item: Dictionary) -> String: return item.name))
		seen += await _buyer_words(root)
		for gem: Dictionary in Gems.data().gems.values():
			if seen.containsn(gem.name):
				return "A list names " + gem.name
		rows[0]["named"] = "tidestone"
		seen = str(Notebook.held(GameState, who).map(func(item: Dictionary) -> String: return item.name))
		return "" if seen.contains("Tidestone") and (await _buyer_words(root)).contains("Tidestone") else "The given name is not shown.")


func _buyer_words(root: Window) -> String:
	var page: Node = BuyerPage.new()
	page.buyer = "diner"
	root.add_child(page)
	page._turn(false, 0, true)
	await _wait(2)
	var out: String = _words(page)
	page.free()
	return out
