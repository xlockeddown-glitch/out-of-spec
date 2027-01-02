extends RefCounted
## The level-up fireworks (slice 1245): every skill has its own, and LevelUps shows each new
## level once, over the right player, at a good moment.

const Farm: GDScript = preload("res://scripts/autoload/GameState.gd")
const SHAPE_KEYS: Array[String] = ["big", "small", "move", "flight"]
## A whole firework must stay light: triangles of all its pieces together.
const MOST_TRIANGLES: int = 40000
const STEP_S: float = 0.05


## A place with players in it, as LevelUps finds one.
class Place extends Node3D:
	var camera := Camera3D.new()
	var figures: Dictionary = {}
	var node_of: Callable = func(player_id: String) -> Node3D: return figures.get(player_id)

	func _init() -> void:
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = 22.0
		camera.position = Vector3(20, 20, 20)
		add_child(camera)

	func _enter_tree() -> void:
		camera.look_at_from_position(camera.position, Vector3.ZERO)
		add_to_group(&"player_finder")

	func put(player_id: String, tall: float) -> Node3D:
		var figure := Node3D.new()
		figure.position = Vector3(3.0 * figures.size(), 0, 0)
		figure.add_child(LevelSparkTestBox.make(tall, 0.0))
		figures[player_id] = figure
		add_child(figure)
		return figure


class LevelSparkTestBox:
	static func make(tall: float, from: float) -> MeshInstance3D:
		var box := MeshInstance3D.new()
		box.mesh = BoxMesh.new()
		box.mesh.size = Vector3(0.4, tall, 0.4)
		box.position.y = from + tall / 2.0
		return box


var _cards: Array = []
var _shown: Array = []


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _me() -> String:
	return GameState.local_player_id


func _card_seen(skill: String, level: int, small: bool) -> void:
	_cards.append([skill, level, small])


func _spark_seen(player_id: String, skill: String, tier: int) -> void:
	_shown.append([player_id, skill, tier])


## Runs `check` in a place with this player and a friend, on a clock of the test's own.
func _in_place(check: Callable, window_size: Vector2i = Vector2i.ZERO) -> String:
	var root: Window = _tree().root
	var old_size: Vector2i = root.size
	var old_units: Vector2i = root.content_scale_size
	root.size = GameSettings.drawn_size() if window_size == Vector2i.ZERO else window_size
	root.content_scale_size = GameSettings.units_for(root.size)
	_cards.clear()
	_shown.clear()
	var place := Place.new()
	_tree().root.add_child(place)
	place.put(_me(), 1.7)
	place.put("player_9", 0.8)
	LevelUps.forget()
	LevelUps._hush_s = 0.0
	LevelUps.set_process(false)
	LevelUps.card_shown.connect(_card_seen)
	LevelUps.spark_shown.connect(_spark_seen)
	var problem: String = await check.call(place)
	LevelUps.card_shown.disconnect(_card_seen)
	LevelUps.spark_shown.disconnect(_spark_seen)
	LevelUps.forget()
	LevelUps._hush_s = 0.0
	LevelUps.set_process(true)
	place.free()
	root.size = old_size
	root.content_scale_size = old_units
	await _tree().process_frame
	return problem


func _level(player_id: String, skill: String, level: int, from: int = 0) -> void:
	GameState._previous_level = from
	GameState.skill_leveled.emit(player_id, skill, level)
	GameState._previous_level = 0


func _run(seconds: float) -> void:
	for i: int in ceili(seconds / STEP_S):
		LevelUps._process(STEP_S)
		if is_instance_valid(LevelUps._card):
			LevelUps._card._process(STEP_S)
		for spark: LevelSpark in LevelUps._sparks.values().filter(is_instance_valid):
			spark._process(STEP_S)
		await _tree().process_frame


func _sparks_in(place: Node) -> Array[Node]:
	return place.find_children("*", "LevelSpark", true, false)


# --- What each skill looks like -----------------------------------------------------

func test_every_skill_has_a_firework_of_its_own() -> String:
	var rows: Array = DataManager.get_value(LevelSpark.TABLE, "sparks", [])
	var ids: Array = rows.map(func(row: Dictionary) -> String: return row["id"])
	for skill: String in GameState.skill_ids():
		if ids.count(skill) != 1:
			return "'%s' must have one row in data/level_sparks.json, not %d." % [skill, ids.count(skill)]
		if (DataManager.get_value(LevelSpark.TABLE, "groups/" + GameState.skill_group(skill), {}) as Dictionary).is_empty():
			return "The group of '%s' has no colors." % skill
	for id: String in ids:
		if id not in GameState.skill_ids():
			return "There is no skill '%s'." % id
	for key: String in SHAPE_KEYS:
		var seen: Dictionary = {}
		for row: Dictionary in rows:
			var value: String = row.get(key, "")
			if seen.has(value):
				return "'%s' and '%s' have the same %s: %s." % [seen[value], row["id"], key, value]
			seen[value] = row["id"]
			var known: bool = LevelSparkShapes.has(value) if key in ["big", "small"] else value in LevelSparkMoves.known("big" if key == "move" else "small")
			if not known:
				return "'%s' has an unknown %s: %s." % [row["id"], key, value]
	return ""


func test_every_firework_is_drawn_and_light() -> String:
	return await _in_place(func(place: Place) -> String:
		for skill: String in GameState.skill_ids():
			var spark := LevelSpark.make(skill, LevelSpark.TOP, place.figures[_me()], place.camera, 1)
			place.add_child(spark)
			var triangles: int = 0
			var draws: int = 0
			for view: Node in spark.find_children("*", "GeometryInstance3D", true, false):
				var many: MultiMesh = view.multimesh if view is MultiMeshInstance3D else null
				var mesh: Mesh = many.mesh if many != null else view.mesh
				if mesh == null or mesh.get_surface_count() != 1:
					return "%s has a piece that is not one mesh." % skill
				draws += 1
				triangles += mesh.get_faces().size() / 3 * (many.instance_count if many != null else 1)
			for u: float in [0.0, 0.01, 0.2, 0.5, 0.8, 0.99]:
				spark.age_s = spark._rise_s + u * (spark.length_s - spark._rise_s)
				spark.pose()
				for view: Node in spark.find_children("*", "Node3D", true, false):
					if not (view as Node3D).transform.is_finite() or absf((view as Node3D).global_basis.determinant()) < 1e-20:
						return "%s has a flat or broken piece at %s." % [skill, u]
			if draws > 8 or triangles > MOST_TRIANGLES:
				return "%s is %d draws and %d triangles." % [skill, draws, triangles]
			spark.free()
		return "")


func test_tens_and_the_last_level_are_grander() -> String:
	var got: Array = [[11, 12], [9, 10], [8, 13], [1, 9], [19, 21], [97, 98], [98, 99], [5, 99]].map(
		func(jump: Array) -> int: return LevelSpark.tier_of(jump[0], jump[1]))
	var want: Array = [LevelSpark.PLAIN, LevelSpark.TENTH, LevelSpark.TENTH, LevelSpark.PLAIN, LevelSpark.TENTH, LevelSpark.PLAIN, LevelSpark.TOP, LevelSpark.TOP]
	return "" if got == want else "Tiers %s, not %s" % [got, want]


func test_it_opens_over_the_measured_head() -> String:
	return await _in_place(func(place: Place) -> String:
		var small: Node3D = place.figures["player_9"]
		var hidden: MeshInstance3D = LevelSparkTestBox.make(3.0, 0.0)
		hidden.hide()
		small.add_child(hidden)
		small.add_child(LevelSparkTestBox.make(6.0, 0.0))  # a banner, not a head
		var tops: Array = [LevelSpark.top_of(place.figures[_me()]), LevelSpark.top_of(small)]
		if not is_equal_approx(tops[0], 1.7) or not is_equal_approx(tops[1], 0.8):
			return "Tops %s, not 1.7 and 0.8" % [tops]
		for player_id: String in place.figures:
			var figure: Node3D = place.figures[player_id]
			var spark := LevelSpark.make("fishing", LevelSpark.PLAIN, figure, place.camera, 1)
			place.add_child(spark)
			figure.position.z += 2.0
			spark._process(0.01)
			var head: Vector2 = place.camera.unproject_position(figure.global_position + Vector3.UP * LevelSpark.top_of(figure))
			var at: Vector2 = place.camera.unproject_position(spark.global_position)
			if head.distance_to(at) > 1.0:
				return "%s moved, and the firework is %s px from the head." % [player_id, head.distance_to(at)]
			spark.free()
		return "")


func test_reduced_effects_keep_it_still() -> String:
	return await _in_place(func(place: Place) -> String:
		var spark := LevelSpark.make("fishing", LevelSpark.TENTH, place.figures[_me()], place.camera, 1, false, true)
		place.add_child(spark)
		var spots: Array[Vector3] = []
		for u: float in [0.3, 0.5, 0.7]:
			spark.age_s = u * spark.length_s
			spark.pose()
			spots.append(spark._big.position)
			spots.append(spark.small_at(0, u).origin)
		if spark._streaks != null or spark._stars != null or spark._rocket.visible or spark._hopper != null:
			return "Calm still has a rocket, streaks or a hop."
		return "" if spots[0] == spots[2] and spots[2] == spots[4] and spots[1] == spots[3] and spots[3] == spots[5] else "Calm still moves: %s" % [spots])


# --- When and over whom -------------------------------------------------------------

func test_a_level_shows_once_and_is_cleared_away() -> String:
	return await _in_place(func(place: Place) -> String:
		_level(_me(), "fishing", 12)
		await _run(0.2)
		if _cards != [["fishing", 12, false]] or _shown != [[_me(), "fishing", LevelSpark.PLAIN]]:
			return "Showed %s and %s" % [_cards, _shown]
		if LevelUps._card.words.text != "Fishing is now level 12.":
			return "The card says '%s'" % LevelUps._card.words.text
		await _run(7.0)
		if _sparks_in(place).size() > 0 or LevelUps._card != null or LevelUps.get_child_count() > 0:
			return "Something stayed after it was over."
		return "" if _cards.size() == 1 and _shown.size() == 1 else "Showed again: %s %s" % [_cards, _shown])


func test_the_pop_is_heard_as_it_opens() -> String:
	return await _in_place(func(_place: Place) -> String:
		var heard: Array[StringName] = []
		var hear := func(sound: StringName) -> void: heard.append(sound)
		EverydaySounds._hush_s = 0.0
		EverydaySounds._next_s.clear()  # an earlier test's pop
		EverydaySounds.played.connect(hear)
		_level(_me(), "fishing", 12)
		LevelUps._process(STEP_S)
		await _tree().process_frame
		var early: bool = &"level" in heard
		for i: int in 30:  # a slow PC gets longer
			if &"level" in heard:
				break
			await _tree().create_timer(0.1).timeout
		EverydaySounds.played.disconnect(hear)
		return "" if not early and heard.count(&"level") == 1 else "Heard %s, before it opened: %s" % [heard, early])


func test_a_jump_is_one_and_two_skills_take_turns() -> String:
	return await _in_place(func(_place: Place) -> String:
		_level(_me(), "fishing", 9)
		_level(_me(), "fishing", 11, 9)
		_level(_me(), "cooking", 3)
		await _run(0.1)
		if _shown != [[_me(), "fishing", LevelSpark.TENTH]]:
			return "First %s" % [_shown]
		await _run(6.0)
		if _cards != [["fishing", 11, false], ["cooking", 3, false]] or _shown.slice(1) != [[_me(), "cooking", LevelSpark.PLAIN]]:
			return "Then %s %s" % [_cards, _shown]
		return "")


func test_a_friend_gets_a_firework_and_no_card() -> String:
	return await _in_place(func(place: Place) -> String:
		_level("player_9", "taming", 4)
		_level("player_5", "taming", 4)  # somewhere else
		_level(_me(), "taming", 5)
		await _run(0.2)
		if _cards != [["taming", 5, false]]:
			return "Cards %s" % [_cards]
		if _shown.size() != 2 or ["player_9", "taming", 0] not in _shown or [_me(), "taming", 0] not in _shown:
			return "Fireworks %s" % [_shown]
		for spark: LevelSpark in _sparks_in(place):
			if spark.figure != place.figures[LevelUps._sparks.find_key(spark)]:
				return "A firework is over the wrong player."
		return "")


func test_a_page_keeps_the_firework_back() -> String:
	return await _in_place(func(_place: Place) -> String:
		var page := Control.new()
		page.add_to_group(QuestsUI.MODAL_GROUP)
		_tree().root.add_child(page)
		_level(_me(), "cooking", 10)
		_level(_me(), "fishing", 12)
		await _run(6.0)
		var early: Array = _shown.duplicate()
		page.free()
		await _run(0.2)
		if _cards != [["cooking", 10, true], ["fishing", 12, true]]:
			return "Cards %s" % [_cards]
		if not early.is_empty():
			return "A firework went off behind the page: %s" % [early]
		await _run(4.0)
		return "" if _shown == [[_me(), "cooking", LevelSpark.TENTH]] else "One firework afterward, the grandest: %s" % [_shown])


func test_a_load_brings_no_old_news() -> String:
	return await _in_place(func(place: Place) -> String:
		_level(_me(), "fishing", 12)
		await _run(0.1)
		_level(_me(), "cooking", 3)
		GameState.farm_loaded.emit()
		_level(_me(), "taming", 30)
		await _run(4.0)
		if _shown.size() != 1 or _cards.size() != 1 or not _sparks_in(place).is_empty():
			return "After a load: %s %s" % [_cards, _shown]
		_level(_me(), "taming", 31)
		await _run(0.2)
		return "" if _shown.size() == 2 else "A level after the load is not shown.")


func test_a_place_that_closes_takes_it_along() -> String:
	return await _in_place(func(place: Place) -> String:
		_level(_me(), "fishing", 12)
		await _run(0.3)
		place.figures[_me()].free()
		place.figures.erase(_me())
		await _run(0.3)
		if _sparks_in(place).is_empty():
			return "It should finish where the player was."
		place.remove_from_group(&"player_finder")
		_level(_me(), "cooking", 3)
		await _run(5.0)
		return "" if _cards.size() == 2 and _shown.size() == 1 else "With nobody to see: %s %s" % [_cards, _shown])


func test_a_guest_is_not_told_a_new_friends_old_levels() -> String:
	var host: Node = Farm.new()
	host.new_farm()
	var guest: Node = Farm.new()
	guest.new_farm()
	guest.local_player_id = "player_2"
	var heard: Array = []
	guest.skill_leveled.connect(func(player_id: String, skill: String, level: int) -> void: heard.append([player_id, skill, level]))
	host.player_skill_xp["player_2"] = {"fishing": host.xp_for_level(3)}
	var was: bool = FarmCommands.guest
	FarmCommands.guest = true
	var problem: String = FarmSync.join(FarmSync.capture(host), guest)
	guest.local_player_id = "player_2"
	var at_join: Array = heard.duplicate()
	host.player_skill_xp["player_3"] = {"fishing": host.xp_for_level(20)}
	problem += FarmSync.update(FarmSync.capture(host), guest)
	var at_friend: Array = heard.duplicate()
	host.player_skill_xp["player_3"]["fishing"] = host.xp_for_level(21)
	host.player_skill_xp["player_2"]["fishing"] = host.xp_for_level(4)
	problem += FarmSync.update(FarmSync.capture(host), guest)
	var so_far: int = heard.size()
	host.player_skill_xp[host.HOST_PLAYER_ID] = {"fishing": host.xp_for_level(2)}  # their first XP
	problem += FarmSync.update(FarmSync.capture(host), guest)
	var at_host: Array = heard.slice(so_far)
	FarmCommands.guest = was
	host.free()
	guest.free()
	if problem != "":
		return problem
	if not at_join.is_empty() or not at_friend.is_empty():
		return "Old levels told: %s, %s" % [at_join, at_friend]
	if at_host != [["player_1", "fishing", 2]]:
		return "The host's first level: %s" % [at_host]
	return "" if so_far == 2 and ["player_3", "fishing", 21] in heard and ["player_2", "fishing", 4] in heard else "New levels: %s" % [heard]


# --- The card itself ----------------------------------------------------------------

func test_the_card_tells_what_all_the_levels_bring() -> String:
	return await _in_place(func(_place: Place) -> String:
		_level(_me(), "calibration", 30, 1)
		await _run(0.1)
		var all: String = LevelUps._card.news.text if LevelUps._card.news != null else ""
		var said: String = GameState.skill_up_text("calibration", 30, 1)
		LevelUps.forget()
		LevelUps._hush_s = 0.0
		_level(_me(), "calibration", 30, 29)
		await _run(0.1)
		var last: String = LevelUps._card.news.text if LevelUps._card.news != null else ""
		if all == "" or not said.ends_with(all):
			return "The card says '%s', not the end of '%s'" % [all, said]
		return "" if all != last else "29 levels at once say no more than one: '%s'" % all)


func test_the_card_waits_while_it_is_hidden() -> String:
	return await _in_place(func(place: Place) -> String:
		for photos: bool in [false, true]:
			LevelUps.forget()
			LevelUps._hush_s = 0.0
			_level(_me(), "fishing", 12)
			await _run(0.5)
			var card: LevelCard = LevelUps._card
			var photo: PhotoMode = null
			if photos:
				place.camera.make_current()
				photo = PhotoMode.open_from(place)
				if photo == null:
					return "Photo mode does not open."
			else:
				_tree().paused = true
			await _run(8.0)
			var hidden: bool = is_instance_valid(card) and not card.visible
			_tree().paused = false
			if photo != null:
				photo.close()
				await _tree().process_frame
			await _run(0.2)
			var name: String = "photo mode" if photos else "the pause"
			if not hidden:
				return "It is not kept for after %s." % name
			if not is_instance_valid(card) or not card.visible or card.card.modulate.a < 1.0:
				return "It does not come back after %s." % name
			await _run(4.0)
			if is_instance_valid(card):
				return "It never goes after %s." % name
		return "")


func test_a_page_opened_later_makes_the_card_small() -> String:
	return await _in_place(func(_place: Place) -> String:
		_level(_me(), "calibration", 30, 1)
		await _run(0.5)
		var card: LevelCard = LevelUps._card
		var big: Vector2 = card.card.size
		var page := Control.new()
		page.add_to_group(QuestsUI.MODAL_GROUP)
		_tree().root.add_child(page)
		await _run(0.2)
		var now := Rect2(card.card.position, card.card.size)
		var said: String = card.words.text
		var is_small: bool = card.small and card.news == null and card.get_child_count() == 1
		await _run(3.0)
		page.free()
		if not is_small or now.size.y > 80.0 or now.size.y >= big.y or now.position.y > 20.0:
			return "Beside the page it is at %s (it was %s)." % [now, big]
		if said != LevelCard.line("calibration", 30) or _cards.size() != 1:
			return "It says '%s', %s" % [said, _cards]
		return "" if not is_instance_valid(card) else "It stays too long beside the page.")


func test_the_greater_firework_is_not_lost() -> String:
	return await _in_place(func(_place: Place) -> String:
		var page := Control.new()
		page.add_to_group(QuestsUI.MODAL_GROUP)
		_tree().root.add_child(page)
		_level(_me(), "cooking", 10)
		await _run(3.0)
		page.free()
		_level(_me(), "fishing", 12)
		await _run(8.0)
		if _shown != [[_me(), "fishing", LevelSpark.PLAIN], [_me(), "cooking", LevelSpark.TENTH]]:
			return "Level 10 was held, then came 12: %s" % [_shown]
		return "")


func test_the_card_stays_off_the_character() -> String:
	return await _in_place(func(_place: Place) -> String:
		for middle: float in [960.0, 768.0, 600.0, 450.0]:
			for rewards: String in ["", "Bench time −36 %, as-left error −23 %. 1 more reward."]:
				var card := LevelCard.make("environmental_monitoring" if LevelSpark.record("environmental_monitoring") else "calibration", 30, rewards, LevelSpark.TENTH, false, 5.0)
				card.middle_px = middle
				_tree().root.add_child(card)
				card._age_s = 1.0
				for i: int in 3:
					card._place()
					await _tree().process_frame
				var box: Rect2 = card.card.get_global_rect()
				var at: float = box.get_center().y / _tree().root.get_visible_rect().size.y
				var scale: float = card.card.scale.x
				card.free()
				if box.end.x > middle - 100.0 or scale < 0.7 or absf(at - LevelCard.DOWN) > 0.03:
					return "With the character at %s it is %s, drawn at %s." % [middle, box, scale]
		return "")


func test_reduced_effects_keep_the_card_still() -> String:
	var was: bool = GameSettings.reduced_effects()
	GameSettings.set_reduced_effects(true)
	var problem: String = await _in_place(func(_place: Place) -> String:
		_level(_me(), "fishing", 12)
		var seen: Array = []
		for i: int in 12:
			await _run(0.05)
			var look: Array = [LevelUps._card.card.scale, LevelUps._card._big.rotation]
			if look not in seen:
				seen.append(look)
		return "" if seen.size() == 1 else "The card moves: %s" % [seen])
	GameSettings.set_reduced_effects(was)
	return problem


func test_it_is_drawn_ahead_once_somebody_is_there() -> String:
	return await _in_place(func(place: Place) -> String:
		var me: Node3D = place.figures[_me()]
		place.figures.erase(_me())
		LevelUps._drawn_once = false
		LevelUps._to_warm.clear()
		await _run(2.0)
		var early: int = _sparks_in(place).size()
		place.figures[_me()] = me
		var late: int = 0
		for i: int in 20:
			LevelUps._process(STEP_S)
			late = maxi(late, _sparks_in(place).size())
		LevelUps._drawn_once = true
		return "" if early == 0 and late == 1 and _shown.is_empty() else "Drawn ahead %d times with nobody there, then %d." % [early, late])


## A phone page needs the screen for its title and keys. The card waits for the page to close.
func test_the_card_waits_for_a_phone_page() -> String:
	return await _in_place(func(_place: Place) -> String:
		if not PhoneZoom.is_small():
			return "The window is not a phone."
		var page := Control.new()
		page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		page.add_to_group(QuestsUI.MODAL_GROUP)
		_tree().root.add_child(page)
		_level(_me(), "calibration", 8)
		await _run(0.5)
		var queued: bool = _cards.is_empty()
		page.hide()
		await _run(0.5)
		var card: LevelCard = LevelUps._card
		var shown: bool = is_instance_valid(card) and card.visible and card.words.text == LevelCard.line("calibration", 8)
		var age: float = card._age_s if shown else 0.0
		page.show()
		await _run(0.5)
		var waiting: bool = is_instance_valid(card) and not card.visible and card._age_s == age
		page.free()
		await _run(0.2)
		if not queued:
			return "A card appeared before the phone page closed."
		if not shown:
			return "The card did not appear after the phone page closed."
		if not waiting:
			return "The card did not pause while another phone page was open."
		return "" if is_instance_valid(card) and card.visible and not card.small else "The card did not resume at full size.", Vector2i(844, 390))


func test_the_key_hints_make_room() -> String:
	return await _in_place(func(_place: Place) -> String:
		var hint := VerbPrompt.new()
		_tree().root.add_child(hint)
		_level(_me(), "fishing", 12)
		await _run(0.1)
		hint._process(1.0)
		var during: float = hint.modulate.a
		await _run(4.0)
		hint._process(1.0)
		var after: float = hint.modulate.a
		hint.free()
		return "" if during < 0.3 and after == 1.0 else "The hint is at %s under it and %s afterward." % [during, after])


# --- In the real places ---------------------------------------------------------------

func test_the_farm_has_it_and_the_hop_comes_back() -> String:
	GameState.new_farm()
	var farm: Node = (load("res://scenes/main_farm.tscn") as PackedScene).instantiate()
	_tree().root.add_child(farm)
	var problem: String = await _farm_problem()
	LevelUps.forget()
	LevelUps._hush_s = 0.0
	farm.free()
	GameState.new_farm()
	return problem


func _farm_problem() -> String:
	await _tree().process_frame
	var finder: Node = LevelUps._finder()
	if finder == null:
		return "The farm doesn't say where its players are."
	var rover: Node3D = finder.node_of.call(_me())
	if not rover is RoverController or LevelSpark.top_of(rover) < 1.0:
		return "In the rover it should be over the rover: %s" % rover
	CoopWalkers.get_out(_me(), 3.0, 3.0)
	for i: int in 240:
		await _tree().physics_frame
		if finder.node_of.call(_me()) is Walker and (finder.node_of.call(_me()) as Walker).is_on_floor():
			break
	var walker := finder.node_of.call(_me()) as Walker
	if walker == null or not walker.is_on_floor():
		return "Nobody stands on the farm."
	walker.velocity = Vector3.ZERO
	walker.model.speed_mps = 0.0
	var stood: Vector3 = walker.model.position
	var spark := LevelSpark.make("fishing", LevelSpark.TENTH, walker, finder.camera, 1)
	spark.set_process(false)
	finder.add_child(spark)
	var highest: float = 0.0
	while spark.age_s < spark.length_s - 0.1:
		spark.age_s += 0.02
		spark.pose()
		highest = maxf(highest, walker.model.position.y - stood.y)
	if highest < 0.2 or walker.model.position != stood:
		return "Hopped %s m and came back to %s, not %s." % [highest, walker.model.position, stood]
	spark.age_s = 0.5
	spark._hopper = walker.model
	spark._hop_last = stood
	spark.pose()
	if walker.model.position == stood:
		return "The second hop did not start."
	spark.free()
	return "" if walker.model.position == stood else "Cut short, the hop must put the walker back."


func test_every_place_says_where_its_players_are() -> String:
	var missing: Array[String] = []
	for scene: String in ["dome_interior", "basalt_tunnels", "walk_area", "phobos_hub"]:
		GameState.new_farm()
		if scene != "phobos_hub" and scene != "walk_area":
			GameState._set_place(_me(), ZonePresence.DOME if scene == "dome_interior" else ZoneDepth.ZONE, 0)
			GameState.rover_zone = "" if scene == "dome_interior" else ZoneDepth.ZONE
		var place: Node = (load("res://scenes/%s.tscn" % scene) as PackedScene).instantiate()
		_tree().root.add_child(place)
		await _tree().process_frame
		await _tree().process_frame
		var finder: Node = LevelUps._finder()
		if finder == null or LevelUps._shown_here(finder, _me()) == null or LevelUps._shown_here(finder, "player_7") != null:
			missing.append(scene)
		place.free()
		await _tree().process_frame
	GameState.new_farm()
	return "" if missing.is_empty() else "No player found in %s" % [missing]


func test_the_words_cover_every_reward_passed() -> String:
	for skill: String in GameState.skill_ids():
		var said: String = LevelUps._rewards({"skill": skill, "from": 1, "level": 30})
		if said.contains(GameState.SKILL_UP) or (said != "" and not said.ends_with(".")):
			return "%s: '%s'" % [skill, said]
	return ""
