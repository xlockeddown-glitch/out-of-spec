extends RefCounted

const Commands := preload("res://scripts/autoload/FarmCommands.gd")
const Farm := preload("res://scripts/autoload/GameState.gd")
const Network := preload("res://tests/test_claim_coop.gd")
const Talk := preload("res://tests/test_umbra_talk.gd")
const Sizes := preload("res://tests/test_text_size.gd")
const Pad := preload("res://tests/test_panel_pad.gd")
const IDS: Array[String] = ["marigold", "midnight_blue", "brick_red", "teal", "plum",
	"olive", "sky_blue", "rust", "rose", "cream", "slate"]


func _on_farm(body: Callable) -> String:
	var commands := Commands.new()
	var farm := Farm.new()
	farm.build_registry()
	commands.state = farm
	var problem: String = body.call(farm, commands, farm.local_player_id)
	commands.free()
	farm.free()
	return problem


func test_the_last_quest_opens_all_eleven_colors_for_free() -> String:
	return _on_farm(func(farm: Farm, commands: Commands, who: String) -> String:
		for stage: String in UmbraCase.ORDER:
			farm.umbra_state.stage = stage
			if stage == "dark":
				break
			var reason: Variant = commands.execute(who, &"set_poncho", [IDS[0]])
			if reason != "Ponchos are not available yet." or not farm.player_loadouts.is_empty():
				return "Early poncho at %s: %s" % [stage, reason]
		if UmbraPeople.PONCHOS.keys() != IDS:
			return "The order or saved ids changed."
		for i: int in UmbraPeople.MEMBERS.size():
			if UmbraPeople.MEMBERS[i].poncho != UmbraPeople.PONCHOS[IDS[i + 2]]:
				return "The wool does not match " + IDS[i + 2]
		farm.credits = 0
		var previous := ""
		for id: String in IDS:
			if Cosmetics.step_poncho(previous, 1) != id or Cosmetics.step_poncho(id, -1) != previous:
				return "Missed a color at " + id
			if commands.execute(who, &"set_poncho", [id]) != "" or farm.loadout_of(who).poncho != id:
				return "Could not put on " + id
			previous = id
		if commands.execute(who, &"set_poncho", ["invisible"]) == "" or farm.poncho() != previous:
			return "A bad id changed the poncho."
		if commands.execute(who, &"set_poncho", [""]) != "" or farm.poncho() != "" or farm.credits != 0:
			return "Taking it off must be free too."
		return "")


func test_save_old_save_and_bad_color() -> String:
	return _on_farm(func(farm: Farm, commands: Commands, who: String) -> String:
		farm.umbra_state.stage = "dark"
		if commands.execute(who, &"set_poncho", ["midnight_blue"]) != "":
			return "No poncho to save."
		var data: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		var entry: Dictionary = data.player_loadouts[who]
		var issue := farm.farm_from_dict(data.duplicate(true))
		if issue != "" or farm.poncho() != "midnight_blue":
			return "Lost a saved id: " + issue
		for bad: Variant in ["missing", 4, null]:
			entry.poncho = bad
			if "poncho" not in farm.farm_dict_problem(data):
				return "Accepted bad saved poncho %s." % [bad]
		entry.erase("poncho")
		issue = farm.farm_from_dict(data)
		return "" if issue == "" and farm.poncho() == "" else "An old entry kept a poncho: " + issue)


func test_loadout_changes_in_both_directions() -> String:
	return _on_farm(func(farm: Farm, commands: Commands, who: String) -> String:
		farm.umbra_state.stage = "dark"
		farm.credits = 100000
		farm.player_skill_xp[who] = {"calibration": farm.xp_for_level(50)}
		farm.shuttle_trips[who] = {"moon": BeltDepth.ZONE, "ends_at": GameClock.elapsed_days + 3.0, "expedition": true}
		farm._set_place(who, BeltDepth.ZONE, 0)
		var changes: Array = [
			[&"set_poncho", ["teal"]],
			[&"set_loadout", ["Fern", "0,0,0,0,0,0"]],
			[&"set_loadout", ["Fern", "1,1,1,1,1,1"]],
			[&"set_lab_coat_color", ["terra"]],
			[&"buy_zone_gear", ["suit_clip"]],
			[&"buy_finish", ["suit_redknee"]],
			[&"wear_finish", ["suit_redknee"]],
		]
		for change: Array in changes:
			var answer: Variant = commands.execute(who, change[0], change[1])
			if answer != "" or farm.poncho() != "teal":
				return "Lost the poncho at %s: %s." % [change, answer]
		var before: Dictionary = farm.player_loadouts[who].duplicate(true)
		before.erase("poncho")
		for id: String in ["plum", ""]:
			if commands.execute(who, &"set_poncho", [id]) != "":
				return "Could not change the poncho away from the farm."
			var after: Dictionary = farm.player_loadouts[who].duplicate(true)
			after.erase("poncho")
			if after != before:
				return "A poncho edit lost another choice."
		return "")


func test_guest_asks_host_and_late_joiner_sees_both() -> String:
	var net := Network.new()
	return net._play(func(farm: Node, guest: Node) -> String:
		var host: String = farm.local_player_id
		var who: String = guest.commands.state.local_player_id
		if net._ask(guest, &"set_poncho", ["olive"]) == "":
			return "A guest got a poncho early."
		farm.umbra_state.stage = "dark"
		farm.umbra_changed.emit()
		if net._ask(net._host_end, &"set_poncho", ["olive"]) != "":
			return "The host could not choose."
		farm._walkers().riding[who] = farm.rover_for(host)
		var answer: Variant = net._ask(guest, &"set_poncho", ["olive"])
		farm._walkers().riding.erase(who)
		if answer != "" or farm.poncho(who) != "olive":
			return "The guest could not match the host while riding: %s." % [answer]
		var got: Array = []
		var forge := func() -> void: got.append(await guest._ask(&"set_poncho", ["slate", host]))
		forge.call()
		if not net._both(func() -> bool: return not got.is_empty()) or got[0] == "" or farm.poncho(host) != "olive":
			return "The guest could name the host."
		if net._ask(guest, &"set_poncho", ["rust"]) != "":
			return "The guest could not change colors."
		net._now += 1000000
		net._host_sync.tick(net._now)
		if not net._both(func() -> bool: return guest.commands.state.poncho(who) == "rust"):
			return "The guest never saw the change."
		var late: Node = net._join()
		if late == null or late.commands.state.poncho(who) != "rust" or late.commands.state.poncho(host) != "olive":
			return "A late arrival lost a color."
		return "")


func test_hester_points_to_the_picker_only_after_dark() -> String:
	return _on_farm(func(farm: Farm, _commands: Commands, who: String) -> String:
		var talk := Talk.new()
		for stage: String in ["sided", "dark"]:
			talk._at_stage(farm, stage)
			var lines := " ".join(talk._said(farm, "hester", who)).to_upper()
			if (PickerUI.TITLE in lines) != (stage == "dark"):
				return "Wrong picker hint at " + stage
		return "")


func test_fitted_parts_and_restoring_the_underlayers() -> String:
	var model := WalkerModel.new()
	var problem := _outfits(model)
	model.free()
	return problem


func _outfits(model: WalkerModel) -> String:
	model.set_coat_color("amber")
	model.set_poncho("plum")
	for head: Dictionary in Loadout.PARTS[Loadout.HEAD]:
		for top: Dictionary in Loadout.PARTS[Loadout.UPPER]:
			model.set_loadout({Loadout.HEAD: head.id, Loadout.UPPER: top.id})
			if model._coat_root.visible or not model._pack.visible:
				return "The coat or pack is on the wrong layer."
			for piece: MeshInstance3D in model._dressing:
				if piece.visible != (piece.get_parent() in [model._head, model._pack]):
					return "Wrong visibility for " + piece.name
	model.set_loadout({Loadout.UPPER: &"calibration_lab_coat"})
	model.set_coat_color("teal")
	model.set_poncho("rose")
	if model._poncho_parts.size() != 5:
		return "Expected two shoulders, the back and both cuts of the front."
	for part: MeshInstance3D in model._poncho_parts:
		var wool := false
		for surface: int in part.mesh.get_surface_count():
			var dye := part.get_surface_override_material(surface) as StandardMaterial3D
			if part.mesh.surface_get_material(surface).resource_name == "FFFFFF":
				wool = dye != null and dye.albedo_color == UmbraPeople.PONCHOS.rose
			elif part.mesh.surface_get_material(surface).resource_name != "B3B3B3" and dye != null:
				return "The stitches or badge took the wool dye."
		if not wool:
			return "No dyed wool on " + part.name
	for side: int in 2:
		if model._poncho_parts[side + 3].get_parent() != model._arms[side]:
			return "A shoulder did not lift with the arm."
		model.pose_leg(side, 0.5, 0.0)
		if model._poncho_parts[0].get_blend_shape_value(side) <= 0.0:
			return "The hem caught a knee."
		model.pose_leg(side, -0.5, 0.0)
		if model._poncho_parts[2].get_blend_shape_value(side) <= 0.0:
			return "The back caught a boot."
		model.pose_leg(side, 0.0, 0.0)
	for seated: bool in [true, false]:
		model.set_seated(seated)
		if model._poncho_parts[0].visible == seated or model._poncho_parts[1].visible != seated:
			return "Wrong front over the lap."
	var hidden: Array[Node3D] = [model._coat_root]
	hidden.append_array(model._under_poncho)
	hidden.append_array(model._coat_sleeves)
	hidden.append_array(model._dressing)
	for piece: Node3D in hidden:
		if piece.visible:
			return "Still showing " + piece.name
	model.set_poncho("")
	for piece: Node3D in hidden:
		if not piece.visible:
			return "Did not restore " + piece.name
	return "" if model.find_children("Poncho*", "MeshInstance3D", true, false).is_empty() else "Left wool behind."


func test_driven_and_stood_on_rides() -> String:
	var who: String = "rider"
	var model := WalkerModel.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(model)
	var rolling: Dictionary = CoopWalkers.rolling.duplicate()
	var last: Dictionary = CoopWalkers.last_ride.duplicate()
	var problem := _rides(model, who)
	CoopWalkers.rolling.assign(rolling)
	CoopWalkers.last_ride.assign(last)
	CoopWalkers.bike_nodes.erase(who)
	model.free()
	return problem


## Mounts (or steps off with ""), then runs one frame of the ride pose.
func _mount(model: WalkerModel, who: String, kind: String, speed: float = 0.0) -> void:
	if kind == "":
		CoopWalkers.rolling.erase(who)
	else:
		CoopWalkers.rolling[who] = kind
		CoopWalkers.last_ride[who] = kind
	model.speed_mps = speed
	model.show_gear(who)
	if kind != "":
		model._motion.ride(model, kind, 0.1)


## A driver keeps the long front, drawn up and lifted over both thighs. Standing, it hangs.
func _worn(model: WalkerModel, driving: bool) -> bool:
	var front: MeshInstance3D = model._poncho_parts[0]
	if not front.visible or model._poncho_parts[1].visible or (front.scale.y < 1.0) != driving:
		return false
	for side: int in 2:
		var fold: float = front.get_blend_shape_value(side)
		# A full fold in the mine cart buries the badge.
		if driving and (fold < 0.2 or fold > WalkerModel.CART_FOLD + 0.01 if model._in_cart() else fold < 0.5):
			return false
	var at: Vector3 = OperatorArt.at("poncho_front")
	var collar: Vector3 = Vector3(0.0, WalkerModel.COLLAR_M - at.y, 0.0)
	var hung: Transform3D = Transform3D(Basis.IDENTITY, at + model._upper_from_ground())
	# The collar stays where it hangs. Only the hem below it draws up.
	if not (front.transform * collar).is_equal_approx(hung * collar):
		return false
	var hem: Vector3 = Vector3(0.0, front.mesh.get_aabb().position.y, 0.0)
	var drawn_up: float = (front.transform * hem).y - (hung * hem).y
	return drawn_up > 0.01 if driving else is_zero_approx(drawn_up)


func _rides(model: WalkerModel, who: String) -> String:
	# Put on while already mounted, then recolored and taken off and put on again.
	_mount(model, who, FirstWheels.ATV)
	for id: String in ["teal", "rose", "", "plum"]:
		model.set_poncho(id)
		model._motion.ride(model, FirstWheels.ATV, 0.1)
		if id != "" and not _worn(model, true):
			return "Wrong drape after changing to %s on the ATV." % id
	for kind: String in WalkerMotion.SAT_ON:
		_mount(model, who, kind)
		if not _worn(model, true):
			return "The cloth is not over the lap on the " + kind
		# The mine cart has a tub around the driver, and the hem must stop above its rim.
		var short: bool = is_equal_approx(model._poncho_parts[0].scale.y, WalkerModel.CART_HEM)
		if short != (kind == FirstWheels.MINE_CART):
			return "The front has the wrong length on the " + kind
		_mount(model, who, "")
		if not _worn(model, false) or model._poncho_parts[0].get_blend_shape_value(0) != 0.0:
			return "The driving drape stayed after the " + kind
	for kind: String in [FirstWheels.SCOOTER, FirstWheels.BOARD, FirstWheels.ELECTRIC, FirstWheels.TRAIL]:
		# Straight from a sat-on ride to a stood-on one and back.
		_mount(model, who, FirstWheels.MOTORCYCLE)
		_mount(model, who, kind)
		if not _worn(model, false):
			return "Still drawn up while standing on the " + kind
		_mount(model, who, FirstWheels.ATV)
		if not _worn(model, true):
			return "No driving drape from the %s to the ATV." % kind
	for kind: String in [FirstWheels.SCOOTER, FirstWheels.BOARD]:
		_mount(model, who, "")
		_mount(model, who, kind, 3.0)
		if model._legs[1].rotation.x >= 0.0 or model._poncho_parts[2].get_blend_shape_value(1) <= 0.1:
			return "The back caught the kick on the " + kind
		_mount(model, who, "")
		if model._poncho_parts[2].get_blend_shape_value(1) != 0.0:
			return "The kick fold stayed after the " + kind
	return ""


func test_picker_reaches_the_row_and_applies_at_both_sizes() -> String:
	var sizes := Sizes.new()
	var root: Window = sizes._tree().root
	var before := root.content_scale_size
	var issue: String = await sizes._on_a_farm(1.0, func(holder: Node) -> String:
		var who: String = GameState.local_player_id
		GameState.player_loadouts.clear()
		GameState.player_skill_xp[who] = {"calibration": GameState.xp_for_level(50)}
		GameState.umbra_state.stage = "sided"
		var picker := PickerUI.new()
		holder.add_child(picker)
		picker.open()
		if picker._poncho_row.visible or not picker._coat_row.visible:
			return "The poncho followed the coat unlock."
		GameState.umbra_state.stage = "dark"
		GameState.umbra_changed.emit()
		if not picker._poncho_row.visible:
			return "The open picker missed the unlock."
		picker.close()
		picker.open()
		for text: float in GameSettings.TEXT_SIZES:
			GameSettings.set_text_size(text)
			for dim: Vector2i in [Vector2i(1280, 720), Vector2i(844, 390)]:
				root.content_scale_size = GameSettings.units_for(dim)
				await sizes._frames(6)
				var problem := await _step(picker, sizes)
				if problem != "":
					return "%s at text %s: %s" % [dim, text, problem]
		picker.cycle_poncho(-1)
		if await picker.apply() != "" or picker.visible or GameState.poncho() != "slate":
			return "Apply lost the last color."
		return "")
	root.content_scale_size = before
	return issue


func _step(picker: PickerUI, sizes: Sizes) -> String:
	var pad := Pad.new()
	var next := picker._poncho_row.get_node("Next_poncho") as Button
	var prev := picker._poncho_row.get_node("Prev_poncho") as Button
	if not picker._poncho_row.is_visible_in_tree() or picker._poncho_label.text != "None":
		return "The unlocked row should start at None."
	picker._coat_row.get_node("Next_coat_color").grab_focus()
	await sizes._frames()
	pad._pad(JOY_BUTTON_DPAD_DOWN)
	await sizes._frames()
	if not next.has_focus():
		return "A pad could not move down to the next color."
	var outside := sizes._outside(picker)
	if outside != "":
		return outside
	for row: HBoxContainer in [picker._coat_row, picker._poncho_row]:
		if not picker._scroll.get_global_rect().grow(1).encloses(row.get_global_rect()):
			return "Row outside the visible list: " + row.name
	var key := InputEventKey.new()
	key.keycode = KEY_ENTER
	key.physical_keycode = KEY_ENTER
	await sizes._press(key)
	var model := picker._preview.walker_model()
	if model.poncho() != "marigold" or picker._poncho_label.text != "Marigold" or picker._poncho_chip.color != UmbraPeople.PONCHOS.marigold:
		return "Enter did not change the chip, name and preview together."
	pad._pad(JOY_BUTTON_A)
	await sizes._frames()
	if model.poncho() != "midnight_blue" or picker._poncho_label.text != "Midnight blue" or GameState.poncho() != "":
		return "The pad should preview the next color without saving."
	pad._pad(JOY_BUTTON_DPAD_LEFT)
	await sizes._frames()
	if not prev.has_focus():
		return "Could not reach the previous button. Focus is on %s." % pad._focus()
	pad._pad(JOY_BUTTON_A)
	if model.poncho() != "marigold":
		return "The previous button skipped a color."
	var point := prev.get_global_rect().get_center()
	for pressed: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.position = point
		click.global_position = point
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		picker.get_viewport().push_input(click, true)
	if model.poncho() != "":
		return "Click did not take the poncho off."
	for button: Button in [next, prev]:
		for pressed: bool in [true, false]:
			var tap := InputEventScreenTouch.new()
			tap.position = button.get_viewport().get_final_transform() * button.get_global_rect().get_center()
			tap.pressed = pressed
			Input.parse_input_event(tap)
			await sizes._frames()
		if model.poncho() != ("marigold" if button == next else ""):
			return "A tap missed " + button.name
	return ""
