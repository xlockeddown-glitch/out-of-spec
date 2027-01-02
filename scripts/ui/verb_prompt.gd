class_name VerbPrompt
extends Label
## One label over the thing the interact key would use: "[E] Calibrate" on the
## keyboard, "[A] Calibrate" on a pad (Controls, at the moment it is shown). A scene
## owns one, points it at a screen position each frame, or clears it. Local only:
## nothing here is saved or sent.

## [PLACEHOLDER] The verb when the target does not name one.
const FALLBACK_VERB: String = "Use"
## [PLACEHOLDER] Pixels the label sits above the point it marks.
const LIFT_PX: float = 56.0
const FONT_SIZE: int = 28
const OUTLINE_PX: int = 8
## [PLACEHOLDER] The label is never closer than this to the screen edge.
const EDGE_PX: float = 24.0
## [PLACEHOLDER] How much of it is left while a level-up firework is over this player.
const UNDER_FIREWORK: float = 0.15
## Place signs (ZoomLabel) join this group so a prompt can move them aside.
const PLACE_LABEL_GROUP: StringName = ZoomLabel.GROUP
## [PLACEHOLDER] How far past the prompt's box a label still counts as under it, px.
const LABEL_CLEAR_PX: float = 12.0

## The area the label stays inside (the world view, not the phone beside it);
## zero keeps it inside its parent.
var corner: Rect2
var limit: Vector2 = Vector2.ZERO
## [PLACEHOLDER] The bottom edge the label keeps clear of (the hint line stands below it), px.
var floor_px: float = 0.0

## The world camera, when the prompt floats over a 3D scene: place labels (group
## PLACE_LABEL_GROUP) that would sit under the prompt are hidden while it shows, then
## shown again. `label_origin` is where that world view starts on screen.
var label_camera: Camera3D = null
var label_origin: Vector2 = Vector2.ZERO

var _hidden_labels: Array[Label3D] = []
var _shown_verb: String = ""
var _shown_action: StringName = &""
var _shown_pad: bool = false
var _shown_tail: String = ""
var _has_text: bool = false


func _init() -> void:
	name = "VerbPrompt"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_theme_color_override(&"font_color", ScopeTheme.INK)
	add_theme_color_override(&"font_outline_color", ScopeTheme.SHADOW)
	add_theme_constant_override(&"outline_size", OUTLINE_PX)
	add_theme_font_size_override(&"font_size", FONT_SIZE)
	process_mode = Node.PROCESS_MODE_ALWAYS
	PhoneZoom.over_world(self)
	theme_changed.connect(reset_size, CONNECT_DEFERRED)
	visible = false


## Hides itself the moment a panel opens or the game pauses: the scene that points
## it stops running while paused, so it cannot be relied on to clear it.
func _process(delta: float) -> void:
	modulate.a = move_toward(modulate.a, UNDER_FIREWORK if LevelUps.over_me() else 1.0, delta * 6.0)
	if visible and screen_held(get_tree()):
		clear()


## "[E] Calibrate": the key or button now in use and the verb ("Use" when it has none).
static func text_for(verb: String, action: StringName = &"interact") -> String:
	if action == &"":
		return verb  # A reason, with no key to press.
	if (action in RoverFuel.OFFER_ACTIONS or action == &"survey") and Controls.shown_pad():
		return "[%s] %s" % [ActionsMenuUI.CHORD_TEXT, verb]
	var key: String = Controls.prompt(action)
	# On a pad the menu path can already spell out the whole verb.
	if verb != "" and key == Controls.MENU_WORDS % verb.to_upper():
		return "[%s]" % key
	return "[%s] %s" % [key, verb if verb != "" else FALLBACK_VERB]


## The verb a target names: its `verb` property, or the fallback.
static func verb_of(target: Object) -> String:
	if target != null and "verb" in target:
		var named: String = str(target.get("verb"))
		if named != "":
			return named
	return FALLBACK_VERB


## True while a menu, panel or mini-game holds the screen, or the game is paused:
## no prompt then.
static func screen_held(tree: SceneTree) -> bool:
	return tree == null or tree.paused or QuestsUI.other_panel_open(tree)


## Whether a place label drawn at `label_px` (its middle, screen px) and about
## `label_size` wide is under the prompt's box `prompt`.
static func label_under(prompt: Rect2, label_px: Vector2, label_size: Vector2) -> bool:
	var box := Rect2(label_px - label_size * 0.5, label_size)
	return prompt.grow(LABEL_CLEAR_PX).intersects(box)


## Hides the place labels under the prompt and shows the ones it left, so a label and its
## own prompt never print on top of each other.
func _clear_labels_under() -> void:
	var now: Array[Label3D] = []
	if label_camera != null and is_instance_valid(label_camera) and is_inside_tree():
		var box := Rect2(position, size)
		for node: Node in get_tree().get_nodes_in_group(PLACE_LABEL_GROUP):
			var label := node as ZoomLabel
			# A sign with no words takes no room (its box would have a height below 0).
			if label == null or label.text == "" or not label.is_inside_tree() or not (label.visible or _hidden_labels.has(label)):
				continue
			if label_camera.is_position_behind(label.global_position):
				continue
			var words: Rect2 = label.box_on(label_camera)
			if label_under(box, label_origin + words.get_center(), words.size):
				now.append(label)
	for label: Label3D in _hidden_labels:
		if is_instance_valid(label) and not now.has(label):
			label.visible = true
	for label: Label3D in now:
		label.visible = false
	_hidden_labels = now


## Marks `screen` (pixels, in this label's parent) with the prompt. Hidden while
## the screen is held. `tail` follows the first line ("  +2 more", more lines). Returns whether it is showing.
func point_at(screen: Vector2, verb: String, action: StringName = &"interact", tail: String = "") -> bool:
	if not is_inside_tree() or screen_held(get_tree()):
		clear()
		return false
	set_words(verb, action, tail)
	# A label measures its new letters only when it is next drawn, so after a small screen it is still too tall.
	if size != get_combined_minimum_size():
		reset_size()
	visible = true
	position = box_at(screen).position
	_clear_labels_under()
	return true


## Sets the words, and the size that follows them, without moving or showing the prompt.
func set_words(verb: String, action: StringName, tail: String) -> void:
	var pad: bool = Controls.shown_pad()
	if not _has_text or verb != _shown_verb or action != _shown_action or pad != _shown_pad or tail != _shown_tail:
		_shown_verb = verb
		_shown_tail = tail
		_shown_action = action
		_shown_pad = pad
		_has_text = true
		text = text_for(verb, action) + tail
		# The size follows the text.
		reset_size()


## The box the prompt would take, with the words it has now, if it marked `screen`.
func box_at(screen: Vector2) -> Rect2:
	var bounds: Vector2 = limit if limit != Vector2.ZERO else get_parent_area_size()
	var at: Vector2 = screen - Vector2(size.x * 0.5, size.y + LIFT_PX)
	var low: float = INF
	if bounds != Vector2.ZERO:
		at.x = clampf(at.x, EDGE_PX, maxf(EDGE_PX, bounds.x - size.x - EDGE_PX))
		low = bounds.y - floor_px - size.y - EDGE_PX
		at.y = clampf(at.y, EDGE_PX, maxf(EDGE_PX, low))
	if corner.has_area() and corner.intersects(Rect2(at, size)):
		# Below the case and its slips, or beside them where there is no room below.
		if corner.end.y + EDGE_PX <= low:
			at.y = corner.end.y + EDGE_PX
		else:
			at.x = maxf(EDGE_PX, corner.position.x - size.x - EDGE_PX)
	return Rect2(at, size)


func _exit_tree() -> void:
	clear()


func clear() -> void:
	visible = false
	if not _hidden_labels.is_empty():
		for label: Label3D in _hidden_labels:
			if is_instance_valid(label):
				label.visible = true
		_hidden_labels.clear()
