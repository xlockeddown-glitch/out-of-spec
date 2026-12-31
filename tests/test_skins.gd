extends "res://tests/coop_net.gd"
## Finishes for the tractor and the suit: bought from the farm's wallet, owned by one player for
## good, for looks only, and the same on every screen.

const SyncScript: GDScript = preload("res://scripts/autoload/CoopSync.gd")
const PanelPad: GDScript = preload("res://tests/test_panel_pad.gd")
const TextSize: GDScript = preload("res://tests/test_text_size.gd")
const ME: String = "player_1"
const STEEL: String = "tractor_bare_steel"
const KNEE: String = "tractor_redknee"
const KNEE_SUIT: String = "suit_redknee"
const MODELS: Array[String] = ["res://assets/voxels_cute/tractor.glb", "res://assets/voxels_cute/tractor_wide.glb"]
const SLOT_REQUESTS: Array[String] = ["res://assets/voxels/tractor.glb", "res://assets/voxels/tractor_wide.glb"]

var _syncs: Array[Node] = []


func _farm(credits: int = 20000) -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(1451)
	gs.local_player_id = ME
	gs.credits = credits
	return gs


func _freed(gs: Node, problem: String) -> String:
	gs.free()
	return problem


## Runs `body` on the game's own farm and puts the players' records and the wallet back.
func _on_own_farm(body: Callable) -> String:
	var kept: Array = [GameState.player_loadouts.duplicate(true), GameState.credits, GameState.has_wide_treads, GameState.rover_owners.duplicate(),
		CoopSession.players.duplicate(), RoverController.input_blocked, GameState.phone_log.duplicate(), GameState.phone_count]
	GameState.player_loadouts = {}
	GameState.credits = 20000
	var problem: String = await body.call()
	GameState.player_loadouts = kept[0]
	GameState.credits = kept[1]
	GameState.has_wide_treads = kept[2]
	GameState.rover_owners = kept[3]
	CoopSession.players.assign(kept[4])
	RoverController.input_blocked = kept[5]
	GameState.phone_log.assign(kept[6])
	GameState.phone_count = kept[7]
	GameState.loadouts_changed.emit()
	return problem


func test_the_list_is_whole_and_uses_no_reading_s_color() -> String:
	var sum: int = 0
	var count: Dictionary = {}
	for one: Dictionary in FinishLook.all():
		sum += int(one["price"])
		count[str(one["kind"])] = int(count.get(str(one["kind"]), 0)) + 1
		if str(one["id"]).length() > FinishLook.MOST_LETTERS or int(one["price"]) <= 0:
			return "%s has a bad id or price." % one["id"]
		if not one.has("paint" if one["kind"] == "tractor" else "cloth"):
			return "%s colors nothing." % one["id"]
		for part: Variant in one.values():
			if not part is Dictionary:
				continue
			var color := Color(str(part["color"]))
			for reading: Color in [ScopeTheme.TEAL, ScopeTheme.AMBER, ScopeTheme.RED]:
				var apart: float = absf(wrapf(color.h - reading.h, -0.5, 0.5))
				if color.s > 0.35 and color.v > 0.4 and apart < 0.03:
					return "%s has %s, too close to the reading color %s." % [one["id"], part["color"], reading.to_html(false)]
	return "" if sum == 14000 and count == { "tractor": 6, "suit": 4 } else "Got %s for %d CR." % [count, sum]


func test_buying_takes_the_price_once_and_refuses_the_rest() -> String:
	var gs: GameStateScript = _farm(4100)
	if gs.buy_finish("tractor_gold") == "" or gs.buy_finish("") == "" or gs.buy_finish(FinishLook.PLAIN[FinishLook.TRACTOR]) == "":
		return _freed(gs, "An unknown or a plain finish is not for sale.")
	if gs.wear_finish(STEEL) != FinishLook.NOT_OWNED_TEXT or gs.wear_finish("tractor_gold") == "" or not gs.player_loadouts.is_empty():
		return _freed(gs, "Nobody wears what they don't own.")
	if gs.buy_finish(STEEL) != "" or gs.credits != 100 or gs.finishes_of() != ([STEEL] as Array[String]):
		return _freed(gs, "Bare Steel must cost 4,000, the wallet holds %d." % gs.credits)
	if gs.finish_worn(FinishLook.TRACTOR) != FinishLook.PLAIN[FinishLook.TRACTOR]:
		return _freed(gs, "Buying is not wearing.")
	if gs.phone_log.is_empty() or not str(gs.phone_log[-1]).contains("Bare Steel"):
		return _freed(gs, "The phone must say who bought it.")
	if gs.buy_finish(STEEL) != FinishLook.OWNED_TEXT or not gs.buy_finish(KNEE).contains("costs") or gs.credits != 100:
		return _freed(gs, "Owned already and too poor must take nothing.")
	if gs.wear_finish(STEEL) != "" or gs.finish_worn(FinishLook.TRACTOR) != STEEL or gs.finish_worn(FinishLook.SUIT) != FinishLook.PLAIN[FinishLook.SUIT]:
		return _freed(gs, "The tractor must wear it, and the suit must not.")
	if gs.wear_finish(FinishLook.PLAIN[FinishLook.TRACTOR]) != "" or gs.finish_worn(FinishLook.TRACTOR) == STEEL or not STEEL in gs.finishes_of():
		return _freed(gs, "Taken off, it must still be owned.")
	return _freed(gs, "")


func test_it_stays_through_a_name_a_coat_the_shop_and_a_save() -> String:
	var gs: GameStateScript = _farm()
	for id: String in [STEEL, KNEE, KNEE_SUIT]:
		gs.buy_finish(id)
	gs.wear_finish(KNEE)
	gs.wear_finish(KNEE_SUIT)
	# One from a later game: this one must not throw it away.
	(gs.player_loadouts[ME][FinishLook.OWNED_KEY] as Array).append("tractor_from_the_future")
	var whole: Callable = func(farm: Node) -> bool:
		return farm.finishes_of(ME).size() == 3 and farm.finish_worn(FinishLook.TRACTOR, ME) == KNEE and farm.finish_worn(FinishLook.SUIT, ME) == KNEE_SUIT \
			and "tractor_from_the_future" in farm.player_loadouts[ME][FinishLook.OWNED_KEY]
	if gs.set_loadout("Quill", "1,1,1,1,1,1") != "" or not whole.call(gs):
		return _freed(gs, "A name and new parts must keep them, got %s." % gs.player_loadouts)
	gs.player_skill_xp[ME] = { "calibration": gs.xp_for_level(60) }
	if gs.set_lab_coat_color("terra") != "" or gs.lab_coat_color() != "terra" or not whole.call(gs):
		return _freed(gs, "A coat color must keep them, got %s." % gs.player_loadouts)
	gs.buy_finish("suit_graphite")
	if gs.lab_coat_color() != "terra" or gs.loadout_of()["name"] != "Quill" or gs.finishes_of().size() != 4:
		return _freed(gs, "Buying must keep the name and the coat.")
	(gs.player_loadouts[ME][FinishLook.OWNED_KEY] as Array).erase("suit_graphite")
	var data: Dictionary = gs.farm_to_dict()
	var other: GameStateScript = _farm()
	var refusal: String = other.farm_from_dict(bytes_to_var(var_to_bytes(data)))
	var problem: String = "" if refusal == "" and whole.call(other) else "A save must keep them, got '%s' %s." % [refusal, other.player_loadouts]
	other.free()
	return _freed(gs, problem)


func test_an_old_record_has_none_and_a_bad_one_is_refused() -> String:
	var gs: GameStateScript = _farm()
	gs.player_loadouts = { ME: { "name": "Old", "parts": {} } }
	if not gs.finishes_of().is_empty() or gs.finish_worn(FinishLook.TRACTOR) != FinishLook.PLAIN[FinishLook.TRACTOR]:
		return _freed(gs, "An old record has no finishes.")
	gs.player_loadouts[ME]["tractor_finish"] = STEEL
	if gs.finish_worn(FinishLook.TRACTOR) == STEEL:
		return _freed(gs, "A finish that was never bought must not show.")
	gs.player_loadouts[ME].merge({ "finishes": ["tractor_from_the_future"], "tractor_finish": "tractor_from_the_future" }, true)
	if Loadout.entry_problem(gs.player_loadouts[ME]) != "" or gs.finish_worn(FinishLook.TRACTOR) != FinishLook.PLAIN[FinishLook.TRACTOR]:
		return _freed(gs, "An unknown finish must load and show as the plain one.")
	gs.player_loadouts[ME].merge({ "finishes": [KNEE_SUIT], "tractor_finish": KNEE_SUIT }, true)
	if gs.finish_worn(FinishLook.TRACTOR) != FinishLook.PLAIN[FinishLook.TRACTOR]:
		return _freed(gs, "A suit's finish is no paint.")
	var many: Array = []
	many.resize(65)
	many.fill("x")
	for bad: Dictionary in [{ "finishes": "x" }, { "finishes": [3] }, { "finishes": many }, { "finishes": ["x".repeat(65)] },
			{ "tractor_finish": 1 }, { "suit_finish": ["x"] }, { "suit_finish": "x".repeat(65) }]:
		if Loadout.entry_problem(bad) == "":
			return _freed(gs, "%s must be refused." % str(bad).left(60))
	return _freed(gs, "")


func _painted(model: Node) -> int:
	var count: int = 0
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		for surface: int in part.get_surface_override_material_count():
			if part.get_surface_override_material(surface) != null and not String(part.name).begins_with("emit_"):
				count += 1
	return count


## The color a tractor's body is painted in now, the stripe aside.
func _body(root: Node) -> Color:
	for node: Node in root.find_children("body", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		for surface: int in part.mesh.get_surface_count():
			if part.owner != null and part.owner.is_queued_for_deletion():
				continue
			if part.mesh.surface_get_material(surface).resource_name in ["FF8748", "C85A2A"]:
				var material: Material = part.get_active_material(surface)
				return material.get_shader_parameter(&"paint") if material is ShaderMaterial else (material as BaseMaterial3D).albedo_color
	return Color.TRANSPARENT


func _paint_of(id: String) -> Color:
	return Color(str(FinishLook.entry(id)["paint"]["color"]))


## Every finish on both tractor widths (explicit cute files and slot-resolved paths), with a second tractor beside it.
func test_paint_covers_each_model_and_only_that_one() -> String:
	var paths: Array[String] = MODELS.duplicate()
	for req: String in SLOT_REQUESTS:
		var resolved: String = CuteLook.model_path(req)
		if not resolved.begins_with("res://assets/voxels_cute/") or not ResourceLoader.exists(resolved):
			return "Slot request %s must resolve to an existing cute model, got '%s'." % [req, resolved]
		paths.append(resolved)
	for path: String in paths:
		var scene: PackedScene = load(path) as PackedScene
		if scene == null:
			return "Could not load %s." % path
		var one: Node = scene.instantiate()
		var two: Node = scene.instantiate()
		var stock: Color = _body(one)
		var problem: String = "" if stock.a > 0.0 else "%s has no paint by name." % path
		for id: String in FinishLook.ids_of(FinishLook.TRACTOR):
			FinishLook.paint_tractor(one, id)
			var plain: bool = id == FinishLook.PLAIN[FinishLook.TRACTOR]
			if problem == "" and (_body(one) != (stock if plain else _paint_of(id)) or (_painted(one) >= 3) == plain):
				problem = "%s on %s: body %s, %d painted." % [id, path, _body(one), _painted(one)]
			if problem == "" and (_body(two) != stock or _painted(two) != 0):
				problem = "%s on %s painted the other tractor too." % [id, path]
		FinishLook.paint_tractor(one, "tractor_from_the_future")
		if problem == "" and (_painted(one) != 0 or _body(one) != stock):
			problem = "An unknown finish must give the plain tractor."
		one.free()
		two.free()
		if problem != "":
			return problem
	return ""


func _rover(id: String) -> RoverController:
	var rover := RoverController.new()
	rover.rover_id = id
	var slot := ModelSlot.new()
	slot.name = &"VisualRoot"
	slot.model_path = "res://assets/voxels/tractor.glb"
	rover.add_child(slot)
	(Engine.get_main_loop() as SceneTree).root.add_child(rover)
	rover.set_physics_process(false)
	return rover


func test_two_tractors_keep_their_own_paint_and_treads_keep_it_too() -> String:
	return await _on_own_farm(func() -> String:
		var friend: String = "player_2"
		GameState.has_wide_treads = false
		GameState.rover_owners = { "rover_2": friend }
		CoopSession.players.assign([GameState.local_player_id, friend])
		GameState.buy_finish(STEEL, GameState.local_player_id)
		GameState.wear_finish(STEEL, GameState.local_player_id)
		GameState.buy_finish(KNEE, friend)
		GameState.wear_finish(KNEE, friend)
		var own: RoverController = _rover(GameState.ROVER)
		var theirs: RoverController = _rover("rover_2")
		var rovers: Array[RoverController] = [own, theirs]
		for rover: RoverController in rovers:
			rover._refresh_loadout()
		var problem: String = "" if _body(own) == _paint_of(STEEL) and _body(theirs) == _paint_of(KNEE) else "Got %s and %s." % [_body(own), _body(theirs)]
		GameState.has_wide_treads = true
		GameState.upgrades_changed.emit()
		if problem == "" and (_body(own) != _paint_of(STEEL) or _body(theirs) != _paint_of(KNEE) or not own.get_node("VisualRoot").model_path.contains("wide")):
			problem = "The wide treads must keep the paint, got %s and %s." % [_body(own), _body(theirs)]
		GameState.wear_finish(FinishLook.PLAIN[FinishLook.TRACTOR], friend)
		for rover: RoverController in rovers:
			rover._refresh_loadout()
		if problem == "" and (_body(theirs) == _paint_of(KNEE) or _body(own) != _paint_of(STEEL)):
			problem = "Taking one off must leave the other."
		for rover: RoverController in rovers:
			rover.get_parent().remove_child(rover)
			rover.free()
		return problem)


func test_a_suit_wears_it_and_the_pack_keeps_the_player_s_color() -> String:
	return await _on_own_farm(func() -> String:
		var friend: String = "player_2"
		CoopSession.players.assign([GameState.local_player_id, friend])
		GameState.buy_finish(KNEE_SUIT, friend)
		var model := WalkerModel.new()
		var other := WalkerModel.new()
		var problem: String = ""
		var pack_body: MeshInstance3D = model._pack.get_child(0) as MeshInstance3D
		var other_body: MeshInstance3D = other._pack.get_child(0) as MeshInstance3D
		var roll_surface: int = -1
		for surface: int in pack_body.mesh.get_surface_count():
			if pack_body.mesh.surface_get_material(surface).resource_name == WalkerModel.PACK_ROLL:
				roll_surface = surface
				break
		if roll_surface == -1:
			other.free()
			model.free()
			return "Pack body must have a surface named %s." % WalkerModel.PACK_ROLL
		var stock_roll: Material = pack_body.mesh.surface_get_material(roll_surface)
		var own: Color = WalkerModel.suit_for(friend, CoopSession.players)
		model.dress_suit(friend)
		var before: Color = model._suit_materials[0].albedo_color
		GameState.wear_finish(KNEE_SUIT, friend)
		model.dress_suit(friend)
		var cloth := Color(str(FinishLook.entry(KNEE_SUIT)["cloth"]["color"]))
		if model.suit_finish() != KNEE_SUIT or model._bands.size() != 2 or model.suit() != own:
			problem = "It must be on, with two knees, and the own color kept."
		for material: StandardMaterial3D in model._suit_materials:
			if material.albedo_color != cloth:
				problem = "The whole suit must take the finish."
		if model._own_mark == null or model._own_mark.albedo_color != model._cloth(own):
			problem = "The pack must show the player's own color."
		if problem == "" and (pack_body.get_surface_override_material(roll_surface) == null or (pack_body.get_active_material(roll_surface) as StandardMaterial3D).albedo_color != model._cloth(own)):
			problem = "Pack roll surface must be overridden with the player's own color."
		if problem == "" and (other_body.get_surface_override_material(roll_surface) != null or other_body.get_active_material(roll_surface) != stock_roll):
			problem = "A second walker sharing the pack mesh must remain unchanged."
		# A screen says it again every frame.
		model.dress_suit(friend)
		if problem == "" and (model._bands.size() != 2 or model._suit_materials[0].albedo_color != cloth or pack_body.get_surface_override_material(roll_surface) == null):
			problem = "Said again it must change nothing."
		# Owner recolor updates the pack roll without altering the finish suit.
		var recolor: Color = WalkerModel.GUEST_SUITS[1]
		model.set_suit(recolor)
		if problem == "" and ((pack_body.get_active_material(roll_surface) as StandardMaterial3D).albedo_color != model._cloth(recolor) or model._suit_materials[0].albedo_color != cloth):
			problem = "Owner recolor must update the pack roll while keeping the finish suit."
		model.dress_suit(friend)
		GameState.wear_finish(FinishLook.PLAIN[FinishLook.SUIT], friend)
		model.dress_suit(friend)
		if problem == "" and (model._suit_materials[0].albedo_color != before or not model._bands.is_empty() or pack_body.get_surface_override_material(roll_surface) != null or pack_body.get_active_material(roll_surface) != stock_roll):
			problem = "Taken off, the suit and pack roll must be as they were."
		other.free()
		model.free()
		return problem)


func test_the_picker_shows_first_asks_twice_and_wears() -> String:
	return await _on_own_farm(func() -> String:
		var picker := PickerUI.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(picker)
		picker.open()
		var button: Button = picker._finish_buttons[FinishLook.TRACTOR]
		var slot: ModelSlot = picker._preview._tractor_slot
		var steps: Array[String] = []
		if button.text != PickerUI.WORN_TEXT:
			steps.append("the plain one is on")
		while picker.shown_finish(FinishLook.TRACTOR) != KNEE:
			picker.cycle_finish(FinishLook.TRACTOR, 1)
		if _body(slot) != _paint_of(KNEE) or not GameState.player_loadouts.is_empty() or not button.text.begins_with("BUY"):
			steps.append("seen before it is bought")
		await picker.press_finish(FinishLook.TRACTOR)
		if GameState.credits != 20000 or not button.text.begins_with("SURE") or not picker._note.text.contains(SP811.integer(1800)):
			steps.append("the first press only names the price")
		picker.cycle_finish(FinishLook.TRACTOR, 1)
		picker.cycle_finish(FinishLook.TRACTOR, -1)
		await picker.press_finish(FinishLook.TRACTOR)
		if GameState.credits != 20000:
			steps.append("turning away forgets the first press")
		picker._sure_at -= 500
		await picker.press_finish(FinishLook.TRACTOR)
		if GameState.credits != 18200 or button.text != PickerUI.WEAR_TEXT:
			steps.append("the second press buys")
		await picker.press_finish(FinishLook.TRACTOR)
		if GameState.finish_worn(FinishLook.TRACTOR) != KNEE or button.text != PickerUI.WORN_TEXT:
			steps.append("WEAR puts it on")
		# APPLY puts on an owned one left on show, and leaves one that is not owned.
		picker.cycle_finish(FinishLook.SUIT, 1)
		while picker.shown_finish(FinishLook.TRACTOR) != FinishLook.PLAIN[FinishLook.TRACTOR]:
			picker.cycle_finish(FinishLook.TRACTOR, 1)
		await picker.apply()
		if GameState.finish_worn(FinishLook.TRACTOR) != FinishLook.PLAIN[FinishLook.TRACTOR] or GameState.credits != 18200 or picker.visible:
			steps.append("APPLY")
		GameState.credits = 10
		picker.open()
		picker.cycle_finish(FinishLook.SUIT, 1)
		await picker.press_finish(FinishLook.SUIT)
		picker._sure_at -= 500
		await picker.press_finish(FinishLook.SUIT)
		if GameState.credits != 10 or not picker._note.text.contains("You have 10 CR"):
			steps.append("too poor")
		picker.close()
		picker.get_parent().remove_child(picker)
		picker.free()
		return "" if steps.is_empty() else "Wrong: %s." % ", ".join(steps))


## A first BUY press lapses: on moving focus, after about 5 s; and a second press under 0.4 s buys nothing.
func test_sure_lapses_and_a_double_tap_buys_nothing() -> String:
	return await _on_own_farm(func() -> String:
		var picker := PickerUI.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(picker)
		picker.open()
		var button: Button = picker._finish_buttons[FinishLook.TRACTOR]
		while picker.shown_finish(FinishLook.TRACTOR) != KNEE:
			picker.cycle_finish(FinishLook.TRACTOR, 1)
		var steps: Array[String] = []
		await picker.press_finish(FinishLook.TRACTOR)
		await picker.press_finish(FinishLook.TRACTOR)
		if GameState.credits != 20000 or not button.text.begins_with("SURE"):
			steps.append("a double tap bought, or disarmed")
		picker._sure_at -= 500
		picker.disarm_finish()
		if button.text.begins_with("SURE"):
			steps.append("moving focus clears SURE?")
		await picker.press_finish(FinishLook.TRACTOR)
		picker._sure_at -= PickerUI.SURE_LAPSE_MSEC + 100
		picker._process(0.0)
		if button.text.begins_with("SURE") or picker._note.text != "":
			steps.append("SURE? clears itself after about 5 s")
		await picker.press_finish(FinishLook.TRACTOR)
		picker._sure_at -= PickerUI.SURE_LAPSE_MSEC + 100
		await picker.press_finish(FinishLook.TRACTOR)
		if GameState.credits != 20000 or not button.text.begins_with("SURE"):
			steps.append("a late second press buys; it should ask again")
		# Focus moving off the button (to another row) clears it for real.
		picker._next_buttons[Loadout.HEAD].grab_focus()
		button.grab_focus()
		picker._next_buttons[Loadout.HEAD].grab_focus()
		if button.text.begins_with("SURE"):
			steps.append("focus on another row clears SURE?")
		picker.close()
		picker.get_parent().remove_child(picker)
		picker.free()
		return "" if steps.is_empty() else "Wrong: %s." % ", ".join(steps))


## Every finish at every text size: nothing leaves the screen, and a real pad reaches both rows.
func test_it_fits_at_the_largest_text_and_a_pad_buys() -> String:
	var sizes: Object = TextSize.new()
	for size: float in GameSettings.TEXT_SIZES:
		var problem: String = await sizes._on_a_farm(size, func(holder: Node) -> String:
			GameState.credits = 24000
			GameState.player_skill_xp[GameState.local_player_id] = { "calibration": GameState.xp_for_level(60) }
			var picker := PickerUI.new()
			holder.add_child(picker)
			picker.open()
			for i: int in FinishLook.ids_of(FinishLook.TRACTOR).size():
				picker.cycle_finish(FinishLook.TRACTOR, 1)
				picker.cycle_finish(FinishLook.SUIT, 1)
				await picker.press_finish(FinishLook.TRACTOR)
				await sizes._frames()
				for kind: StringName in FinishLook.KINDS:
					if picker._finish_lines[kind].get_line_count() > 2:
						return "The words of %s take more than two lines." % picker.shown_finish(kind)
				var out: String = sizes._outside(picker)
				if out != "":
					return "%s: %s" % [picker.shown_finish(FinishLook.TRACTOR), out]
			var pad: Object = PanelPad.new()
			for kind: StringName in FinishLook.KINDS:
				while picker.shown_finish(kind) != (KNEE if kind == FinishLook.TRACTOR else KNEE_SUIT):
					picker.cycle_finish(kind, 1)
				var button: Button = picker._finish_buttons[kind]
				picker._next_buttons[Loadout.HEAD].grab_focus()
				for i: int in 20:
					if pad._focus() == button or pad._focus() == picker._apply_button:
						break
					pad._pad(JOY_BUTTON_DPAD_DOWN)
				for i: int in 3:
					if pad._focus() != button and pad._focus() != picker._apply_button:
						pad._pad(JOY_BUTTON_DPAD_RIGHT)
				if pad._focus() != button:
					return "Down the panel a pad must reach the button of the %s, got %s." % [kind, pad._focus()]
				await sizes._frames()
				if not picker._scroll.get_global_rect().grow(1.0).encloses(button.get_global_rect()):
					return "The button of the %s must scroll into view: %s in %s." % [kind, button.get_global_rect(), picker._scroll.get_global_rect()]
				for i: int in 3:
					picker._sure_at -= 500
					pad._pad(JOY_BUTTON_A)
					await sizes._frames()
				if GameState.finish_worn(kind, GameState.local_player_id) != picker.shown_finish(kind) or pad._focus() != button:
					return "Three presses must buy and wear the %s's finish." % kind
			picker.close()
			return "")
		if problem != "":
			return "At %s: %s" % [size, problem]
	return ""


func _sync(session: Node) -> Node:
	var sync: Node = SyncScript.new()
	sync.start(session, session.commands.state)
	_syncs.append(sync)
	return sync


## Over a real connection: a guest buys from the farm's wallet, for itself, and all see it.
func test_a_guest_buys_and_everybody_sees_it() -> String:
	var clock: Array = [GameClock.elapsed_days, GameClock.seconds_per_day, GameClock.paused, SaveGame.farm_open]
	GameClock.elapsed_days = 2.25
	var ready: Array = []
	var host: Node = _host()
	_sync(host)
	host.commands.state.credits = 5000
	FarmCommands.guest = true
	var guests: Array[Node] = []
	for i: int in 2:
		var guest: Node = _session()
		_sync(guest).farm_ready.connect(func() -> void: ready.append(i))
		guest.join(LOCAL, host.port())
		guests.append(guest)
	var problem: String = "Both guests must get the farm."
	if _until(func() -> bool: return ready.size() == 2):
		problem = _guest_buys(host, guests[0], guests[1])
	problem = _finish(problem)
	for sync: Node in _syncs:
		sync.free()
	_syncs.clear()
	FarmCommands.guest = false
	GameClock.elapsed_days = clock[0]
	GameClock.seconds_per_day = clock[1]
	GameClock.paused = clock[2]
	SaveGame.farm_open = clock[3]
	return problem


func _answer(session: Node, action: StringName, arguments: Array) -> String:
	var answer: Array = _request(session, action, arguments)
	_until(func() -> bool: return not answer.is_empty())
	return "no answer" if answer.is_empty() else str(answer[0])


func _guest_buys(host: Node, first: Node, second: Node) -> String:
	var mine: String = first.commands.state.local_player_id
	var farm: Node = host.commands.state
	if _answer(first, &"wear_finish", [KNEE]) == "" or _answer(first, &"buy_finish", ["tractor_gold"]) == "":
		return "The host must refuse an unowned and an unknown finish."
	if _answer(first, &"buy_finish", [KNEE, "player_1"]) == "" or farm.credits != 5000:
		return "A request must not name another player."
	if _answer(first, &"buy_finish", [KNEE]) != "" or _answer(first, &"wear_finish", [KNEE]) != "" or farm.credits != 3200:
		return "The guest must buy and wear it, the wallet holds %d." % farm.credits
	if _answer(first, &"buy_finish", [KNEE]) == "" or farm.credits != 3200:
		return "It must not be sold twice."
	var seen: Callable = func() -> bool:
		_syncs[0].tick(Time.get_ticks_msec())
		return second.commands.state.finish_worn(FinishLook.TRACTOR, mine) == KNEE and first.commands.state.finish_worn(FinishLook.TRACTOR, mine) == KNEE
	if not _until(seen):
		return "Every screen must have the guest's finish."
	if farm.finish_worn(FinishLook.TRACTOR, "player_1") == KNEE or second.commands.state.credits != 3200:
		return "It is the guest's alone, and the wallet is everybody's."
	return ""
