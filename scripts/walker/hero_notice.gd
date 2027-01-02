class_name HeroNotice
extends RefCounted
## What a main character looks at: the thing in reach first, then people and animals. It looks for a
## few seconds, rests, and leaves the same one alone for a while. Each screen works it out from where
## everybody stands, so a friend looks at the same things. Looks only, never sent or saved.

## People and animals, and things a player can use. Nodes join by themselves.
const ALIVE: StringName = &"alive_to_see"
const THING: StringName = &"thing_to_see"
## How high over its feet somebody is looked in the eye, standing and on a seat, and an animal.
const EYES_M: float = 1.35
const SAT_EYES_M: float = 0.75
const ANIMAL_M: float = 0.3

var _seen: WeakRef = null
var _looks_s: float = 0.0
var _rests_s: float = 0.0
var _check_s: float = 0.0
## Instance id -> how long it is still left alone.
var _had: Dictionary[int, float] = {}


func reset() -> void:
	_seen = null
	_looks_s = 0.0
	_rests_s = 0.0
	_check_s = 0.0
	_had.clear()


## What it looks at now, or null.
func seen() -> Node3D:
	return _seen.get_ref() as Node3D if _seen != null else null


## True in the moment it turns to something new.
func watch(model: WalkerModel, moving: bool, delta: float) -> bool:
	_check_s -= delta
	if _check_s > 0.0:
		return false
	var passed: float = HeroLife.number("check_s") - _check_s
	_check_s = HeroLife.number("check_s")
	for id: int in _had.keys():
		_had[id] -= passed
		if _had[id] <= 0.0:
			_had.erase(id)
	var now: Node3D = seen()
	if now != null:
		_looks_s -= passed
		var far: float = HeroLife.number("alive_m") * 1.3
		if _looks_s > 0.0 and _can_see(model, now, far) and not (moving and now.is_in_group(THING)):
			return false
		_had[now.get_instance_id()] = HeroLife.number("again_s")
		_rests_s = HeroLife.number("look_rest_s")
		_seen = null
		return false
	_seen = null
	_rests_s -= passed
	if _rests_s > 0.0:
		return false
	var found: Node3D = null
	if not moving:
		found = _nearest(model, THING, HeroLife.number("thing_m"))
	if found == null:
		found = _nearest(model, ALIVE, HeroLife.number("alive_walk_m" if moving else "alive_m"))
	if found == null:
		return false
	_seen = weakref(found)
	_looks_s = HeroLife.number("look_s")
	return true


## Where the head turns for it: up and to the left, measured from the body.
func way(model: WalkerModel) -> Vector2:
	var to: Vector3 = model.global_transform.affine_inverse() * point_of(seen())
	to.y -= EYES_M
	return Vector2(atan2(to.y, maxf(Vector2(to.x, to.z).length(), 0.3)), atan2(-to.x, -to.z))


static func point_of(node: Node3D) -> Vector3:
	var high: float = 0.0
	if node is WalkerModel:
		high = SAT_EYES_M if (node as WalkerModel).is_seated() else EYES_M
	elif node is NpcFigure:
		high = EYES_M
	elif node.is_in_group(ALIVE):
		high = ANIMAL_M
	return node.global_position + Vector3.UP * high


func _nearest(model: WalkerModel, group: StringName, within_m: float) -> Node3D:
	var best: Node3D = null
	var nearest: float = within_m
	for node: Node3D in model.get_tree().get_nodes_in_group(group):
		var away: float = node.global_position.distance_to(model.global_position)
		if away < nearest and node != model and not _had.has(node.get_instance_id()) and _can_see(model, node, within_m):
			best = node
			nearest = away
	return best


static func _can_see(model: WalkerModel, node: Node3D, within_m: float) -> bool:
	if not node.is_inside_tree() or node.global_position.distance_to(model.global_position) > within_m:
		return false
	if not node.is_visible_in_tree() or node.get_world_3d() != model.get_world_3d():
		return false
	if node is Clickable and not (node as Clickable).enabled:
		return false
	var to: Vector3 = model.global_transform.basis.orthonormalized().inverse() * (node.global_position - model.global_position)
	var flat := Vector2(to.x, to.z)
	return flat.length() > 0.25 and absf(atan2(-to.x, -to.z)) < deg_to_rad(HeroLife.number("behind_deg"))
