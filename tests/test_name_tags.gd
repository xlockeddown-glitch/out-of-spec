extends RefCounted
## The names over the players' heads: one size and height everywhere, and none covers another.

const HOST: String = "player_1"
const GUEST: String = "player_2"
const THIRD: String = "player_3"
## The farm's view, metres high.
const VIEW_M: float = 22.0


## Runs `body(place, camera)` with a view like the farm's.
func _in_view(body: Callable) -> String:
	var players: Array[String] = CoopSession.players.duplicate()
	var place := Node3D.new()
	var camera := IsoCamera.new()
	place.add_child(camera)
	(Engine.get_main_loop() as SceneTree).root.add_child(place)
	camera.make_current()
	CoopPing.forget()
	CoopSession.players.assign([HOST, GUEST, THIRD])
	var problem: String = await body.call(place, camera)
	place.free()
	CoopPing.forget()
	CoopSession.players.assign(players)
	return problem


func _person(place: Node3D, player_id: String, text: String, at: Vector3) -> WalkerModel:
	var made := WalkerModel.new(player_id)
	made.set_name_tag(text)
	place.add_child(made)
	made.position = at
	return made


## Long enough for every tag to be where it is going.
func _settle(people: Array) -> void:
	await (Engine.get_main_loop() as SceneTree).process_frame
	for i: int in 60:
		for one: WalkerModel in people:
			one._name_tag._process(0.05)


func _drawn(one: WalkerModel, camera: Camera3D) -> Rect2:
	return one._name_tag._on_screen(camera, one._name_tag.lift_m)


func _cover(people: Array, camera: Camera3D) -> bool:
	for i: int in people.size():
		for k: int in i:
			if _drawn(people[i], camera).grow(-0.01).intersects(_drawn(people[k], camera)):
				return true
	return false


func test_a_name_can_be_read_from_the_farms_camera() -> String:
	var model := WalkerModel.new()
	model.set_name_tag("Pat")
	var tag: Label3D = model._name_tag
	var px: float = tag.font_size * tag.pixel_size / VIEW_M * 1080.0
	var standing: float = tag.position.y
	model.set_seated(true)
	var seated: float = tag.position.y
	var hip: float = model._hip_voxels * WalkerModel.VOXEL_M * WalkerModel.FIGURE_SCALE
	model.set_seated(false)
	var problem: String = ""
	if px < 14.0:
		problem = "A name must be about three times the old 5 px, got %.1f." % px
	elif tag.outline_size <= 0 or tag.outline_modulate.get_luminance() > 0.1 or tag.modulate.get_luminance() < 0.8:
		problem = "A light name with a dark edge reads on any ground."
	elif not is_equal_approx(standing, WalkerModel.NAME_TAG_M) or not is_equal_approx(seated, standing - hip) or not is_equal_approx(tag.position.y, standing):
		problem = "It sits down and gets up with the figure: %.2f, %.2f, %.2f." % [standing, seated, tag.position.y]
	model.free()
	return problem


func test_a_name_ends_under_a_signal() -> String:
	return await _in_view(func(place: Node3D, camera: Camera3D) -> String:
		var one: WalkerModel = _person(place, GUEST, "Quill", Vector3.ZERO)
		await _settle([one])
		var up: Vector3 = camera.global_basis.y
		var drawn_m: float = one._name_tag.font_size * one._name_tag.pixel_size
		var top: float = one._name_tag.global_position.dot(up) + drawn_m / 2.0
		var sign_from: float = (Vector3.UP * PingMarkers.HEAD_M).dot(up)
		return "" if top <= sign_from else "The name reaches %.2f, the signal starts at %.2f." % [top, sign_from])


func test_in_the_dome_the_name_keeps_the_domes_size() -> String:
	var spot := TransferSpot.new()
	spot._bring_her()
	var tag: Label3D = spot.odalys._name_tag
	var problem: String = "" if is_equal_approx(tag.pixel_size, WatchBoard.DOME_PIXEL) and tag.position.y < WalkerModel.NAME_TAG_M else "Seen from up close it is as big as the dome's other labels, got %.3f." % tag.pixel_size
	spot.free()
	return problem


func test_names_side_by_side_do_not_cover_each_other() -> String:
	return await _in_view(func(place: Node3D, camera: Camera3D) -> String:
		var people: Array = [
			_person(place, HOST, "Quill · Apprentice", Vector3.ZERO),
			_person(place, GUEST, "Wilhelmina Brigh · Metrologist", Vector3(0.7, 0.0, -0.7)),
			_person(place, THIRD, "Sam", Vector3(-0.5, 0.0, 0.5)),
		]
		await _settle(people)
		if people.any(func(one: WalkerModel) -> bool: return _drawn(one, camera).size.x < 0.5):
			return "The tags have no width: %s" % _drawn(people[0], camera)
		if _cover(people, camera):
			return "Three who stand together: every name must be clear."
		if people[0]._name_tag.lift_m != 0.0:
			return "The first one's name stays where it is."
		people[1].position = Vector3(8.0, 0.0, -8.0)
		people[2].position = Vector3(-8.0, 0.0, 8.0)
		await _settle(people)
		for one: WalkerModel in people:
			if not is_equal_approx(one._name_tag.position.y, WalkerModel.NAME_TAG_M):
				return "Apart again, each name is over its own head."
		return "")


func test_a_raised_name_does_not_flicker_at_the_edge() -> String:
	return await _in_view(func(place: Node3D, camera: Camera3D) -> String:
		var one: WalkerModel = _person(place, HOST, "Quill", Vector3.ZERO)
		# Lower on the screen, or beside: the ways the later one stops covering the first.
		var ways: Dictionary = { "below": Vector3(1.0, 0.0, 1.0).normalized() / sin(deg_to_rad(35.264)) * NameTag.ROW_M, "beside": Vector3(1.0, 0.0, -1.0).normalized() * 1.0 }
		for way: String in ways:
			var two: WalkerModel = _person(place, GUEST, "Quill", Vector3.ZERO)
			await _settle([one, two])
			var edge: Vector3 = ways[way] if way == "below" else ways[way] * (_drawn(one, camera).size.x / 2.0 + _drawn(two, camera).size.x / 2.0)
			var rows: Array[float] = []
			for i: int in 20:
				two.position = edge * (1.04 if i % 2 == 0 else 0.96)
				two._name_tag._process(0.05)
				rows.append(two._name_tag._row_m)
			if rows.min() <= 0.0:
				return "Stepping to and fro at the edge (%s) must keep the name up." % way
			two.position = edge * 3.0
			await _settle([one, two])
			if two._name_tag._row_m != 0.0:
				return "Well clear (%s), it comes down." % way
			two.free()
		return "")


func test_three_in_one_rover_can_all_be_read() -> String:
	return await _in_view(func(place: Node3D, camera: Camera3D) -> String:
		var people: Array = []
		for i: int in CoopWalkers.CREW_SEATS:
			people.append(_person(place, "", ["Quill · Apprentice", "Wilhelmina Brigh · Metrologist", "Sam · Technician"][i], CoopWalkers.seat_offset(i)))
			people[i].set_seated(true)
		await _settle(people)
		return "" if not _cover(people, camera) else "Every rider's name must be clear.")


func test_a_name_gives_way_to_its_own_signal_only_in_a_crowd() -> String:
	return await _in_view(func(place: Node3D, _camera: Camera3D) -> String:
		var one: WalkerModel = _person(place, HOST, "Quill", Vector3.ZERO)
		var two: WalkerModel = _person(place, GUEST, "Sam", Vector3(0.3, 0.0, -0.3))
		CoopPing._keep(HOST, [CoopPing.WAVE, ZonePresence.FARM, 0, 0.0, 0.0], Time.get_ticks_msec())
		await _settle([one, two])
		if one._name_tag.modulate.a != 0.0 or two._name_tag.modulate.a != 1.0 or two._name_tag.lift_m > 0.01:
			return "The signal says who it is: its name goes, and the other stays under it."
		two.position = Vector3(8.0, 0.0, -8.0)
		await _settle([one, two])
		if one._name_tag.modulate.a != 1.0:
			return "Alone, the name shows under the signal."
		two.position = Vector3(0.3, 0.0, -0.3)
		CoopPing.forget()
		await _settle([one, two])
		return "" if one._name_tag.modulate.a == 1.0 and two._name_tag.lift_m > 0.1 else "After the signal both names show, one over the other.")


## One of the farm's people, `camera` following whoever is at the middle.
func _local(place: Node3D, npc_id: String, at: Vector3) -> NameTag:
	var figure := NpcFigure.make(npc_id)
	place.add_child(figure)
	figure.position = at
	return figure.get_node(^"NameTag") as NameTag


func _run(tags: Array, seconds: float = 2.0) -> void:
	await (Engine.get_main_loop() as SceneTree).process_frame
	for i: int in int(seconds / 0.05):
		for tag: NameTag in tags:
			tag._process(0.05)


func test_the_farms_people_have_names_as_big_as_the_players() -> String:
	for id: String in NpcFigure.NAMES:
		var figure := NpcFigure.make(id)
		var tag: NameTag = figure.get_node(^"NameTag")
		var icon: Sprite3D = figure.get_node(^"MoodIcon")
		var flat: float = cos(deg_to_rad(35.264))
		var gap: float = (icon.position.y - tag.position.y) * flat - 5.5 * icon.pixel_size - NameTag.FONT * NameTag.PIXEL / 2.0
		var near := NpcFigure.make(id, true)
		var small: float = (near.get_node(^"NameTag") as NameTag).pixel_size
		var fine: bool = is_equal_approx(tag.pixel_size, NameTag.PIXEL) and is_equal_approx(small, WatchBoard.DOME_PIXEL) and tag.yields and gap >= 0.0
		figure.free()
		near.free()
		if not fine:
			return "%s: the farm's size there, the dome's in the dome, and the mood clear over it (%.2f m)." % [id, gap]
	var view := NpcView.make(NpcRounds.DOME)
	var shown: float = (view._figure("bram").get_node(^"NameTag") as NameTag).pixel_size
	view.free()
	return "" if is_equal_approx(shown, WatchBoard.DOME_PIXEL) else "In the dome Bram's name keeps the dome's size."


func test_in_a_crowd_of_people_the_nearest_names_show_and_none_covers_another() -> String:
	return await _in_view(func(place: Node3D, camera: Camera3D) -> String:
		var me := Node3D.new()
		place.add_child(me)
		(camera as IsoCamera).target = me
		camera.global_position = camera.global_basis.z * 40.0
		var tags: Array = []
		var ids: Array[String] = ["ondine", "philippa", "tibby", "posy", "bertram", "juniper"]
		for i: int in ids.size():
			tags.append(_local(place, ids[i], Vector3(1.0 + 0.4 * i, 0.0, -1.0 - 0.4 * i)))
		await _run(tags)
		var up: Array = tags.filter(func(tag: NameTag) -> bool: return tag.modulate.a == 1.0)
		if up.is_empty() or up.size() == tags.size() or tags[0] not in up:
			return "Some give way, and the nearest shows: %d of %d." % [up.size(), tags.size()]
		for tag: NameTag in tags:
			if tag not in up and (tag.modulate.a != 0.0 or tag.outline_modulate.a != 0.0):
				return "The others are gone whole, edge included."
		for i: int in up.size():
			for k: int in i:
				if up[i]._on_screen(camera, 0.0).intersects(up[k]._on_screen(camera, 0.0)):
					return "No two of them cover each other."
		me.position = Vector3(3.0, 0.0, -3.0)
		await _run(tags)
		return "" if tags[-1].modulate.a == 1.0 else "Walk over to the last one and you read their name.")


func test_a_name_does_not_flicker_between_two_as_near() -> String:
	return await _in_view(func(place: Node3D, camera: Camera3D) -> String:
		var me := Node3D.new()
		place.add_child(me)
		(camera as IsoCamera).target = me
		camera.global_position = camera.global_basis.z * 40.0
		var tags: Array = [_local(place, "ondine", Vector3(0.5, 0.0, -0.5)), _local(place, "tibby", Vector3(-0.5, 0.0, 0.5))]
		me.position = Vector3(0.2, 0.0, -0.2)
		await _run(tags)
		var first: Array = tags.map(func(tag: NameTag) -> bool: return tag._shows)
		for i: int in 40:
			me.position = Vector3(0.2, 0.0, -0.2) * (1.0 if i % 2 == 0 else -1.0)
			await _run(tags, 0.05)
			if tags.map(func(tag: NameTag) -> bool: return tag._shows) != first:
				return "A step to and fro must not swap them."
		return "" if first.count(true) == 1 else "One of the two shows, got %s." % [first])


func test_the_farms_people_give_way_to_a_player() -> String:
	return await _in_view(func(place: Node3D, camera: Camera3D) -> String:
		camera.global_position = camera.global_basis.z * 40.0
		var one: WalkerModel = _person(place, GUEST, "Quill · Apprentice", Vector3(0.4, 0.0, -0.4))
		var bram: NameTag = _local(place, "bram", Vector3.ZERO)
		await _run([one._name_tag, bram])
		if one._name_tag.modulate.a != 1.0 or one._name_tag.lift_m != 0.0 or bram.modulate.a != 0.0:
			return "The player's name stays, and Bram's goes."
		one.position = Vector3(9.0, 0.0, -9.0)
		await _run([one._name_tag, bram])
		return "" if bram.modulate.a == 1.0 else "Bram's is back when they have gone.")


func test_a_driver_has_their_name_over_their_rover() -> String:
	var players: Array[String] = CoopSession.players.duplicate()
	var places: Dictionary = GameState.player_places.duplicate(true)
	var was: bool = CoopWalkers.is_processing()
	CoopWalkers.set_process(false)
	CoopWalkers.out.clear()
	CoopWalkers.riding.clear()
	CoopSession.players.assign([HOST])
	var walkers := FarmWalkers.new()
	var rover := RoverController.new()
	rover.rover_id = GameState.rover_for(HOST)
	rover.position = Vector3(3.0, 1.0, 4.0)
	rover.process_mode = Node.PROCESS_MODE_DISABLED
	walkers.rover = rover
	walkers.set_physics_process(false)
	walkers._name_drivers()
	var problem: String = "" if walkers._drivers.is_empty() else "Alone nobody has a name."
	CoopSession.players.assign([HOST, GUEST])
	GameState.player_places[HOST] = [ZonePresence.FARM, 0]
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	tree.root.add_child(rover)
	tree.root.add_child(walkers)
	walkers._name_drivers()
	if problem == "" and (walkers._drivers.keys() != [HOST] or walkers._drivers[HOST].text != Cosmetics.name_tag_text(GameState, HOST)):
		problem = "With company the driver's name is there: %s." % [walkers._drivers]
	elif problem == "" and not walkers._drivers[HOST].global_position.is_equal_approx(rover.global_position + Vector3.UP * FarmWalkers.DRIVER_TAG_M):
		problem = "Over the rover, got %s." % walkers._drivers[HOST].global_position
	if problem == "" and FarmWalkers.DRIVER_TAG_M + NameTag.ROW_M / 2.0 > PingMarkers.ROVER_M:
		problem = "And under a signal."
	CoopWalkers.out[HOST] = [0.0, 0.0, 0.0, 0.0, 0.0]
	walkers._name_drivers()
	if problem == "" and not walkers._drivers.is_empty():
		problem = "On foot the name goes with the walker."
	CoopWalkers.out.clear()
	GameState.player_places[HOST] = [ZonePresence.DOME, 0]
	walkers._name_drivers()
	if problem == "" and not walkers._drivers.is_empty():
		problem = "In the dome nobody drives it."
	walkers.free()
	rover.free()
	CoopWalkers.set_process(was)
	CoopSession.players.assign(players)
	GameState.player_places = places
	return problem


func test_photo_mode_takes_the_names_out() -> String:
	var model := WalkerModel.new()
	model.set_name_tag("Pat")
	var billboard: bool = model._name_tag.billboard != BaseMaterial3D.BILLBOARD_DISABLED
	model.free()
	return "" if billboard else "Photo mode hides the labels that face the camera."
