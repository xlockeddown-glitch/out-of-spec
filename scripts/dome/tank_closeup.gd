class_name TankCloseup
extends Node
## A closer look at a tank: a click on one brings the dome's camera up to its spider, framed in the
## part of the screen that the tank's panel, the status card and the hint line leave free. Closing
## the panel, Esc, B or a click on nothing takes it back to exactly where it was. With the feeder cup
## in hand (FeederBox) a click on her own tank feeds her and stays, and a roach in with her is in the
## picture too. Only this player's own picture: nothing here is sent, saved or counted. Every number
## is [PLACEHOLDER].

## Seconds a glide takes. With reduced effects it is a cut.
const GLIDE_S: float = 0.6
## Close up the lens is longer than the room's, so the spider is not bent by it.
const FOV: float = 34.0
## How much of the free part of the screen the spider fills, across the tighter way.
const FILL: float = 0.72
## Degrees the lens looks down at one on the floor, and at one flat on her cork.
const PITCH: float = 30.0
const PITCH_CLIMBER: float = 6.0
## No closer look where the panel leaves less than this, in the panel's own pixels.
const MIN_FREE_PX: float = 200.0
## Kept clear around a panel, the card and the hint line.
const GAP_PX: float = 16.0
## From the top of BACK to the top of the key under it.
const CORNER_STEP_PX: float = 64.0
## A phone makes the corner keys' letters as if they were this small.
const KEY_LETTERS: float = 15.0
## A panel at the lower left ends this far over the screen's foot (the hint line is there), and
## comes no nearer its top than this.
const PANEL_FOOT_PX: float = 88.0
const PANEL_EDGE_PX: float = 24.0
## The spider may move this share of the lens's distance before the lens goes after her. With reduced
## effects the lens then cuts to her; otherwise it trails her by half of it, with no step.
const FOLLOW: float = 0.05
## How fast the lens closes on where it should be while it follows, per second.
const FOLLOW_RATE: float = 4.0
## Seconds between looks for somebody who has walked in front of the lens.
const LOOK_S: float = 0.3
## How far around the line of sight counts as in front, in shares of the spider's size.
const SIGHT: float = 0.6
## A part of her own tank that is around her and at least this share of the largest such part is
## its glass or frame.
const SHELL: float = 0.5
## A part of her tank that ends under this share of her height is what she stands on.
const BED: float = 0.25
## The lens never comes nearer than this, in metres.
const NEAREST: float = 0.25
## [PLACEHOLDER] The way back when no panel is open, with the key or button for it.
const BACK_TEXT: String = "BACK  (%s)"
## [PLACEHOLDER] The key under it, which opens the page for the home's hide, plants, soil and background.
const DECORATE_TEXT: String = "DECORATE  (%s)"
const DECORATE: StringName = &"rover_dig"  # nothing is dug in here
## [PLACEHOLDER] The hint line while close: with mouse and keys (the key for back), with the pad (the
## buttons to use and for back), and beside an open panel.
const HINT_KEYS: String = "Up close. Click another tank to look at it. Click anywhere else, or press %s, to step back."
const HINT_SILK: String = "Up close. Her silk is ready: click her to take it. Click anywhere else, or press %s, to step back."
const HINT_PAD: String = "Up close. D-pad and %s: another tank. %s: step back."
const HINT_PANEL: String = "Up close. Close the panel to step back."
const HINT_CUP_PAD: String = "Feeder cup in hand. D-pad: pick a tank. %s: feed her. %s: step back."
const HINT_CUP: String = "Feeder cup in hand. Click her to feed her, or another tank to feed that one. %s: step back."
const HINT_PICK: String = "  ·  %s: step back"
## Behind the hint line while close, so it reads over a bright floor.
const PLATE := Color(0.03, 0.05, 0.06, 0.8)

var camera: Camera3D
var pointer: DomePadPointer
## The dome's status card and its hint line.
var card: Control
var hint: Control

## Click -> { "tank": Node3D, "subjects": Array[Node3D], "panel": Control }.
var _watched: Dictionary[Clickable, Dictionary] = {}
## The tank the lens is at, or going to. Null at home and on the way back.
var _at: Clickable
## True from the first step away until the lens is home again.
var _away: bool = false
var _home: Transform3D
var _home_fov: float = 0.0
var _from: Transform3D
var _from_fov: float = 0.0
var _from_near: float = 0.0
var _goal: Transform3D
## Where the lens should be by where she is now, less the slack she has (FOLLOW).
var _want: Transform3D
var _goal_fov: float = 0.0
var _t: float = 1.0
## 0.0 at home, 1.0 close.
var _near: float = 0.0
## The tank last clicked, while the panel that click opened is up.
var _asked: Clickable
var _panel_seen: bool = false
var _look_wait: float = 0.0
## What stood in front of the lens, and how see-through it was before.
var _faded: Dictionary[int, float] = {}
var _back: Button
var _decorate: Button
## The page that key opened. The lens stays here while it is up.
var _page: HomeDecorUI
var _plate: StyleBoxFlat
var _plated: bool = false


func setup(dome_camera: Camera3D, ui: Node, pad_pointer: DomePadPointer, status_card: Control, hint_line: Control) -> void:
	camera = dome_camera
	pointer = pad_pointer
	card = status_card
	hint = hint_line
	_back = _corner_key(ui, "CloseupBack", 24.0, leave)
	_decorate = _corner_key(ui, "CloseupDecorate", 24.0 + CORNER_STEP_PX, func() -> void: decorate())
	_plate = StyleBoxFlat.new()
	_plate.bg_color = PLATE
	_plate.set_corner_radius_all(8)
	_plate.set_content_margin_all(8.0)


func _corner_key(ui: Node, called: String, top: float, pressed: Callable) -> Button:
	var key: Button = PlanBoardUI._button("")
	key.name = called
	key.theme = ScopeTheme.theme()
	key.focus_mode = Control.FOCUS_NONE  # the pad has its own buttons, and its pick stays in the room
	key.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 24)
	key.offset_bottom += top - key.offset_top
	key.offset_top = top
	key.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	key.pressed.connect(pressed)
	key.hide()
	ui.add_child(key)
	return key


## The home the lens is at, as HomeDecor knows it, or "" where there is nothing to decorate: the pairing
## tank is nobody's home.
func home_shown() -> String:
	if _at == null or not _watched.has(_at) or not is_instance_valid(_watched[_at]["tank"]):
		return ""
	var tank: Node = _watched[_at]["tank"]
	var key: String = (tank as Terrarium)._tank_key() if tank is Terrarium else (tank as DisplayTank).species_id if tank is DisplayTank else ""
	return key if key != "" and SpiderCare.lives_here(GameState, key) else ""


## Opens the page for this home, or for the one the care bed's panel was about. The lens waits where it is,
## so the change is there to see afterwards.
func decorate(tank_key: String = "") -> void:
	var home_key: String = tank_key if tank_key != "" else home_shown()
	if home_key == "" or is_instance_valid(_page):
		return
	_panel_seen = false
	_page = HomeDecorUI.open(_back.get_parent(), home_key)


## A click on `click` looks at the first of `subjects` that is to be seen in `tank`. `panel` is the
## panel that the same click may open.
func watch(click: Clickable, tank: Node3D, subjects: Array[Node3D], panel: Control = null) -> void:
	_watched[click] = { "tank": tank, "subjects": subjects, "panel": panel }
	click.clicked.connect(_on_clicked.bind(click))
	click.done_instead.connect(_on_instead.bind(click))


## The tank the lens is at or going to, or null.
func tank_shown() -> Clickable:
	return _at


## True until the lens is back where it was.
func is_away() -> bool:
	return _away


## Where the lens goes back to.
func home() -> Transform3D:
	return _home if _away else camera.global_transform


## The room's own fov, for the shape the screen has now.
func set_room_fov(fov: float) -> void:
	if not _away:
		camera.fov = fov
		return
	_home_fov = fov
	if _at == null:
		_goal_fov = fov


func _on_clicked(click: Clickable) -> void:
	if camera == null or not camera.is_inside_tree() or not camera.current:
		return
	var panel: Control = _panel_of(click)
	_asked = click
	if panel != null and panel.is_visible_in_tree():
		_look.call_deferred(click)  # once the panel that this click opened has its size
	else:
		_look(click)


## While close, a click that did something else to another tank (fed its spider) still takes the lens
## there. Her own tank keeps it; so does a tank with nobody to see.
func _on_instead(click: Clickable) -> void:
	if _at != null and click != _at and camera.current and not _pose(click, free_rect(click)).is_empty():
		_look(click)


## What the dome's hint line says while close and nothing else has the line, or "" at home.
func hint_text() -> String:
	if _at == null:
		return ""
	var panel: Control = _panel_of(_at)
	if panel != null and panel.is_visible_in_tree():
		return HINT_PANEL
	if Controls.shown_pad():
		return HINT_PAD % [Controls.prompt(&"interact"), Controls.prompt(&"ui_cancel")]
	# The cup has its own line (cup_hint), so what a click does instead here is her silk.
	return (HINT_SILK if _at.instead.is_valid() else HINT_KEYS) % Controls.prompt(&"ui_cancel")


## The line while close with the feeder cup in hand: the box is out of reach from here, so it
## names what a click does here.
func cup_hint() -> String:
	if _at == null:
		return ""
	if Controls.shown_pad():
		return HINT_CUP_PAD % [Controls.prompt(&"interact"), Controls.prompt(&"ui_cancel")]
	return HINT_CUP % Controls.prompt(&"ui_cancel")


## True when a mouse click on this thing would only step back from here: the tank the lens is at
## (without the feeder cup) and all that is not a tank or a thing in this one. The hint line then
## says so, and not what the thing would do from the room.
func click_steps_back(thing: Clickable) -> bool:
	if _at == null or thing == null or not _watched.has(_at):
		return false
	if thing == _at:
		return not _at.instead.is_valid()
	return not _watched.has(thing) and not (_watched[_at]["tank"] as Node).is_ancestor_of(thing)


## What goes after the name of the pad's pick on the hint line while close: the way back.
func pick_tail() -> String:
	var panel: Control = _panel_of(_at)
	if _at == null or (panel != null and panel.is_visible_in_tree()):
		return ""
	return HINT_PICK % Controls.prompt(&"ui_cancel")


# Untyped: the tank can be freed while the click waits.
func _look(waiting: Variant) -> void:
	if not is_instance_valid(waiting) or not is_inside_tree():
		return
	var click := waiting as Clickable
	var free: Rect2 = free_rect(click)
	if _pose(click, free).is_empty():
		# Nobody to look at there (an empty tank, a spider in her burrow or away, no room by the panel).
		if _at != null and _at != click:
			leave()
		return
	if not _away:
		_home = camera.global_transform
		_home_fov = camera.fov
		_away = true
	_at = click
	_panel_seen = false
	_look_wait = 0.0
	if pointer != null:
		pointer.always_seen = click
	_aim(true, 0.0)
	_move(0.0)


## Back to where the lens was.
func leave() -> void:
	if _at == null:
		return
	_at = null
	_from = camera.global_transform
	_from_fov = camera.fov
	_from_near = _near
	_goal = _home
	_goal_fov = _home_fov
	_t = 0.0
	_back.hide()
	_decorate.hide()
	_move(0.0)


func _process(delta: float) -> void:
	advance(delta)


## One frame of it. A test may call this with any step.
func advance(delta: float) -> void:
	if camera == null:
		return
	if _at == null and _asked != null:
		_look_again()
	if _at != null:
		if _must_leave():
			leave()
		else:
			_aim(false, delta)
	if _at != null:
		_look_wait -= delta
		if _look_wait <= 0.0:
			_look_wait = LOOK_S
			_clear_the_view()
		_show_back()
	_show_plate()
	_move(delta)


## The panel of the tank last clicked is still open and now there is somebody in it to look at:
## the pair that has just been let in, say.
func _look_again() -> void:
	if not is_instance_valid(_asked) or not _watched.has(_asked):
		_asked = null
		return
	var panel: Control = _panel_of(_asked)
	if panel == null or not panel.is_visible_in_tree():
		_asked = null
	elif _asked.enabled and camera.current and not QuestsUI.other_panel_open(get_tree(), panel):
		_look(_asked)


func _must_leave() -> bool:
	if not is_instance_valid(_at) or not _watched.has(_at):
		return true
	if not (_at.enabled and _at.is_inside_tree() and _at.is_visible_in_tree()):
		return true
	if not camera.current:
		return true  # the house wing has its own
	var panel: Control = _panel_of(_at)
	var open: bool = panel != null and panel.is_visible_in_tree()
	if open:
		_panel_seen = true
	elif _panel_seen:
		return true
	if is_instance_valid(_page):
		return false
	# The pause menu, a forced message, another console: the room is theirs.
	return QuestsUI.other_panel_open(get_tree(), panel)


func _panel_of(click: Clickable) -> Control:
	if click == null or not _watched.has(click):
		return null
	var panel: Variant = _watched[click]["panel"]
	return panel as Control if is_instance_valid(panel) else null


func _show_back() -> void:
	var panel: Control = _panel_of(_at)
	var wanted: bool = (panel == null or not panel.is_visible_in_tree()) and not is_instance_valid(_page)
	_decorate.visible = wanted and home_shown() != ""
	if _decorate.visible:
		var words: String = DECORATE_TEXT % Controls.prompt(DECORATE)
		if _decorate.text != words:
			_decorate.text = words
	if wanted:
		var text: String = BACK_TEXT % Controls.prompt(&"ui_cancel")
		if _back.text != text:
			_back.text = text
		_size_keys()
	if _back.visible != wanted:
		_back.visible = wanted


## On a phone both keys are large enough for a finger, and their letters larger than the least for
## words: the display font is drawn small for its size.
func _size_keys() -> void:
	var high: float = maxf(CORNER_STEP_PX - GAP_PX / 2.0, PhoneZoom.key_height())
	if is_equal_approx(_back.custom_minimum_size.y, high):
		return
	for key: Button in [_back, _decorate]:
		key.custom_minimum_size.y = high
		key.add_theme_font_size_override(&"font_size", ceili(20.0 * PhoneZoom.words_scale(KEY_LETTERS)))
		key.offset_top = PANEL_EDGE_PX + (0.0 if key == _back else high + GAP_PX / 2.0)
		key.offset_bottom = key.offset_top + high


## Sets the goal by where she is now. A fresh look glides there. After that the lens goes after her
## without a new glide: she has a little slack, and past it the goal trails her and closes in softly.
## While she pounces the aim holds still.
func _aim(fresh: bool, delta: float) -> void:
	var pose: Dictionary = _pose(_at, free_rect(_at))
	if pose.is_empty():
		leave()
		return
	var target: Transform3D = pose["transform"]
	if fresh:
		_from = camera.global_transform
		_from_fov = camera.fov
		_from_near = _near
		_goal = target
		_want = target
		_goal_fov = FOV
		_t = 0.0
		_look_wait = 0.0
		return
	var dish: SpiderDish = _dish_of(_at)
	if dish != null and dish.pouncing():
		return
	var slack: float = FOLLOW * float(pose["distance"])
	var off: Vector3 = target.origin - _want.origin
	if GameSettings.reduced_effects():
		if off.length() > slack or target.basis.z.dot(_want.basis.z) <= 0.999:
			_want = target
		_goal = _want
		return
	if off.length() > slack / 2.0:
		_want.origin = target.origin - off.normalized() * slack / 2.0
	if target.basis.z.dot(_want.basis.z) <= 0.999:
		_want.basis = target.basis
	if not _goal.is_equal_approx(_want):
		_goal = _goal.interpolate_with(_want, 1.0 - exp(-delta * FOLLOW_RATE))


## Her dish and roach (SpiderDish), where the tank has them.
func _dish_of(click: Clickable) -> SpiderDish:
	if click == null or not _watched.has(click) or not is_instance_valid(_watched[click]["tank"]):
		return null
	return (_watched[click]["tank"] as Node).get_node_or_null(^"SpiderDish") as SpiderDish


## The hint line gets a dark plate behind it while close.
func _show_plate() -> void:
	var wanted: bool = _at != null
	if wanted == _plated or hint == null or not is_instance_valid(hint):
		return
	_plated = wanted
	if wanted:
		hint.add_theme_stylebox_override(&"normal", _plate)
	else:
		hint.remove_theme_stylebox_override(&"normal")


func _move(delta: float) -> void:
	if not _away:
		return
	_t = 1.0 if GameSettings.reduced_effects() else minf(_t + delta / GLIDE_S, 1.0)
	var w: float = smoothstep(0.0, 1.0, _t)
	_near = lerpf(_from_near, 1.0 if _at != null else 0.0, w)
	if _t < 1.0:
		camera.global_transform = _from.interpolate_with(_goal, w)
		camera.fov = lerpf(_from_fov, _goal_fov, w)
	else:
		camera.global_transform = _goal
		camera.fov = _goal_fov
		if _at == null:
			_near = 0.0
			_away = false
			if pointer != null:
				pointer.always_seen = null
	_fade()


func _exit_tree() -> void:
	if _away and camera != null and is_instance_valid(camera):
		if camera.is_inside_tree():
			camera.global_transform = _home
		camera.fov = _home_fov
	_at = null
	_away = false
	_near = 0.0
	_fade()
	_show_plate()
	if pointer != null and is_instance_valid(pointer):
		pointer.always_seen = null


# --- The ways back when no panel is open ---

func _unhandled_input(event: InputEvent) -> void:
	if _at == null or PlaytestNotes.is_typing() or is_instance_valid(_page):
		return
	var panel: Control = _panel_of(_at)
	if panel != null and panel.is_visible_in_tree():
		return
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		leave()
	elif event.is_action_pressed(DECORATE) and home_shown() != "":
		get_viewport().set_input_as_handled()
		decorate()
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed \
			and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		# The lens is inside the box that takes this tank's clicks, and the rest of the room is at
		# an odd angle from here. So a click is for another tank (straight there), for something
		# to pick up in this one, for her own tank with the feeder cup in hand (she is fed, and the
		# lens stays), or else the way back.
		get_viewport().set_input_as_handled()
		if Clickable.clicks_held():
			return  # the key that brought the lens here came with this click
		var spot: Vector2 = (event as InputEventMouseButton).position
		var found: Clickable = _under(spot)
		# A tank that stands behind her is not what a click on her is for.
		var hers: bool = on_her(spot)
		if found != null and ((_watched[_at]["tank"] as Node).is_ancestor_of(found) or (_watched.has(found) and not hers)):
			found.activate()
		elif _at.instead.is_valid() and (hers or on_her_tank(spot)):
			_at.activate()
		else:
			leave()


## True when this spot of the screen is on the one in the tank the lens is at, or on the roach in
## with her.
func on_her(spot: Vector2) -> bool:
	if _at == null or not _watched.has(_at):
		return false
	var from: Vector3 = camera.project_ray_origin(spot)
	var way: Vector3 = camera.project_ray_normal(spot)
	var roots: Array = []
	for subject: Variant in _watched[_at]["subjects"]:
		if is_instance_valid(subject) and (subject as Node3D).is_inside_tree():
			roots.append(subject)
	var dish: SpiderDish = _dish_of(_at)
	if dish != null and dish.roach_seen() != null:
		roots.append(dish.roach_seen())
	for root: Node in roots:
		for part: Node in [root] + root.find_children("*", "GeometryInstance3D", true, false):
			var shape := part as GeometryInstance3D
			if shape == null or not _solid(shape) or not shape.is_visible_in_tree() or shape.get_aabb().size == Vector3.ZERO:
				continue
			# In the shape's own space, so a turned spider has no bloated box.
			var inverse: Transform3D = shape.global_transform.affine_inverse()
			if shape.get_aabb().intersects_ray(inverse * from, inverse.basis * way) != null:
				return true
	return false


## True when this spot of the screen is on the glass of the tank the lens is at.
func on_her_tank(spot: Vector2) -> bool:
	if _at == null or not _watched.has(_at):
		return false
	var glass: Node = (_watched[_at]["tank"] as Node).get_node_or_null(^"TankModel")
	if glass == null:
		return false
	var from: Vector3 = camera.project_ray_origin(spot)
	var way: Vector3 = camera.project_ray_normal(spot)
	for part: Node in [glass] + glass.find_children("*", "GeometryInstance3D", true, false):
		var shape := part as GeometryInstance3D
		if shape == null or not _solid(shape) or not shape.is_visible_in_tree():
			continue
		var box: AABB = shape.global_transform * shape.get_aabb()
		if box.has_point(from) or box.intersects_ray(from, way) != null:
			return true
	return false


## The thing to click under this spot of the screen as the lens sees it now, past the box of the
## tank it is at.
func _under(spot: Vector2) -> Clickable:
	var world: World3D = camera.get_world_3d()
	if world == null or world.direct_space_state == null:
		return null
	var ray := PhysicsRayQueryParameters3D.create(camera.project_ray_origin(spot),
		camera.project_ray_origin(spot) + camera.project_ray_normal(spot) * camera.far)
	ray.collide_with_areas = true
	ray.collide_with_bodies = false
	ray.collision_mask = _at.collision_layer
	ray.exclude = [_at.get_rid()]
	var hit: Dictionary = world.direct_space_state.intersect_ray(ray)
	var found: Clickable = hit.get("collider") as Clickable
	return found if found != null and found.enabled else null


# --- Where the lens goes ---

## The part of the screen that this tank's open panel, the card and the hint line leave free.
func free_rect(click: Clickable) -> Rect2:
	var free: Rect2 = camera.get_viewport().get_visible_rect()
	free.position = Vector2.ZERO
	if hint != null and hint.is_visible_in_tree():
		var line: Rect2 = hint.get_global_rect()
		if line.position.y > free.size.y / 2.0:
			# As if the line had one row: a second row of words must not nudge the lens.
			var row: float = hint.get_line_height() + hint.get_theme_stylebox(&"normal").get_minimum_size().y
			free.size.y = line.end.y - minf(line.size.y, row) - GAP_PX
	var panel: Control = _panel_of(click) if _watched.has(click) else null
	if panel != null and panel.is_visible_in_tree():
		var boxes: Array[Node] = panel.find_children("*", "PanelContainer", true, false)
		free = _beside(free, (boxes[0] as Control).get_global_rect() if not boxes.is_empty() else panel.get_global_rect())
	if card != null and card.is_visible_in_tree():
		free = _beside(free, card.get_global_rect())
	return free


## How tall a panel at the lower left may be, so that it stays under the dome's status card (its
## sibling, where there is one) and over the hint line.
static func panel_room(panel: Control) -> float:
	var top: float = PANEL_EDGE_PX
	var status: Control = status_card(panel)
	if status != null:
		top = status.get_global_rect().end.y + GAP_PX
	return panel.get_viewport_rect().size.y - PANEL_FOOT_PX - top


## The dome's status card, when this panel is in the dome and the card shows.
static func status_card(panel: Control) -> Control:
	var status: Control = panel.get_parent().get_node_or_null(^"StatusPanel") as Control if panel.get_parent() != null else null
	return status if status != null and status.is_visible_in_tree() else null


## The largest part of `free` that is clear of `taken`.
static func _beside(free: Rect2, taken: Rect2) -> Rect2:
	var box: Rect2 = taken.grow(GAP_PX)
	if not free.intersects(box):
		return free
	var best := Rect2(free.position, Vector2.ZERO)
	for part: Rect2 in [
			Rect2(free.position, Vector2(box.position.x - free.position.x, free.size.y)),
			Rect2(Vector2(box.end.x, free.position.y), Vector2(free.end.x - box.end.x, free.size.y)),
			Rect2(free.position, Vector2(free.size.x, box.position.y - free.position.y)),
			Rect2(Vector2(free.position.x, box.end.y), Vector2(free.size.x, free.end.y - box.end.y))]:
		if part.size.x > 0.0 and part.size.y > 0.0 and part.get_area() > best.get_area():
			best = part
	return best


## The corners of everything that is to be seen of the one in this tank, in the room's metres.
func subject_points(click: Clickable) -> PackedVector3Array:
	var points := PackedVector3Array()
	if not _watched.has(click):
		return points
	for subject: Variant in _watched[click]["subjects"]:
		if not is_instance_valid(subject) or not (subject as Node3D).is_inside_tree():
			continue
		for part: Node in [subject] + (subject as Node).find_children("*", "GeometryInstance3D", true, false):
			var shape := part as GeometryInstance3D
			if shape == null or not _solid(shape) or not shape.is_visible_in_tree():
				continue
			var box: AABB = shape.get_aabb()
			if box.size == Vector3.ZERO:
				continue
			for i: int in 8:
				points.append(shape.global_transform * box.get_endpoint(i))
		if not points.is_empty():
			break
	return points


## What the lens frames: her, and the roach in with her while it is there.
func framed_points(click: Clickable) -> PackedVector3Array:
	var points: PackedVector3Array = subject_points(click)
	var dish: SpiderDish = _dish_of(click)
	var roach: Node3D = dish.roach_seen() if dish != null else null
	if points.is_empty() or roach == null:
		return points
	for part: Node in roach.find_children("*", "GeometryInstance3D", true, false):
		var shape := part as GeometryInstance3D
		for i: int in 8:
			points.append(shape.global_transform * shape.get_aabb().get_endpoint(i))
	return points


## A model, a box or a sign: what has a shape of its own. Not sparks or mist.
static func _solid(shape: GeometryInstance3D) -> bool:
	return shape is MeshInstance3D or shape is CSGShape3D or shape is SpriteBase3D or shape is Label3D \
		or shape is MultiMeshInstance3D


## The side of the tank that faces the room: the lens looks in through that glass.
func _front(tank: Node3D, from: Vector3) -> Vector3:
	var to_room: Vector3 = ((_home.origin if _away else camera.global_position) - from) * Vector3(1.0, 0.0, 1.0)
	# A burrow is dug along one glass, and she looks out through it, wherever in it she is.
	var glass := tank.get_node_or_null("TankModel") as ModelSlot
	if glass != null and TankRoom.is_deep(glass):
		var dug: Vector3 = (glass.global_basis.z * Vector3(1.0, 0.0, 1.0)).normalized()
		if dug.dot(to_room) > 0.0:
			return dug
	var best := Vector3.BACK
	var most: float = -INF
	for axis: Vector3 in [tank.global_basis.x, -tank.global_basis.x, tank.global_basis.z, -tank.global_basis.z]:
		var flat: Vector3 = (axis * Vector3(1.0, 0.0, 1.0)).normalized()
		if flat.dot(to_room) > most:
			most = flat.dot(to_room)
			best = flat
	return best


## { "transform", "distance" } for the lens at this tank with `free` to show her in, or {} when
## there is nobody to look at or no room to show her.
func _pose(click: Clickable, free: Rect2) -> Dictionary:
	if not _watched.has(click) or minf(free.size.x, free.size.y) < MIN_FREE_PX:
		return {}
	var points: PackedVector3Array = framed_points(click)
	if points.is_empty():
		return {}
	var bounds := AABB(points[0], Vector3.ZERO)
	for point: Vector3 in points:
		bounds = bounds.expand(point)
	var middle: Vector3 = bounds.get_center()
	var climbs: bool = bounds.size.y > maxf(bounds.size.x, bounds.size.z)
	var pitch: float = deg_to_rad(PITCH_CLIMBER if climbs else PITCH)
	var back: Vector3 = _front(_watched[click]["tank"], middle) * cos(pitch) + Vector3.UP * sin(pitch)
	var turn: Basis = Basis.looking_at(-back, Vector3.UP)
	var view: Vector2 = camera.get_viewport().get_visible_rect().size
	var tan_v: float = tan(deg_to_rad(FOV) / 2.0)
	var tan_h: float = tan_v * view.x / view.y
	# The free part as the lens has it: -1 to 1 each way, up is up.
	var want := Vector2(free.get_center().x / view.x * 2.0 - 1.0, 1.0 - free.get_center().y / view.y * 2.0)
	var half: Vector2 = free.size / view * FILL
	var seen := PackedVector3Array()
	var front_most: float = -INF
	for point: Vector3 in points:
		var local: Vector3 = turn.inverse() * (point - middle)
		seen.append(local)
		front_most = maxf(front_most, local.z)
	# The lens's place in its own axes, from her middle. A few rounds settle it.
	var at := Vector3(0.0, 0.0, front_most + bounds.get_longest_axis_size() * 3.0)
	for i: int in 8:
		var box: Rect2 = _seen_box(seen, at, tan_h, tan_v)
		var grow: float = maxf(box.size.x / (2.0 * half.x), box.size.y / (2.0 * half.y))
		at.z = maxf(front_most + (at.z - front_most) * grow, front_most + NEAREST)
		box = _seen_box(seen, at, tan_h, tan_v)
		at.x += (box.get_center().x - want.x) * at.z * tan_h
		at.y += (box.get_center().y - want.y) * at.z * tan_v
	return { "transform": Transform3D(turn, middle + turn * at), "distance": at.z }


## The box around the points as a lens at `at` has them, -1 to 1 each way.
static func _seen_box(points: PackedVector3Array, at: Vector3, tan_h: float, tan_v: float) -> Rect2:
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	for point: Vector3 in points:
		var deep: float = maxf(at.z - point.z, 0.001)
		var spot := Vector2((point.x - at.x) / (deep * tan_h), (point.y - at.y) / (deep * tan_v))
		low = low.min(spot)
		high = high.max(spot)
	return Rect2(low, high - low)


# --- Nothing in front of the lens ---

## What would be in front of the lens: the glass and frame of her own tank, the signs that show
## through everything, and whatever else stands between the lens's place and her. Not the room, and
## not her water dish or the roach in with her.
func in_the_way() -> Array[GeometryInstance3D]:
	var found: Array[GeometryInstance3D] = []
	if _at == null or not is_instance_valid(_at) or not _watched.has(_at):
		return found
	var points: PackedVector3Array = subject_points(_at)
	if points.is_empty():
		return found
	var bounds := AABB(points[0], Vector3.ZERO)
	for point: Vector3 in points:
		bounds = bounds.expand(point)
	var tank: Node3D = _watched[_at]["tank"]
	var dish: Node3D = _dish_of(_at)
	if tank is ShowTank:
		dish = (tank as ShowTank).dish()
	var around: float = bounds.get_longest_axis_size() * SIGHT
	var shells: Array[GeometryInstance3D] = []
	var largest: float = 0.0
	for node: Node in camera.get_parent().find_children("*", "GeometryInstance3D", true, false):
		var shape := node as GeometryInstance3D
		if not _solid(shape) or not shape.is_visible_in_tree():
			continue
		if _shows_through(shape):
			found.append(shape)
			continue
		var box: AABB = shape.global_transform * shape.get_aabb()
		if tank.is_ancestor_of(shape):
			if TankRoom.in_her_soil(shape):
				continue
			if _is_subject(shape) or (dish != null and dish.is_ancestor_of(shape)):
				continue
			if box.encloses(bounds):
				shells.append(shape)
				largest = maxf(largest, box.get_volume())
				continue
			if box.end.y <= bounds.position.y + bounds.size.y * BED:
				continue  # what she stands on
			# A plush spider is round, so her middle is outside the bark she holds on to: what
			# touches her and lies behind her middle stays.
			var sight: Vector3 = bounds.get_center() - _goal.origin
			if box.intersects(bounds) and (box.get_center() - bounds.get_center()).dot(sight) > 0.0:
				continue
		if box.has_point(bounds.get_center()):
			continue  # the room around her, or the bed she stands on
		box = box.grow(around)
		if box.has_point(_goal.origin) or box.intersects_segment(_goal.origin, bounds.get_center()):
			found.append(shape)
	for shell: GeometryInstance3D in shells:
		# Her bed and what is on it are as wide as the tank, but far less tall than its glass.
		if (shell.global_transform * shell.get_aabb()).get_volume() >= largest * SHELL:
			found.append(shell)
	return found


static func _shows_through(shape: GeometryInstance3D) -> bool:
	return (shape is Label3D and (shape as Label3D).no_depth_test) \
		or (shape is SpriteBase3D and (shape as SpriteBase3D).no_depth_test)


func _is_subject(shape: Node) -> bool:
	for subject: Variant in _watched[_at]["subjects"]:
		if is_instance_valid(subject) and (subject == shape or (subject as Node).is_ancestor_of(shape)):
			return true
	return false


func _clear_the_view() -> void:
	var now: Array[GeometryInstance3D] = in_the_way()
	for shape: GeometryInstance3D in now:
		if not _faded.has(shape.get_instance_id()):
			_faded[shape.get_instance_id()] = shape.transparency
	for id: int in _faded.keys():
		var shape := instance_from_id(id) as GeometryInstance3D
		if shape == null:
			_faded.erase(id)
		elif not shape in now:
			shape.transparency = _faded[id]
			_faded.erase(id)
	_fade()


## What is in the way goes as the lens comes near, and is back when it is home.
func _fade() -> void:
	for id: int in _faded.keys():
		var shape := instance_from_id(id) as GeometryInstance3D
		if shape != null:
			shape.transparency = lerpf(_faded[id], 1.0, _near)
		if shape == null or not _away:
			_faded.erase(id)


## What is out of the picture now.
func faded() -> Array[GeometryInstance3D]:
	var out: Array[GeometryInstance3D] = []
	for id: int in _faded:
		var shape := instance_from_id(id) as GeometryInstance3D
		if shape != null:
			out.append(shape)
	return out
