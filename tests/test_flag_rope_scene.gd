extends RefCounted
## The flag rope in the real farm and the real polar hub, played with the player's own keys.

const Q := preload("res://scripts/quest/flag_rope_quest.gd")
const ID := Q.ID
const ZONE := PolarDepth.ZONE
const Offers := preload("res://tests/test_load_offers.gd")
const KEY_PX := 48.0
var _tree := Engine.get_main_loop() as SceneTree
var _who := GameState.local_player_id

func _settle(count: int = 6) -> void:
	for i: int in count:
		await _tree.process_frame

func _press_interact() -> void:
	for down: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = &"interact"
		event.pressed = down
		_tree.root.push_input(event)
	await _settle()

func _card(scene: Node) -> SideCardUI:
	var found := scene.find_children("*", "SideCardUI", true, false)
	return found[0] if found.size() == 1 else null

func _key(page: SideCardUI, text: String) -> Button:
	for button: Button in page.find_children("*", "Button", true, false):
		if button.text == PlayerText.glue(text):
			return button
	return null

## Presses a key on the card once the card listens.
func _press(page: SideCardUI, text: String) -> bool:
	var button := _key(page, text)
	if button == null:
		return false
	while Time.get_ticks_msec() < page._hold_until:
		await _tree.process_frame
	button.pressed.emit()
	await _settle()
	return true

func test_nana_by_the_chair() -> String:
	var guide := preload("res://tests/test_quest_guide.gd").new()
	return await guide._on_farm(func(farm: Node, _guide: QuestGuide) -> String:
		Offers._done(GameState, EchoCase.QUEST_ID)
		Offers._before_rope(GameState)
		GameState.side_quests()
		GameState.second_state[EchoCase.KEY] = EchoCase.clean().merged({"entered": true, "found": 0, "met": true, "home": true}, true)
		guide._stand(EchoCase.NANA_AT)
		await guide._settle()
		if farm.verb_target().get("echo") != "talk":
			return "There is no prompt at Nana's chair."
		await _press_interact()
		var page := _card(farm)
		if page == null or not page._said.has(PlayerText.glue(Q.line("intro"))):
			return "The key did not open Nana's request."
		# First the other answer. She still has her words for the day.
		if not await _press(page, Q.line("chat")):
			return "There is no way to talk about something else."
		var today: String = EchoCase.said_today(GameClock.get_day_index())
		if not Array(farm._hud._log_lines).slice(-3).has(today):
			return "Nana's words for the day were skipped."
		var talk: Node = _tree.get_first_node_in_group(ConversationUI.GROUP)
		if talk == null or _card(farm) != null:
			return "Talking about something else did not open the conversation."
		talk.free()
		if GameState.side_state[ID].stage != "":
			return "Talking about something else took the rope."
		await _settle()
		await _press_interact()
		page = _card(farm)
		if page == null or not await _press(page, Q.line("take")):
			return "Could not come back for the rope."
		if GameState.side_state[ID].stage != "asked" or not page._said.has(PlayerText.glue(Q.line("go"))):
			return "Taking the rope did not say where to bring it."
		page.free()
		return "")

## The real polar hub, with the window at `size` and the phone out.
func _in_hub(size: Vector2i, stage: String, body: Callable) -> String:
	var root := _tree.root
	var window := [root.size, root.content_scale_size, RoverController.input_blocked, ZoneDepth.local_zone, ZoneDepth.local_depth, ZoneDepth.local_layout]
	var away: bool = GameSettings.put_away()
	var zone := CoopWalkers.in_zone.duplicate(true)
	var held: Dictionary = SaveGame.snapshot()
	var why: String = await preload("res://tests/test_planboard_kestrel_ui.gd").new()._with_state(func() -> String:
		root.size = size
		root.content_scale_size = GameSettings.units_for(size)
		if away:
			GameSettings.toggle_phone()
		Offers._before_rope(GameState)
		GameState.side_quests()
		GameState.side_state[ID].stage = stage
		GameState.player_places[_who] = [ZONE, 0]
		GameState.rover_zone = ZONE
		GameState.rover_depth = 0
		GameState.rover_lent = true
		ZoneDepth.local_zone = ZONE
		ZoneDepth.local_depth = 0
		ZoneDepth.local_layout = {}
		var scene: Node = (load(SceneSwitcher.POLAR_SCENE) as PackedScene).instantiate()
		root.add_child(scene)
		await _settle(10)
		var problem: String = await body.call(scene)
		scene.free()
		return problem)
	if GameSettings.put_away() != away:
		GameSettings.toggle_phone()
	SaveGame.restore(held)
	CoopWalkers.in_zone = zone
	root.size = window[0]
	root.content_scale_size = window[1]
	RoverController.input_blocked = window[2]
	ZoneDepth.local_zone = window[3]
	ZoneDepth.local_depth = window[4]
	ZoneDepth.local_layout = window[5]
	return why

func _drive(scene: Node, at: Vector3) -> void:
	scene._rover.global_position = Vector3(at.x, 0.05, at.z)
	for i: int in 3:
		await _tree.physics_frame
	await _settle(3)

func test_the_post_at_the_polar_hub() -> String:
	return await _in_hub(Vector2i(1280, 720), "", func(scene: Node) -> String:
		var post := Q.post() + Vector3(-2.5, 0, 0)
		await _drive(scene, post)
		if scene._hub_near.get("kind") == ID:
			return "The post has a prompt before Nana hands over the rope."
		GameState.side_state[ID].stage = "asked"
		await _drive(scene, GameState.TUNNEL_START.origin)
		if scene._hub_near.get("kind") == ID:
			return "The prompt shows from too far away."
		await _drive(scene, post)
		if scene._hub_near.get("kind") != ID or scene.verb_target().get("verb", "") == "":
			return "There is no prompt at the post."
		await _press_interact()
		var page := _card(scene)
		if page == null or not page._said.has(PlayerText.glue(Q.line("post"))):
			return "The key did not open the card."
		for step: Array in [["hang", "hung"], ["", "hung"], ["ruler", "hung"], ["probe", "hung"], ["short", "why"]]:
			if step[0] == "":
				var work: HandWork = page.find_children("*", "HandWork", true, false)[0]
				work.value = 50.0
				work._judge()
				if GameState.side_state[ID].found != 0 or page._shell.note.text != PlayerText.glue(Q.line("loose")):
					return "A short pull counted."
				work.value = 85.0
				await work._finish()
				await _settle()
				continue
			if not await _press(page, Q.line(step[0])) or GameState.side_state[ID].stage != step[1]:
				return "The card stopped at '%s': %s" % [step[0], page._shell.note.text]
		for digit: String in ["1", "1", "5"]:
			await _press(page, digit)
		if not await _press(page, SideCase.words("answer")) or GameState.side_state[ID].stage != "worked":
			return "The keypad's answer did not count."
		if _key(page, Q.line("pompom")) != null:
			return "Tied off before the walk."
		page.free()
		var why := await _hooded_walk(scene)
		if why != "":
			return why
		await _drive(scene, post)
		if scene._hood == null:
			return "The hood came up before the end."
		await _press_interact()
		page = _card(scene)
		if page == null or not await _press(page, Q.line("pompom")) or GameState.side_state[ID].pick != "pompom":
			return "Could not finish the rope."
		page.free()
		await _settle(2)
		if scene._hood != null or not "\n".join(scene._hud._log_lines).contains(Q.line("hood_off")):
			return "The hood stayed down."
		return "")

## At the second striped post the player pulls the hood down and sees only the next few steps.
func _hooded_walk(scene: Node) -> String:
	await _drive(scene, PolarHub.Rope.red_end())
	if scene._hub_near != {"kind": ID, "id": "far"} or scene._hood != null:
		return "There is no prompt at the far end."
	await _press_interact()
	var page := _card(scene)
	if page == null or not await _press(page, Q.line("hood")) or not Q.hooded(GameState, _who):
		return "Could not pull the hood down."
	page.free()
	await _settle(2)
	if scene._hood == null or not scene._hood.is_inside_tree() or scene._hood.get_viewport() != scene._rover.get_viewport():
		return "The hood hides nothing."
	var rim: Control = scene._hood.get_child(0)
	var me: Vector2 = scene._rover.get_viewport().get_camera_3d().unproject_position(scene._rover.global_position)
	if rim.get_rect().get_center().distance_to(me) > 100 or not rim.get_rect().encloses(scene._rover.get_viewport().get_visible_rect()):
		return "The hood opens away from the player, or leaves an edge."
	GameState.side_state[ID].by = "pal"
	await _settle(2)
	var friend: bool = scene._hood != null
	GameState.side_state[ID].by = _who
	await _settle(2)
	return "The friend's hood hides the view too." if friend else ""

## Each stage has its own look, and it is what the hub shows.
func test_the_rope_changes_with_each_stage() -> String:
	return await _in_hub(Vector2i(1280, 720), "", func(scene: Node) -> String:
		var rope: MultiMeshInstance3D = scene.find_child("FlagRope", true, false)
		if rope == null or rope.multimesh != null:
			return "A rope hangs before Nana has asked."
		var seen: Dictionary = {}
		var middle := Q.post()
		for look: Array in [["asked", ""], ["hung", ""], ["why", ""], ["worked", ""], ["tied", "knot"], ["tied", "pompom"], ["tied", "pocket"]]:
			GameState.side_state[ID].merge({"stage": look[0], "pick": look[1]}, true)
			GameState.side_changed.emit()
			await _settle(1)
			if rope.multimesh == null or not rope.is_visible_in_tree():
				return "Nothing is drawn at " + look[0]
			var low := 9.0
			var strands := 0
			for pose: Transform3D in _poses_of(rope):
				var size := pose.basis.get_scale()
				if absf(size.x - 0.15) < 0.005:  # rope, not a flag
					strands += 1
					# The measured stretch ends at the post, so look only between the last two posts.
					if Vector2(pose.origin.x - middle.x, pose.origin.z - middle.z).length() < 4:
						low = minf(low, pose.origin.y)
			if (strands == 0) != (look[0] == "asked"):
				return "Only the posts belong there before the rope is hung."
			# 11.5 cm of extra rope lowers the middle of a 6 m span by about a third of a meter.
			if look[0] in ["hung", "why", "worked"] and (low < 1.0 or low > 1.2):
				return "The slack does not match the ruler: %.2f m." % low
			if look[0] == "tied" and low < 1.3:
				return "The %s leaves the rope hanging: %.2f m." % [look[1], low]
			seen[look[1] if look[1] != "" else "asked" if look[0] == "asked" else "loose"] = rope.multimesh.instance_count
		var counts: Dictionary = {}
		for look: String in seen:
			counts[seen[look]] = true
		return "" if seen.size() == 5 and counts.size() == 5 else "Two looks are the same: %s" % seen)

func _poses_of(rope: MultiMeshInstance3D) -> Array[Transform3D]:
	# Without a screen Godot keeps no stitches to read back, so build the same look again.
	var copy := PolarHub.Rope.new()
	copy._shown = rope._shown
	copy._build(rope._shown if rope._shown in Q.PICKS else "")
	var poses: Array[Transform3D] = copy._poses.duplicate()
	copy.free()
	return poses

func test_the_rope_shows_in_a_whiteout() -> String:
	return await _in_hub(Vector2i(1280, 720), "hung", func(scene: Node) -> String:
		scene._set_fog(true)
		var env: Environment = scene.get_node("WorldView/WorldViewport/World/WorldEnvironment").environment
		var rope: MultiMeshInstance3D = scene.find_child("FlagRope", true, false)
		if not env.fog_enabled:
			return "There is no white-out."
		if rope == null or not rope.is_visible_in_tree() or rope.multimesh == null or rope.multimesh.instance_count == 0:
			return "The rope is not drawn."
		var wool := rope.multimesh.mesh.surface_get_material(0) as StandardMaterial3D
		return "" if wool.disable_fog and wool.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED else "The fog covers the rope.")

func test_the_card_and_its_keys_fit_beside_the_phone() -> String:
	for size: Vector2i in [Vector2i(844, 390), Vector2i(1280, 720)]:
		var why: String = await _in_hub(size, "why", _card_fits)
		if why != "":
			return "%s: %s" % [size, why]
	return ""

func test_the_card_fits_at_nanas_chair() -> String:
	var root := _tree.root
	var window := [root.size, root.content_scale_size]
	var away: bool = GameSettings.put_away()
	var why := ""
	for size: Vector2i in [Vector2i(844, 390), Vector2i(1280, 720)]:
		var guide := preload("res://tests/test_quest_guide.gd").new()
		why = await guide._on_farm(func(farm: Node, _guide: QuestGuide) -> String:
			root.size = size
			root.content_scale_size = GameSettings.units_for(size)
			if GameSettings.put_away():
				GameSettings.toggle_phone()
			Offers._done(GameState, EchoCase.QUEST_ID)
			Offers._before_rope(GameState)
			GameState.side_quests()
			GameState.second_state[EchoCase.KEY] = EchoCase.clean().merged({"entered": true, "found": 0, "met": true, "home": true}, true)
			guide._stand(EchoCase.NANA_AT)
			await guide._settle()
			await _press_interact()
			if not _tree.root.find_children("*", "FieldPhoneHUD", true, false).any(func(hud: Control) -> bool: return hud.is_visible_in_tree()):
				return "The phone is not out."
			var page := _card(farm)
			if page == null:
				return "The key did not open the card."
			var problem := _page_fits(page, "offer")
			if problem != "" or not await _press(page, Q.line("take")):
				return problem if problem != "" else "Could not take the rope."
			return _page_fits(page, "asked"))
		root.size = window[0]
		root.content_scale_size = window[1]
		if GameSettings.put_away() != away:
			GameSettings.toggle_phone()
		if why != "":
			return "%s: %s" % [size, why]
	return ""

## Whether the card is on the screen, clear of the phone, with keys big enough to tap.
func _page_fits(page: SideCardUI, at: String, over_phone: bool = false) -> String:
	var px: Vector2 = Vector2(_tree.root.size) / _tree.root.get_visible_rect().size
	var panel: Rect2 = page._shell.panel.get_global_rect()
	if not _tree.root.get_visible_rect().encloses(panel):
		return "The card at '%s' runs off the screen: %s" % [at, panel]
	for hud: Control in _tree.root.find_children("*", "FieldPhoneHUD", true, false):
		if not over_phone and hud.is_visible_in_tree() and panel.intersects(hud.get_global_rect()):
			return "The card at '%s' lies over the phone: %s" % [at, panel]
	var view: Rect2 = page._scroll.get_global_rect()
	for button: Button in page.find_children("*", "Button", true, false):
		var box := button.get_global_rect()
		if not button.is_visible_in_tree():
			continue
		if minf(box.size.x * px.x, box.size.y * px.y) < KEY_PX - 0.01:
			return "'%s' is only %s px." % [button.text, box.size * px]
		if page._scroll.is_ancestor_of(button) and not view.grow(1).encloses(box):
			return "'%s' at '%s' is out of view." % [button.text, at]
	return ""

func _card_fits(scene: Node) -> String:
	var phone: Control = null
	for hud: Control in _tree.root.find_children("*", "FieldPhoneHUD", true, false):
		if hud.is_visible_in_tree():
			phone = hud
	if phone == null:
		return "The phone is not out."
	for row: Array in [["asked", 0, 0], ["hung", 0, 0], ["hung", Q.PULLED, 0], ["hung", 3 | Q.HINT, Q.COUNT], ["why", 3, 0], ["why", 3 | Q.HINT, 300], ["worked", 3, 0], ["worked", Q.BOTH | Q.WALKING, 0]]:
		GameState.side_state[ID].merge({"stage": row[0], "found": row[1], "value": float(row[2]), "by": _who}, true)
		scene._use_hub({"kind": ID, "id": ""})
		await _settle()
		var page := _card(scene)
		if page == null:
			return "There is no card."
		var problem := _page_fits(page, row[0])
		if problem != "":
			return problem
		page.free()
		await _settle(2)
	return ""
