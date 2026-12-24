class_name UmbraCast
extends Node3D

## Between two tries to be noted as an eyewitness [PLACEHOLDER].
const RETRY_S: float = 1.0
## Who each of the nine half turns to, as they chat in twos (-1: to the desk), and how each one feels,
## so that no two neighbors stand alike.
const CHATS_WITH: Array[int] = [1, 0, 3, 2, 5, 4, -1, 8, 7]
const MOODS: Array[String] = ["happy", "neutral", "excited", "happy", "neutral", "happy", "neutral", "happy", "neutral"]

var people: Array[NpcFigure] = []
var _bodies: Array[StaticBody3D] = []
var _sun: DirectionalLight3D
var _camp: UmbraCamp
var _bubble: Label3D
var _left: float
var _clapped := -1
var _watching := -1
var _ask_in: float


func _init(camp: UmbraCamp, sun: DirectionalLight3D) -> void:
	name = "Society"
	_camp = camp
	_sun = sun
	camp.add_child(self)
	for i: int in UmbraQuests.PLACES.size():
		var person: NpcFigure = NpcFigure.make(UmbraPeople.IDS[i]) if i < UmbraQuests.FIRST_MEMBER else UmbraPeople.make_member(i - UmbraQuests.FIRST_MEMBER)
		add_child(person)
		person.position = ClaimPatch.ground(UmbraQuests.spot(i))
		var ahead: Vector2 = -UmbraQuests.PLACES[i].normalized()
		var member: int = i - UmbraQuests.FIRST_MEMBER
		if member >= 0:
			if CHATS_WITH[member] >= 0:
				ahead += UmbraQuests.PLACES[i].direction_to(UmbraQuests.PLACES[CHATS_WITH[member] + UmbraQuests.FIRST_MEMBER])
			person.set_mood(MOODS[member])
		person.rotation.y = atan2(-ahead.x, -ahead.y)
		(person.get_node("MoodIcon") as Node3D).hide()  # As for all the story's people.
		person.hide()
		people.append(person)
		# Keep the solid upright while Desmond turns.
		var stand := Node3D.new()
		add_child(stand)
		stand.position = person.position
		_bodies.append(camp._solid(stand, Vector3(1.05, 1.95, 1.05)))
	var glow := MeshInstance3D.new()
	var shape := SphereMesh.new()
	shape.radius = 0.045
	shape.height = 0.09
	glow.mesh = shape
	glow.material_override = TunnelLook.glow_mat(UmbraCamp.LAMP, 1.8)
	glow.position = Vector3(0.17, 0.24, -0.215)
	people[UmbraQuests.DESMOND]._upper.add_child(glow)
	_bubble = ClaimPatch.label("", 32, NameTag.PIXEL)
	_bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_bubble.hide()
	add_child(_bubble)


func speak(i: int, said: String) -> void:
	_bubble.position = people[i].position + Vector3.UP * 3.3
	_bubble.text = said
	_left = 3.5
	_bubble.show()


func _clear_face(tag: NameTag, camera: Camera3D) -> bool:
	if camera == null:
		return true
	var rect: Rect2 = tag._on_screen(camera, 0.0).grow(0.5)
	for pose: Array in CoopWalkers.out.values():
		var head: Vector3 = CoopWalkers.spot(pose) + Vector3.UP * 1.4
		if rect.has_point(Vector2(head.dot(camera.global_basis.x), head.dot(camera.global_basis.y))):
			return false
	for other: NpcFigure in people:
		if other == tag.get_parent() or not other.visible:
			continue
		var face: Vector3 = other.global_position + Vector3.UP * (1.7 if other.npc_id == "desmond" else 1.4)
		if rect.has_point(Vector2(face.dot(camera.global_basis.x), face.dot(camera.global_basis.y))):
			return false
	return true


## Of the nine, only the nearest shows a name: the one that the talk prompt names.
func show_tags(at: Vector2, camera: Camera3D) -> void:
	var near: int = -1
	var best: float = 2.5
	for i: int in range(UmbraQuests.FIRST_MEMBER, people.size()):
		var away: float = at.distance_to(UmbraQuests.spot(i))
		if people[i].visible and away <= best:
			near = i
			best = away
	for i: int in people.size():
		var tag: NameTag = people[i].get_node("NameTag")
		tag.visible = (i < UmbraQuests.FIRST_MEMBER or i == near) and _clear_face(tag, camera)


func _process(delta: float) -> void:
	visible = _camp.is_open()
	if not visible:
		return
	for i: int in people.size():
		people[i].visible = _bodies[i].collision_layer != 0
	var foot: Vector2 = ClaimCase.foot_of(GameState, GameState.local_player_id)
	show_tags(foot, get_viewport().get_camera_3d())
	_left -= delta
	_ask_in -= delta
	_bubble.visible = _left > 0.0
	people[UmbraQuests.DESMOND].rotation.y = _sun.rotation.y
	var now: float = GameClock.elapsed_days
	if UmbraPass.share(now) >= 1.0:
		return
	var k: int = UmbraPass._window(now)
	if _clapped != k and now >= UmbraPass._middle_days(k):
		for i: int in range(UmbraQuests.FIRST_MEMBER, people.size()):
			if people[i].visible:
				_clapped = k
				speak(i, UmbraQuests.words("clap"))
				break
	if _watching != k and _ask_in <= 0.0 and UmbraCamp.covers(foot) and GameState.umbra_stage == "viewed" and GameState._quest_open(UmbraQuests.BLINK):
		_watching = k
		_ask_in = RETRY_S
		_noted(await FarmCommands.request(&"umbra_do", [UmbraQuests.WATCH]))


## A host sees a guest a little late, so it can refuse one who has just walked in: ask again.
func _noted(reply: Dictionary) -> void:
	if not reply.get("ok", false) and reply.get("said", "") != UmbraMeters.line("writing"):
		_watching = -1
