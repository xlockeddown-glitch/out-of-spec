class_name BenchGlitchLayer
extends Control
## Glitch Pack B on the bench overlay: drops and a line while it rains over the bench, a
## bench game that sways in wet hands, and the web over an as-found nobody looked after.
##
## Only a picture. No score, record or verdict reads any of it: the game's whole panel
## moves, so its needle stays where it was on its scale. Brushing is on this player's own
## screen, never saved or sent.

## The web is off because its instrument is no longer due, not because it was brushed.
signal web_gone

const CHECK_S: float = 0.5
const DROPS: int = 14
const DROP_COLOR := Color(0.62, 0.78, 0.95, 0.5)
const WEB_COLOR := Color(0.93, 0.94, 0.97, 0.6)
## All [PLACEHOLDER].
const BRUSH_TEXT: String = "BRUSH OFF THE WEB"
const WEB_TEXT: String = "A spider has webbed this display. Brush it off to read it."
const BRUSHED_TEXT: String = "Web brushed off. Only the glass was covered and nothing was adjusted, so the as-found stands."
const WET_HANDS_TEXT: String = " Your hands are wet, so the bench game sways. It scores the same."

## The instrument whose as-found is webbed, or "".
var web_id: String = "":
	set(value):
		web_id = value
		queue_redraw()
## The instrument it rains for, or "".
var rain_id: String = ""

## The webs this player brushed, and the farm day they did.
static var _brushed: Array[String] = []
static var _brushed_on: String = ""

var _bench: CalBenchUI
var _panel: Control
var _card: Control
var _games: Array[Control] = []
var _note := Label.new()
var _wait: float = 0.0
var _seconds: float = 0.0
## The game panel moved aside, and by how much.
var _swaying: Control
var _moved: Vector2 = Vector2.ZERO


## Whether a web hides this display from this player.
static func covers(farm: Node, day: int, id: String) -> bool:
	var done: Array[String] = _brushed_today(farm, day)
	return not id in done and done.size() < Glitches.webs_at_most() and id in Glitches.of(farm, day)["webs"]


static func brush(farm: Node, day: int, id: String) -> void:
	var done: Array[String] = _brushed_today(farm, day)
	if not id in done:
		done.append(id)


static func _brushed_today(farm: Node, day: int) -> Array[String]:
	var today: String = "%d:%d" % [farm.world_seed, day]
	if _brushed_on != today:
		_brushed_on = today
		_brushed.clear()
	return _brushed


## Where wet hands hold the panel, from its own place.
static func sway_at(seconds: float) -> Vector2:
	return Vector2(sin(seconds * TAU / 1.9), 0.6 * sin(seconds * TAU / 1.3)) * Glitches.number("rain/sway_px", 6.0)


## Over the bench's `panel` and under its `games`. The rain's line goes under `header`.
func attach(bench: CalBenchUI, panel: Control, header: Control, card: Control, games: Array[Control]) -> void:
	name = "BenchGlitchLayer"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bench = bench
	_panel = panel
	_card = card
	_games = games
	bench.add_child(self)
	bench.move_child(self, panel.get_index() + 1)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_note.name = "RainNote"
	_note.add_theme_font_size_override(&"font_size", 18)
	# On the bench's enamel, like the words on its buttons.
	_note.add_theme_color_override(&"font_color", ScopeTheme.CARD_INK)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.hide()
	header.add_sibling(_note)
	visibility_changed.connect(_on_visibility_changed)


func _on_visibility_changed() -> void:
	if is_visible_in_tree():
		refresh(GameState, GameClock.get_day_index())
	else:
		_sway(null, Vector2.ZERO)


## Asks the farm again: the rain and its line, and whether a shown web still belongs.
func refresh(farm: Node, day: int) -> void:
	_wait = CHECK_S
	rain_id = Glitches.of(farm, day)["rain"]
	_note.visible = rain_id != ""
	if rain_id != "":
		_note.text = Glitches.rain_note(farm, rain_id, day) + (WET_HANDS_TEXT if _wet() else "")
	if web_id != "" and not covers(farm, day, web_id):
		web_id = ""
		web_gone.emit()
	queue_redraw()


## Standing in the rain, with the picture of it wanted. From the Loom the bench is worked
## from afar, so nothing drips on the player.
func _wet() -> bool:
	return rain_id != "" and not _bench.instruments_only and not GameSettings.reduced_effects()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_wait -= delta
	if _wait <= 0.0:
		refresh(GameState, GameClock.get_day_index())
	_seconds += delta
	var wet: bool = _wet()
	var game: Control = _game_up() if wet else null
	_sway(game, sway_at(_seconds) if game != null else Vector2.ZERO)
	if wet:
		queue_redraw()


## The panel of the bench game that is open, or null.
func _game_up() -> Control:
	for game: Control in _games:
		if game.visible:
			for child: Node in game.get_children():
				if child is PanelContainer:
					return child
	return null


## Moves `panel` to `by` from its own place, and puts the last one back.
func _sway(panel: Control, by: Vector2) -> void:
	if _swaying != null and is_instance_valid(_swaying):
		_swaying.position -= _moved
	_swaying = panel
	_moved = by
	if panel != null:
		panel.position += by


func _draw() -> void:
	if _panel == null:
		return
	if web_id != "":
		_draw_web(Rect2(_card.global_position - global_position, _card.size))
	if _wet():
		_draw_drops(Rect2(_panel.position, _panel.size).grow(-14.0))


## Drops running down the bench's glass, each at its own place and speed.
func _draw_drops(glass: Rect2) -> void:
	for i: int in DROPS:
		var at: float = fposmod(_seconds * (0.35 + 0.05 * (i % 5)) + i * 0.37, 1.0)
		var x: float = glass.position.x + glass.size.x * fposmod(i * 0.618, 1.0)
		var y: float = glass.position.y + (glass.size.y - 26.0) * at
		draw_line(Vector2(x, y), Vector2(x, y + 18.0), DROP_COLOR, 2.0)
		draw_circle(Vector2(x, y + 20.0), 4.0, DROP_COLOR)


## A cobweb in two corners of the card, a big one and a small one across from it.
func _draw_web(card: Rect2) -> void:
	_draw_corner(card.position, 0.0, card.size.y * 0.97)
	_draw_corner(card.end, 180.0, card.size.y * 0.7)


## A quarter of a web: spokes from the corner, and sagging threads between them.
func _draw_corner(corner: Vector2, turned: float, reach: float) -> void:
	var spokes: Array[Vector2] = []
	for i: int in 6:
		spokes.append(Vector2.RIGHT.rotated(deg_to_rad(turned + 18.0 * i)) * reach)
		draw_line(corner, corner + spokes[i], WEB_COLOR, 1.5)
	for ring: int in range(1, 8):
		var threads := PackedVector2Array()
		for i: int in spokes.size() - 1:
			var a: Vector2 = spokes[i] * ring / 7.5
			var b: Vector2 = spokes[i + 1] * ring / 7.5
			for step: int in 5:
				var along: float = step / 4.0
				threads.append(corner + a.lerp(b, along) * (1.0 - 0.32 * along * (1.0 - along)))
		draw_polyline(threads, WEB_COLOR, 1.5)
