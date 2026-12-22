class_name MoonWalkers
extends FarmWalkers
## The friends in this room of a moon, as CoopWalkers has them (`on_moon`), with the farm's
## models, names and clothes: a hub's open deck, or a room below it. It also says where this
## screen's own walker is, which the scene made. Friends do not collide: they are models only.
##
## The scene is a PhobosHub, or has the same `camera`, `_hint`, `_toast_left`, `_leaving` and
## `_toast`.

## The hint line, once for each friend while this room is open [PLACEHOLDER].
const HERE_TEXT: String = "%s is here."
## Everyone who comes in lands on one spot, so each stands this far from the one before
## them [PLACEHOLDER].
const APART_M: float = 1.3
## No walker goes this far in one tick: the scene put it there, on a spot others may be put on.
const PUT_M: float = 1.0
## In a claim everyone holds the same few grips and can't step aside, so a friend is drawn this
## far beside where they are, each on a side of their own [PLACEHOLDER].
const BESIDE_M: float = 1.0
## The model's own name tag is about 3 px high from a hub's camera and sinks into the
## helmet: here it is as big as the signals' words, and between the helmet and a signal
## (PingMarkers.HEAD_M) [PLACEHOLDER].
const NAME_PIXEL: float = WatchBoard.FARM_PIXEL
const NAME_M: float = 2.3

var room: String = ""
## () -> String: the room the scene shows now. A cave's or a claim's next depth is the same scene.
var room_now: Callable
var scene: Node3D
## A PhobosWalker, or a claim's DriftWalker.
var walker: Node3D
var model: WalkerModel
var markers: PingMarkers

var _greeted: Dictionary = {}
var _ticks: int = 0
var _at := Vector3.INF
var _left: bool = false


## Puts the friends and their signals in `with_scene`, whose own player is `with_walker`,
## drawn as `with_model`.
static func join(with_scene: Node3D, with_room_now: Callable, with_walker: Node3D, with_model: WalkerModel) -> void:
	var made := MoonWalkers.new()
	made.name = "MoonWalkers"
	made.scene = with_scene
	made.room_now = with_room_now
	made.walker = with_walker
	made.model = with_model
	made.markers = PingMarkers.make("", 0, with_scene.camera, made.shown_as)
	made._look_round()
	with_scene.add_child(made)
	with_scene.add_child(made.markers)


func _exit_tree() -> void:
	CoopWalkers.moon_left()


## Another room: its friends are said anew, and signals are read at its depth.
func _look_round() -> void:
	if room == room_now.call():
		return
	room = room_now.call()
	var facts: Dictionary = CoopWalkers.moon_rooms()[room]
	markers.place = facts["moon"]
	markers.depth = facts["depth"]
	_greeted.clear()


func _physics_process(_delta: float) -> void:
	_look_round()
	if walker.global_position.distance_to(_at) > PUT_M:
		_ticks = 0
	_ticks += 1
	if _ticks == 2:
		_stand_apart()  # the room's bodies are in the space after the first step
	_at = walker.global_position
	if SceneSwitcher.swap_pending():
		# On the way out: the others hear it now, not once the next place has loaded.
		if not _left:
			CoopWalkers.moon_left()
		_left = true
		return
	_left = false
	# The body's hop is the model's own; friends see it in the pose.
	CoopWalkers.moon_moved(room, model.global_position, model.global_rotation.y, model.speed_mps)


func _process(delta: float) -> void:
	_look_round()
	var poses: Dictionary = CoopWalkers.moon_poses(room)
	_show_friends(poses, delta)
	for player_id: String in poses:
		if player_id != GameState.local_player_id and not _greeted.has(player_id) and _say(HERE_TEXT % CoopUI.player_name(player_id)):
			_greeted[player_id] = true


## Says it once the hint line is free, so it never cuts a tip or an answer short. False if not yet.
func _say(line: String) -> bool:
	if scene._toast_left > 0.0 or scene._leaving or scene._hint == null:
		return false
	scene._toast(line)
	return true


func _show_friend(player_id: String, pose: Array, delta: float) -> void:
	if walker is DriftWalker:
		var beside := Vector3(BESIDE_M, 0.0, 0.0).rotated(Vector3.UP, TAU * CoopSession.players.find(player_id) / CoopSession.MAX_PLAYERS)
		pose = [pose[0] + beside.x, pose[1], pose[2] + beside.z] + pose.slice(3)
	super(player_id, pose, delta)
	var tag: Label3D = _friends[player_id].find_child("NameTag", true, false) as Label3D
	if tag != null and tag.pixel_size != NAME_PIXEL:
		tag.pixel_size = NAME_PIXEL
		tag.position.y = NAME_M


## The node a player is shown as here, or null (PingMarkers).
func shown_as(player_id: String) -> Node3D:
	return walker if player_id == GameState.local_player_id else _friends.get(player_id)


## Moves this screen's walker off the shared landing spot, to its own place in the roster:
## the first clear one of eight round it. The first player stays, and so does one with no
## clear place or in a claim, where the walker is on its hold.
func _stand_apart() -> void:
	var body: PhobosWalker = walker as PhobosWalker
	var place: int = CoopSession.players.find(GameState.local_player_id)
	if place <= 0 or body == null:
		return
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	for turn: int in 8:
		var at: Vector3 = body.global_position + Vector3(APART_M, 0.0, 0.0).rotated(Vector3.UP, TAU * (place - 1 + turn * 3) / 8.0)
		var shape := PhysicsShapeQueryParameters3D.new()
		shape.shape = Walker.capsule()
		shape.collision_mask = body.collision_mask
		shape.transform.origin = at + Vector3.UP * (Walker.TALL_M / 2.0 + LIFT_M)
		if space.intersect_shape(shape, 1).is_empty():
			body.global_position = at
			return
