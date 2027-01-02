extends RefCounted

const HOST := "player_1"
const GUEST := "player_2"
const DAY := 3
const VIEWS := {
	"dew_trays": preload("res://scripts/world/dew_trays_view.gd"),
	"knock_stones": preload("res://scripts/world/knock_stones_view.gd"),
	"puff_boats": preload("res://scripts/world/puff_boat_view.gd"),
	"wash_lines": preload("res://scripts/world/wash_line_view.gd"),
	"frost_zippers": preload("res://scripts/world/frost_zippers_view.gd"),
	"core_halves": preload("res://scripts/world/core_halves_view.gd"),
	"grit_sieve": preload("res://scripts/world/grit_sieve_view.gd"),
	"rabbit_crossings": preload("res://scripts/world/rabbit_crossing_view.gd"),
	"mug_trays": preload("res://scripts/world/mug_trays_view.gd"),
	"lins_display": preload("res://scripts/world/lins_display_view.gd"),
	"asterisk_says": preload("res://scripts/world/asterisk_says_view.gd"),
	"say_again_chet": preload("res://scripts/world/say_again_chet_view.gd"),
	"pollen_puffs": preload("res://scripts/world/pollen_puffs_view.gd"),
	"egg_runs": preload("res://scripts/world/egg_runs_view.gd"),
}


func _farm(body: Callable) -> String:
	var saved := SaveGame.snapshot().duplicate(true)
	var local := GameState.local_player_id
	var guest := FarmCommands.guest
	var days := GameClock.elapsed_days
	FarmCommands.guest = false
	GameState.new_farm()
	GameState.gem_state.erase(ShownFirst.KEY)
	GameState.set_world_seed(384)
	GameState.local_player_id = HOST
	GameClock.elapsed_days = GameClock.elapsed_at_hour(DAY, 11)
	var issue: Variant = body.call()
	FarmCommands.guest = false
	SaveGame.restore(saved)
	GameState.local_player_id = local
	GameClock.elapsed_days = days
	FarmCommands.guest = guest
	return issue if issue is String else "The check stopped early."


func test_game_and_view_constants_preload_their_scripts() -> String:
	var games := FileAccess.get_file_as_string("res://scripts/systems/today_spots.gd")
	var views := FileAccess.get_file_as_string("res://tests/test_today_spots.gd")
	for book: String in VIEWS:
		if not games.contains('preload("%s")' % TodaySpots.GAMES[book][0].resource_path):
			return "Missing game preload for " + book
		if not views.contains('preload("%s")' % VIEWS[book].resource_path):
			return "Missing view preload for " + book
	return ""


func test_open_slots_follow_every_stand() -> String:
	return _farm(func() -> String:
		var page := TodaySpots.read(GameState, HOST, DAY)
		if page.rows.size() != VIEWS.size() or page.finished:
			return "Expected all the stands on this farm."
		var calls := TodaySpots.place_calls
		for book: String in VIEWS:
			var view: Node = VIEWS[book].new()
			(Engine.get_main_loop() as SceneTree).root.add_child(view)
			var issue := _compare(book, view)
			view.free()
			if issue != "":
				return book + ": " + issue
		if calls != TodaySpots.place_calls:
			return "Finishing slots dealt the ground again."
		var finished := TodaySpots.read(GameState, HOST, DAY)
		if not finished.rows.is_empty() or not finished.finished:
			return "No more stands should be left."
		if TodaySpots.read(GameState, GUEST, DAY).rows != page.rows:
			return "One player changed another's day."
		return "")


func _compare(book: String, view: Node) -> String:
	var id := TodaySpots.PREFIX + book
	var fresh := TodaySpots.row(GameState, HOST, DAY, id)
	var all: Dictionary = view.left.duplicate()
	if all.is_empty() or fresh.get("places") != all or fresh.total != all.size() or fresh.left != all.size():
		return "Wrong places or count on a fresh day."
	if fresh.name == "" or fresh.line == "" or fresh.line.contains("[PLACEHOLDER]"):
		return "Missing words."
	if not fresh.is_read_only() or not fresh.places.is_read_only():
		return "The list handed out a writable cache."
	var slots: Array = [all.keys()[0]]
	GameState.set(book, {"day": DAY, "done": {HOST: slots}})
	view.refresh()
	var part := TodaySpots.row(GameState, HOST, DAY, id)
	if part.get("places", {}) != view.left or part.get("left", 0) != all.size() - 1:
		return "Wrong after one turn."
	if not part.is_empty() and part.total != all.size():
		return "The other places changed the total."
	if TodaySpots.row(GameState, GUEST, DAY, id) != fresh:
		return "A guest lost the host's slot."
	slots.assign(all.keys())
	view.refresh()
	if not view.left.is_empty() or not TodaySpots.row(GameState, HOST, DAY, id).is_empty():
		return "The finished stand stayed."
	return ""


func _books() -> Dictionary:
	var out := {}
	for book: String in VIEWS:
		out[book] = GameState.get(book).duplicate(true)
	return out


func test_read_leaves_host_and_guest_books_alone() -> String:
	return _farm(func() -> String:
		for guest: bool in [false, true]:
			FarmCommands.guest = guest
			var who := GUEST if guest else HOST
			GameState.local_player_id = who
			for value: Dictionary in [{}, {"bad": true}, {"day": DAY, "done": 1},
					{"day": DAY, "done": {who: "bad"}}, {"day": DAY - 1, "done": {who: [0]}},
					{"day": DAY, "done": {who: [0, 1]}}]:
				for book: String in VIEWS:
					GameState.set(book, value.duplicate(true))
				var before := _books()
				var page := TodaySpots.read(GameState, who, DAY)
				if before != _books() or page.rows.is_empty():
					return "Reading changed a book or hid the farm for " + who
				if value.get("day") == DAY - 1 and page.rows[0].left != page.rows[0].total:
					return "Yesterday's turns counted today."
		return "")


func test_changed_ground_and_carts() -> String:
	return _farm(func() -> String:
		var id := "today/dew_trays"
		var first := TodaySpots.row(GameState, HOST, DAY, id)
		var slot: int = first.places.keys()[0]
		var cell := Terrain.cell_at(first.places[slot])
		GameState.plantings[Vector3i(cell.x, 0, cell.y)] = {"crop_id": "radish"}
		GameState.crops_changed.emit()
		var moved := TodaySpots.row(GameState, HOST, DAY, id)
		if moved.places.get(slot) == first.places[slot]:
			return "The tray still stands in the crop."
		id = "today/pollen_puffs"
		first = TodaySpots.row(GameState, HOST, DAY, id)
		slot = first.places.keys()[0]
		var calls := TodaySpots.place_calls
		var at := Transform3D(Basis.IDENTITY, GolfCart.ground(GameState, first.places[slot]))
		GameState.carts[HOST] = {"at": at, "used": 0.0}
		GameState.carts_changed.emit()
		if slot in TodaySpots.row(GameState, HOST, DAY, id).places:
			return "A cart covers the pollen pot."
		GameState.carts.clear()
		GameState.carts_changed.emit()
		if TodaySpots.row(GameState, HOST, DAY, id) != first:
			return "The cart moved but the pot did not come back."
		return "" if TodaySpots.place_calls <= calls + 2 * PollenPuffs.COUNT else "A cart dealt the whole farm.")


const Guide := preload("res://tests/test_quest_guide.gd")
const World := preload("res://tests/test_claim_world.gd")
const STORE := "user://test_today_notes.cfg"


func _notes(body: Callable) -> String:
	return await Guide.new()._apart(func() -> String:
		var world := World.new()
		var saved := world._saved()
		var path := HazardHints.path
		var blocked := RoverController.input_blocked
		var driving := CoopWalkers.driving.duplicate()
		var paused := GameClock.paused
		GameClock.paused = true
		HazardHints.path = STORE
		DirAccess.remove_absolute(STORE)
		HazardHints.reset()
		GameState.new_farm()
		GameState.gem_state.erase(ShownFirst.KEY)
		GameState.set_world_seed(384)
		GameClock.elapsed_days = GameClock.elapsed_at_hour(DAY, 11)
		var farm := await world._open_farm()
		var notes := farm.get_node("WorldView/WorldViewport/World/TodayNotes") as TodayNotes
		RoverController.input_blocked = false
		farm._hud.strip.clear()
		farm._hud._alerts.clear()
		farm._hud._warning_banner.hide()
		farm._inspect_left = 0.0
		var issue: Variant = body.call(farm, notes)
		GameState.local_player_id = HOST
		FarmCommands.guest = false
		world._end_farm(farm)
		world._put_back(saved)
		CoopWalkers.driving = driving
		RoverController.input_blocked = blocked
		GameClock.paused = paused
		DirAccess.remove_absolute(STORE)
		HazardHints.path = path
		HazardHints.reset()
		return issue if issue is String else "The note check stopped early.")


func test_first_line_once_per_game_per_player_on_this_computer() -> String:
	return await _notes(func(farm: Node, notes: TodayNotes) -> String:
		var page := TodaySpots.read(GameState, HOST, DAY)
		if notes._stands.size() != page.rows.size():
			return "Not every game has a note."
		var calls := TodaySpots.place_calls
		for game: Dictionary in page.rows:
			var at: Vector2 = game.places.values()[0]
			Guide.new()._stand(at)
			farm._inspect_left = 0.0
			notes._process(6.0)
			if farm._hover_hint.text != game.line:
				return "Expected the nearest game's line for " + game.name
			notes._process(0.25)
			if farm._hover_hint.text != game.line:
				return "A second line covered the first."
			notes._process(1.75)
		if TodaySpots.place_calls != calls:
			return "Walking searched for sites."
		HazardHints.reset()
		var first: Dictionary = page.rows[0]
		var point: Vector2 = first.places.values()[0]
		Guide.new()._stand(point)
		farm._inspect_left = 0.0
		farm._hover_hint.text = ""
		notes._process(6.0)
		if farm._hover_hint.text != "":
			return "Reloading the file repeated a line."
		CoopWalkers.out[GUEST] = CoopWalkers.out[HOST].duplicate()
		GameState.local_player_id = GUEST
		FarmCommands.guest = true
		notes._process(6.0)
		return "" if farm._hover_hint.text == first.line else "The guest missed their own line.")


func test_first_line_waits_for_walking_a_clear_screen_and_hazards() -> String:
	return await _notes(func(farm: Node, notes: TodayNotes) -> String:
		var game := TodaySpots.row(GameState, HOST, DAY, "today/rabbit_crossings")
		var point: Vector2 = game.places.values()[0]
		notes._stands.clear()
		notes._stands["rabbit_crossings"] = farm._rabbits
		GameState.rabbit_crossings = {"day": DAY, "done": {HOST: game.places.keys()}}
		GameState.rabbit_crossings_changed.emit()
		Guide.new()._stand(point)
		notes._process(1.0)
		# Reopen just one crossing for both sides of the distance check.
		GameState.rabbit_crossings.done[HOST] = game.places.keys().slice(1)
		GameState.rabbit_crossings_changed.emit()
		Guide.new()._stand(point + Vector2.RIGHT * 6.1)
		notes._process(1.0)
		Guide.new()._stand(point + Vector2.RIGHT * 5.9)
		CoopWalkers.driving[HOST] = true
		notes._process(1.0)
		CoopWalkers.driving.erase(HOST)
		farm._hud.set_page(FieldPhoneHUD.Page.TASKS, false)
		notes._process(1.0)
		farm._hud.set_page(FieldPhoneHUD.Page.DRIVE, false)
		var page := Control.new()
		page.add_to_group(QuestsUI.MODAL_GROUP)
		farm.add_child(page)
		notes._process(1.0)
		page.free()
		var talk := Control.new()
		talk.add_to_group(ConversationUI.GROUP)
		talk.add_to_group(QuestsUI.MODAL_GROUP)
		farm.add_child(talk)
		RoverController.input_blocked = true
		notes._process(1.0)
		talk.free()
		RoverController.input_blocked = false
		var round_page := GatherPanel.new()
		farm.add_child(round_page)
		notes._process(1.0)
		round_page.close()
		farm._hud._alerts.append("Low battery")
		notes._process(1.0)
		farm._hud._alerts.clear()
		farm._gnats.line.emit(HazardHints.tell(&"glow_gnats", HOST))
		notes._process(0.25)
		if farm._hover_hint.text == game.line or HazardHints._config().has_section_key(HazardHints.SECTION, "today|player_1|rabbit_crossings"):
			return "A blocked line was spent early."
		notes._process(6.0)
		if farm._hover_hint.text != game.line:
			return "The crossing wasn't explained once the hazard had its turn."
		var key := "today|player_1|rabbit_crossings"
		notes._process(1.9)
		farm._hud._alerts.append("Low battery")
		notes._process(0.01)
		if farm._hover_hint.text == game.line or HazardHints.seen_key(key):
			return "A warning must interrupt the line without spending it."
		farm._hud._alerts.clear()
		notes._process(6.0)
		if farm._hover_hint.text != game.line:
			return "The interrupted line never came back."
		notes._process(0.25)
		if HazardHints.seen_key(key):
			return "The interrupted time counted toward the retry."
		notes._process(1.75)
		HazardHints.reset()
		return "" if HazardHints.seen_key(key) else "The readable line was never remembered.")
