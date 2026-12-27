extends RefCounted

const Tool = FarmTools.Tool
const AREA := Rect2(0, 0, 760, 576)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _nine() -> FarmToolbar:
	var bar := FarmToolbar.new()
	_tree().root.add_child(bar)
	bar.tools = FarmTools.new()
	bar.tools.refresh(true)
	# Normally the player leaves the tractor tools behind to ride.
	bar.tools.slots.assign(FarmTools.NAMES.keys())
	bar.present(AREA, "", {})
	return bar


func test_each_tool_and_seed_has_its_own_picture() -> String:
	var bar := FarmToolbar.new()
	var pictures: Dictionary[String, Texture2D] = {}
	for tool: Tool in FarmTools.NAMES:
		if tool == Tool.SEEDS:
			for crop: String in GameState.crop_ids():
				bar._crop = crop
				pictures[crop] = bar._picture(tool)
		else:
			pictures[FarmTools.NAMES[tool].to_lower()] = bar._picture(tool)
	bar.free()
	var grey: Dictionary[String, PackedByteArray] = {}
	for id: String in pictures:
		var picture: Texture2D = pictures[id]
		if picture == null or picture.resource_path != "res://assets/ui/toolbar/%s.png" % id:
			return "Wrong picture for " + id
		var image: Image = picture.get_image()
		var bounds: Rect2i = image.get_used_rect()
		if not bounds.has_area() or not Rect2i(Vector2i.ZERO, image.get_size()).grow(-1).encloses(bounds):
			return id + " is empty or touches the edge"
		image.resize(44, 44, Image.INTERPOLATE_LANCZOS)
		# Only the electric scooter has a bolt above the back wheel.
		if id in ["scooter", "electric"] and (image.get_pixel(16, 18).a > 0.5) != (id == "electric"):
			return "Wrong scooter silhouette for " + id
		var solid: int = 0
		var sample := PackedByteArray()
		for y: int in 44:
			for x: int in 44:
				var pixel: Color = image.get_pixel(x, y)
				if pixel.a > 0.5:
					solid += 1
				sample.append(roundi(255 * lerpf(0.85, pixel.get_luminance(), pixel.a)))
		if solid < 300:
			return "Hardly any picture for " + id
		for other: String in grey:
			var apart: int = 0
			for i: int in sample.size():
				if absi(sample[i] - grey[other][i]) > 25:
					apart += 1
			if apart < 60:
				return "%s looks like %s in grey" % [id, other]
		grey[id] = sample
	return ""


func _click(bar: FarmToolbar, at: Vector2) -> bool:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = bar.get_global_transform() * at
	return bar.switch(click, AREA, false)


func _targets(bar: FarmToolbar) -> bool:
	for i: int in 9:
		var expected := Rect2(i * 104 + 2, 32 if i == 1 else 40, 100, 78)
		if bar.slot_rect(i) != expected:
			return false
		for point: Vector2 in [expected.position + Vector2.ONE, expected.end - Vector2.ONE]:
			if not bar._has_point(point) or bar._slot_at(point) != i + 1:
				return false
		if bar._has_point(expected.position + Vector2(50, -1)) or bar._has_point(expected.end - Vector2(50, 0)) or bar._has_point(expected.end - Vector2(0, 30)):
			return false
	return true


func test_hop_keeps_hit_boxes_and_accepts_another_click() -> String:
	var reduced: bool = GameSettings.reduced_effects()
	GameSettings.set_reduced_effects(false)
	var bar: FarmToolbar = _nine()
	bar.tools.pick(Tool.PROBE)
	bar.present(AREA, "", {})
	var ok: bool = _targets(bar) and bar._offset(Tool.PROBE) > 0
	bar._process(0.09)
	ok = ok and _targets(bar) and bar._offset(Tool.PROBE) < 0
	bar._process(0.23)
	ok = ok and _targets(bar) and is_zero_approx(bar._offset(Tool.PROBE))
	bar.tools.pick(Tool.STACK)
	bar.present(AREA, "", {})
	bar._process(0.03)
	ok = ok and _click(bar, bar.slot_rect(8).end - Vector2.ONE) and bar.tools.picked() == Tool.ELECTRIC
	bar.present(AREA, "", {})
	bar._process(0.07)
	ok = ok and bar._press > 0 and bar._offset(Tool.ELECTRIC) > 0
	bar.free()
	GameSettings.set_reduced_effects(reduced)
	return "" if ok else "A hop moved a target, missed a click or lost the press."


func test_reduced_effects_settles_every_motion() -> String:
	var reduced: bool = GameSettings.reduced_effects()
	GameSettings.set_reduced_effects(false)
	var bar: FarmToolbar = _nine()
	_click(bar, bar.slot_rect(1).get_center())
	bar.present(AREA, "", {})
	bar._new = [Tool.BOARD]
	bar._wiggle = FarmToolbar.WIGGLE
	bar._process(0.04)
	var moved: bool = bar._angle(Tool.BOARD) != 0 and bar._offset(Tool.PROBE) != 0
	GameSettings.set_reduced_effects(true)
	bar._process(0.01)
	var still: bool = bar._angle(Tool.BOARD) == 0 and bar._offset(Tool.PROBE) == 0
	_click(bar, bar.slot_rect(7).get_center())
	bar.present(AREA, "", {})
	still = still and bar._press == 0 and bar._hop == 0 and bar._wiggle == 0
	bar.free()
	GameSettings.set_reduced_effects(reduced)
	return "" if moved and still else "Reduced effects left a moving tool."


func test_redraws_stop_after_the_hop() -> String:
	var bar: FarmToolbar = _nine()
	var draws: Array[int] = []
	bar.draw.connect(func() -> void: draws.append(1))
	bar.tools.pick(Tool.SURVEY)
	bar.present(AREA, "", {})
	bar._process(0.34)
	await _tree().process_frame
	await _tree().process_frame
	var settled: int = draws.size()
	for i: int in 4:
		bar.present(AREA, "", {})
		await _tree().process_frame
	bar.free()
	return "" if settled > 0 and draws.size() == settled else "Expected a draw followed by four quiet frames."


func test_nine_tiles_fit_beside_the_phone_at_largest_text() -> String:
	var bar: FarmToolbar = _nine()
	var view := Vector2(1280, 720) / 1.25
	var clear := Rect2(0, 0, view.x * FieldPhoneHUD.left_anchor(view), view.y)
	bar.present(clear, "", {})
	var ok: bool = clear.encloses(bar.get_global_rect()) and bar.size == Vector2(936, 128)
	for i: int in 9:
		var tile: Rect2 = bar.slot_rect(i)
		var tool: Tool = bar._slots[i]
		var title: String = "Seeds 12" if tool == Tool.SEEDS else FarmTools.NAMES[tool]
		var width: float = ScopeTheme.body_font().get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		ok = ok and Rect2(Vector2.ZERO, bar.size).encloses(tile) and width <= tile.size.x - 8
	bar.free()
	return "" if ok else "Nine tools or a name escaped the strip."


func test_lift_empty_count_and_stop_disc_have_separate_shapes() -> String:
	var bar: FarmToolbar = _nine()
	var pick: Rect2 = bar._face_rect(Tool.HANDS)
	var other: Rect2 = bar._face_rect(Tool.PROBE)
	var ok: bool = pick.encloses(other) and pick.size != other.size and bar.slot_rect(0).position.y < bar.slot_rect(1).position.y
	bar._count = 0
	var count: Rect2 = bar._count_badge(Tool.SEEDS)
	ok = ok and count.has_area() and not bar._stop_badge(Tool.SEEDS).has_area()
	bar._off[Tool.SEEDS] = "Needs tilled soil"
	var stop: Rect2 = bar._stop_badge(Tool.SEEDS)
	ok = ok and stop.has_area() and not stop.intersects(count) and other.encloses(stop) and other.encloses(count)
	bar._count = 2
	ok = ok and not bar._count_badge(Tool.SEEDS).has_area() and bar._stop_badge(Tool.SEEDS) == stop
	bar.free()
	return "" if ok else "Selection, zero seeds and unavailable need distinct shapes."


func test_note_and_error_clear_the_farm_even_with_tools_hidden() -> String:
	var fixture := preload("res://tests/test_look_closer.gd").new()
	return await fixture._on_farm(func(farm: Node) -> String:
		var window: Window = _tree().root
		var before: Vector2i = window.size
		var scale: float = window.content_scale_factor
		var scene: Node = _tree().current_scene
		_tree().current_scene = farm
		var toast: Label = PlaytestNotes._toast
		var old_text: String = toast.text
		var was_away: bool = GameSettings.put_away()
		var bar: FarmToolbar = farm._toolbar
		var problems: PackedStringArray = []
		toast.show()
		for pixels: Vector2i in [Vector2i(1280, 720), Vector2i(1280, 1024), Vector2i(2560, 1080)]:
			window.size = pixels
			for zoom: float in [1.0, 1.25]:
				window.content_scale_factor = zoom
				for away: bool in [false, true]:
					GameSettings._config().set_value("phone", "put_away", away)
					farm._hud._switch(false)
					await fixture._frames(3)
					var phone: Control = farm._hud.strip.face if away else farm._hud
					for hidden: bool in [false, true]:
						bar.visible = not hidden
						for words: String in ["Note saved - notes_2026-12-27.md", "Note NOT saved"]:
							toast.text = words
							farm._verb_prompt.point_at(Vector2(125, 60), "Talk")
							PlaytestNotes._place_toast()
							var box: Rect2 = toast.get_global_rect().grow(6)
							if not window.get_visible_rect().encloses(box):
								problems.append("Note outside %s" % pixels)
							for item: Control in [bar, farm._hover_hint, phone, farm._verb_prompt]:
								if box.intersects(item.get_global_rect()):
									problems.append("Note covers %s at %s" % [item.name, pixels])
		GameSettings._config().set_value("phone", "put_away", was_away)
		toast.hide()
		toast.text = old_text
		window.content_scale_factor = scale
		window.size = before
		_tree().current_scene = scene
		return "; ".join(problems))
