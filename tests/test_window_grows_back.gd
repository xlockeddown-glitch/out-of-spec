extends RefCounted
## Slice 1072: a window made small and then large again looks as it did before. The words on the
## watch used to stay tiny after one step from small to large, as when a window is maximized.

const Small: GDScript = preload("res://tests/test_small_phone.gd")
const Wide: GDScript = preload("res://tests/test_wide_screens.gd")
const Photo: GDScript = preload("res://tests/test_photo_mode.gd")
const LAPTOP: Vector2i = Vector2i(1280, 720)
const DESK: Vector2i = Vector2i(1920, 1080)
const PHONE: Vector2i = Vector2i(844, 390)
const SETTLE: int = 30

var tree: SceneTree = Engine.get_main_loop() as SceneTree


func test_everything_on_the_farm_comes_back() -> String:
	return await _on_farm(func(farm: Node) -> String:
		for raised: bool in [false, true]:
			if farm._hud.put_away == raised:
				farm._hud._toggle()
			for large: Vector2i in [LAPTOP, DESK]:
				await _resize(large)
				var before: Dictionary = _looks(farm)
				await _resize(PHONE)
				var small: Dictionary = _looks(farm)
				if small == before:
					return "Nothing changed on the small window, so this checks nothing."
				await _resize(large)
				var changed: String = _difference(before, _looks(farm))
				if changed != "":
					return "Phone out %s, back at %s: %s" % [raised, large, changed]
		return "")


## Dragging the edge of the window ends in the same place as one step.
func test_a_slow_drag_ends_like_one_step() -> String:
	return await _on_farm(func(farm: Node) -> String:
		await _resize(PHONE)
		var small: Dictionary = _looks(farm)
		await _resize(LAPTOP)
		var large: Dictionary = _looks(farm)
		for way: Array in [[LAPTOP, PHONE, small], [PHONE, LAPTOP, large]]:
			for part: int in range(1, 11):
				await _resize(Vector2i(Vector2(way[0]).lerp(Vector2(way[1]), part / 10.0)), 2)
			await _resize(way[1])
			var changed: String = _difference(way[2], _looks(farm))
			if changed != "":
				return "Dragged to %s: %s" % [way[1], changed]
		return "")


func _on_farm(body: Callable) -> String:
	return await Small.new()._own(func() -> String:
		GameSettings.set_reduced_effects(true)
		return await Photo.new()._in_scene(SceneSwitcher.FARM_SCENE, func(farm: Node) -> String:
			# The news on the watch must not run out or take turns while two sizes are compared.
			farm._hud.strip.process_mode = Node.PROCESS_MODE_DISABLED
			return await Wide.new()._shaped(LAPTOP, body.bind(farm))))


## One step, as when a window is maximized.
func _resize(size: Vector2i, frames: int = SETTLE) -> void:
	tree.root.size = size
	GameSettings.fill(tree.root)
	for i: int in frames:
		await tree.process_frame


## Where everything on the watch, the phone, the toolbar and the hint line is, and how large its words are.
func _looks(farm: Node) -> Dictionary:
	var out: Dictionary = {}
	for part: Control in [farm._hud, farm._hud.strip, farm._toolbar, farm._hover_hint]:
		var all: Array[Node] = part.find_children("*", "Control", true, false)
		all.append(part)
		for it: Control in all:
			if it.is_visible_in_tree():
				var words: int = it.get_theme_font_size(&"font_size") if it is Label or it is Button else 0
				out[farm.get_path_to(it)] = [it.get_global_rect(), it.get_global_transform().get_scale(), words]
	return out


func _difference(before: Dictionary, after: Dictionary) -> String:
	for path: NodePath in before:
		if not after.has(path):
			return "%s is gone" % path
		var was: Array = before[path]
		var now: Array = after[path]
		var moved: float = maxf((was[0].position - now[0].position).abs().length(), (was[0].size - now[0].size).abs().length())
		if moved > 1.0 or not was[1].is_equal_approx(now[1]) or was[2] != now[2]:
			return "%s was %s and is %s" % [path, was, now]
	for path: NodePath in after:
		if not before.has(path):
			return "%s is new" % path
	return ""
