class_name Asterisk
extends Node3D
## Asterisk the goat as a model, for the cute look: breathing, blinking, an ear that flicks and a
## head that turns now and then to see who is reading. Only looks, never a rule or a body. It lives
## in the town's own scene, so nothing runs while nobody is there, and with reduced effects it
## stands still.

const NEEDED: Array[String] = ["body", "head", "eyes", "eyes_shut", "ear_l", "ear_r", "tail"]
const BREATH_S: float = 3.4
const FLICK_EVERY_S: float = 5.3
const FLICK_S: float = 0.45
const LOOK_EVERY_S: float = 11.0
## The part of that time its head is turned, coming and going included.
const LOOK_S: float = 4.5
const LOOK_RAD: float = 0.34

static var model_path: String = "res://assets/voxels_cute/asterisk.glb"

var _nodes: Dictionary[String, MeshInstance3D] = {}
var _time: float = 0.0


## The goat, facing +X as the plain one does, or null where the model cannot be used.
static func build() -> Asterisk:
	var found: Dictionary = TadahArt.parts(model_path, NEEDED)
	if found.is_empty():
		return null
	var goat := Asterisk.new()
	var turned := Node3D.new()
	turned.rotation.y = -PI * 0.5  # the model looks along -Z
	goat.add_child(turned)
	for part_name: String in NEEDED:
		var on_head: bool = part_name.begins_with("e")
		var parent: Node3D = goat._nodes["head"] if on_head else turned
		var at: Vector3 = found[part_name]["at"] - (found["head"]["at"] if on_head else Vector3.ZERO)
		goat._nodes[part_name] = TadahArt.hang(found, part_name, parent, at)
	goat.pose(0.0)
	return goat


func _ready() -> void:
	GameSettings.bus().connect(&"reduced_effects_changed", _on_reduced_effects_changed)
	_on_reduced_effects_changed(GameSettings.reduced_effects())


func _process(delta: float) -> void:
	_time += delta
	pose(_time)


func pose(time: float) -> void:
	var breath: float = sin(TAU * time / BREATH_S)
	_nodes["body"].scale = Vector3(1.0 + 0.010 * breath, 1.0 + 0.004 * breath, 1.0)
	var look: float = fmod(time, LOOK_EVERY_S) - (LOOK_EVERY_S - LOOK_S)
	var turn: float = smoothstep(0.0, 0.8, look) * (1.0 - smoothstep(LOOK_S - 0.8, LOOK_S, look))
	_nodes["head"].rotation = Vector3(0.012 * breath, LOOK_RAD * turn, 0.05 * turn)
	var flick: float = fmod(time, FLICK_EVERY_S) - (FLICK_EVERY_S - FLICK_S)
	var ear: float = absf(sin(TAU * flick / FLICK_S)) * 0.5 if flick > 0.0 else 0.0
	_nodes["ear_l"].rotation.z = -ear
	_nodes["ear_r"].rotation.z = ear * 0.3
	_nodes["tail"].rotation.y = 0.05 * breath
	_nodes["eyes_shut"].visible = fmod(time, CastArt.BLINK_EVERY_S) > CastArt.BLINK_EVERY_S - CastArt.BLINK_S
	_nodes["eyes"].visible = not _nodes["eyes_shut"].visible


func _on_reduced_effects_changed(reduced: bool) -> void:
	set_process(not reduced)
	if reduced:
		_time = 0.0
		pose(0.0)
