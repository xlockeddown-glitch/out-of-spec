class_name NorthMark
extends Control
## A small N at the end of a line, pointing to where north runs on the farm's picture: the
## hints say "28 m SE", and the camera is turned. The camera never turns, so it stands still.
## Farm only (main_farm.gd makes one). View only.

## [PLACEHOLDER] The box, its room to the phone's left edge and the picture's foot, and the letter, px.
const BOX_PX: float = 60.0
const GAP_PX: float = 12.0
const UP_PX: float = 130.0
const FONT_SIZE: int = 24
## North on the ground, as (x, z): the way PlaceBearing counts it.
const NORTH := Vector2(0.0, -1.0)

var way: Vector2 = Vector2.UP

var _hud: Control


## The mark for a farm screen: `hud` is the phone it stands beside, `camera` the world's.
static func make(hud: Control, camera: IsoCamera) -> NorthMark:
	var mark := NorthMark.new()
	mark.name = "NorthMark"
	mark._hud = hud
	mark.way = QuestGuide.screen_way(Basis.from_euler(Vector3(deg_to_rad(camera.pitch_deg), deg_to_rad(camera.yaw_deg), 0.0)), Vector2.ZERO, NORTH)
	return mark


func _ready() -> void:
	add_to_group(ZoomLabel.COVER)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(BOX_PX, BOX_PX)
	GameSettings.bus().phone_changed.connect(_stand_by_phone)
	_stand_by_phone()
	get_viewport().size_changed.connect(_stand_by_phone)
	if _hud != null:
		_hud.item_rect_changed.connect(_stand_by_phone)


## Left of the phone, over the end of the hint line.
func _stand_by_phone() -> void:
	var foot: float = get_viewport_rect().size.y
	var right: float = _hud.global_position.x if _hud != null and not GameSettings.put_away() else get_viewport_rect().size.x
	var by: float = PhoneZoom.words_scale(FONT_SIZE)
	scale = Vector2.ONE * by
	# A larger toolbar can be as wide as the screen, so this stands over it.
	var up: float = maxf(UP_PX, FarmToolbar.height() + GAP_PX) if by > 1.0 else UP_PX
	global_position = Vector2(right - GAP_PX - BOX_PX * by, foot - up - BOX_PX * by)


func _draw() -> void:
	draw_style_box(ScopeTheme.chip_box(ScopeTheme.GLASS_LINE), Rect2(Vector2.ZERO, size))
	var middle: Vector2 = size * 0.5
	var font: Font = ThemeDB.fallback_font
	# The line from the foot to just short of the letter, which stands at its north end.
	draw_line(middle - way * 24.0, middle + way * 2.0, ScopeTheme.INK, 3.0, true)
	var wide: float = font.get_string_size("N", HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE).x
	var tall: float = font.get_ascent(FONT_SIZE) * 0.7
	draw_string(font, middle + way * 14.0 + Vector2(-wide * 0.5, tall * 0.5), "N", HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, ScopeTheme.INK)
