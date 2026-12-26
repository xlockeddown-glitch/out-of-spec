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
		await Pages.Sizes.new()._frames()
		var before: int = tree.get_node_count()
		for i: int in 30:
			# Loading a book clears the walker's location. Walk up again each time.
			var pose: Dictionary = GameState.npc_pose("bram")
			var who: String = GameState.local_player_id
			GameState.player_places[who] = [pose.zone, 0]
			CoopWalkers.out[who] = [pose.at.x + 1.0, 0.0, pose.at.y, 0.0, 0.0]
			var talk: Talk = Held.new()._open(holder, "bram")
			var world: WeakRef = weakref(talk._portrait.view.find_world_3d())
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
			await Pages.Sizes.new()._frames()
			if holder.get_child_count() != 0 or world.get_ref() != null:
				return "Portrait world survived exit %d" % i
		return "" if tree.get_node_count() == before else "Nodes changed from %d to %d" % [before, tree.get_node_count()])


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
				errors.append("Unsafe focus on %s" % [path])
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
