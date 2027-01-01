class_name RoomAnimal
extends MoonAnimal
## An animal of MoonMeetings that lives in a room one walks about in (WalkAreaScene). The scene keeps it with its other
## helpers (cave_jobs) and asks it what the key does.

var scene: WalkAreaScene
var sign: Label3D
var _marker: Node3D
## What the picture followed before it came closer.
var _was_target: Node3D
var _was_offset: float = 0.0


## The animal of this room, or nothing.
static func build(in_scene: WalkAreaScene) -> Array[Node3D]:
	var made: Array[Node3D] = []
	match in_scene.area.id:
		Hairbreadth.ID:
			made.append(BrickTortoise.new(in_scene))
		QuietHouse.ID:
			made.append(SlipperHedgehog.new(in_scene))
	return made


func _init(in_scene: WalkAreaScene, of_kind: String, at: Vector3) -> void:
	super(null, of_kind, at)
	scene = in_scene
	_marker = Node3D.new()
	_marker.name = name + "Marker"


func settle(size: Vector3) -> void:
	super(size)
	place().add_child(_marker)
	arm()


func place() -> Node3D:
	return scene


func player() -> Node3D:
	return scene.walker


func lens() -> IsoCamera:
	return scene.camera


func tell(text: String) -> void:
	scene._toast(text)


func is_leaving() -> bool:
	return scene._leaving


func is_busy() -> bool:
	return scene._busy


func is_asleep() -> bool:
	return false


func too_far() -> String:
	return DataManager.get_value(&"animals", "meetings").closer


func make_click(at: Vector3, size: Vector3, verb: String) -> Clickable:
	var made := Clickable.new()
	made.collision_layer = 8
	made.collision_mask = 0
	made.hint = "%s: %s" % [words().name, verb]
	made.verb = verb
	made.position = at
	var form := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	form.shape = box
	made.add_child(form)
	add_child(made)
	return made


func make_sign(high_m: float) -> Label3D:
	var made := TunnelLook.label(words().sign, Vector3.UP * high_m, HairbreadthArt.CREAM)
	add_child(made)
	return made


func shows_sign() -> bool:
	return stage == Stage.IDLE and distance() > near_m


## The room has its own way to say what the key works on, so what the mouse is on does not matter.
func pick() -> Clickable:
	return click if stage == Stage.IDLE and is_free() and distance() <= near_m else null


func go(to: Stage) -> void:
	super(to)
	scene._hint_dirty = true


# --- What the scene asks of its helpers ------------------------------------------------

## What the key does here: {"at", "call", "hint"}, or empty.
func target() -> Dictionary:
	var on := pick()
	if on == null:
		return {}
	return {"at": global_position, "call": on.activate, "hint": "[%s] %s  %s" % [Controls.prompt(&"interact"), words().name, on.verb]}


func layout() -> void:
	if stage == Stage.IDLE and day != GameClock.get_day_index():
		make_plan()


func show_friend(_player_id: String) -> void:
	pass


func _look(delta: float) -> void:
	var camera := lens()
	if camera != null and _close == 0.0:
		_wide_m = camera.ortho_size_m
		_was_target = camera.target
		_was_offset = camera.v_offset
	super(delta)


## How far to the side of the player it stays in sight, from where the camera is.
const CLEAR_M: float = 1.15
## To the right in the picture, along the floor.
const ACROSS := Vector3(0.7071, 0.0, -0.7071)
const TO_CAMERA := Vector3(0.7071, 0.0, 0.7071)


## Whether the player stands between it and the camera when it is at `at`.
func is_hidden_at(at: Vector3) -> bool:
	var off := player().global_position - at
	return absf(off.dot(ACROSS)) < CLEAR_M - 0.05 and off.dot(TO_CAMERA) > -0.2 and off.length() < 3.5


## Where the picture looks when it is close.
func middle() -> Vector3:
	return global_position + Vector3.UP * 0.5


func _aim(camera: IsoCamera, share: float) -> void:
	if not is_instance_valid(_was_target):
		return
	_marker.global_position = _was_target.global_position.lerp(middle(), share)
	camera.v_offset = lerpf(_was_offset, 0.0, share)
	camera.target = _marker if share > 0.0 else _was_target
