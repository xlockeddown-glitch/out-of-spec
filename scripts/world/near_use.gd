class_name NearUse
extends Node
## The interact key and button in the rooms under the moons' hubs: they use the nearest thing
## in reach, with the "[E] verb" prompt over it. A room offers each of its Clickables, and adds
## one NearUse. Using a thing is its click, so the mouse, the keyboard, a pad and a guest all go
## the same way.

const GROUP: StringName = &"near_use"
const DO_META: StringName = &"near_use_do"
const CAN_META: StringName = &"near_use_can"
const PRESS_TEXT: String = "Press %s to %s."
const OR_CLICK_TEXT: String = "%s, or click it"

var _room: Node3D
var _walker: Node3D
var _prompt: VerbPrompt
## True once the room is being left: nothing is offered then.
var _leaving: Callable


## Lets interact use `click` while `can` says yes: the same reach its click asks for. `verb` is on
## the prompt, and `what` ends the hint line "Press E to ...".
static func offer(click: Clickable, verb: String, what: String, can: Callable) -> void:
	click.add_to_group(GROUP)
	click.set_meta(CAN_META, can)
	say(click, verb, what)


## New words for a thing already offered.
static func say(click: Clickable, verb: String, what: String) -> void:
	click.verb = verb
	click.set_meta(DO_META, what)


static func join(room: Node3D, walker: Node3D, camera: Camera3D, hint: Label, leaving: Callable) -> NearUse:
	var use := NearUse.new()
	use.name = "NearUse"
	use._room = room
	use._walker = walker
	use._leaving = leaving
	use._prompt = VerbPrompt.new()
	use._prompt.label_camera = camera
	use._prompt.floor_px = -hint.offset_top
	# Two lines of larger words reach higher.
	hint.resized.connect(func() -> void: use._prompt.floor_px = maxf(-hint.offset_top, hint.size.y) if PhoneZoom.is_small() else -hint.offset_top)
	hint.get_parent().add_child(use._prompt)
	room.add_child(use)
	return use


## The thing interact would use now, or null.
func pick() -> Clickable:
	if not is_inside_tree() or bool(_leaving.call()) or SceneSwitcher.swap_pending() or PlaytestNotes.is_typing() \
			or RoverController.input_blocked or VerbPrompt.screen_held(get_tree()):
		return null
	var best: Clickable = null
	var near_m: float = INF
	for node: Node in get_tree().get_nodes_in_group(GROUP):
		var click := node as Clickable
		if click == null or not click.enabled or not _room.is_ancestor_of(click) or not click.is_visible_in_tree():
			continue
		var off: Vector3 = click.global_position - _walker.global_position
		var away_m: float = Vector2(off.x, off.z).length()
		if away_m < near_m and bool((click.get_meta(CAN_META) as Callable).call()):
			best = click
			near_m = away_m
	return best


## The line at the bottom: what the mouse is on, else what interact does here, else `ambient`,
## with the key in place of its %s.
func line(ambient: String) -> String:
	var pad: bool = Controls.shown_pad()
	var hovered: Clickable = Clickable.hovered
	if hovered != null and hovered.hint != "" and not pad:
		return hovered.hint
	var key: String = Controls.prompt(&"interact")
	var item: Clickable = pick()
	var words: String = PRESS_TEXT % [key, item.get_meta(DO_META)] if item != null else ambient % (key if pad else OR_CLICK_TEXT % key)
	return words + "  " + PhobosWalker.hint_text()


func _process(_delta: float) -> void:
	var item: Clickable = pick()
	var camera: Camera3D = get_viewport().get_camera_3d()
	if item == null or camera == null:
		_prompt.clear()
	else:
		_prompt.point_at(camera.unproject_position(item.global_position), item.verb)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"interact"):
		return
	var item: Clickable = pick()
	if item != null:
		get_viewport().set_input_as_handled()
		item.activate()
