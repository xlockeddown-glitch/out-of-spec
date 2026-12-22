extends RefCounted
## What a cave cache tells whoever opens it: every part of the reward, once, in one line that fits
## the hint at the bottom of the screen and stays long enough to read.

## The hint's size on the 1920 x 1080 canvas (WalkAreaScene._build_ui): the full width less its
## left margin, 96 px high, in the default font at 20 px.
const HINT_SIZE := Vector2(1904.0, 96.0)
const HINT_FONT_SIZE: int = 20


## Every cache but the ones that hold a pickup (the lava crawl's breaker has a line of its own).
func _caches() -> Array[Array]:
	var out: Array[Array] = []
	for area_id: String in WalkArea.ids():
		for cache: Dictionary in WalkArea.get_area(area_id).caches:
			if not (cache["reward"] as Dictionary).has("pickup"):
				out.append([area_id + " " + str(cache["id"]), cache["reward"]])
	return out


func _item_name(id: String) -> String:
	if not Cooking.ingredient(id).is_empty():
		return Cooking.ingredient_name(id)
	return str(DataManager.get_value(&"items", "%s/display_name" % id, id.replace("_", " ").capitalize()))


## The names a reward's line must hold, one for each part.
func _parts(reward: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if int(reward.get("credits", 0)) > 0:
		out.append("%d CR" % int(reward["credits"]))
	for id: String in reward.get("items", {}):
		var count: int = int(reward["items"][id])
		out.append(_item_name(id) if count == 1 else "%d × %s" % [count, _item_name(id)])
	for id: String in reward.get("standards", []):
		out.append("the " + id.replace("_", " "))
	for id: String in reward.get("decor", []):
		out.append(id.trim_prefix("decor_").replace("_", " "))
	for id: String in reward.get("recipes", []):
		out.append("the recipe for " + Cooking.dish_name(id))
	return out


func test_every_line_names_each_part_once_and_nothing_else() -> String:
	var problems: Array[String] = []
	for cache: Array in _caches():
		var line: String = WalkPuzzles.reward_text(cache[1])
		var said: Array = Array(line.trim_prefix("You take ").trim_suffix(".").split(", ")).map(
			func(bit: String) -> String: return bit.trim_prefix("a ").trim_prefix("an "))
		var parts: Array[String] = _parts(cache[1])
		for part: String in parts:
			if said.count(part) != 1:
				problems.append("%s: \"%s\" is in it %d times: %s" % [cache[0], part, said.count(part), line])
		if said.size() != parts.size():
			problems.append("%s: %d parts, not %d: %s" % [cache[0], said.size(), parts.size(), line])
		for wrong: String in ["_", "0 CR,", " a a", " a o", " a i", " a e", " a u"]:
			if (" " + line).contains(wrong) and not (wrong == "0 CR," and int(cache[1].get("credits", 0)) > 0):
				problems.append("%s: reads badly (\"%s\"): %s" % [cache[0], wrong, line])
	return "\n".join(problems)


func test_every_line_fits_the_hint() -> String:
	for cache: Array in _caches():
		var line: String = WalkPuzzles.reward_text(cache[1])
		var size: Vector2 = ThemeDB.fallback_font.get_multiline_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, HINT_SIZE.x, HINT_FONT_SIZE)
		if size.x > HINT_SIZE.x or size.y > HINT_SIZE.y:
			return "%s needs %s, not %s: %s" % [cache[0], size, HINT_SIZE, line]
	return ""


## The best cache in the game, opened in the scene.
func test_the_scene_says_all_of_it_and_leaves_it_up() -> String:
	var held: Dictionary = {}
	for field: String in GameState.SAVED_FIELDS + GameState.SAVED_LATER:
		var value: Variant = GameState.get(field)
		held[field] = value.duplicate(true) if value is Array or value is Dictionary else value
	var held_guest: bool = FarmCommands.guest
	FarmCommands.guest = false
	GameState.walk_areas = { OlympusCrawl.ID: { "levers": ["l0"], "solved": ["d_steam", "d_plate", "d_pair"] } }
	WalkAreaScene.begin(OlympusCrawl.ID, Transform3D.IDENTITY)
	var scene: WalkAreaScene = (load(WalkAreaScene.SCENE_PATH) as PackedScene).instantiate() as WalkAreaScene
	(Engine.get_main_loop() as SceneTree).root.add_child(scene)
	scene.set_physics_process(false)
	scene.set_process(false)
	var cache: Dictionary = scene.area.cache_in("c3")
	var at: Vector3 = scene.area.cell_to_world(cache["cell"])
	scene.walker.global_position = at
	CoopWalkers.enter_area(GameState.local_player_id, OlympusCrawl.ID, [at.x, at.y, at.z, 0.0, 0.0])
	scene._on_cache("c3")
	var said: String = scene._hint.text
	var line: String = WalkPuzzles.reward_text(cache["reward"])
	scene._update_hint(line.length() * WalkAreaScene.TIP_SECONDS_PER_CHAR - 0.1)
	var later: String = scene._hint.text
	var hint_size: Vector2 = Vector2(HINT_SIZE.x, -scene._hint.offset_top)
	var hint_font: int = scene._hint.get_theme_font_size(&"font_size")
	scene.free()
	CoopWalkers.forget()
	WalkPuzzles.forget()
	for field: String in held:
		GameState.set(field, held[field])
	FarmCommands.guest = held_guest
	if said != line:
		return "It must say \"%s\", not \"%s\"." % [line, said]
	if later != line:
		return "%d letters must stay up as long as a tip of that length does." % line.length()
	return "" if hint_size == HINT_SIZE and hint_font == HINT_FONT_SIZE else "The hint is %s at %d px now: mend this test's sizes." % [hint_size, hint_font]
