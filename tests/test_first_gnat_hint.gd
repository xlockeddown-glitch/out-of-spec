extends RefCounted
## Slice 817: first-sight glow gnat tip (A) and low-priority no-jar gnat prompt (B).

const G: GDScript = preload("res://scripts/world/glow_gnats.gd")
const World: GDScript = preload("res://tests/test_claim_world.gd")
const SEEN_PATH: String = "user://test_first_gnat_hint_seen.cfg"
const ME: String = GameState.HOST_PLAYER_ID


func _run(body: Callable) -> String:
	var world: World = World.new()
	var save: Dictionary = world._saved()
	var held_path: String = HazardHints.path
	var held_paused: bool = GameClock.paused
	var held_blocked: bool = RoverController.input_blocked
	var held_jars: Dictionary = GameState.gnat_jars.duplicate(true)
	var held_books: Dictionary = GameState.gnat_books.duplicate(true)
	HazardHints.path = SEEN_PATH
	DirAccess.remove_absolute(SEEN_PATH)
	HazardHints.reset()
	GameClock.paused = true
	GameClock.elapsed_days = GameClock.elapsed_at_hour(4, 22)
	GameState.gnat_jars.clear()
	GameState.gnat_books.clear()
	var farm: Node = await world._open_farm()
	await world._park(farm, Vector2(-40.0, -40.0))
	var problem: String = await body.call(world, farm, farm._gnats)
	world._end_farm(farm)
	DirAccess.remove_absolute(SEEN_PATH)
	HazardHints.path = held_path
	HazardHints.reset()
	RoverController.input_blocked = held_blocked
	GameClock.paused = held_paused
	GameState.gnat_jars = held_jars
	GameState.gnat_books = held_books
	world._put_back(save)
	return problem


func _place(who: String, at: Vector2) -> void:
	CoopWalkers.out[who] = [at.x, Terrain.height(at, GameState.dug), at.y, 0.0, 0.0]


func test_told_once_per_farm_and_player_and_survives_reload() -> String:
	return await _run(func(world: World, farm: Node, view: Node) -> String:
		var seen: Array[String] = []
		view.line.connect(func(text: String) -> void: seen.append(text))
		var tip: String = str(HazardHints.WORDS[&"glow_gnats"])
		if not tip.contains("glow gnats") or not tip.contains("jar") or not tip.contains("GLOW GNATS"):
			return "First-sight line missing key words: '%s'." % tip
		var spot: Vector2 = view.spots[0]
		await world._stand(spot + Vector2(3.0, 0.0))
		if seen != [tip] or not tip in world._log(farm):
			return "Expected first-sight tip once in signal and log, got %s." % [seen]
		# Walking away and back stays silent.
		await world._stand(spot + Vector2(12.0, 0.0))
		await world._stand(spot + Vector2(2.0, 0.0))
		if seen.size() != 1:
			return "Second approach should stay silent, got %d lines." % seen.size()
		# Survives reloading the hints file from disk and a farm reload.
		HazardHints.reset()
		GameState.farm_loaded.emit()
		await world._frames()
		if seen.size() != 1:
			return "Reloading the hints file should stay silent, got %d lines." % seen.size()
		# Another farm (new world_seed) tells it once again.
		GameState.world_seed += 1
		GameState.farm_loaded.emit()
		await world._frames()
		await world._stand(view.spots[0] + Vector2(3.0, 0.0))
		if seen.size() != 2:
			return "Another farm should tell the tip once, got %d lines." % seen.size()
		# Another player on this PC gets their own tip once, then silent.
		CoopWalkers.out.erase(ME)
		GameState.local_player_id = "player_2"
		_place("player_2", view.spots[0] + Vector2(3.0, 0.0))
		await world._frames()
		_place("player_2", view.spots[0] + Vector2(2.0, 0.0))
		await world._frames()
		CoopWalkers.out.erase("player_2")
		return "" if seen.size() == 3 else "Another player should be told once, got %d lines." % seen.size())


func test_waits_while_a_screen_is_open_and_not_marked() -> String:
	return await _run(func(world: World, _farm: Node, view: Node) -> String:
		var seen: Array[String] = []
		view.line.connect(func(text: String) -> void: seen.append(text))
		var modal := Control.new()
		modal.add_to_group(QuestsUI.MODAL_GROUP)
		world._tree().root.add_child(modal)
		await world._stand(view.spots[0] + Vector2(2.5, 0.0))
		var blocked_lines: int = seen.size()
		var marked_while_open: bool = HazardHints.is_seen(&"glow_gnats", ME)
		modal.get_parent().remove_child(modal)
		modal.free()
		await world._frames()
		if blocked_lines != 0 or marked_while_open:
			return "Must wait while a screen is open and not mark told (lines=%d, marked=%s)." % [blocked_lines, marked_while_open]
		if seen.size() != 1 or not HazardHints.is_seen(&"glow_gnats", ME):
			return "Should fire once the screen closes (lines=%d)." % seen.size()
		return "")


func test_silent_for_day_rover_jar_book_and_friend() -> String:
	return await _run(func(world: World, farm: Node, view: Node) -> String:
		var seen: Array[String] = []
		view.line.connect(func(text: String) -> void: seen.append(text))
		var spot: Vector2 = view.spots[0]
		# Silent by day.
		GameClock.elapsed_days = GameClock.elapsed_at_hour(4, 12)
		await world._stand(spot)
		if not seen.is_empty():
			return "Must stay silent by day."
		GameClock.elapsed_days = GameClock.elapsed_at_hour(4, 22)
		CoopWalkers.out.erase(ME)
		await world._frames()
		spot = view.spots[0]
		# Silent in the rover right beside a gnat.
		await world._park(farm, spot)
		if not seen.is_empty() or HazardHints.is_seen(&"glow_gnats", ME):
			return "Must stay silent while in the rover."
		await world._park(farm, Vector2(-40.0, -40.0))
		# Silent when a friend stands near a gnat while this player is far away.
		_place(ME, spot + Vector2(20.0, 0.0))
		CoopSession.players.append("guest_friend")
		CoopWalkers._heard_at["guest_friend"] = Time.get_ticks_msec()
		_place("guest_friend", spot)
		await world._frames()
		var friend_here: bool = CoopWalkers.out.has("guest_friend")
		CoopWalkers.out.erase("guest_friend")
		CoopWalkers._heard_at.erase("guest_friend")
		CoopSession.players.erase("guest_friend")
		if not friend_here:
			return "Test setup error: friend was not kept on foot."
		if not seen.is_empty() or HazardHints.is_seen(&"glow_gnats", ME):
			return "Must stay silent for another player's position."
		# Silent when already holding a jar.
		GameState.gnat_jars[ME] = {"day": view.day, "mask": 0, "seen": 0}
		await world._stand(spot)
		if not seen.is_empty() or HazardHints.is_seen(&"glow_gnats", ME):
			return "Must stay silent when already holding a jar."
		GameState.gnat_jars.clear()
		# Silent when gnats are already in the notebook.
		GameState.gnat_books[ME] = {"day": 3, "mask": 1, "seen": 1, "total": 1, "full": 0}
		await world._frames()
		if not seen.is_empty() or HazardHints.is_seen(&"glow_gnats", ME):
			return "Must stay silent when gnats are already in the book."
		# Positive control: clearing the book lets the tip fire once.
		GameState.gnat_books.clear()
		await world._frames()
		return "" if seen.size() == 1 else "Positive control failed: expected 1 tip, got %d." % seen.size())


func test_close_without_jar_prompt_and_priority() -> String:
	return await _run(func(world: World, farm: Node, view: Node) -> String:
		HazardHints.tell(&"glow_gnats", ME)
		var seen: Array[String] = []
		view.line.connect(func(text: String) -> void: seen.append(text))
		var spot: Vector2 = view.spots[0]
		await world._stand(spot + Vector2(0.5, 0.0))
		var target: Dictionary = farm.verb_target()
		if not (target.has("at") and target.has("verb") and target.has("action")):
			return "Missing required verb_target keys: %s." % [target]
		if target.verb != view.NO_JAR_LINE or not target.verb.contains("GLOW GNATS") or not target.verb.contains("Jar"):
			return "Wrong no-jar prompt: '%s'." % target.verb
		var before: Dictionary = GameState.farm_to_dict()
		world._tree().root.push_input(world._press(KEY_E))
		var asked: bool = view.asking
		await world._frames()
		if seen != [view.NO_JAR_LINE] or asked or view.asking or not GameState.gnat_jars.is_empty() or GameState.farm_to_dict() != before:
			return "No-jar interact must only emit the line and change nothing (seen=%s, asking=%s)." % [seen, asked or view.asking]
		# Must lose to the rover at the same place.
		await world._park(farm, spot)
		await world._stand(spot + Vector2(0.5, 0.0))
		if world._verb(farm) != farm.VERB_ROVER:
			return "No-jar prompt beat the rover at the same place: '%s'." % world._verb(farm)
		# Must lose to a rover standing nearer.
		await world._park(farm, spot + Vector2(0.5, 0.0))
		await world._stand(spot + Vector2(0.8, 0.0))
		if world._verb(farm) != farm.VERB_ROVER:
			return "No-jar prompt beat a nearer rover: '%s'." % world._verb(farm)
		return "")
