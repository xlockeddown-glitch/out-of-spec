extends RefCounted

const Talk := preload("res://scripts/ui/conversation_ui.gd")
const Pages := preload("res://tests/test_easier_talks.gd")
const Held := preload("res://tests/test_stay_with_me.gd")
var pages := Pages.new()
var state := pages._helper


func _contrast(a: Color, b: Color) -> float:
	var x: float = a.srgb_to_linear().get_luminance()
	var y: float = b.srgb_to_linear().get_luminance()
	return (maxf(x, y) + 0.05) / (minf(x, y) + 0.05)


func test_paper_contrast() -> String:
	for ink: Color in [PaperPanel.INK, PaperPanel.STAMP, PaperPanel.RING]:
		if _contrast(ink, PaperPanel.PAPER) < 7.0:
			return "Faint ink on paper"
	return "" if _contrast(PaperPanel.INK, PaperPanel.BUTTON) >= 4.5 else "Faint buttons"


func test_every_speaker_and_initials() -> String:
	return await state._with_state(func() -> String:
		var errors: Array[String] = []
		pages._stage()
		for id: String in NpcMoods.IDS:
			var talk: Talk = pages._talk(id)
			for line: Label in talk._rows.get_children():
				if line.text.begins_with("{"):
					errors.append("Printed the stage table for " + id)
			var portrait: NpcPortraitView = talk._portrait
			if portrait.figure == null or portrait.view.size != Vector2i(184, 184) or portrait.figure.mood() != NpcTalk.mood_of(id):
				errors.append("Missing face or mood for " + id)
			talk.free()
		var sticker := NpcPortraitView.new()
		sticker.show_person("missing", "Two Names")
		if sticker.view != null or (sticker.get_child(1) as Label).text != "TN":
			errors.append("Missing sticker")
		sticker.free()
		return "\n".join(errors))


func test_reduced_effects() -> String:
	return await state._with_state(func() -> String:
		var before: bool = GameSettings.reduced_effects()
		GameSettings.set_reduced_effects(true)
		var talk: Talk = pages._talk("lin")
		var face: NpcPortraitView = talk._portrait
		var at: float = face.figure._time
		face.speak("happy", "Next")
		await Pages.Sizes.new()._frames()
		var still: bool = face.figure._time == at and face.figure.position.y == 0 and not face.is_processing()
		talk.free()
		GameSettings.set_reduced_effects(before)
		return "" if still else "The portrait moved with reduced effects")


func test_longest_name_and_line_fit() -> String:
	return await state._with_state(func() -> String:
		var errors: Array[String] = []
		var longest: String = ""
		var id: String = "lin"
		for person: String in NpcMoods.IDS:
			var row: Dictionary = NpcMoods.definition(person)
			if row.name.length() > NpcMoods.definition(id).name.length():
				id = person
			for mood: Dictionary in row.moods.values():
				for line: String in mood.lines + mood.friend_lines:
					if line.length() > longest.length():
						longest = line
		for size: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2520, 1080)]:
			for scale: float in [1.0, 1.25]:
				var view := SubViewport.new()
				view.size = size
				view.size_2d_override = Vector2i(Vector2(size) / scale)
				view.size_2d_override_stretch = true
				state._tree().root.add_child(view)
				var talk: Talk = pages._talk(id, view)
				talk._reply = longest
				talk._refresh()
				await Pages.Sizes.new()._frames()
				var room: Rect2 = view.get_visible_rect()
				room.size.x *= FieldPhoneHUD.left_anchor(room.size)
				var paper: Rect2 = talk._panel.get_global_rect()
				if not room.encloses(paper) or not paper.encloses(talk._speaker.get_global_rect()) or talk._answer.size.x > talk._scroll.size.x:
					errors.append("%s at %s outside %s" % [paper, scale, room])
				view.free()
		return "\n".join(errors))


func test_hold_and_world_leave_together() -> String:
	return await Held.new()._with_screen("bram", func(holder: Node, _pose: Dictionary) -> String:
		var tree: SceneTree = holder.get_tree()
		# Unrelated nodes can finish leaving the shared tree while a talk closes.
		var earlier := Node.new()
		tree.root.add_child(earlier)
		earlier.queue_free()
		# Only newcomers count, so a node from earlier may leave and one a talk leaves behind still shows.
		var before: Dictionary = {}
		for node: Node in tree.root.find_children("*", "", true, false):
			before[node.get_instance_id()] = true
		for i: int in 30:
			# Loading a book clears the walker's location. Walk up again each time.
			var pose: Dictionary = GameState.npc_pose("bram")
			var who: String = GameState.local_player_id
			GameState.player_places[who] = [pose.zone, 0]
			CoopWalkers.out[who] = [pose.at.x + 1.0, 0.0, pose.at.y, 0.0, 0.0]
			var talk: Talk = Held.new()._open(holder, "bram")
			if talk == null or talk._portrait == null or talk._portrait.view == null:
				return "Opening %d has no portrait view." % i
			var portrait: NpcPortraitView = talk._portrait
			var view: SubViewport = portrait.view
			var world: WeakRef = weakref(view.find_world_3d())
			if not GameState._talks.has(GameState.local_player_id) or world.get_ref() == null:
				return "Opening %d has hold %s and world %s" % [i, GameState._talks, world.get_ref()]
			match i % 6:
				0: pages._key(talk, KEY_ESCAPE)
				1: talk._close_button.pressed.emit()
				2: GameState.farm_loaded.emit()
				3: talk.free()
				4:
					# The screen hears the disconnect without loading the title menu over the test.
					CoopSession.lost.disconnect(CoopScenes._on_lost)
					CoopSession.lost.emit()
					CoopSession.lost.connect(CoopScenes._on_lost)
				5:
					var back := InputEventJoypadButton.new()
					back.button_index = JOY_BUTTON_B
					back.pressed = true
					talk._input(back)
			if not GameState._talks.is_empty():
				return "Hold still active on exit %d" % i
			var deadline: SceneTreeTimer = tree.create_timer(1.0)
			while is_instance_valid(talk) or is_instance_valid(portrait) or is_instance_valid(view) or world.get_ref() != null:
				if deadline.time_left <= 0.0:
					return "The talk or portrait world survived exit %d" % i
				await tree.process_frame
			if holder.get_child_count() != 0 or tree.get_first_node_in_group(Talk.GROUP) != null:
				return "The talk left nodes in the tree on exit %d" % i
		var left: Array[String] = []
		var until: SceneTreeTimer = tree.create_timer(1.0)
		while until.time_left > 0.0:
			await tree.process_frame
			left.clear()
			for node: Node in tree.root.find_children("*", "", true, false):
				if not before.has(node.get_instance_id()):
					left.append(str(node.get_path()))
			if left.is_empty():
				return ""
		return "Nodes left behind after the talks: %s" % ", ".join(left.slice(0, 5)))


func test_late_reply_after_escape() -> String:
	return await state._with_state(func() -> String:
		var slow := Pages.SlowHost.new()
		var remote: Callable = FarmCommands.remote
		FarmCommands.remote = slow.ask
		FarmCommands.guest = true
		var talk: Talk = pages._talk("bram", null, false)
		var pending: bool = slow.asked and talk._busy
		pages._key(talk, KEY_ESCAPE)
		await Pages.Sizes.new()._frames()
		slow.answered.emit()
		FarmCommands.remote = remote
		return "" if pending and not is_instance_valid(talk) else "Esc did not dismiss a pending reply")


func test_safe_focus_and_controls_on_each_page() -> String:
	return await state._with_state(func() -> String:
		var errors: Array[String] = []
		pages._stage()
		var talk: Talk = pages._talk("lin")
		for path: Array in [[], [Talk.MORE], [Talk.GIFT], [Talk.MORE, Talk.SHOW], [Talk.MORE, Talk.BED]]:
			talk._path.assign(path)
			talk._return_to = Talk.SAFE if path else ""
			talk._refresh()
			await Pages.Sizes.new()._frames()
			var focused: Control = talk.get_viewport().gui_get_focus_owner()
			if not pages._on_safe(talk) and focused.get_meta(&"stop", "") != Talk.BACK:
				errors.append("Unsafe focus on %s: %s" % [path, focused])
			if talk._choices.size() > 5 or talk._path != path:
				errors.append("Bad choices on %s" % [path])
			for pad: bool in [false, true]:
				var reached: Array[Control] = []
				for i: int in talk._stops.size():
					if pad:
						var down := InputEventJoypadButton.new()
						down.button_index = JOY_BUTTON_DPAD_DOWN
						down.pressed = true
						talk._input(down)
					else:
						pages._key(talk, KEY_TAB)
					reached.append(talk.get_viewport().gui_get_focus_owner())
				for key: Button in talk._choices:
					var move := InputEventMouseMotion.new()
					move.position = key.get_global_rect().get_center()
					move.global_position = move.position
					talk.get_viewport().push_input(move, true)
					if key not in reached or not key.is_hovered() or key.disabled:
						errors.append("Cannot reach " + key.text)
		talk.free()
		return "\n".join(errors))


class Many extends ConversationUI:
	var count: int
	var stock: int = 1

	func _gifts() -> Array[Dictionary]:
		var result: Array[Dictionary] = []
		for i: int in count:
			var id: String = "lensberry" if i == 0 else "crop_%d" % i
			result.append({"id": id, "name": id.capitalize(), "count": stock, "dish": false})
		return result


func test_grid_pages_and_count_changes() -> String:
	return await state._with_state(func() -> String:
		var errors: Array[String] = []
		for n: int in [0, 1, 4, 5, 60]:
			var talk := Many.new()
			talk.count = n
			pages._talk("lin", null, true, talk)
			talk._path.assign([Talk.GIFT])
			talk._return_to = Talk.BACK
			talk._refresh()
			if n == 0 and talk._picking_gift:
				errors.append("Empty gift grid stayed open")
			var seen: Array[String] = []
			while talk._picking_gift and seen.size() < n:
				if talk._actions.columns != 4 or talk._choices.size() > 5 or not pages._on_page_safe(talk):
					errors.append("Unsafe or crowded grid at %d" % n)
				for key: Button in talk._choices:
					if key.has_meta(&"item"):
						seen.append(key.get_meta(&"item"))
				var pick: Button = talk._choices[0]
				pick.grab_focus()
				talk.stock += 1
				GameState.crops_changed.emit()
				await Pages.Sizes.new()._frames()
				if not talk._choices[0].has_focus() or not talk._choices[0].text.contains(", %d in" % talk.stock):
					errors.append("Count change moved focus at %d" % n)
				var more: Button = state._find_button(talk, Talk.MORE)
				if more == null:
					break
				more.pressed.emit()
			if seen != talk._gifts().map(func(item: Dictionary) -> String: return item.id):
				errors.append("Lost grid order at %d" % n)
			talk.free()
		return "\n".join(errors))


func test_only_tried_gifts_have_opinions() -> String:
	return await state._with_state(func() -> String:
		var errors: Array[String] = []
		GameState.npc_bonds.clear()
		var talk: Talk = pages._talk("bram")
		var fired: Dictionary = NpcMoods.bond(GameState, "bram", GameState.local_player_id, true).fired
		GameState.harvest_bin.clear()
		for id: String in ["lensberry", "dust_turnip", "biscuit_reed"]:
			GameState.harvest_bin.append({"crop_id": id, "in_spec": true})
		talk._path.assign([Talk.GIFT])
		talk._refresh()
		for tile: Button in talk._choices:
			if tile.get_meta(&"known") != "" or tile.get_node("Badge").text != "?":
				errors.append("Untried gift revealed a preference")
			fired[NpcMoods.GAVE + str(tile.get_meta(&"item"))] = 0
		talk._refresh()
		for tile: Button in talk._choices:
			var opinion: String = NpcMoods.gift_kind("bram", tile.get_meta(&"item"))
			if tile.get_meta(&"known") != opinion or tile.get_node("Badge").text == "?":
				errors.append("Known preference missing")
		talk.free()
		return "\n".join(errors))


func test_news_waits_for_mouse_up() -> String:
	return await state._with_state(func() -> String:
		var talk: Talk = pages._talk("lin")
		await Pages.Sizes.new()._frames()
		var key: Button = talk._choices[0]
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = key.get_global_rect().get_center()
		event.global_position = event.position
		event.pressed = true
		talk.get_viewport().push_input(event, true)
		GameState.crops_changed.emit()
		await Pages.Sizes.new()._frames()
		var kept: bool = is_instance_valid(key) and key == talk._choices[0]
		event.pressed = false
		talk.get_viewport().push_input(event, true)
		talk.free()
		return "" if kept else "News replaced the button under a click")


func _frames() -> void:
	await Pages.Sizes.new()._frames()


func _fresh(id: String, count: int = -1) -> Talk:
	if count < 0:
		return pages._talk(id)
	var talk := Many.new()
	talk.count = count
	return pages._talk(id, null, true, talk)


func test_disabled_button_looks_off() -> String:
	var key: Button = PaperPanel.button("Test", func() -> void: pass)
	var normal: StyleBoxFlat = key.get_theme_stylebox("normal")
	var off: StyleBoxFlat = key.get_theme_stylebox("disabled")
	var ink: Color = key.get_theme_color("font_disabled_color")
	var fill: Color = off.bg_color
	key.free()
	if fill.is_equal_approx(normal.bg_color) or ink.is_equal_approx(PaperPanel.INK):
		return "Disabled looks like normal"
	return "" if _contrast(ink, fill) >= 4.5 else "Disabled ink is faint: %.2f" % _contrast(ink, fill)


func test_no_highlight_on_first_choice() -> String:
	return await state._with_state(func() -> String:
		pages._stage()
		var talk: Talk = pages._talk("lin")
		var first: Button = talk._choices[0]
		var other: Button = talk._choices[1]
		var same: bool = first.get_theme_stylebox("normal") == other.get_theme_stylebox("normal") \
			or (first.get_theme_stylebox("normal") as StyleBoxFlat).bg_color == (other.get_theme_stylebox("normal") as StyleBoxFlat).bg_color
		talk.free()
		return "" if same else "The first choice is painted differently")


func test_pages_keep_four_numbered_choices() -> String:
	return await state._with_state(func() -> String:
		var errors: Array[String] = []
		var talk: Talk = pages._talk("bram", null, true, ManyTopics.new())
		var numbered: int = 0
		for page: int in 6:
			numbered += talk._choices.size()
			for i: int in talk._choices.size():
				if talk._choices[i].text != "%d. %s" % [i + 1, talk._choices[i].get_meta(&"stop")] or i > 3:
					errors.append("Choice %d on page %d has no number: %s" % [i, page, talk._choices[i].text])
			var more: Button = state._find_button(talk, Talk.MORE)
			if more == null:
				break
			more.pressed.emit()
		talk.free()
		if numbered < 12:
			errors.append("Too few choices seen: %d" % numbered)
		return "\n".join(errors))


func test_aurelia_and_leopold_swap() -> String:
	return await state._with_state(func() -> String:
		var talk: Talk = pages._talk("aurelia")
		var names: Array[String] = []
		for line: String in ["Leopold: A towel.", "Aurelia: Hello.", "Leopold: Again."]:
			talk._speak(line)
			names.append(talk._speaker.text)
			if talk._portrait.figure == null:
				names.append("no figure")
		talk.free()
		var want: Array[String] = [NpcFigure.NAMES.leopold, NpcFigure.NAMES.aurelia, NpcFigure.NAMES.leopold]
		return "" if names == want else "Swapped wrongly: %s" % [names])


func test_place_follows_refresh() -> String:
	return await state._with_state(func() -> String:
		var talk: Talk = pages._talk("lin")
		talk._place.text = "stale"
		talk._refresh()
		var ok: bool = talk._place.text == talk._where()
		talk.free()
		return "" if ok else "Place stayed stale")


func test_portrait_twice_and_headroom() -> String:
	return await state._with_state(func() -> String:
		var errors: Array[String] = []
		var portrait := NpcPortraitView.new()
		portrait.show_person("nana", "Nana")
		portrait.show_person("nana", "Nana")
		portrait.show_person("lin", "Lin")
		if portrait.figure == null:
			errors.append("No figure after repeats")
		state._tree().root.add_child(portrait)
		for id: String in NpcMoods.IDS:
			portrait.show_person(id, id)
			var head: Vector3 = portrait.figure.to_global(Vector3(0, 0, 0))
			var top: float = 0.0
			for part: Node in portrait.figure.get_node("Body/Upper/Head").find_children("*", "MeshInstance3D", true, false):
				var shape := part as MeshInstance3D
				var bounds: AABB = shape.get_aabb()
				var corner: Vector3 = shape.global_transform * (bounds.position + Vector3(bounds.size.x / 2.0, bounds.size.y, bounds.size.z / 2.0))
				top = maxf(top, corner.y - head.y)
			# The most NpcFigure lifts the head: 0.122 m of excited bounce and breath, and 0.045 m of speaking hop.
			var peak: Vector3 = Vector3(0, top + 0.167, 0) + head
			var spot: Vector2 = portrait.camera.unproject_position(peak)
			if spot.y < 0.0 or spot.y > 184.0:
				errors.append("%s head leaves the card at %s" % [id, spot])
		portrait.free()
		return "\n".join(errors))


func test_scroll_survives_refresh_until_player_scrolls() -> String:
	return await state._with_state(func() -> String:
		var errors: Array[String] = []
		var talk: Talk = pages._talk("lin")
		talk._reply = "A long line of words. ".repeat(80)
		talk._reading = true
		talk._refresh()
		await _frames()
		talk._scroll.scroll_vertical = 60
		talk._refresh()
		await _frames()
		if talk._scroll.scroll_vertical == 0 or not talk._reading:
			errors.append("Refresh dropped the reading place")
		var wheel := InputEventMouseButton.new()
		wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
		wheel.pressed = true
		talk._on_scroll_input(wheel)
		if talk._reading:
			errors.append("The player's own scroll kept the pin")
		talk.free()
		return "\n".join(errors))


func test_focus_loss_clears_mouse_down() -> String:
	return await state._with_state(func() -> String:
		var talk: Talk = pages._talk("lin")
		talk._mouse_down = true
		talk._notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
		var ok: bool = not talk._mouse_down
		talk.free()
		return "" if ok else "Mouse stayed down")


func test_busy_disables_choices_but_not_goodbye() -> String:
	return await state._with_state(func() -> String:
		var talk: Talk = pages._talk("lin")
		var waiting: Array[bool] = [false]
		var seen: Array[String] = []
		var ask: Callable = func() -> String:
			for key: Button in talk._stops:
				if key.disabled != (key != talk._close_button):
					seen.append(key.text)
			waiting[0] = true
			return ""
		talk._act(ask, "Fine.")
		await _frames()
		talk.free()
		return "" if waiting[0] and seen.is_empty() else "Wrong buttons off: %s" % [seen])


func test_show_a_page_names_the_fetch_sticker() -> String:
	return await state._with_state(func() -> String:
		var who := GameState.local_player_id
		GameState.player_pets[who] = {"owned": {"hen": "taming"}, "active": "hen", "help": false, "days": {}}
		GameState.fetch_books[who] = {"pets": {"hen": true}}
		var entries := ShowAndTell.entries(GameState, who)
		var name: String = Pets.species("hen").name
		if entries.get("animals:hen") != name or entries.get("animals:fetch_hen") != name + " (Fetch)":
			return "The pet and its fetch sticker need separate names."
		return "")


func test_grid_caption_and_tiles() -> String:
	return await state._with_state(func() -> String:
		var errors: Array[String] = []
		var talk := Many.new()
		talk.count = 9
		pages._talk("lin", null, true, talk)
		talk._path.assign([Talk.GIFT])
		talk._return_to = Talk.BACK
		talk._refresh()
		await _frames()
		var height: float = talk._detail.size.y
		talk._choices[1].grab_focus()
		if talk._detail.text != talk._choices[1].get_meta(&"detail"):
			errors.append("Caption does not follow the tile")
		talk._choices[0].mouse_entered.emit()
		talk._choices[0].mouse_exited.emit()
		if talk._detail.text != talk._choices[1].get_meta(&"detail"):
			errors.append("Caption did not return to the focused tile")
		state._find_button(talk, Talk.MORE).grab_focus()
		if talk._detail.text != "":
			errors.append("Caption stays on More")
		await _frames()
		if absf(talk._detail.size.y - height) > 0.5:
			errors.append("Caption changed height")
		talk.free()
		return "\n".join(errors))


func test_three_text_sizes_and_small_windows() -> String:
	return await state._with_state(func() -> String:
		pages._stage()
		var errors: Array[String] = []
		for size: Vector2i in [Vector2i(1280, 720), Vector2i(800, 450)]:
			for scale: float in [1.0, 1.15, 1.25]:
				var view := SubViewport.new()
				view.size = size
				view.size_2d_override = Vector2i(Vector2(size) / scale)
				view.size_2d_override_stretch = true
				state._tree().root.add_child(view)
				for id: String in ["nana", "bram", PuckerCase.NPC]:
					var talk: Talk = pages._talk(id, view)
					await _frames()
					var paper: Rect2 = talk._panel.get_global_rect()
					if paper.position.x < 0.0 or paper.position.y < 0.0 or talk._scroll.size.y < Talk.SCROLL_FLOOR - 1.0 and size.y >= 720:
						errors.append("%s at %s, %s: %s" % [id, size, scale, paper])
					talk.free()
				view.free()
		return "\n".join(errors))


func test_lake_slot_collapses_when_unused() -> String:
	return await state._with_state(func() -> String:
		pages._stage()
		GameState.quest_state.erase(PuckerCase.QUEST_OPENING)
		var talk: Talk = pages._talk(PuckerCase.NPC)
		await _frames()
		var ok: bool = talk._lake_slot != null and talk._open_button == null and talk._lake_slot.custom_minimum_size.x == 0.0
		talk.free()
		return "" if ok else "Empty lake slot keeps its width")


func test_notebook_pages_have_no_count() -> String:
	return await state._with_state(func() -> String:
		var talk: Talk = pages._talk("lin")
		var ok: bool = true
		talk._picking_show = true
		for label: Node in talk.find_children("*", "Label", true, false):
			if (label as Label).text == "1":
				ok = false
		talk.free()
		return "" if ok else "A notebook tile shows a count")


class ManyTopics extends ConversationUI:
	func _draw_talk(offer: Dictionary, gifts: Array[Dictionary], mood: Dictionary, who: String) -> void:
		for i: int in 9:
			var topic: String = "Topic %d" % i
			_add_action(topic, func() -> String: return "", topic)
		super(offer, gifts, mood, who)
