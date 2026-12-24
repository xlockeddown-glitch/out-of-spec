extends RefCounted

const World := preload("res://tests/test_claim_world.gd")
var _world := World.new()


func _layout(camp: UmbraCamp, cast: UmbraCast, solids: Array[StaticBody3D]) -> String:
	if cast.people.size() != 11:
		return "Not eleven people."
	var from := Vector2(3, 8)
	for i: int in 11:
		var person: NpcFigure = cast.people[i]
		var at: Vector2 = UmbraQuests.spot(i)
		if person.position.distance_to(ClaimPatch.ground(at)) > 0.01 or not person.visible:
			return "Missing or floating person %d." % i
		if i >= 2 and person.get_node("NameTag").text != UmbraPeople.MEMBERS[i - 2].name:
			return "Member %d has the wrong name." % i
		if person.get_node("MoodIcon").visible:
			return "A mood mark over person %d." % i
		for j: int in i:
			if at.distance_to(UmbraQuests.spot(j)) < 1.6:
				return "Neighbors %d and %d." % [i, j]
		for solid: StaticBody3D in solids:
			var shape: CollisionShape3D = solid.get_child(0)
			var center: Vector3 = shape.global_position
			var size: Vector3 = shape.shape.size
			var rect := Rect2(Vector2(center.x, center.z) - Vector2(size.x, size.z) / 2.0, Vector2(size.x, size.z))
			if at.distance_to(at.clamp(rect.position, rect.end)) < 1.6:
				return "%d crowds %s." % [i, solid.get_parent().name]
		for end: Vector2 in [camp.DESK_AT, camp.RACK_AT, camp.SUN_CARD_AT]:
			var offset: Vector2 = at - camp.CENTER
			if offset.distance_to(Geometry2D.get_closest_point_to_segment(offset, from, end)) < 1.2:
				return "Person %d blocks the way to %s." % [i, end]
		for distance: float in [0.7, 5.0]:
			cast.show_tags(at + Vector2.RIGHT * distance, null)
			if person.get_node("NameTag").visible != (distance < 2.5 or i < 2):
				return "Wrong tag %d at %s m." % [i, distance]
		if UmbraQuests.say(GameState, i).is_empty():
			return "Missing line for %d." % i
	return ""


func test_people_wait_for_clear_ground_then_clap_once() -> String:
	var camp: UmbraCamp = UmbraCamp.build()
	_world._tree().root.add_child(camp)
	var sun := DirectionalLight3D.new()
	camp.add_child(sun)
	var solids: Array[StaticBody3D] = camp._solids.duplicate()
	var cast := UmbraCast.new(camp, sun)
	for i: int in 2:
		var body: PhysicsBody3D = CharacterBody3D.new() if i == 0 else RigidBody3D.new()
		if body is RigidBody3D:
			body.freeze = true
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		body.add_child(shape)
		body.position = ClaimPatch.ground(UmbraQuests.spot(i)) + Vector3.UP
		body.name = "Block%d" % i
		camp.add_child(body)
	var foot: Vector3 = cast.people[3].position
	var before: Dictionary = CoopWalkers.out.duplicate(true)
	CoopWalkers.out[GameState.local_player_id] = [foot.x, foot.y, foot.z, 0.0, 0.0]
	camp.set_open(true)
	for tick: int in UmbraCamp.SETTLE_FRAMES + 4:
		await _world._tree().physics_frame
	cast._process(0.0)
	var held: bool = not cast.people[0].visible and not cast.people[1].visible and cast.people[2].visible and not cast.people[3].visible
	CoopWalkers.out = before
	for i: int in 2:
		camp.get_node("Block%d" % i).free()
	for tick: int in 4:
		await _world._tree().physics_frame
	cast._process(0.0)
	var problem: String = _layout(camp, cast, solids)
	var camera := Camera3D.new()
	camp.add_child(camera)
	var tag: NameTag = cast.people[2].get_node("NameTag")
	var other: NpcFigure = cast.people[3]
	other.position = tag.global_position - Vector3.UP * 1.4 + Vector3.FORWARD * 3.0
	cast.show_tags(UmbraQuests.spot(2), camera)
	if tag.visible:
		problem = "A nearby tag hid another face."
	var saved: float = GameClock.elapsed_days
	GameClock.elapsed_days = UmbraPass._middle_days(7)
	sun.rotation.y = 0.4
	cast._process(0.1)
	var clap: bool = cast._bubble.visible and cast._bubble.text == UmbraQuests.words("clap")
	var back: bool = -cast.people[1].basis.z.dot(sun.basis.z) < -0.98
	cast._process(5.0)
	clap = clap and not cast._bubble.visible
	GameClock.elapsed_days = saved
	cast._watching = 7
	cast._noted({"ok": false, "said": UmbraMeters.line("writing")})
	var asks: bool = cast._watching == 7
	cast._noted({"ok": false, "said": UmbraMeters.line("too_far")})
	asks = asks and cast._watching == -1
	camp.free()
	if not asks:
		return "Someone refused at the camp's edge should be noted at the next try."
	if not held or not clap or not back:
		return "Waited %s, clapped once %s, back turned %s." % [held, clap, back]
	return problem


## Beside each member, a little on the side of the nearest other one: the prompt and the only
## tag among the nine name the same person.
func _between_two(farm: Node) -> String:
	for i: int in range(UmbraQuests.FIRST_MEMBER, UmbraQuests.BOARD):
		var other: int = -1
		for j: int in range(UmbraQuests.FIRST_MEMBER, UmbraQuests.BOARD):
			if j != i and (other < 0 or UmbraQuests.spot(i).distance_to(UmbraQuests.spot(j)) < UmbraQuests.spot(i).distance_to(UmbraQuests.spot(other))):
				other = j
		var at: Vector2 = UmbraQuests.spot(i).move_toward(UmbraQuests.spot(other), UmbraQuests.spot(i).distance_to(UmbraQuests.spot(other)) * 0.45)
		await _world._stand(at)
		# Where the walker really came to stand decides who is nearest.
		farm._society.show_tags(ClaimCase.foot_of(GameState, GameState.local_player_id), null)
		var named: Array[int] = []
		for j: int in range(UmbraQuests.FIRST_MEMBER, UmbraQuests.BOARD):
			if farm._society.people[j].get_node("NameTag").visible:
				named.append(j)
		if named.size() != 1 or named[0] not in [i, other] or farm._umbra_target().get("umbra") != named[0]:
			return "Between %d and %d the tags name %s, the prompt %s." % [i, other, named, farm._umbra_target().get("umbra")]
	return ""


func test_opening_the_camp_and_talking_on_foot() -> String:
	var saved: Dictionary = _world._saved()
	var farm: Node = await _world._open_farm()
	var got: Variant = await _talk(farm)
	for node: Node in _world._tree().get_nodes_in_group(UmbraPage.GROUP):
		node.free()
	_world._end_farm(farm)
	_world._put_back(saved)
	return got if got is String else "Talk stopped early."


func _talk(farm: Node) -> String:
	if farm._umbra_camp.is_open():
		return "Open before the offer."
	GameState.lab_xp = GameState.xp_for_level(15)
	var ids: Array[String] = [UmbraQuests.PONCHO]
	QuestEngine.update(GameState, GameState.players_present(), true, {}, ids)
	GameState.quests_changed.emit()
	if not farm._umbra_camp.is_open():
		return "No camp when accepted."
	for tick: int in UmbraCamp.SETTLE_FRAMES + 3:
		await _world._tree().physics_frame
	await _world._stand(UmbraQuests.spot(2) + Vector2.RIGHT)
	_world._tree().root.push_input(_world._press(KEY_E))
	await _world._frames()
	if farm._society._bubble.text != UmbraQuests.say(GameState, 2):
		return "No member speech."
	var pair: String = await _between_two(farm)
	if pair != "":
		return pair
	await _world._stand(UmbraQuests.spot(0) + Vector2.DOWN)
	_world._tree().root.push_input(_world._press(KEY_E))
	await _world._frames()
	var page: UmbraPage = _world._tree().get_first_node_in_group(UmbraPage.GROUP)
	if GameState.umbra_stage != "camped" or page == null:
		return "Hester did not open the first step."
	page._hold_until = 0
	_world._tree().root.push_input(_world._press(KEY_ENTER))
	await _world._frames()
	if _world._tree().get_first_node_in_group(UmbraPage.GROUP) != null:
		return "Closing reopened Hester."
	GameState.umbra_state.stage = "viewed"
	GameState.lab_xp = GameState.xp_for_level(18)
	ids.assign([UmbraQuests.BLINK])
	QuestEngine.update(GameState, GameState.players_present(), true, {}, ids)
	GameClock.elapsed_days = UmbraPass._middle_days(7)
	await _world._frames()
	GameClock.elapsed_days += 0.1
	return "" if UmbraQuests.paired(GameState.umbra_state) else "The camp did not run the meters for a witness."
