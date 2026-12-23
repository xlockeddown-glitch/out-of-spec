extends RefCounted
## Slice 487B. Step the picture's own seconds, never the farm clock.

const Opening := preload("res://scripts/world/pucker_opening.gd")
const Shore := preload("res://tests/test_pucker_shore.gd")
const Stages := preload("res://tests/test_pucker_stages.gd")
const World := preload("res://tests/test_npc_view.gd")
const SETTINGS := "user://test_pucker_opening.cfg"
const RICK := "somethings_biting"


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _stand(at: Vector2 = PuckerCase.ODILE_AT) -> void:
	CoopWalkers.stand(GameState.local_player_id, PuckerLook.on_ground(at))


func _mark(mark: String, home: String = "cove") -> void:
	GameState.pucker_state = {"mark": mark, "day": 0, "refuge": home}
	GameState.pucker_changed.emit()


func _with_lake(check: Callable) -> String:
	var world := World.new()
	var held := world._saved()
	var path := GameSettings.path
	var opened := SaveGame.farm_open
	var scene := SaveGame.open_scene
	var blocked := RoverController.input_blocked
	var paused := GameClock.paused
	GameSettings.path = SETTINGS
	GameSettings.set_reduced_effects(false)
	GameClock.paused = true
	FarmCommands.guest = false
	GameState.pucker_state = {"mark": "stocked", "day": 0}
	_stand()
	var lake := PuckerLake.new()
	_tree().root.add_child(lake)
	var problem: Variant = check.call(lake)
	if is_instance_valid(lake):
		lake.free()
	world._put_back(held)
	GameClock.paused = paused
	SaveGame.farm_open = opened
	SaveGame.open_scene = scene
	RoverController.input_blocked = blocked
	GameSettings.path = path
	GameSettings.reset()
	DirAccess.remove_absolute(SETTINGS)
	return problem if problem is String else "The check stopped early."


func _all_met() -> void:
	for quest: Dictionary in QuestEngine.quests():
		if quest.get("kind") == "story":
			GameState.quest_state[quest.id] = {"done": 0}


func test_only_the_first_story_introduces_a_guest() -> String:
	return _with_lake(func(lake: PuckerLake) -> String:
		GameState.quest_state = {}
		if not Opening.guests(GameState).is_empty():
			return "Strangers on an empty beach."
		for quest: Dictionary in QuestEngine.daily_quests():
			GameState.quest_state[quest.id] = {"done": 0}
		GameState.quest_state["pucker_up"] = {"done": 0}
		GameState.quest_state["read_the_probe"] = {"done": 0}
		if not Opening.guests(GameState).is_empty():
			return "A daily, Odile or a later story counted."
		GameState.quest_state[RICK] = {"done": 0}
		_mark("q7")
		var picture := lake.opening()
		if Opening.guests(GameState) != ["rill"] or picture.crowd.size() != 1 or picture.crowd[0].npc_id != "rill":
			return "Only Rick should be on the sand."
		_all_met()
		var ids := Opening.guests(GameState)
		if ids.size() != 8 or ids[0] != "rill" or PuckerCase.NPC in ids or Opening.guests(GameState) != ids:
			return "Wrong company: %s" % [ids]
		for id: String in ids:
			if ids.count(id) != 1:
				return "Two of %s." % id
		return "")


func test_near_far_load_join_and_live_guest() -> String:
	return _with_lake(func(lake: PuckerLake) -> String:
		_stand(PuckerLake.CENTER + Vector2.DOWN * 41.0)
		_mark("q7")
		_stand()
		GameState.pucker_changed.emit()
		if lake.opening() != null:
			return "Walking up to an open lake started the picture."
		var saved := SaveGame.snapshot()
		var bytes := FarmSync.capture()
		# A real load forgets the walkers. Stand by the chair between loaded and changed.
		GameState.farm_loaded.connect(_stand)
		for join: bool in [false, true]:
			_mark("q6")
			FarmCommands.guest = join
			var why: String = FarmSync.join(bytes) if join else SaveGame.restore(saved)
			if why != "" or lake.view.current_stage != 7 or lake.opening() != null:
				GameState.farm_loaded.disconnect(_stand)
				return "A load or join played opening day or failed: " + why
		GameState.farm_loaded.disconnect(_stand)
		_mark("q6")
		_stand()
		if FarmSync.update(bytes) != "" or lake.opening() == null:
			return "The nearby guest missed the change."
		var picture := lake.opening()
		picture._process(5.0)
		if FarmSync.update(bytes) != "" or lake.opening() != picture or picture.elapsed != 5.0:
			return "A second copy of the farm restarted the picture."
		picture._process(Opening.TIMES.end)
		if FarmSync.update(bytes) != "" or lake.opening() != null:
			return "The finished picture played twice."
		return "")


func _restored(lake: PuckerLake, blocked: bool) -> String:
	var view := lake.view
	if not view.odile.visible or not view.commodore.visible or view.odile._poses.pose != FigurePoses.SIT:
		return "Odile or the Commodore did not come back."
	if view.odile_click.verb != NpcTalk.verb(PuckerCase.NPC) or RoverController.input_blocked != blocked:
		return "The chair verb or the player's controls changed."
	if lake.opening() != null or not view.find_children("*", "CanvasLayer", true, false).is_empty():
		return "The picture or its captions stayed behind."
	if lake.find_children("LifeguardChair", "", true, false).size() != 1:
		return "There should be one chair."
	var at := view.commodore.position
	view._process(0.25)
	if not GameSettings.reduced_effects() and at.is_equal_approx(view.commodore.position):
		return "The Commodore stopped making his round."
	return ""


func test_end_skip_and_replay_change_no_saved_byte() -> String:
	return _with_lake(func(lake: PuckerLake) -> String:
		var blocked := RoverController.input_blocked
		GameState.quest_state[RICK] = {"done": 0}
		GameState._talked_on[GameState.local_player_id] = {PuckerCase.NPC: GameClock.get_day_index()}
		_mark("q7")
		var saved := SaveGame.to_bytes(SaveGame.snapshot())
		for pass_no: int in 3:
			if pass_no > 0:
				if not ConversationUI.open_for(lake, PuckerCase.NPC):
					return "The chair did not answer."
				var talk := _tree().get_first_node_in_group(ConversationUI.GROUP) as ConversationUI
				var pressed := false
				if talk._open_button != null or not _tree().root.gui_get_focus_owner() in talk._stops:
					talk.free()
					return "The talk after opening day can still open the lake, or has no focus."
				for button: Button in talk._stops:
					if button.text == "Tell me about opening day":
						button.pressed.emit()
						pressed = true
						break
				var closed := talk._closing
				talk.free()
				if not pressed or not closed:
					return "The plain replay button did not close the talk."
			var picture := lake.opening()
			if picture == null:
				return "Missing opening day on pass %d." % pass_no
			picture._process(0.0)
			lake.play_opening()
			if lake.opening() != picture or lake.view.get_child_count() != 1 or picture.crowd.is_empty():
				return "A repeat request changed the cast."
			picture._process(25.0)
			if lake.odile.visible or lake.view.commodore.visible or lake.view.odile_click.verb != "Skip ahead":
				return "Two swimmers or no skip."
			if RoverController.input_blocked != blocked:
				return "The swim took the controls."
			if pass_no == 1:
				lake.view.odile_click.clicked.emit()
				if not lake.odile.visible or picture.captions.plate.text != "Odile: Walk, please." or picture.captions.clock.visible:
					return "Skip did not go to the last picture."
				lake.view.odile_click.clicked.emit()
				if lake.opening() != picture or picture.captions.plate.text != "Odile: Walk, please.":
					return "A second press at once took the last line away."
				picture._process(Opening.LAST_S)
				lake.view.odile_click.clicked.emit()
			else:
				picture._process(20.0)
				picture._process(5.0)
			var why := _restored(lake, blocked)
			if why != "":
				return why
			if saved != SaveGame.to_bytes(SaveGame.snapshot()):
				return "The save changed on pass %d." % pass_no
		return "")


func test_panel_pause_walk_load_stage_and_free() -> String:
	return _with_lake(func(lake: PuckerLake) -> String:
		RoverController.input_blocked = true
		var panel := Control.new()
		panel.add_to_group(QuestsUI.MODAL_GROUP)
		lake.add_child(panel)
		_mark("q7")
		var picture := lake.opening()
		if picture == null or picture.captions != null or picture.get_child_count() != 0:
			return "The scene should be waiting for the panel."
		panel.hide()
		picture._process(25.0)
		panel.show()
		picture._process(3.0)
		if picture.captions.visible or picture.elapsed != 25.0:
			return "A panel covered a line while it ran."
		panel.free()
		var paused := _tree().paused
		_tree().paused = true
		picture._process(4.0)
		_tree().paused = paused
		if picture.elapsed != 25.0:
			return "Pause lost part of the swim."
		picture._process(1.0)
		if picture.elapsed != 26.0 or not picture.captions.visible:
			return "The picture did not resume."
		for way: String in ["walk", "load", "free", "stage"]:
			lake.play_opening()
			picture = lake.opening()
			picture._process(26.0 - picture.elapsed)
			if lake.odile.visible:
				return "Not in the water before " + way
			match way:
				"walk":
					_stand(PuckerLake.CENTER + Vector2.RIGHT * 40.1)
					picture._process(0.1)
					_stand()
				"load":
					var refused := GameState.farm_from_dict(GameState.farm_to_dict())
					if refused != "":
						return refused
					_stand()
				"free":
					picture.free()
				"stage":
					_mark("q6")
			var why := _restored(lake, true)
			if why != "":
				return way + ": " + why
		return "")


func test_e_at_the_chair_and_leaving_for_the_dome() -> String:
	var world := World.new()
	var held := world._saved()
	var blocked := RoverController.input_blocked
	GameState.pucker_state = {"mark": "stocked", "day": 0}
	var made := await world._open_farm(7.0)
	var farm: Node = made[0]
	var problem := ""
	if not is_instance_valid(farm) or not farm.is_inside_tree():
		problem = "No farm."
	else:
		problem = await _leave_farm(farm, world)
	if is_instance_valid(farm):
		farm.free()
	world._put_back(held)
	RoverController.input_blocked = blocked
	return problem


func _leave_farm(farm: Node, world: World) -> String:
	var lake: PuckerLake = farm._pucker_lake
	farm._rover.global_position = PuckerLook.on_ground(PuckerCase.ODILE_AT + Vector2.DOWN * 1.5) + Vector3.UP * 0.6
	await world._frames()
	if not is_instance_valid(lake) or not lake.is_inside_tree():
		return "Lost the lake."
	var blocked := RoverController.input_blocked
	_mark("q7")
	var picture := lake.opening()
	if picture == null or farm.verb_target().get("verb") != "Skip ahead":
		return "No skip at the chair."
	picture._process(25.0)
	farm._update_verb_prompt()
	var prompt: VerbPrompt = farm._verb_prompt
	if not prompt.visible or prompt.position.y + prompt.size.y > prompt.limit.y - picture.caption_height():
		return "The opening covered E."
	_tree().root.push_input(world._press(KEY_E))
	await world._frames()
	if not is_instance_valid(picture) or not picture.is_inside_tree() or picture.captions.plate.text != "Odile: Walk, please.":
		return "E did not skip to Walk, please."
	picture._process(5.0)
	lake.play_opening()
	picture = lake.opening()
	picture._process(25.0)
	if lake.odile.visible or lake.view.commodore.visible:
		return "The replay never got to the swim."
	_tree().root.remove_child(farm)
	var dome := World.DomeScene.instantiate()
	_tree().root.add_child(dome)
	var clean: bool = lake.odile.visible and lake.view.commodore.visible and not picture.is_inside_tree() and not picture.captions.visible
	dome.free()
	_tree().root.add_child(farm)
	await world._frames()
	if lake.opening() != null or not lake.odile.visible:
		return "The farm brought a finished picture back with it."
	return "" if clean and RoverController.input_blocked == blocked else "The dome left Odile hidden, a caption up or the controls changed."


func _surfaces(node: Node, visible_only: bool = false) -> int:
	var count := 0
	for part: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		if part.mesh != null and (not visible_only or part.is_visible_in_tree()):
			count += part.mesh.get_surface_count()
	return count


func _clear_of_props(at: Vector2, props: Array[PuckerProps], margin: float) -> bool:
	for prop: PuckerProps in props:
		var local := prop.to_local(Vector3(at.x, prop.global_position.y, at.y))
		var half: Vector2 = PuckerProps.SIZES[prop.id] * 0.5
		var gap := (Vector2(local.x, local.z).abs() - half).max(Vector2.ZERO)
		if gap.length() < margin:
			return false
	return true


func _dry(picture: Opening, props: Array[PuckerProps]) -> String:
	if picture.crowd.size() != 8:
		return "Not the full beach."
	for i: int in picture.crowd.size():
		var who := picture.crowd[i]
		for child: Node in who.find_children("*", "", true, false):
			if child is NameTag or child is Sprite3D or child is CollisionObject3D or child is CollisionShape3D:
				return "A guest brought a tag, icon or solid."
		var at := Vector2(who.position.x, who.position.z)
		if not who.position.is_equal_approx(PuckerLook.on_ground(at)) or PuckerLake.shore_m(at) <= 0.3 or PuckerLake.PAD_SOUTH.has_point(at):
			return "Bad footing for %s at %s." % [who.npc_id, at]
		if not _clear_of_props(at, props, 0.3):
			return "A guest stands in a prop at %s." % at
		for j: int in i:
			if at.distance_to(Opening.SAND[j]) < 1.0:
				return "Two guests are too close."
	return ""


func _wet(who: Node3D, props: Array[PuckerProps], home: String, margin: float) -> String:
	var at := Vector2(who.position.x, who.position.z)
	if PuckerLake.depth_m(at) < 0.5 or PuckerLook.on_ground(at).y >= who.position.y or PuckerLake.side_at(at, 7, home) != "open":
		return "Swimmer at %s in the shallows or the refuge." % at
	if not _clear_of_props(at, props, margin):
		return "Swimmer meets a prop at %s." % at
	return ""


## The ground a figure covers, arms, hat and all.
func _ground_of(who: Node3D) -> Rect2:
	var out := Rect2()
	for node: Node in who.find_children("*", "GeometryInstance3D", true, false):
		var part := node as GeometryInstance3D
		if part is Label3D or part is Sprite3D or not part.is_visible_in_tree():
			continue
		var box := part.global_transform * part.get_aabb()
		var flat := Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
		out = flat if out.size == Vector2.ZERO else out.merge(flat)
	return out


## His whole round, by the lake's own clock, against the whole of every swimmer.
func _clear_of_commodore(lake: PuckerLake, picture: Opening) -> String:
	var least: float = INF
	var round_x := Vector2(INF, -INF)
	for step: int in 184:
		lake.view._swim(0.25)
		picture._process(0.0)
		var fish := lake.view.commodore
		round_x = Vector2(minf(round_x.x, fish.position.x), maxf(round_x.y, fish.position.x))
		if not fish.is_visible_in_tree() or PuckerLake.depth_m(Vector2(fish.position.x, fish.position.z)) < 0.4:
			return "The Commodore is hidden or aground at %s." % fish.position
		var his := _ground_of(fish)
		for who: NpcFigure in picture.crowd:
			if who._poses.pose != FigurePoses.SWIM:
				continue
			who.advance(0.25)
			var theirs := _ground_of(who)
			var gap := Vector2(maxf(his.position.x - theirs.end.x, theirs.position.x - his.end.x), maxf(his.position.y - theirs.end.y, theirs.position.y - his.end.y))
			least = minf(least, gap.max(Vector2.ZERO).length())
			if least <= 0.0:
				return "The Commodore at %s swims through %s at %s." % [fish.position, who.npc_id, who.position]
	print("Opening day, nearest the Commodore comes to a swimmer: %.2f m, round %.1f to %.1f" % [least, round_x.x, round_x.y])
	return "" if round_x.y - round_x.x > 5.0 else "That was not his whole round."


func test_a_full_beach_and_the_whole_swim() -> String:
	return _with_lake(func(lake: PuckerLake) -> String:
		_all_met()
		for home: String in ["cove", "drip"]:
			_mark("q7", home)
			lake._on_farm_loaded()
			var props := Stages.new()._props(lake)
			var budget := _surfaces(lake.view._stage_root)
			var before := _surfaces(lake, true)
			if budget > Shore.STAGE_SURFACES:
				return "The ring took the stage over budget."
			lake.play_opening()
			var picture := lake.opening()
			var why := _dry(picture, props)
			if why != "":
				return why
			picture._process(Opening.TIMES.dock)
			var deck := lake.find_child("End", true, false) as Node3D
			if not picture.swimmer.global_position.is_equal_approx(deck.global_position):
				return "Odile did not set off from End."
			print("Opening day, ", home, ", cute=", CuteLook.enabled(), ", stage surfaces=", budget, ", extra visible surfaces=", _surfaces(lake, true) - before)
			for step: int in 300:
				picture._process(Opening.TIMES.swim + step * 0.05 - picture.elapsed)
				if picture.swimmer._poses.pose != FigurePoses.SWIM or picture.swimmer.position.y != PuckerLake.WATER_LEVEL_M:
					return "Odile isn't swimming at the surface."
				if ((picture.swimmer.basis * Vector3.FORWARD).x > 0.0) != (step < 150):
					return "Odile is facing the wrong way."
				if step == 150 and Vector2(picture.swimmer.position.x, picture.swimmer.position.z).distance_to(PuckerLook.RAFT_AT) > 2.5:
					return "She turned short of the raft."
				why = _wet(picture.swimmer, props, home, 0.85)
				if why == "":
					why = _wet(picture.escort, props, home, 0.35)
				if why != "":
					return why
			var dock := lake.find_child("Dock", true, false) as Node3D
			for step: int in 20:
				picture._process(Opening.TIMES.sign + Opening.UP_S + 0.01 + step * 0.11 - picture.elapsed)
				var on_deck := dock.to_local(picture.swimmer.global_position)
				if absf(on_deck.x) > 0.6 or absf(on_deck.z) > 3.05 or not is_equal_approx(picture.swimmer.global_position.y, deck.global_position.y):
					return "Odile walked off the dock at %s." % on_deck
			picture._process(Opening.TIMES.beach - picture.elapsed)
			var in_water: int = 0
			for i: int in 8:
				var swims := picture.crowd[i]._poses.pose == FigurePoses.SWIM
				if not swims and picture.crowd[i]._poses.pose != FigurePoses.WAVE or swims and picture.crowd[i].npc_id in Opening.DRY:
					return "The guests didn't swim and wave."
				if swims:
					in_water += 1
					# Left to right on screen is x - z: Odile's name ends at 175, the umbrella starts at 181.
					var across := picture.crowd[i].position.x - picture.crowd[i].position.z
					if across < 175.5 or across > 181.0:
						return "%s swims under a name or behind an umbrella." % picture.crowd[i].npc_id
					why = _wet(picture.crowd[i], props, home, 0.4)
					if why != "":
						return why
			if in_water != 4:
				return "%d guests in the water." % in_water
			why = _clear_of_commodore(lake, picture)
			if why != "":
				return why
			picture._process(Opening.TIMES.gone - picture.elapsed)
			if picture.crowd.any(func(who: NpcFigure) -> bool: return who.visible):
				return "The Commodore turns for home before the guests are gone."
			picture._process(Opening.TIMES.end - 0.01 - picture.elapsed)
			picture._process(0.0)
			var last := lake.view.commodore.position
			picture._process(Opening.TIMES.end - picture.elapsed)
			var after := lake.view.commodore.position
			lake.view._swim(0.0)
			if last.distance_to(after) > 0.02 or after != lake.view.commodore.position:
				return "The Commodore jumped when the scene ended."
			if _surfaces(lake.view._stage_root) != budget or _surfaces(lake, true) != before:
				return "Opening day left extra draws behind."
			_mark("q6", home)
		return "")


func _fits(picture: Opening) -> String:
	var layer := picture.captions
	for size: float in GameSettings.TEXT_SIZES:
		# A 1536 x 864 window uses the 1920 x 1080 canvas divided by the setting.
		# Reserve a further 500 logical pixels for the phone.
		var room := Vector2(GameSettings.units_for(Vector2i(1536, 864))) / size - Vector2(500, 0)
		layer.arrange(room)
		var below := room.y - 90.0
		for label: Label in [layer.plate, layer.paper, layer.clock]:
			if label.mouse_filter != Control.MOUSE_FILTER_IGNORE or label.focus_mode != Control.FOCUS_NONE:
				return "The scene takes input."
			if not label.visible:
				continue
			if label.text == "" or label.text.contains(PlayerText.TAG) or label.get_line_count() > label.get_visible_line_count():
				return "Blank or clipped text at %s: %s" % [size, label.text]
			var box := label.get_rect()
			if box.end.y > below or not Rect2(Vector2.ZERO, room).encloses(box):
				return "Overlapping text at %s: %s" % [size, label.text]
			below = box.position.y
	return ""


func test_the_four_stories_and_their_still_pictures() -> String:
	return _with_lake(func(lake: PuckerLake) -> String:
		for home: String in ["cove", "drip"]:
			for met: bool in [false, true]:
				GameState.quest_state = {RICK: {"done": 0}} if met else {}
				var spoken: Array[String] = []
				for still: bool in [false, true]:
					GameSettings.set_reduced_effects(still)
					_mark("q6", home)
					_mark("q7", home)
					var picture := lake.opening()
					if picture.crowd.size() != int(met) or Stages.new()._home_drawn(lake.view) != home:
						return "Wrong guests or refuge for %s, Rick %s." % [home, met]
					var lines: Array[String] = []
					var at := Transform3D.IDENTITY
					var escort_at := Transform3D.IDENTITY
					var last := -3.0
					for cue: String in Opening.TIMES:
						if cue == "end":
							break
						picture._process(Opening.TIMES[cue] - picture.elapsed)
						var why := _fits(picture)
						if why != "":
							return why
						var text := picture.captions.plate.text
						if lines.is_empty() or lines.back() != text:
							if picture.elapsed - last < 3.0 or not text.begins_with("Odile: "):
								return "Too quick or no speaker: " + text
							last = picture.elapsed
							lines.append(text)
						match cue:
							"whistle":
								if lake.odile._poses.pose != FigurePoses.WHISTLE:
									return "No whistle."
							"watch", "sign":
								var expected := "Swimming: assumed." if cue == "watch" else "Swimming: tested."
								if not picture.captions.paper.visible or picture.captions.paper.text != expected:
									return "Missing certificate: " + expected
							"swim":
								at = picture.swimmer.transform
								escort_at = picture.escort.transform
								if not picture.captions.clock.visible or picture.captions.clock.text != ("4 min 12 s" if still else "0 min 00 s"):
									return "Wrong stopwatch at the start."
							"turn":
								if at.is_equal_approx(picture.swimmer.transform) != still or escort_at.is_equal_approx(picture.escort.transform) != still:
									return "Wrong motion at reduced effects %s." % still
								if picture.captions.clock.text != ("4 min 12 s" if still else "2 min 06 s"):
									return "Wrong stopwatch on the turn."
						if cue == "sign" and picture.captions.clock.text != "4 min 12 s":
							return "Wrong finish time."
					var story := " ".join(lines)
					var place := "Pickle Cove" if home == "cove" else "The Drip"
					if story.count(place) != 2 or story.count("five") != 2 or not story.ends_with("Walk, please."):
						return "Missing home or ending: " + story
					if story.contains("Rick") != met or story.contains("leaflet") == met or story.contains("river shallows") != met:
						return "Wrong teacher: " + story
					if still and spoken != lines:
						return "Different story with reduced effects."
					spoken = lines
					picture._process(1.0)
		return "")


func test_a_wave_is_seated_and_waits_for_another_visit() -> String:
	return _with_lake(func(lake: PuckerLake) -> String:
		var view := lake.view
		var seated := lake.odile._body.transform
		_stand(Vector2.ZERO)
		_mark("q7")
		for visit: int in 3:
			_stand(Vector2.ZERO)
			view._process(61.0 if visit == 2 else 1.0)
			_stand()
			view._process(1.0)
			if (lake.odile._poses.pose == FigurePoses.WAVE) != (visit != 1):
				return "Wrong wave on visit %d." % visit
			if not seated.is_equal_approx(lake.odile._body.transform):
				return "Odile stood up to wave."
			view._process(2.0)
			if lake.odile._poses.pose != FigurePoses.SIT:
				return "Odile kept waving."
		return "")
