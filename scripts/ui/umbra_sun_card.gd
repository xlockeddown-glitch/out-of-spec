class_name UmbraSunCard
extends CanvasLayer
## The corner card for a player at the Umbra Society's Sun card (slice 562): the pinhole picture of the
## Sun with the bite in it, and one line that says the same in words. It takes no click and no key.
## Words and sizes are in data/umbra.json, under "pass_light".

const LAYER: int = 2  # Over the HUD, under the pages' 90.
const SUN := ScopeTheme.AMBER
const CARD := ScopeTheme.ENAMEL_TOP

var pings: PingMarkers
## At a standing stone: its post, and whether the own walker stands near its card. The camp's has no `near`.
var post: int = UmbraSky.CAMP
var near := Callable()
var _camp: UmbraCamp
var _own_walker: Callable
var _panel: PanelContainer
var _picture: Picture
var _title: Label
var _line: Label
var _until_check: float = 0.0
var _wanted: bool = false
var _seen: float = 0.0


## The picture. `moon` is the moon's middle from the Sun's, in pixels; INF with none before it.
class Picture:
	extends Control

	var sun_up: bool = true
	var moon := Vector2.INF
	var sun_radius: float = 0.0
	var moon_radius: float = 0.0

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), CARD)
		if not sun_up:
			return
		var middle: Vector2 = size / 2.0
		draw_circle(middle, sun_radius, SUN, true, -1.0, true)
		# The card's own colour, so only the bite out of the Sun shows.
		if moon.is_finite():
			draw_circle(middle + moon, moon_radius, CARD, true, -1.0, true)


func _init(camp: UmbraCamp, own_walker: Callable) -> void:
	name = "UmbraSunCard"
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS  # So it also gives way to the pause page, which stops the farm.
	_camp = camp
	_own_walker = own_walker


func _ready() -> void:
	_panel = PanelContainer.new()
	_panel.theme = ScopeTheme.theme()
	_panel.theme_type_variation = ScopeTheme.PHONE_CARD
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.position = Vector2(UmbraSky.num("pass_light/left_px"), UmbraSky.num("pass_light/top_px"))
	add_child(_panel)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(column)
	_title = _label(column, int(UmbraSky.num("pass_light/title_font")))
	_title.add_theme_font_override(&"font", ScopeTheme.display_font())
	_title.text = _words("title")
	_picture = Picture.new()
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture.clip_contents = true
	_picture.custom_minimum_size = Vector2.ONE * UmbraSky.num("pass_light/picture_px")
	_picture.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_picture.sun_radius = UmbraSky.num("pass_light/sun_px")
	_picture.moon_radius = _picture.sun_radius * UmbraSky.num("sky/moon_km") / UmbraSky.num("sky/blur_km")
	column.add_child(_picture)
	_line = _label(column, int(UmbraSky.num("pass_light/line_font")))
	_panel.hide()


func _label(column: Control, font_size: int) -> Label:
	var made: Label = ScopeTheme.label("", ScopeTheme.CARD_INK, font_size)
	made.custom_minimum_size.x = UmbraSky.num("pass_light/width_px")
	made.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(made)
	return made


func _words(key: String) -> String:
	return PlayerText.glue(str(DataManager.get_value(UmbraSky.TABLE, "pass_light/" + key, "")))


func _wants_to_show() -> bool:
	if near.is_valid():
		return bool(near.call()) and not QuestsUI.other_panel_open(get_tree())
	if not is_instance_valid(_camp) or not _camp.is_open() or QuestsUI.other_panel_open(get_tree()):
		return false
	var walker := _own_walker.call() as Node3D
	return walker != null and Vector2(walker.global_position.x, walker.global_position.z).distance_to(
			UmbraCamp.CENTER + UmbraCamp.SUN_CARD_AT) <= UmbraSky.num("pass_light/show_m")


func _covers_arrow() -> bool:
	if not is_instance_valid(pings):
		return false
	var box: Rect2 = _panel.get_global_rect().grow(PingMarkers.ARROW_PX * 1.5)
	for mark: PingMarkers.Mark in pings._shown.values():
		if mark.arrow.visible and box.has_point(mark.arrow.position):
			return true
	return false


func _process(delta: float) -> void:
	_until_check -= delta
	if _until_check <= 0.0:
		_until_check = UmbraSky.num("pass_light/check_s")
		_wanted = _wants_to_show()
	if not _wanted and _seen <= 0.0:
		return
	var goal: float = 1.0 if _wanted else 0.0
	_seen = goal if GameSettings.reduced_effects() else move_toward(_seen, goal, delta / UmbraSky.num("pass_light/fade_s"))
	_panel.visible = _seen > 0.0 and not _covers_arrow()
	_panel.modulate.a = _seen
	if _panel.visible:
		_refresh()


## Draws and words the Sun as the clock has it now.
func _refresh() -> void:
	var hour: float = GameClock.get_hour()
	var night: bool = hour <= DataManager.get_number(DayNight.CONFIG_TABLE, "dawn_hour", 0.0) \
			or hour >= DataManager.get_number(DayNight.CONFIG_TABLE, "dusk_hour", GameClock.HOURS_PER_DAY)
	# The pass of the flag shows through the dust, or a storm would cost 11 days.
	var storm: bool = post != UmbraSky.FLAG and Weather.storm_on(GameState.world_seed, GameClock.get_day_index())
	var seen: Dictionary = UmbraPass.at_card(GameClock.elapsed_days, post)
	var key: String = "night" if night else ("storm" if storm else "round")
	night = night or storm
	var moon := Vector2.INF
	if not night and not seen.is_empty():
		var at: Vector2 = seen["at"]
		var whole: float = (UmbraSky.num("sky/blur_km") - UmbraSky.num("sky/moon_km")) / 2.0
		key = "inside" if at.length() <= whole else "bite"
		moon = at * _picture.sun_radius / (UmbraSky.num("sky/blur_km") / 2.0)
	if _picture.sun_up == night or _picture.moon != moon:
		_picture.sun_up = not night
		_picture.moon = moon
		_picture.queue_redraw()
	var words: String = _words(key)
	if _line.text != words:
		_line.text = words
		_panel.reset_size()
