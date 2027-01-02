extends RefCounted
## Words that stand over the world, and not on a page, on a phone-sized screen (844x390): hints,
## clocks, prompts, place signs, names and the farm's toolbar. All are as they were on a larger window.

const PhoneTest: GDScript = preload("res://tests/test_phone_readable.gd")
const SCENES: Array[String] = ["main_farm", "dome_interior", "basalt_tunnels", "phobos_hub", "phobos_deep", "phobos_service_tunnel", "deimos_deep"]


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


## Real pixels for one unit of `it`.
static func _px(it: Control) -> float:
	return it.get_global_transform().get_scale().y * PhoneZoom.pixels()


## The words and tools of `scene` that are too small here.
func _small(scene: Node) -> PackedStringArray:
	var bad: PackedStringArray = []
	var root: Window = _tree().root
	for node: Node in scene.find_children("*", "Label", true, false):
		var words := node as Label
		if words.text == "" or not words.is_visible_in_tree() or words.get_viewport() != root:
			continue
		var high: float = words.get_theme_font_size(&"font_size") * _px(words)
		if high < PhoneTest.LEAST_WORDS:
			bad.append("%s is %.1f px high" % [words.name, high])
	for node: Node in scene.find_children("*", "Label3D", true, false):
		var sign := node as Label3D
		if not (sign is ZoomLabel or sign is NameTag) or sign.text == "" or not sign.is_visible_in_tree():
			continue
		var camera: Camera3D = sign.get_viewport().get_camera_3d()
		if camera == null or not camera.is_position_in_frustum(sign.global_position):
			continue
		var high: float = sign.font_size * sign.pixel_size * sign.global_basis.get_scale().y * PhoneZoom.pixels() \
				* sign.get_viewport().get_visible_rect().size.y / ZoomLabel.view_height_m(camera, sign.global_position)
		if high < PhoneTest.LEAST_WORDS:
			bad.append("the sign \"%s\" is %.1f px high" % [sign.text.left(20), high])
	return bad


## What of `scene` a small screen changes.
func _sizes(scene: Node) -> Dictionary[String, Array]:
	var found: Dictionary[String, Array] = {}
	for node: Node in scene.find_children("*", "Control", true, false):
		var it := node as Control
		if it is VerbPrompt:
			# It follows a thing in the world, so only its own size is compared.
			found[String(scene.get_path_to(it))] = [it.get_theme_font_size(&"font_size"), it.size.y]
		elif it.is_in_group(PhoneZoom.OVER_WORLD):
			found[String(scene.get_path_to(it))] = [it.get_theme_font_size(&"font_size"), it.offset_top, it.offset_bottom, it.grow_vertical]
		elif it is FarmToolbar or it is NorthMark:
			found[String(scene.get_path_to(it))] = [it.scale, it.size, it.is_in_group(ZoomLabel.COVER)]
	return found


func test_words_over_the_world_can_be_read_and_are_their_own_size_on_a_larger_window() -> String:
	var phone: RefCounted = PhoneTest.new()
	return await phone._on_a_phone(func(_zoom: PhoneZoom) -> String:
		var bad: PackedStringArray = []
		for file: String in SCENES:
			phone._resize(PhoneTest.LAPTOP)
			var scene: Node = (load("res://scenes/%s.tscn" % file) as PackedScene).instantiate()
			_tree().root.add_child(scene)
			await phone._frames(12)
			var own: Dictionary[String, Array] = _sizes(scene)
			phone._resize(PhoneTest.PHONE)
			await phone._frames(12)
			for said: String in _small(scene):
				bad.append("%s: %s" % [file, said])
			if own.is_empty() or _sizes(scene) == own:
				bad.append("%s: nothing is larger on a small screen" % file)
			phone._resize(PhoneTest.LAPTOP)
			await phone._frames(12)
			var after: Dictionary[String, Array] = _sizes(scene)
			for path: String in own:
				if after.get(path, []) != own[path]:
					bad.append("%s: %s was %s and is %s on the larger window again" % [file, path, own[path], after.get(path)])
			scene.queue_free()
			await phone._frames(2)
		return "\n".join(bad))


func test_the_farms_tools_are_large_enough_to_press_and_the_hint_is_above_them() -> String:
	var phone: RefCounted = PhoneTest.new()
	return await phone._on_a_phone(func(_zoom: PhoneZoom) -> String:
		phone._resize(PhoneTest.LAPTOP)
		var farm: Node = (load("res://scenes/main_farm.tscn") as PackedScene).instantiate()
		_tree().root.add_child(farm)
		await phone._frames(12)
		var bar: FarmToolbar = farm._toolbar
		var hint: Label = farm._hover_hint
		var said: String = ""
		if bar.scale != Vector2.ONE or hint.get_theme_font_size(&"font_size") != farm.HINT_FONT_SIZE or not is_equal_approx(hint.offset_bottom, -24.0 - FarmToolbar.HEIGHT):
			said = "a larger window's toolbar or hint has another size: %s, %d, %s" % [bar.scale, hint.get_theme_font_size(&"font_size"), hint.offset_bottom]
		phone._resize(PhoneTest.PHONE)
		await phone._frames(12)
		var screen: Rect2 = _tree().root.get_visible_rect()
		var slot: Rect2 = bar.slot_rect(0)
		var narrow: float = minf(slot.size.x, slot.size.y) * _px(bar)
		if said == "" and narrow < PhoneTest.LEAST_KEY:
			said = "a tool is %.1f px wide" % narrow
		if said == "" and FarmToolbar.NAME_PX * _px(bar) < PhoneTest.LEAST_WORDS:
			said = "a tool's name is %.1f px high" % (FarmToolbar.NAME_PX * _px(bar))
		if said == "" and not screen.encloses(bar.get_global_rect()):
			said = "the toolbar %s goes past the screen %s" % [bar.get_global_rect(), screen]
		if said == "" and hint.get_global_rect().end.y > bar.get_global_rect().position.y + 1.0:
			said = "the hint %s is over the toolbar %s" % [hint.get_global_rect(), bar.get_global_rect()]
		if said == "" and not bar.is_in_group(ZoomLabel.COVER):
			said = "place signs show behind the larger toolbar"
		farm.queue_free()
		await phone._frames(2)
		return said)


func test_the_open_phone_and_the_toolbar_do_not_cover_each_other() -> String:
	var phone: RefCounted = PhoneTest.new()
	return await phone._on_a_phone(func(_zoom: PhoneZoom) -> String:
		phone._resize(PhoneTest.PHONE)
		var out_before: bool = not GameSettings.put_away()
		if not out_before:
			GameSettings.toggle_phone()
		var farm: Node = (load("res://scenes/main_farm.tscn") as PackedScene).instantiate()
		_tree().root.add_child(farm)
		await phone._frames(30)
		var bar: FarmToolbar = farm._toolbar
		var hud: Control = farm._hud
		var page: Rect2 = hud.get_global_transform() * Rect2(Vector2.ZERO, hud.size)
		var strip: Rect2 = bar.get_global_transform() * Rect2(Vector2.ZERO, bar.size)
		var said: String = ""
		if strip.intersects(page):
			said = "the toolbar %s and the phone %s cover each other" % [strip, page]
		# With every kind of tool at once it takes more rows instead of shrinking under a finger.
		var area: Rect2 = farm._world_view.clear_rect()
		var many := FarmToolbar.new()
		_tree().root.add_child(many)
		many.tools = FarmTools.new()
		var owned: Array[FarmTools.Tool] = []
		owned.assign([1, 2, 4, 5, 6, 7, 8, 9, 10, 11, 12])
		many.tools.slots = owned
		var heard: Array[bool] = []
		many.rows_changed.connect(func() -> void: heard.append(true))
		many.present(area, "", {})
		many.present(area, "", {})
		if said == "" and many.scale.y > PhoneZoom.words_scale(FarmToolbar.NAME_PX) + 0.001:
			said = "more rows drew the signs larger, x%.2f" % many.scale.y
		if said == "" and (heard.size() != 1 or FarmToolbar.height() < many.size.y * many.scale.y):
			said = "the signs were not told to stand above %d rows" % roundi(many.size.y / FarmToolbar.ROW)
		for i: int in owned.size():
			var tile: Rect2 = many.get_global_transform() * many.slot_rect(i)
			if said == "" and (minf(tile.size.x, tile.size.y) * PhoneZoom.pixels() < PhoneTest.LEAST_KEY or not area.grow(1).encloses(tile)):
				said = "tool %d of %d is %s in %s" % [i, owned.size(), tile, area]
			if said == "" and many._slot_at(many.slot_rect(i).get_center()) != owned[i]:
				said = "a press on tool %d picks another" % i
			for other: int in i:
				if said == "" and many.slot_rect(i).intersects(many.slot_rect(other)):
					said = "tools %d and %d cover each other" % [other, i]
		many.free()
		farm.queue_free()
		await phone._frames(2)
		if not out_before:
			GameSettings.toggle_phone()
		return said)


func test_a_prompt_can_be_read_and_stays_on_the_screen() -> String:
	var phone: RefCounted = PhoneTest.new()
	return await phone._on_a_phone(func(_zoom: PhoneZoom) -> String:
		var prompt := VerbPrompt.new()
		_tree().root.add_child(prompt)
		prompt.set_process(false)  # it goes out where another panel holds the screen
		await phone._frames(2)
		var screen: Rect2 = _tree().root.get_visible_rect()
		for at: Vector2 in [screen.get_center(), screen.end]:
			prompt.point_at(at, "Take the measurement")
			await phone._frames(3)
			prompt.point_at(at, "Take the measurement")
			var high: float = prompt.get_theme_font_size(&"font_size") * _px(prompt)
			var box: Rect2 = prompt.get_global_rect()
			if high < PhoneTest.LEAST_WORDS or not screen.encloses(box):
				prompt.free()
				return "the prompt is %.1f px high, at %s of %s" % [high, box, screen]
		phone._resize(PhoneTest.LAPTOP)
		await phone._frames(3)
		var size: int = prompt.get_theme_font_size(&"font_size")
		prompt.free()
		return "" if size == VerbPrompt.FONT_SIZE else "the prompt keeps %d on a larger window" % size)


## A sign and a name over somebody's head, near the camera and far from it.
func test_signs_and_names_are_exactly_their_own_size_again_on_a_larger_window() -> String:
	var phone: RefCounted = PhoneTest.new()
	return await phone._on_a_phone(func(_zoom: PhoneZoom) -> String:
		phone._resize(PhoneTest.LAPTOP)
		var place := Node3D.new()
		_tree().root.add_child(place)
		var camera := Camera3D.new()
		camera.position = Vector3(0, 0, 30)
		place.add_child(camera)
		camera.make_current()
		var words: Array[Label3D] = [ZoomLabel.new(), NameTag.make("Juniper")]
		for i: int in 2:
			words[i].text = "Juniper"
			words[i].position = Vector3(i * 6 - 3, 0, 0)
			place.add_child(words[i])
		var sizes := func() -> Array:
			return words.map(func(it: Label3D) -> Array: return [it.scale, it.offset, it.pixel_size, it.font_size, it.position])
		await phone._frames(12)
		var own: Array = sizes.call()
		phone._resize(PhoneTest.PHONE)
		await phone._frames(12)
		var small: Array = sizes.call()
		phone._resize(PhoneTest.LAPTOP)
		await phone._frames(12)
		var after: Array = sizes.call()
		# On a larger window a name is left alone: somebody else may size it.
		words[1].scale = Vector3.ONE * 1.25
		await phone._frames(3)
		var left: Vector3 = words[1].scale
		place.free()
		for i: int in 2:
			if small[i] == own[i]:
				return "Words %d are not larger on a phone: %s." % [i, own[i]]
			if after[i] != own[i]:
				return "Words %d were %s and are %s on the larger window again." % [i, own[i], after[i]]
		return "" if left.is_equal_approx(Vector3.ONE * 1.25) else "A name is sized every frame on a larger window.")


const LONG_HINT: String = "A long line of hint text that has to break over several lines, because it says far more than one line of this size has room for on the farm's picture, whether the phone is open or put away."


## The farm's bottom hint ends before the N, and before the phone: each where it is drawn, and on a
## small screen both are drawn larger. Also after the window changes size.
func test_the_farms_hint_ends_before_the_north_mark_and_the_phone() -> String:
	var phone: RefCounted = PhoneTest.new()
	return await phone._on_a_phone(phone._own_settings.bind(func(_zoom: PhoneZoom) -> String:
		var bad: PackedStringArray = []
		phone._resize(PhoneTest.LAPTOP)
		var farm: Node = (load("res://scenes/main_farm.tscn") as PackedScene).instantiate()
		_tree().root.add_child(farm)
		await phone._frames(12)
		farm.set_process(false)  # it would set its own words
		var hint: Label = farm._hover_hint
		var hud: FieldPhoneHUD = farm._hud
		var chip: Control = farm.find_child("HintChip", true, false)
		var mark: Control = farm.find_child("NorthMark", true, false)
		hint.text = LONG_HINT
		for away: bool in [false, true]:
			for key: String in ["put_away", "put_away_small"]:
				GameSettings._config().set_value("phone", key, away)
			GameSettings.bus().phone_changed.emit()
			for size: Vector2i in [PhoneTest.LAPTOP, PhoneTest.PHONE, PhoneTest.LAPTOP, PhoneTest.PHONE]:
				phone._resize(size)
				await phone._frames(20)
				var at: String = "at %s, put away: %s" % [size, away]
				var words: Rect2 = hint.get_global_rect()
				var north: Rect2 = mark.get_global_rect()
				var beside: Rect2 = hud.get_global_rect()
				var screen: Rect2 = _tree().root.get_visible_rect()
				if hud.put_away != away or not chip.visible or not screen.encloses(chip.get_global_rect()) or words.size.x < 400.0:
					bad.append("%s: nothing is tested, or the line is off the screen: %s" % [at, words])
				if size == PhoneTest.PHONE and (mark.scale.x <= 1.0 or not away and hud.scale.x <= 1.0):
					bad.append("%s: the N or the phone is not drawn larger" % at)
				for box: Rect2 in [words, chip.get_global_rect()]:
					if box.intersects(north) or not away and box.intersects(beside):
						bad.append("%s: the line %s is under the N %s or the phone %s" % [at, box, north, beside])
				if size == PhoneTest.LAPTOP and (hint.anchor_right != (1.0 if away else hud.anchor_left) or hint.offset_right != -24.0 - NorthMark.BOX_PX):
					bad.append("%s: the line is not as it was, it ends at %.1f" % [at, words.end.x])
		farm.free()
		return ", ".join(bad)))
