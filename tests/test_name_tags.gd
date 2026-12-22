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
			one._process(0.05)


func _drawn(one: WalkerModel, camera: Camera3D) -> Rect2:
	return one._tag_on_screen(camera, one._tag_lift_m)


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
	var hip: float = model._hip_voxels * WalkerModel.VOXEL_M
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
		if people[0]._tag_lift_m != 0.0:
			return "The first one's name stays where it is."
		people[1].position = Vector3(8.0, 0.0, -8.0)
		people[2].position = Vector3(-8.0, 0.0, 8.0)
		await _settle(people)
		for one: WalkerModel in people:
			if not is_equal_approx(one._name_tag.position.y, WalkerModel.NAME_TAG_M):
				return "Apart again, each name is over its own head."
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
		if one._name_tag.modulate.a != 0.0 or two._name_tag.modulate.a != 1.0 or two._tag_lift_m > 0.01:
			return "The signal says who it is: its name goes, and the other stays under it."
		two.position = Vector3(8.0, 0.0, -8.0)
		await _settle([one, two])
		if one._name_tag.modulate.a != 1.0:
			return "Alone, the name shows under the signal."
		two.position = Vector3(0.3, 0.0, -0.3)
		CoopPing.forget()
		await _settle([one, two])
		return "" if one._name_tag.modulate.a == 1.0 and two._tag_lift_m > 0.1 else "After the signal both names show, one over the other.")


func test_photo_mode_takes_the_names_out() -> String:
	var model := WalkerModel.new()
	model.set_name_tag("Pat")
	var billboard: bool = model._name_tag.billboard != BaseMaterial3D.BILLBOARD_DISABLED
	model.free()
	return "" if billboard else "Photo mode hides the labels that face the camera."
