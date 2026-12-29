extends RefCounted

const HOST := "player_1"
const GUEST := "player_2"
const DAY := 3
const VIEWS := {
	"dew_trays": DewTraysView, "knock_stones": KnockStonesView,
	"puff_boats": PuffBoatView, "wash_lines": WashLineView,
	"frost_zippers": FrostZippersView, "core_halves": CoreHalvesView,
	"grit_sieve": GritSieveView, "rabbit_crossings": RabbitCrossingView,
	"mug_trays": MugTraysView, "lins_display": LinsDisplayView,
	"asterisk_says": AsteriskSaysView, "say_again_chet": SayAgainChetView,
	"pollen_puffs": PollenPuffsView, "egg_runs": EggRunsView,
}


func _farm(body: Callable) -> String:
	var saved := SaveGame.snapshot().duplicate(true)
	var local := GameState.local_player_id
	var guest := FarmCommands.guest
	var days := GameClock.elapsed_days
	FarmCommands.guest = false
	GameState.new_farm()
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
