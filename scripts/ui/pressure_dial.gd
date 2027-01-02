class_name PressureDial
extends Control
## A round pressure gauge face (slice 384), by default 0 to GaugeRules.FULL_SCALE_KPA over a 270 deg
## sweep like the claim's kg dial: a green painted band, a needle and, when a reference has
## been read, a triangle at the reference reading. Knows nothing of the well, so the river
## pump (slice 389) can use it too. Sizes and colours are [PLACEHOLDER].

const SWEEP_DEG: float = 270.0
const START_DEG: float = 135.0  # 0 kPa at the lower left; screen angles run clockwise
const MAJOR_KPA: float = 50.0
const MINOR_KPA: float = 10.0
const FACE := Color("#fff1d3")
const INK := Color("#2b2420")
const BAND := Color("#3d9a5c")
const NEEDLE := Color("#943e2b")
const MARKER := Color("#1f5f9e")

var full_scale: float = GaugeRules.FULL_SCALE_KPA
var major: float = MAJOR_KPA
var minor: float = MINOR_KPA
var value: float = 0.0
var lo: float = 0.0
var hi: float = 0.0
## The reference reading; below 0 when there is none.
var marker: float = -1.0
var unit: String = "kPa"


func set_reading(reading: float, band_lo: float, band_hi: float, reference: float = -1.0) -> void:
	value = reading
	lo = band_lo
	hi = band_hi
	marker = reference
	queue_redraw()


## The screen angle (radians, clockwise from +X) of `kpa` on the face, held on the scale.
static func angle_for(kpa: float, maximum: float = GaugeRules.FULL_SCALE_KPA) -> float:
	var t: float = clampf(kpa / maximum, 0.0, 1.0)
	return deg_to_rad(START_DEG + SWEEP_DEG * t)


## 1 when every major mark has room for its number in letters of `px`, 2 when every other one has.
func numbers_every(radius: float, px: int) -> int:
	var apart: float = radius * 0.62 * deg_to_rad(SWEEP_DEG) * major / full_scale
	return 1 if apart > px * 1.9 else 2


func _draw() -> void:
	var middle: Vector2 = size * 0.5
	var radius: float = minf(size.x, size.y) * 0.5 - 6.0
	if radius <= 8.0:
		return
	var font: Font = get_theme_default_font()
	draw_circle(middle, radius + 4.0, ScopeTheme.GOLD)
	draw_circle(middle, radius, FACE)
	if hi > lo:
		draw_arc(middle, radius * 0.86, angle_for(lo, full_scale), angle_for(hi, full_scale), 32, BAND, radius * 0.09, true)
	var px: int = PhoneZoom.drawn(self, maxi(14, int(radius * 0.11)))
	var every: int = numbers_every(radius, px)
	var steps: int = roundi(full_scale / minor)
	for i: int in steps + 1:
		var kpa: float = i * minor
		var way: Vector2 = Vector2.from_angle(angle_for(kpa, full_scale))
		var is_major: bool = is_zero_approx(fposmod(kpa, major))
		var inner: float = radius * (0.78 if is_major else 0.88)
		draw_line(middle + way * inner, middle + way * (radius - 4.0), INK, 3.0 if is_major else 1.5, true)
		if is_major and font != null and roundi(kpa / major) % every == 0:
			var text: String = SP811.number(kpa, 0)
			var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			draw_string(font, middle + way * radius * 0.62 + Vector2(-width * 0.5, px * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, INK)
	if font != null:
		var unit_px: int = PhoneZoom.drawn(self, maxi(14, int(radius * 0.12)))
		var unit_w: float = font.get_string_size(unit, HORIZONTAL_ALIGNMENT_LEFT, -1, unit_px).x
		draw_string(font, middle + Vector2(-unit_w * 0.5, radius * (0.45 if radius > px * 5.0 else 0.8)), unit, HORIZONTAL_ALIGNMENT_LEFT, -1, unit_px, INK)
	if marker >= 0.0:
		var out: Vector2 = Vector2.from_angle(angle_for(marker, full_scale))
		var side: Vector2 = out.orthogonal() * radius * 0.05
		var tip: Vector2 = middle + out * radius * 0.92
		var base: Vector2 = middle + out * (radius - 2.0)
		draw_colored_polygon(PackedVector2Array([tip, base + side, base - side]), MARKER)
	var needle_tip: Vector2 = middle + Vector2.from_angle(angle_for(value, full_scale)) * radius * 0.84
	draw_line(middle, needle_tip, NEEDLE, 5.0, true)
	draw_circle(middle, radius * 0.07, ScopeTheme.TERRA_DARK)
