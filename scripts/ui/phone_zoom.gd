class_name PhoneZoom
extends CanvasLayer
## Makes the pages big enough for a small screen. The pages are drawn for 1920 x 1080, and on a
## phone their keys come out about 19 pixels high. While the window is small, this makes the open
## page as wide as the screen, makes its keys tall enough for a finger, and shows keys to move
## up and down, and one to close it, when the page no longer fits. On a larger window it does nothing at all.
## A page that already sizes itself for a small screen is left alone. Every size is a [PLACEHOLDER].

## A window with fewer pixels than this to a unit is a small one. 1280 x 720 has 0.67.
const SMALL: float = 0.55
## Below this nobody can read or tap anything (160 pixels high): it is a window without a screen.
const TINY: float = 0.15
## How high a key has to be, in pixels of the screen.
const KEY: float = 48.0
## How high words have to be, in pixels of the screen.
const WORDS: float = 12.0
## Never larger than this, however narrow the page is.
const MOST: float = 2.6
const EDGE: float = 12.0
## How often the keys are looked over again: a page makes new ones as it goes.
const LOOK_EVERY: float = 0.2
## For a page that is not over a game, like the title: those are not in the modal group.
const GROUP: StringName = &"phone_zoom_page"
## A page with this meta makes its own words and keys larger.
const OWN_FIT: StringName = &"phone_own_fit"
## A card with this meta makes itself larger and its letters with it (see SideCardUI._fit).
const OWN_LETTERS: StringName = &"phone_own_letters"
## Letters drawn at less than one pixel to a unit sit between the pixels of the screen and look soft.
## On a card with OWN_LETTERS they are made this many times as fine [PLACEHOLDER].
const FINE: float = 2.0
## A page with this meta has nothing behind it, so there is no key to close it.
const NO_CLOSE: StringName = &"phone_no_close"
## A page with this meta belongs to play: it keeps to the right, so the middle of the world stays in view.
const AT_RIGHT: StringName = &"phone_at_right"
## A page that leaves the open field phone visible beside it.
const BESIDE_PHONE: StringName = &"phone_beside"
## A bar with this meta stays at the bottom of the screen, off the view it is used with.
const AT_BOTTOM: StringName = &"phone_at_bottom"
## A page with this meta asks for a press at the right moment: it is only made as large as still fits
## on the screen whole, so its key never has to be scrolled to.
const WHOLE: StringName = &"phone_whole"
const OLD_KEY: StringName = &"phone_zoom_key"
const OLD_WORDS: StringName = &"phone_zoom_words"
const OLD_PLACE: StringName = &"phone_zoom_place"
## Keys a page places by hand, or keeps tall on a page that sizes itself. See `tall`.
const TALL_KEYS: StringName = &"phone_tall_key"
const OLD_TALL: StringName = &"phone_zoom_tall"
const SMALL_X: StringName = &"phone_small_x"
## Words that stand over the world, on no page. See `over_world`.
const OVER_WORLD: StringName = &"phone_over_world"
## What paints its own words, and how large its units were when it last did. See `drawn`.
const DRAWN: StringName = &"phone_drawn_words"
const DRAWN_AT: StringName = &"phone_drawn_at"
## Where a page that paints all of itself put its card, and how large, when it last painted. See `lay`.
const LAID: StringName = &"phone_laid"

static var _shown: PhoneZoom  # the one with its keys on the screen
## Optional observer for the phone readability test. Receives the arguments used to paint the word.
static var word_probe: Callable

var _on: bool = false  # a page that is gone leaves nothing in _host to ask
var _whole: bool = false  # see WHOLE
var _host: Control
var _panel: Control
var _fine: bool = false  # the letters of a card with OWN_LETTERS are finer now
var _down: float = 0.0
var _wait: float = 0.0
var _seen: Array[Node] = []  # the pages that showed when last looked at
var _inner: Dictionary[Node, Array] = {}  # what is inside a page, until something comes or goes
var _under: Dictionary[Control, float] = {}  # how far down a page was when another came over it
var _focused: Control
var _wanted: Control  # a row to bring into view
const OWN_PRESS: StringName = &"phone_close_press"
var _steered: bool = false  # the last press came from the keyboard or a pad
var _stretched: bool = false  # a tall key or words over the world are larger than they were made
var _painted: bool = false  # words that pages paint themselves may be larger than they were made
var _keys := VBoxContainer.new()
var _close_key: Button
var _up_key: Button
var _down_key: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000  # after the page has placed itself
	_keys.visible = false
	_keys.add_theme_constant_override(&"separation", 24)
	_keys.theme = PaperTheme.theme()
	add_child(_keys)
	_close_key = _strip_key("Close", close_page, func(key: Button, mid: Vector2, r: float) -> void:
		key.draw_line(mid - Vector2(r, r), mid + Vector2(r, r), PaperTheme.TITLE_INK, r * 0.4, true)
		key.draw_line(mid + Vector2(-r, r), mid + Vector2(r, -r), PaperTheme.TITLE_INK, r * 0.4, true))
	_up_key = _arrow(-1.0)
	_down_key = _arrow(1.0)
	get_tree().node_added.connect(_changed)
	get_tree().node_removed.connect(_changed)


func _changed(node: Node) -> void:
	if node is Control:
		_inner.clear()


## Once for each size: what shows but has no words of its own any more would ask again every frame.
func _paint_again() -> void:
	for node: Node in get_tree().get_nodes_in_group(DRAWN):
		var on := node as CanvasItem
		var at: float = _drawn_at(on)
		# What is hidden paints itself when it shows.
		if on.is_visible_in_tree() and not is_equal_approx(at, on.get_meta(DRAWN_AT)):
			on.set_meta(DRAWN_AT, at)
			on.queue_redraw()


## Walking through the phone takes longer than all the rest, and it is open all through play.
func _inside(page: Node) -> Array:
	if not _inner.has(page):
		_inner[page] = page.find_children("*", "Control", true, false)
	return _inner[page]


func _exit_tree() -> void:
	_let_go()
	_shorten_keys()


## Marks a key for a finger on a small screen, where the rest of this cannot do it: one with a place
## of its own, which grows about its middle but stays on its page, or one on a page that sizes itself.
## `small_x` moves a key sideways on a small window, where its usual place has no room for it.
static func tall(key: Control, small_x: float = NAN) -> void:
	key.add_to_group(TALL_KEYS)
	if not is_nan(small_x):
		key.set_meta(SMALL_X, small_x)


## Marks words that stand over the world, on no page: they are made larger where they stand.
static func over_world(words: Control) -> void:
	words.add_to_group(OVER_WORLD)


## How much larger words of this many units have to be on a small screen. 1 on a larger window.
static func words_scale(units: float) -> float:
	return maxf(1.0, WORDS / (units * pixels())) if is_small() else 1.0


## The size for words that `on` paints itself: `units`, or more where a small screen needs more.
## `zoom` is how much larger it paints by itself. It paints again when the window or the page changes size.
static func drawn(on: CanvasItem, units: int, zoom: float = 1.0) -> int:
	on.add_to_group(DRAWN)
	var at: float = _drawn_at(on)
	on.set_meta(DRAWN_AT, at)
	return maxi(units, ceili(WORDS / (at * zoom))) if at > 0.0 else units


## A line of text centered on a point, measured with the font that will paint it.
static func word_box(font: Font, words: String, px: int, middle: Vector2) -> Rect2:
	var extent: Vector2 = font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px)
	return Rect2(middle - extent * 0.5, extent)


static func paint_word(on: Control, font: Font, at: Vector2, words: String, align: HorizontalAlignment,
		width: float, px: int, ink: Color, art: Transform2D = Transform2D.IDENTITY) -> void:
	on.draw_string(font, at, words, align, width, px, ink)
	if word_probe.is_valid():
		word_probe.call(on, font, at, words, align, width, px, art)


## Pixels of the screen to one of its units. 0 on a larger window, where nothing changes.
static func _drawn_at(on: CanvasItem) -> float:
	return pixels() * on.get_global_transform().get_scale().y if is_small() else 0.0


## How large a page that paints all of itself may be to fit in `room`: never more than it was made
## on a larger window, and as large as fits on a small one.
static func page_scale(made: Vector2, room: Vector2) -> float:
	return minf(MOST if is_small() else 1.0, minf(room.x / made.x, room.y / made.y))


## Everything a page paints after this is from `corner` on and `zoom` times as large. Called while it
## paints, and written down on the page, so a test can see where it was painted.
static func lay(on: CanvasItem, corner: Vector2, zoom: float) -> void:
	on.draw_set_transform(corner, 0, Vector2.ONE * zoom)
	on.set_meta(LAID, Transform2D(0, Vector2.ONE * zoom, 0, corner))


## How high a key has to be on a screen that has no page to make larger. 0 on a larger window.
static func key_height() -> float:
	return ceilf(KEY / pixels()) if is_small() else 0.0


static func is_small() -> bool:
	return pixels() < SMALL and pixels() > TINY


## Pixels of the screen to a unit.
static func pixels() -> float:
	return (Engine.get_main_loop() as SceneTree).root.get_stretch_transform().get_scale().y


func _process(delta: float) -> void:
	if is_small():
		_painted = true
		_paint_again()
	else:
		if _painted:
			_painted = false
			_paint_again()
		if _on:
			_let_go()
		_under.clear()
		_shorten_keys()
		_refine()
		return
	_wait -= delta
	var pages: Array[Node] = _pages()
	# Looking inside the pages takes a while, so only when one came or went, or now and then.
	if _wait <= 0.0 or pages != _seen or _on and not _still_open():
		_wait = LOOK_EVERY
		_seen = pages
		_look(pages)
	if _on:
		_place()
	_refine()
	_stretch_keys()


## Finer letters while a card that fits itself is open, also in a laptop's window.
func _refine() -> void:
	var fine: bool = false
	if not _on:
		for node: Node in get_tree().get_nodes_in_group(QuestsUI.MODAL_GROUP):
			var card := node as Control
			if card != null and card.has_meta(OWN_LETTERS) and card.is_visible_in_tree() and card.get_viewport() == get_tree().root:
				fine = fine or pixels() * card.get_global_transform().get_scale().y < 0.99
	if fine:
		get_tree().root.oversampling_override = pixels() * FINE
	elif _fine and not _on:
		get_tree().root.oversampling_override = 0.0
	_fine = fine


## Every frame, after the page has its size: a few keys, and their page may still be opening.
func _stretch_keys() -> void:
	for node: Node in get_tree().get_nodes_in_group(TALL_KEYS):
		var key := node as Control
		if key.get_viewport() != get_tree().root:
			continue
		if not key.has_meta(OLD_TALL):
			key.set_meta(OLD_TALL, [key.custom_minimum_size.y, key.size.y, key.position])
		var old: Array = key.get_meta(OLD_TALL)
		var scaled: float = key.get_global_transform().get_scale().y
		if scaled <= 0.0:
			continue
		var least: float = ceilf(KEY / (pixels() * scaled))
		_stretched = true
		if key.get_parent() is Container:
			key.custom_minimum_size.y = maxf(old[0], least)
		else:
			var high: float = maxf(old[1], least)
			key.custom_minimum_size.y = maxf(old[0], least)
			key.size.y = high
			var y: float = old[2].y - (high - old[1]) / 2.0
			var page := key.get_parent() as Control
			if page != null and page.size.y >= high:
				y = minf(y, page.size.y - high)
			key.position = Vector2(key.get_meta(SMALL_X, old[2].x), y)
		_enlarge(key, ceili(WORDS / (pixels() * scaled)))
	for node: Node in get_tree().get_nodes_in_group(OVER_WORLD):
		var words := node as Control
		var scaled: float = words.get_global_transform().get_scale().y
		if scaled > 0.0 and words.get_viewport() == get_tree().root:
			_stretched = true
			_enlarge(words, ceili(WORDS / (pixels() * scaled)))


func _shorten_keys() -> void:
	if not _stretched or not is_inside_tree():
		return
	_stretched = false
	for node: Node in get_tree().get_nodes_in_group(TALL_KEYS):
		if not node.has_meta(OLD_TALL):
			continue
		var key := node as Control
		var old: Array = key.get_meta(OLD_TALL)
		key.remove_meta(OLD_TALL)
		_give_back_words(key)
		key.custom_minimum_size.y = old[0]
		if not key.get_parent() is Container:
			key.size.y = old[1]
			key.position = old[2]
	for node: Node in get_tree().get_nodes_in_group(OVER_WORLD):
		_give_back_words(node as Control)


func _input(event: InputEvent) -> void:
	if event.has_meta(OWN_PRESS):
		return  # a tap on Close, not a player at the keyboard
	if event is InputEventMouseButton or event is InputEventScreenTouch:
		_steered = false
	elif event.is_pressed() and (event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion):
		_steered = true


func _still_open() -> bool:
	return is_instance_valid(_host) and is_instance_valid(_panel) and _panel.is_visible_in_tree()


## Every page that is not hidden. Many are made once and only shown when they are needed.
func _pages() -> Array[Node]:
	# Of two on the same layer the last is taken, and that has to be the one over the game.
	return (get_tree().get_nodes_in_group(GROUP) + get_tree().get_nodes_in_group(QuestsUI.MODAL_GROUP)).filter(func(it: Node) -> bool:
		if it is CanvasItem:
			return (it as CanvasItem).is_visible_in_tree()
		return not it is CanvasLayer or (it as CanvasLayer).visible)


## Whether a tap is meant for the keys beside the page. A page that takes every tap asks this first.
static func takes(event: InputEvent) -> bool:
	return event is InputEventMouse and is_instance_valid(_shown) and _shown._keys.visible \
			and _shown._keys.get_global_rect().has_point((event as InputEventMouse).position)


## Brings a row into view when the page it is on is higher than the screen.
static func bring(row: Control) -> void:
	if _moves(row):
		_shown._wanted = row


## Moves the page on by what a list on it could not scroll any further.
static func push(list: Control, units: float) -> void:
	if _moves(list):
		_shown._down += units * _shown._host.scale.y


static func _moves(it: Control) -> bool:
	return is_instance_valid(_shown) and _shown._on and _shown._keys.visible \
			and is_instance_valid(_shown._panel) and _shown._panel.is_ancestor_of(it)


## Finds the page on top and makes its keys tall enough.
func _look(pages: Array[Node]) -> void:
	var host: Control = null
	var panel: Control = null
	var top: int = -1000
	for node: Node in pages:
		if node.get_viewport() != get_tree().root:
			continue
		var found: Control = panel_of(node)
		# A card that fits itself still covers the older pages: one behind it is left alone.
		var own: Control = node as Control if node.has_meta(OWN_LETTERS) else null
		if found == null and own == null:
			continue
		var layer: CanvasLayer = (found if found != null else own).get_canvas_layer_node()
		var at: int = layer.layer if layer != null else 0
		if at >= top:
			top = at
			panel = found
			host = host_of(found, node) if found != null else null
			_close_key.visible = not node.has_meta(NO_CLOSE)
			_whole = node.has_meta(WHOLE)
	if host == null and _on or host != _host or panel != _panel:
		for page: Variant in _under.keys():
			if not is_instance_valid(page) or not (page as Control).is_visible_in_tree():
				_under.erase(page)
		if _on and _still_open():
			_under[_panel] = _down
		_let_go()
		_host = host
		_panel = panel
		_down = _under.get(panel, 0.0) if panel != null else 0.0
		_under.erase(panel)
		_on = _host != null
		if _on:
			_host.set_meta(OLD_PLACE, [_host.offset_left, _host.offset_top, _host.offset_right, _host.offset_bottom])
	if _on:
		layer = top + 1
		_grow_keys()
		_grow_words()


## The largest panel of a page that does not fill the screen. Null when the page has none, or
## when it already sizes itself.
func panel_of(page: Node) -> Control:
	if page.has_meta(OWN_FIT):
		return null
	var from: Node = page
	if page is Control and page.get_child_count() == 0:
		from = page.get_parent()  # only the shade is in the group
	if not (from is Control or from is CanvasLayer):
		return null
	var best: Control = null
	var most: float = 0.0
	var room: Vector2 = page.get_viewport().get_visible_rect().size
	# A small page can be the panel itself.
	for node: Node in ([from] if from is Control else []) + _inside(from):
		var it := node as Control
		if not (it is PanelContainer or it is Panel or it is NotebookPaper) or not it.is_visible_in_tree():
			continue
		if it.size.x >= room.x - 2.0 and it.size.y >= room.y - 2.0:
			continue
		if _scrolled_past(it):
			continue
		if it.size.x * it.size.y > most:
			most = it.size.x * it.size.y
			best = it
	if best == null:
		return null
	var host: Control = host_of(best, page)
	var up: Node = best
	while up is Control:
		# A page may swell a little as it opens. More than that is its own fit for the screen.
		if up != host or not host.has_meta(OLD_PLACE):
			if absf((up as Control).scale.x - 1.0) > 0.05:
				return null
		if up == host:
			break
		up = up.get_parent()
	return best


## A card taller than the list that scrolls it is not the page, however large it is.
static func _scrolled_past(panel: Control) -> bool:
	var up: Node = panel.get_parent()
	while up is Control:
		if up is ScrollContainer and panel.size.y > (up as Control).size.y + 1.0:
			return true
		up = up.get_parent()
	return false


## What is made larger: the page itself, or on a layer the part of it that holds the panel.
static func host_of(panel: Control, page: Node) -> Control:
	var host: Control = panel
	while host != page and host.get_parent() is Control:
		host = host.get_parent()
	return host


func _grow_keys() -> void:
	var least: float = ceilf(KEY / (pixels() * _zoom(_room())))
	for node: Node in _inside(_panel):
		var key := node as Control
		if not (key is BaseButton or key is Slider or key is LineEdit):
			continue
		# One with a place of its own is part of a picture.
		if not key.get_parent() is Container or key.custom_minimum_size.y >= least:
			continue
		if not key.has_meta(OLD_KEY):
			key.set_meta(OLD_KEY, key.custom_minimum_size.y)
		key.custom_minimum_size.y = least


## A wide page is not made much larger, so its smallest words are given a larger letter. One with a
## place of its own keeps its size: there may be no room around it.
func _grow_words() -> void:
	var least: int = ceili(WORDS / (pixels() * _zoom(_room())))
	for node: Node in _inside(_panel):
		if node.get_parent() is Container:
			_enlarge(node as Control, least)


## Only ever larger than the page made them, and smaller again when the page itself is made larger.
static func _enlarge(it: Control, least: int) -> void:
	for part: StringName in _word_parts(it):
		var now: int = it.get_theme_font_size(part)
		var old: Dictionary = it.get_meta(OLD_WORDS, {})
		if not old.has(part) or now != old[part].given:
			if now >= least:
				continue
			old[part] = { "own": now if it.has_theme_font_size_override(part) else 0, "size": now, "given": now }
			it.set_meta(OLD_WORDS, old)
		var next: int = maxi(least, old[part].size)
		if next != now:
			old[part].given = next
			it.add_theme_font_size_override(part, next)


static func _give_back_words(it: Control) -> void:
	var old: Dictionary = it.get_meta(OLD_WORDS, {})
	for part: StringName in old:
		if it.get_theme_font_size(part) != old[part].given:
			continue  # the page has given it another size since
		if old[part].own > 0:
			it.add_theme_font_size_override(part, old[part].own)
		else:
			it.remove_theme_font_size_override(part)
	if not old.is_empty():
		it.remove_meta(OLD_WORDS)


static func _word_parts(it: Control) -> Array[StringName]:
	if it is Label or it is Button or it is LineEdit or it is TextEdit:
		return [&"font_size"]
	if it is RichTextLabel:
		return [&"normal_font_size", &"bold_font_size", &"italics_font_size", &"bold_italics_font_size"]
	return []


func _room() -> Vector2:
	var room := _keys.get_viewport_rect().size
	if _host.get_meta(BESIDE_PHONE, false):
		for hud: FieldPhoneHUD in get_tree().get_nodes_in_group(FieldPhoneHUD.PHONE_GROUP):
			if hud.get_viewport() == _host.get_viewport() and hud.is_visible_in_tree() and not hud.put_away:
				room.x = minf(room.x, hud.get_global_rect().position.x)
	return room


func _zoom(room: Vector2) -> float:
	var wide: float = minf(MOST, (room.x - EDGE * 2.0) / maxf(1.0, _panel.size.x))
	if _whole:
		wide = minf(wide, (room.y - EDGE * 2.0) / maxf(1.0, _panel.size.y))
	elif _panel.size.y * wide > room.y - EDGE * 2.0:
		wide = minf(MOST, (room.x - EDGE * 3.0 - KEY / pixels()) / maxf(1.0, _panel.size.x))
	return maxf(1.0, wide)


func _place() -> void:
	var room: Vector2 = _room()
	var zoom: float = _zoom(room)
	var side: float = KEY / pixels()
	var inside: Rect2 = _host.get_global_transform().affine_inverse() * _panel.get_global_rect()
	var tall: float = inside.size.y * zoom
	var over: float = maxf(0.0, tall - (room.y - EDGE * 2.0))
	if over < 1.0:
		over = 0.0  # a page made to fit exactly is a hair too high by rounding, and has nothing to scroll
	_follow_focus(zoom, inside, room)
	_down = clampf(_down, 0.0, over)
	var left: float = room.x - (side + EDGE if over > 0.0 else 0.0)
	var corner := Vector2((left - inside.size.x * zoom) / 2.0, EDGE - _down if over > 0.0 else (room.y - tall) / 2.0)
	if _host.has_meta(AT_RIGHT):
		corner.x = left - inside.size.x * zoom - EDGE
	if _panel.has_meta(AT_BOTTOM) and over == 0.0:
		corner.y = room.y - tall - EDGE
	_host.scale = Vector2.ONE * zoom
	get_tree().root.oversampling_override = pixels() * zoom  # or the letters are blurred
	_host.global_position = corner - inside.position * zoom
	_keys.visible = over > 0.0
	if _keys.visible:
		_shown = self
		for key: Button in [_close_key, _up_key, _down_key]:
			key.custom_minimum_size = Vector2(side, side * 1.3)
		_keys.size = Vector2.ZERO
		_keys.position = Vector2(room.x - side - EDGE, (room.y - _keys.get_combined_minimum_size().y) / 2.0)
		_up_key.disabled = _down <= 0.0
		_down_key.disabled = _down >= over


## Someone who plays with keys or a pad never touches the arrows: the page follows what is picked.
## Most pages pick CLOSE as they open, and that must not start them at the bottom.
func _follow_focus(zoom: float, inside: Rect2, room: Vector2) -> void:
	var now: Control = get_viewport().gui_get_focus_owner()
	var picked: bool = now != _focused and _steered
	_focused = now
	if is_instance_valid(_wanted):
		now = _wanted
		picked = true
	_wanted = null
	if not picked or now == null or not _panel.is_ancestor_of(now):
		return
	var at: Rect2 = _host.get_global_transform().affine_inverse() * now.get_global_rect()
	var top: float = (at.position.y - inside.position.y) * zoom
	var bottom: float = top + at.size.y * zoom
	if top < _down:
		_down = top - EDGE
	elif bottom > _down + room.y - EDGE * 2.0:
		_down = bottom - room.y + EDGE * 3.0


## Moves the page by most of a screen, so the last line read is still there.
func move(way: float) -> void:
	_down += way * _keys.get_viewport_rect().size.y * 0.6


## Presses Esc: CLOSE itself may be further down than the screen shows. It is the real key, as a page
## over another page keeps every key to itself, but not always an action without one.
func close_page() -> void:
	var keys: Array = InputMap.action_get_events(&"ui_cancel").filter(func(it: InputEvent) -> bool: return it is InputEventKey)
	for down: bool in [true, false]:
		var press: InputEvent = InputEventAction.new() if keys.is_empty() else keys[0].duplicate()
		if press is InputEventAction:
			(press as InputEventAction).action = &"ui_cancel"
		press.set(&"pressed", down)
		press.set_meta(OWN_PRESS, true)
		Input.parse_input_event(press)


func _let_go() -> void:
	_keys.visible = false
	if _on:
		get_tree().root.oversampling_override = 0.0
	if is_instance_valid(_host):
		_host.scale = Vector2.ONE
		for node: Node in _host.find_children("*", "Control", true, false):
			if node.has_meta(OLD_KEY):
				(node as Control).custom_minimum_size.y = node.get_meta(OLD_KEY)
				node.remove_meta(OLD_KEY)
			_give_back_words(node as Control)
		# The offsets and not the position: the window may have another size by now.
		if _host.has_meta(OLD_PLACE):
			var old: Array = _host.get_meta(OLD_PLACE)
			for side: int in 4:
				_host.set_offset(side as Side, old[side])
			_host.remove_meta(OLD_PLACE)
	_on = false
	_host = null
	_panel = null
	_wanted = null
	_focused = null
	_steered = false


func _arrow(way: float) -> Button:
	return _strip_key("Move up" if way < 0.0 else "Move down", move.bind(way), func(key: Button, mid: Vector2, r: float) -> void:
		var shade: Color = ScopeTheme.CARD_INK_MUTED if key.disabled else PaperTheme.TITLE_INK
		key.draw_colored_polygon(PackedVector2Array([mid + Vector2(0, r * way), mid + Vector2(-r, -r * way * 0.7), mid + Vector2(r, -r * way * 0.7)]), shade))


func _strip_key(words: String, pressed: Callable, picture: Callable) -> Button:
	var key: Button = ScopeTheme.button("")
	key.focus_mode = Control.FOCUS_NONE
	key.tooltip_text = words
	key.pressed.connect(pressed)
	key.draw.connect(func() -> void: picture.call(key, key.size / 2.0, key.size.x * 0.24))
	_keys.add_child(key)
	return key
