class_name MoonWalkers
extends FarmWalkers
## The friends on foot on this moon's deck, as CoopWalkers has them (`on_moon`), with the
## farm's models, names and clothes. It also says where this screen's own walker stands,
## which the hub made (PhobosWalker). Friends do not collide: they are models only.

## The hint line, once for each friend while this deck is open [PLACEHOLDER].
const HERE_TEXT: String = "%s is here."
## Everyone on a flight lands on one spot, so each stands this far from the one before
## them [PLACEHOLDER].
const APART_M: float = 1.3
## The model's own name tag is about 3 px high from a hub's camera and sinks into the
## helmet: here it is as big as the signals' words, and between the helmet and a signal
## (PingMarkers.HEAD_M) [PLACEHOLDER].
const NAME_PIXEL: float = WatchBoard.FARM_PIXEL
const NAME_M: float = 2.3

var moon: String = ""
var walker: PhobosWalker
## (line: String) -> bool: true once the hub has shown it.
var say: Callable

var _greeted: Dictionary = {}
var _ticks: int = 0


static func make(on: String, with_walker: PhobosWalker, with_say: Callable) -> MoonWalkers:
	var made := MoonWalkers.new()
	made.name = "MoonWalkers"
	made.moon = on
	made.walker = with_walker
	made.say = with_say
	return made


func _exit_tree() -> void:
	CoopWalkers.moon_left()


func _physics_process(_delta: float) -> void:
	_ticks += 1
	if _ticks == 2:
		_stand_apart()  # the deck's bodies are in the space after the first step
	# The body's hop is the model's own; friends see it in the pose.
	var at: Vector3 = walker.global_position + Vector3.UP * walker.model.position.y
	CoopWalkers.moon_moved(moon, at, walker.rotation.y, walker.model.speed_mps)


func _process(delta: float) -> void:
	var poses: Dictionary = CoopWalkers.moon_poses(moon)
	_show_friends(poses, delta)
	for player_id: String in poses:
		if player_id != GameState.local_player_id and not _greeted.has(player_id) and bool(say.call(HERE_TEXT % CoopUI.player_name(player_id))):
			_greeted[player_id] = true


func _show_friend(player_id: String, pose: Array, delta: float) -> void:
	super(player_id, pose, delta)
	var tag: Label3D = _friends[player_id].find_child("NameTag", true, false) as Label3D
	if tag != null and tag.pixel_size != NAME_PIXEL:
		tag.pixel_size = NAME_PIXEL
		tag.position.y = NAME_M


## The node a player is shown as here, or null (PingMarkers).
func shown_as(player_id: String) -> Node3D:
	return walker if player_id == GameState.local_player_id else _friends.get(player_id)


## Moves this screen's walker off the shared landing spot, to its own place in the roster:
## the first clear one of eight round it. The first player stays.
func _stand_apart() -> void:
	var place: int = CoopSession.players.find(GameState.local_player_id)
	if place <= 0:
		return
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	for turn: int in 8:
		var at: Vector3 = walker.global_position + Vector3(APART_M, 0.0, 0.0).rotated(Vector3.UP, TAU * (place - 1 + turn * 3) / 8.0)
		var shape := PhysicsShapeQueryParameters3D.new()
		shape.shape = Walker.capsule()
		shape.collision_mask = walker.collision_mask
		shape.transform.origin = at + Vector3.UP * (Walker.TALL_M / 2.0 + LIFT_M)
		if space.intersect_shape(shape, 1).is_empty():
			walker.global_position = at
			return
