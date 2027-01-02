extends RefCounted
## The Long List's page LOTS, the card with the moon's name, and the moon as the farm draws it.

const StateHelper: GDScript = preload("res://tests/test_planboard_kestrel_ui.gd")
const TextSize: GDScript = preload("res://tests/test_text_size.gd")
const ME: String = "player_1"
const SIGNED: Dictionary = { "jar": 0, "rock": "potato", "name": "Crumb", "by": ME, "signed_day": 62, "arrives_day": 65 }


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(count: int = 2) -> void:
	for i: int in count:
		await _tree().process_frame


## Turns `list` to the page and gives it.
func _turn(list: LongListUI) -> LotsPage:
	list.turn_to(1 + list._pages.find_custom(func(page: LongListPage) -> bool: return page is LotsPage))
	return list._pages[list.page - 1]


## Runs `body(page, list)` with the page open on a licensed farm with 100,000 CR and `moon`.
func _open(moon: Dictionary, body: Callable) -> String:
	var held: bool = RoverController.input_blocked
	RoverController.input_blocked = false
	var holder := CanvasLayer.new()
	_tree().root.add_child(holder)
	var problem: String = await StateHelper.new()._with_state(func() -> String:
		GameState.credits = 100000
		GameState.shuttle_licensed = true
		GameState.own_moon = moon
		GameClock.elapsed_days = 61.3
		var list := LongListUI.new()
		holder.add_child(list)
		list.open()
		var page: LotsPage = _turn(list)
		await _frames()
		return await body.call(page, list))
	holder.free()
	RoverController.input_blocked = held
	return problem


func _focus() -> Control:
	return _tree().root.gui_get_focus_owner()


func test_the_page_is_there_once_the_farm_can_fly() -> String:
	return await _open({}, func(page: LotsPage, list: LongListUI) -> String:
		# Other pages may stand beside this one: only its own tab counts here.
		var tab := list._tabs.get_child(list.page) as Button
		if not page.visible or list._yard.visible or not tab.is_visible_in_tree():
			return "The tab shows the page and puts the yard away."
		list.close()
		if page.is_visible_in_tree() or page._turntable.get_child_count() > 0 or RoverController.input_blocked:
			return "Closing the list closes the page."
		GameState.shuttle_licensed = false
		list.open()
		if page.visible or tab.visible or not list._yard.visible:
			return "Without the license the list opens on the yard, and LOTS has no tab."
		GameState.own_moon = SIGNED
		list._refresh_tabs()
		return "" if tab.is_visible_in_tree() else "A farm that has its moon always has the page.")


func test_coins_go_in_and_out() -> String:
	return await _open({}, func(page: LotsPage, list: LongListUI) -> String:
		if not page._out.disabled or page._in.disabled or page._sign_box.visible or page._fill.visible:
			return "An empty jar: only PUT IN."
		page._in.grab_focus()
		for i: int in 3:
			page._in.pressed.emit()
			await _frames()
		if GameState.own_moon != { "jar": 3000 } or GameState.credits != 97000 or not page._jar_text.text.contains("3000") or not list._funds.text.contains("97"):
			return "Three coins: %s, '%s', '%s'." % [GameState.own_moon, page._jar_text.text, list._funds.text]
		if page._jar.find_children("Coin*", "", false, false).size() != 3 or not is_equal_approx(page._fill.anchor_right, 3000.0 / OwnMoon.price()):
			return "Three coins in the glass, and the bar as far."
		if _focus() != page._in:
			return "The pad stays on PUT IN."
		GameState.credits = 400
		GameState.credits_changed.emit(400)
		if not page._in.disabled or _focus() == page._out or not _focus() in page._rows.values():
			return "Too poor for a coin: the pad goes to a rock and not to TAKE OUT, is on %s." % _focus()
		page._out.pressed.emit()
		await _frames()
		return "" if GameState.own_moon == { "jar": 2000 } and GameState.credits == 1400 else "And one out: %s." % GameState.own_moon)


func test_the_last_coin_brings_the_name_and_two_presses_sign() -> String:
	return await _open({ "jar": OwnMoon.price() - 1000 }, func(page: LotsPage, list: LongListUI) -> String:
		page._in.grab_focus()
		page._in.pressed.emit()
		await _frames()
		if not page._sign_box.visible or _focus() != page._name or not page._sign.disabled:
			return "Full: the name comes next, and nothing to sign without one. On %s." % _focus()
		page.pick("thimble")
		page._name.text = "Crumb"
		page._name.text_changed.emit("Crumb")
		if not page._rows["thimble"].text.contains("on the stand") or page._rows["snowball"].text.contains("on the stand"):
			return "The list says which one is on the stand."
		if page._sign.disabled or page._plate.text != "Crumb":
			return "The plate under the rock takes the name as it is typed: '%s'." % page._plate.text
		page._sign.grab_focus()
		page._sign.pressed.emit()
		if OwnMoon.is_signed(GameState.own_moon) or not page._sign.text.contains("AGAIN") or not page._jar_note.text.contains("Crumb"):
			return "The first press only says what the second does: '%s', '%s'." % [page._sign.text, page._jar_note.text]
		list.step_back()
		if not list.visible or page._armed or page._sign.text.contains("AGAIN"):
			return "BACK takes the question back and stays."
		page._sign.pressed.emit()
		page.pick("snowball")
		if page._armed:
			return "So does another rock."
		page._sign.pressed.emit()
		page._name.text_changed.emit("Crumb")
		if page._armed:
			return "And another name."
		page.pick("thimble")
		page._sign.pressed.emit()
		page._sign.pressed.emit()
		await _frames()
		if str(GameState.own_moon.get("rock", "")) != "thimble" or GameState.own_moon["name"] != "Crumb":
			return "The second press signs for what is on the stand: %s." % GameState.own_moon
		if page._shop.visible or not page._deed.visible or page._deed_lines["name"].text != "Crumb" or not page._stamp.visible or page._jar_at.visible:
			return "Then there is a bill of sale with a stamp, and no jar."
		if _focus() != list._close_button:
			return "The pad goes to BACK, is on %s." % _focus()
		return "")


func test_a_guest_waits_for_the_host_to_sign() -> String:
	return await _open({ "jar": OwnMoon.price() }, func(page: LotsPage, _list: LongListUI) -> String:
		GameState.local_player_id = "player_2"
		page._refresh()
		if page._sign_box.visible or page._jar_note.text != OwnMoon.line("wait_host"):
			return "A guest sees who the page waits for: '%s'." % page._jar_note.text
		page._out.grab_focus()
		GameState.sign_moon("potato", "Crumb", ME)
		await _frames()
		if not page._deed.visible or not page._deed_lines["by"].text.contains("62") or _focus() == null or not _focus().is_visible_in_tree():
			return "And sees the host sign: '%s', the pad on %s." % [page._deed_lines["by"].text, _focus()]
		return "")


func test_the_pads_keys_type_the_name() -> String:
	return await _open({ "jar": OwnMoon.price() }, func(page: LotsPage, _list: LongListUI) -> String:
		page._keys.pressed.emit()
		if not page._keyboard.visible or page._keyboard.size != page.get_viewport_rect().size:
			return "KEYS opens the keyboard over the whole screen: %s." % page._keyboard.size
		for key: String in ["o", "r", "t"]:
			page._keyboard.press_key(key)
		page._keyboard.finish()
		if page._name.text != "ort" or page._plate.text != "ort" or _focus() != page._name:
			return "What it types is the name: '%s'." % page._name.text
		page._keys.pressed.emit()
		GameState.own_moon = SIGNED
		GameState.own_moon_changed.emit()
		return "" if not page._keyboard.visible else "Signed, the keys go away.")


## The bill of sale has a line more once there is a flag up there, also while it is open.
func test_the_bill_of_sale_tells_the_first_landing() -> String:
	return await _open(SIGNED, func(page: LotsPage, _list: LongListUI) -> String:
		if page._deed_lines["landing"].visible:
			return "Nobody has been there yet."
		GameState.own_moon = SIGNED.merged({ "first_landing": { "day": 66, "who": ["Ada"] } })
		GameState.own_moon_changed.emit()
		if not page._deed_lines["landing"].visible or not page._deed_lines["landing"].text.contains("66"):
			return "The day of the first landing: '%s'." % page._deed_lines["landing"].text
		return "")


func test_the_clock_stays_off_lot_titles_on_a_phone() -> String:
	var phone := preload("res://tests/test_phone_readable.gd").new()
	return await phone._on_a_phone(func(zoom: PhoneZoom) -> String:
		var root := _tree().root
		var hud: FieldPhoneHUD = phone.HudScene.instantiate()
		var offered: Node = GameSettings.bus().offer_phone
		GameSettings.bus().offer_phone = hud
		root.add_child(hud)
		hud.set_clock("DAY 2  09:30")
		var clock: Control = hud.get_node("Bezel/Screen/Content/HeaderCard")
		var why := await _open({}, func(_page: LotsPage, list: LongListUI) -> String:
			var bar := list._funds.get_parent().get_parent() as Control
			return await _check_title(zoom, clock, bar, list._close_button))
		if why == "":
			var lot := SideCase.rules("west_lot") as SideCase.LotQuest
			var page := SideCardUI.new()
			page.quest = lot.id
			page.describe = lot.card.bind(false)
			root.add_child(page)
			why = await _check_title(zoom, clock, page._shell.header.get_parent() as Control, page._close)
			page.free()
		GameSettings.bus().offer_phone = offered
		hud.free()
		return why)


func _check_title(zoom: PhoneZoom, clock: Control, bar: Control, key: Button) -> String:
	await _frames(3)
	zoom._process(PhoneZoom.LOOK_EVERY)
	await _frames(3)
	var stretch := _tree().root.get_stretch_transform()
	var title := stretch * bar.get_global_rect()
	var card := stretch * clock.get_global_rect()
	if not clock.is_visible_in_tree() or not card.has_area() or not title.has_area():
		return "Missing the title bar or the clock card."
	if title.end.x > card.position.x or title.position.x < 0.0:
		return "The lot title does not fit beside the clock: %s and %s." % [title, card]
	if zoom._keys.visible and zoom._keys.get_global_rect().end.x > clock.get_global_rect().position.x:
		return "The page keys overlap the phone."
	var tall: float = (stretch * key.get_global_rect()).size.y
	return "" if tall + 0.5 >= PhoneZoom.KEY else "The close key is %.0f px." % tall


func test_the_page_fits_at_each_text_size() -> String:
	var problems: PackedStringArray = []
	for size: float in GameSettings.TEXT_SIZES:
		var said: String = await TextSize.new()._on_a_farm(size, func(holder: Node) -> String:
			GameState.shuttle_licensed = true
			GameState.credits = 1234567
			var out: PackedStringArray = []
			var there: Dictionary = SIGNED.merged({ "arrives_day": 1, "name": "WWWWWWWWWWWWWWWW", "first_landing": { "day": 3, "who": ["Ada"] } }, true)
			for moon: Dictionary in [{ "jar": 24000 }, { "jar": OwnMoon.price() }, SIGNED, there]:
				GameState.own_moon = moon
				var list := LongListUI.new()
				holder.add_child(list)
				list.open()
				var page: LotsPage = _turn(list)
				page._name.text = "WWWWWWWWWWWWWWWW"
				if page._sign_box.visible:
					page._on_sign()
				await _frames(3)
				var problem: String = TextSize.new()._outside(list)
				if problem != "":
					out.append("%s at %s: %s" % [moon, size, problem])
				list.free()
			return "\n".join(out))
		if said != "":
			problems.append(said)
	return "\n".join(problems)


# --- On the farm -------------------------------------------------------------------

## Runs `body(view, camera)` with the farm's moon drawn, seen by a camera like the farm's, on day 65.
func _drawn(moon: Dictionary, body: Callable) -> String:
	var calm: bool = GameSettings.reduced_effects()
	var problem: String = await StateHelper.new()._with_state(func() -> String:
		GameState.own_moon = moon
		GameState.structures = {}
		GameState.stone_pieces = {} as Dictionary[Vector2i, int]
		GameState.player_places.clear()
		GameState.local_player_id = ME
		GameClock.elapsed_days = GameClock.elapsed_at_hour(65, 9.0)
		var world := Node3D.new()
		_tree().root.add_child(world)
		var camera := Camera3D.new()
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = 22.0
		camera.rotation_degrees = Vector3(-35.264, 45.0, 0.0)
		world.add_child(camera)
		camera.position = camera.basis.z * 40.0
		camera.current = true
		OwnMoonView._shown.clear()
		var view := OwnMoonView.new()
		world.add_child(view)
		var said: String = await body.call(view, camera)
		world.free()
		return said)
	GameSettings.set_reduced_effects(calm)
	return problem


func test_a_farm_without_one_draws_nothing() -> String:
	return await _drawn({ "jar": 24000 }, func(view: OwnMoonView, _camera: Camera3D) -> String:
		if view.get_child_count() != 0:
			return "A jar is nothing to look at on the farm."
		GameState.own_moon = SIGNED
		GameState.own_moon_changed.emit()
		return "" if view._post != null and view._moon != null else "Signed and there, it is drawn.")


func test_an_empty_hook_until_it_comes() -> String:
	return await _drawn(SIGNED.merged({ "arrives_day": 66 }, true), func(view: OwnMoonView, _camera: Camera3D) -> String:
		var heard: Array[String] = []
		view.said.connect(func(text: String) -> void: heard.append(text))
		view._press.clicked.emit()
		if view._moon != null or view._small != null or heard.size() != 1 or not heard[0].contains("Crumb") or not heard[0].contains("66"):
			return "On its way: a post with nothing on it, and it says for whom: %s." % [heard]
		GameClock.elapsed_days = 65.0  # 06:00 on day 66
		view._process(0.1)
		view._press.clicked.emit()
		if view._moon == null or view._small == null or not heard[1].contains("Crumb") or not heard[1].contains("day 62") or heard[1].contains("["):
			return "The morning it comes it is on the post: %s." % [heard]
		return "")


func test_it_goes_over_with_its_shadow_and_nothing_solid() -> String:
	return await _drawn(SIGNED, func(view: OwnMoonView, camera: Camera3D) -> String:
		var problems: PackedStringArray = []
		if not view._moon.find_children("*", "CollisionObject3D", true, false).is_empty():
			problems.append("The rock must stop nobody and block no link.")
		for part: Node in view._moon.find_children("*", "GeometryInstance3D", true, false):
			if (part as GeometryInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				problems.append("%s throws a real shadow." % part.name)
		for hour: float in [7.5, 9.5, 11.5, 19.0, 21.0, 23.0]:
			var at: float = GameClock.elapsed_at_hour(66 if hour > 12.0 else 65, hour)
			view.show_at(at)
			var ground: Vector2 = OwnMoon.ground_at(OwnMoon.pass_share(SIGNED, at))
			if not view._moon.visible or not view._shadow.visible or not Vector2(view._moon.position.x, view._moon.position.z).is_equal_approx(ground) \
					or not Vector2(view._shadow.position.x, view._shadow.position.z).is_equal_approx(ground):
				problems.append("%s: it is where the clock says, over its own shadow." % hour)
			# In front of the camera wherever in the picture it is, so it is never cut.
			for corner: Vector2 in [Vector2(-1.0, -1.0), Vector2(1.0, 1.0)]:
				var away: Vector3 = Vector3(ground.x, 0.0, ground.y) + (camera.basis.x * corner.x * 18.0) + Vector3(-1.0, 0.0, -1.0).normalized() * corner.y * 12.0
				camera.position = away + camera.basis.z * 40.0
				var ahead: float = (camera.global_transform.affine_inverse() * view._moon.global_position).z
				if -ahead - OwnMoonView.ACROSS_M * 0.5 < camera.near:
					problems.append("%s: the camera cuts it, %f m." % [hour, -ahead])
		for hour: float in [6.2, 13.0, 18.0, 0.5]:
			view.show_at(GameClock.elapsed_at_hour(66, hour))
			if view._moon.visible or view._shadow.visible:
				problems.append("%s: it isn't up." % hour)
		GameState.player_places[ME] = [ZonePresence.DOME, 0]
		view.show_at(GameClock.elapsed_at_hour(66, 21.0))
		if view._moon.visible:
			problems.append("Somebody who isn't on the farm doesn't see it.")
		return "\n".join(problems))


func test_the_tug_brings_it_and_lets_go_over_the_plot() -> String:
	return await _drawn(SIGNED, func(view: OwnMoonView, _camera: Camera3D) -> String:
		view.show_at(GameClock.elapsed_at_hour(65, 9.0))
		if not view._tug.visible or not view._rope.visible or view._tug.position.length() < OwnMoonView.ACROSS_M * 0.5 + 1.0:
			return "Behind the tug, on a rope."
		var ahead := Vector3(OwnMoon.ground_at(0.45).x - OwnMoon.ground_at(0.4).x, 0.0, OwnMoon.ground_at(0.45).y - OwnMoon.ground_at(0.4).y)
		if view._tug.position.dot(ahead) <= 0.0 or (-view._tug.basis.z).dot(ahead.normalized()) < 0.95:
			return "The tug is in front and looks where it goes."
		view.show_at(GameClock.elapsed_at_hour(65, 9.7))
		if not view._tug.visible or view._rope.visible:
			return "Over the plot it lets go."
		var near: float = view._tug.position.length()
		view.show_at(GameClock.elapsed_at_hour(65, 9.9))
		if view._tug.position.length() <= near:
			return "And goes."
		view.show_at(GameClock.elapsed_at_hour(65, 10.5))
		if view._tug.visible or not view._moon.visible:
			return "Then the rock goes on alone."
		view.show_at(GameClock.elapsed_at_hour(65, 20.0))
		return "" if not view._tug.visible and view._moon.visible else "No tug at night.")


func test_reduced_effects_hang_it_still() -> String:
	return await _drawn(SIGNED, func(view: OwnMoonView, _camera: Camera3D) -> String:
		GameSettings.set_reduced_effects(true)
		var seen: Array[Transform3D] = []
		for hour: float in [19.0, 21.0, 23.0]:
			view._process(0.5)
			view.show_at(GameClock.elapsed_at_hour(66, hour))
			seen.append(view._moon.transform * view._turning.transform)
		if not seen[0].is_equal_approx(seen[1]) or not seen[1].is_equal_approx(seen[2]) or not view._moon.visible:
			return "It must not move at all: %s." % [seen]
		view.show_at(GameClock.elapsed_at_hour(65, 9.0))
		return "" if not view._tug.visible else "And no tug rushes about.")


## Its name comes up the first time it is in the picture, and once.
func test_the_card_comes_once_when_it_is_first_seen() -> String:
	return await _drawn(SIGNED, func(view: OwnMoonView, camera: Camera3D) -> String:
		var times: Array[int] = [0]
		view.seen.connect(func(_record: Dictionary) -> void: times[0] += 1)
		OwnMoonView._shown.clear()
		view.show_at(GameClock.elapsed_at_hour(65, 7.1))
		if times[0] != 0:
			return "Far off at the edge of the land is not seen."
		view.show_at(GameClock.elapsed_at_hour(65, 9.5))
		view.show_at(GameClock.elapsed_at_hour(65, 9.6))
		if times[0] != 1:
			return "Once, not %d times." % times[0]
		OwnMoonView._shown.clear()
		GameClock.elapsed_days = GameClock.elapsed_at_hour(70, 21.0)
		view.show_at(GameClock.elapsed_days)
		if times[0] != 1:
			return "A moon that has been there for days is no news."
		var card := OwnMoonCard.new()
		_tree().root.add_child(card)
		card.show_for(SIGNED)
		var problem: String = ""
		if not card.visible or card._name.text != "CRUMB" or not card._under.text.contains("62") or card.mouse_filter != Control.MOUSE_FILTER_IGNORE:
			problem = "The card has its name and who signed: '%s', '%s'." % [card._name.text, card._under.text]
		card._process(OwnMoonCard.HOLD_S + 5.0)
		if card.visible:
			problem = "And goes by itself."
		card.free()
		return problem)


## The post: free ground on every farm, out of the terminal's reach, and out of the way of what is built.
func test_the_post_stands_free() -> String:
	var cell: Vector2i = Terrain.cell_at(OwnMoonView.POST_AT)
	if OwnMoonView.POST_AT.distance_to(Shuttle.TERMINAL_AT) <= Shuttle.REACH_M:
		return "The terminal would answer the same key."
	for world_seed: int in [7, 357, 991, 424242]:
		if Structures.bare_ground_problem(cell, world_seed) != "" or not LandingDressing.clear(Vector4(OwnMoonView.POST_AT.x, OwnMoonView.POST_AT.y, 0.6, 0.6)):
			return "Seed %d: something is there: %s" % [world_seed, Structures.bare_ground_problem(cell, world_seed)]
	return await _drawn(SIGNED, func(view: OwnMoonView, _camera: Camera3D) -> String:
		if not view._post.visible or not view._press.enabled:
			return "It stands."
		GameState.structures = { cell: { "kind": "fence", "rot": 0, "by": "" } }
		GameState.structures_changed.emit()
		if view._post.visible or view._press.enabled:
			return "Somebody has built there: it makes way."
		GameState.structures = {}
		GameState.structures_changed.emit()
		return "" if view._post.visible else "And comes back.")


func test_each_small_rock_is_whole() -> String:
	var problems: PackedStringArray = []
	for id: String in OwnMoon.rocks():
		var mesh: ArrayMesh = OwnMoonModel.rock_mesh(id)
		if mesh == null or mesh.get_surface_count() != 1 or mesh.surface_get_primitive_type(0) != Mesh.PRIMITIVE_TRIANGLES:
			return "%s needs one triangle surface." % id
		var arrays: Array = mesh.surface_get_arrays(0)
		for slot: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_INDEX]:
			if arrays[slot] == null or arrays[slot].is_empty():
				return "%s is missing array %d." % [id, slot]
		var count: int = arrays[Mesh.ARRAY_VERTEX].size()
		if arrays[Mesh.ARRAY_NORMAL].size() != count or arrays[Mesh.ARRAY_COLOR].size() != count or arrays[Mesh.ARRAY_INDEX].size() != 4032 * 3:
			return "%s has %d vertices, %d normals, %d colors, %d indices." % [id, count, arrays[Mesh.ARRAY_NORMAL].size(), arrays[Mesh.ARRAY_COLOR].size(), arrays[Mesh.ARRAY_INDEX].size()]
		var box: AABB = mesh.get_aabb()
		if box.size.x < 1.6 or box.size[box.get_longest_axis_index()] > 2.01 or box.size.y < 0.7:
			problems.append("%s is %s across, not about 2." % [id, box.size])
		for normal: Vector3 in arrays[Mesh.ARRAY_NORMAL]:
			if not is_equal_approx(normal.length(), 1.0):
				problems.append("%s has a normal of %s." % [id, normal])
				break
		# Its outside is what is drawn: Godot draws a triangle whose corners go clockwise.
		var faces: PackedVector3Array = mesh.get_faces()
		if faces.is_empty() or faces.size() % 3 != 0:
			return "%s has %d face corners." % [id, faces.size()]
		var inside_out: int = 0
		for i: int in range(0, faces.size(), 3):
			if (faces[i + 1] - faces[i]).cross(faces[i + 2] - faces[i]).dot(faces[i]) > 0.0:
				inside_out += 1
		if inside_out * 3 > faces.size() / 10.0:
			problems.append("%s: %d of %d triangles show their inside." % [id, inside_out, faces.size() / 3.0])
	return "\n".join(problems)


func test_rock_instances_share_only_the_right_mesh() -> String:
	var kept: Dictionary[String, ArrayMesh] = OwnMoonModel._meshes
	var stone: StandardMaterial3D = OwnMoonModel._stone
	OwnMoonModel._stone = null
	var problem: String = ""
	for order: Array in [["snowball", "potato", "thimble"], ["thimble", "snowball", "potato"]]:
		OwnMoonModel._meshes = {}
		problem = _rock_order(order)
		if problem != "":
			break
	OwnMoonModel._meshes = kept
	OwnMoonModel._stone = stone
	return problem


func _rock_order(order: Array) -> String:
	var seen: Dictionary[String, ArrayMesh] = {}
	for id: String in order:
		var mesh: ArrayMesh = OwnMoonModel.rock_mesh(id)
		if mesh == null or mesh.get_surface_count() != 1:
			return "%s has no single rock mesh." % id
		if mesh in seen.values():
			return "%s shares the small mesh of %s." % [id, seen.find_key(mesh)]
		seen[id] = mesh
		# The south pole is clear of crater rims. Its radius samples the short axis and seeded bumps.
		var sample: Array = {"snowball": [0.97, 0.035, 5], "potato": [0.56, 0.13, 76], "thimble": [0.92, 0.06, 147]}[id]
		var noise := FastNoiseLite.new()
		noise.seed = sample[2]
		noise.frequency = 1.1
		var radius: float = minf(1.0, sample[0] * (1.0 + sample[1] * noise.get_noise_3dv(Vector3.DOWN * 1.6) * 2.0))
		var nearest: float = INF
		for point: Vector3 in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			nearest = minf(nearest, point.distance_to(Vector3.DOWN * radius))
		if nearest > 0.001:
			return "%s misses its %.4f m south pole by %.4f m." % [id, radius, nearest]
	var shared: StandardMaterial3D
	order.reverse()
	for id: String in order:
		if OwnMoonModel.rock_mesh(id) != seen[id]:
			return "%s was rebuilt." % id
		var post: MeshInstance3D = OwnMoonModel.rock(id, 1.3)
		if shared == null:
			shared = post.material_override as StandardMaterial3D
		var sky: MeshInstance3D = OwnMoonModel.rock(id, 6.4)
		var problem: String = _pair_problem(id, post, sky, seen[id], shared)
		if sky != post:
			sky.free()
		post.free()
		if problem != "":
			return problem
	var unknown: MeshInstance3D = OwnMoonModel.rock("missing", 1.3)
	var fallback: bool = unknown.mesh == seen["snowball"]
	unknown.free()
	return "" if fallback else "An unknown rock did not use snowball."


func _pair_problem(id: String, post: MeshInstance3D, sky: MeshInstance3D, mesh: ArrayMesh, stone: StandardMaterial3D) -> String:
	if post == sky or post.name != &"Rock" or sky.name != &"Rock" or post.mesh != mesh or sky.mesh != mesh:
		return "%s needs two Rocks with its own mesh." % id
	if not post.scale.is_equal_approx(Vector3.ONE * 0.65) or not sky.scale.is_equal_approx(Vector3.ONE * 3.2):
		return "%s has post and sky scales %s, %s." % [id, post.scale, sky.scale]
	if stone == null or post.material_override != stone or sky.material_override != stone:
		return "%s lost the shared stone." % id
	if not stone.vertex_color_use_as_albedo or not stone.vertex_color_is_srgb or not is_equal_approx(stone.roughness, 0.95):
		return "%s stone has albedo %s, sRGB %s, roughness %s." % [id, stone.vertex_color_use_as_albedo, stone.vertex_color_is_srgb, stone.roughness]
	return ""


func test_tug_and_jar_keep_their_round_parts() -> String:
	var tug: Node3D = OwnMoonModel.tug()
	var problem: String = _tug_problem(tug)
	tug.free()
	if problem != "":
		return problem
	for count: int in [0, 1, 5, 6, 25]:
		var jar: Node3D = OwnMoonModel.jar(count / 25.0, 25)
		problem = _jar_problem(jar, count)
		jar.free()
		if problem != "":
			return "Jar with %d coins: %s" % [count, problem]
	return ""


func _tug_problem(tug: Node3D) -> String:
	var boxes: int = 0
	var eyes: int = 0
	var cans: int = 0
	var hook: bool = false
	for child: Node in tug.get_children():
		if child.name == &"Lamp":
			continue
		var part := child as MeshInstance3D
		if part == null or part.mesh == null or part.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			return "Missing or shadowed tug part at %s." % child.name
		if part.mesh is CylinderMesh:
			var drum := part.mesh as CylinderMesh
			if drum.radial_segments != 20 or drum.rings != 1 or not part.rotation_degrees.is_equal_approx(Vector3(90, 0, 0)):
				return "Tug drum at %s has %d sides, %d rings and rotation %s." % [part.position, drum.radial_segments, drum.rings, part.rotation_degrees]
			cans += 1
		elif part.mesh is SphereMesh:
			eyes += 1
		elif part.mesh is ArrayMesh:
			var box: AABB = part.mesh.get_aabb()
			var arrays: Array = part.mesh.surface_get_arrays(0)
			# Six faces, twelve bevel strips and eight triangular corners.
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			if vertices.size() != 96 or arrays[Mesh.ARRAY_INDEX].size() != 132:
				return "Tug box %s at %s lost its bevels." % [box, part.position]
			var bevel: float = box.size[box.size.min_axis_index()] * 0.2
			for vertex: Vector3 in vertices:
				var inset: Vector3 = box.size * 0.5 - vertex.abs()
				if not is_equal_approx(inset.length(), sqrt(2.0) * bevel):
					return "Tug box %s has a corner inset of %s." % [box, inset]
			boxes += 1
			var housing := part.material_override as StandardMaterial3D
			if housing != null and housing.albedo_color.is_equal_approx(OwnMoonModel.BRASS):
				hook = (part.position + Vector3.BACK * box.end.z).is_equal_approx(OwnMoonModel.HOOK)
	if boxes != 6 or eyes != 4 or cans != 4 or not hook or tug.get_child_count() != 15:
		return "Tug has %d boxes, %d eye parts, %d drums, hook %s." % [boxes, eyes, cans, hook]
	var lamp := tug.get_node_or_null("Lamp") as Node3D
	if lamp == null or lamp.get_child_count() != 2:
		return "Missing tug lamp."
	var bulb := lamp.get_child(0) as MeshInstance3D
	var light := lamp.get_child(1) as OmniLight3D
	if bulb == null or not bulb.mesh is SphereMesh or not is_equal_approx((bulb.mesh as SphereMesh).radius, 0.16):
		return "Missing round tug bulb."
	var skin := bulb.material_override as StandardMaterial3D
	if skin == null or skin.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED or light == null or light.shadow_enabled \
			or not is_equal_approx(light.light_energy, 1.1) or not is_equal_approx(light.omni_range, 5.0):
		return "The tug lamp must glow and light only its surroundings."
	return ""


func _jar_problem(jar: Node3D, count: int) -> String:
	var feet: int = 0
	var rings: int = 0
	var coins: int = 0
	for child: Node in jar.get_children():
		var part := child as MeshInstance3D
		if part == null or part.mesh == null:
			return "Missing mesh for %s." % child.name
		if part.mesh is TorusMesh:
			rings += 1
			continue
		var drum := part.mesh as CylinderMesh
		if drum == null:
			return "Expected a cylinder for %s." % part.name
		if part.name == &"Glass":
			var glass := part.material_override as StandardMaterial3D
			if drum.cap_top or not is_equal_approx(drum.top_radius, 0.34) or not is_equal_approx(drum.height, 0.95) or glass == null \
					or glass.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA or not is_equal_approx(glass.albedo_color.a, 0.22):
				return "Expected an open, transparent glass wall."
		elif str(part.name).begins_with("Coin"):
			if str(part.name) != "Coin%d" % coins or drum.radial_segments != 16:
				return "%s has %d sides at coin %d." % [part.name, drum.radial_segments, coins]
			var high: float = 0.05 + 0.95 * 0.84 / 5 * (floori(coins / 5.0) + 0.4)
			if not is_equal_approx(part.position.y, high):
				return "%s is at %s m instead of %s m." % [part.name, part.position.y, high]
			coins += 1
		else:
			if drum.radial_segments != 20 or drum.rings != 1 or not is_equal_approx(drum.top_radius, 0.36) or not is_equal_approx(drum.bottom_radius, 0.36) \
					or not is_equal_approx(drum.height, 0.04) or not part.position.is_equal_approx(Vector3.UP * 0.02):
				return "Foot at %s has %d sides, %d rings, radius %s and height %s." % [part.position, drum.radial_segments, drum.rings, drum.top_radius, drum.height]
			feet += 1
	if feet != 1 or rings != 2 or coins != count or jar.get_child_count() != count + 4:
		return "%d feet, %d rings and %d coins." % [feet, rings, coins]
	return ""
