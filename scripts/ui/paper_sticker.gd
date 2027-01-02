class_name PaperSticker
extends NotebookSticker
## More round stickers in the notebook's hand: one drawing for each kind of instrument, and the
## small pictures beside titles and headings. Drawn in code, so there is no picture file to fetch.
## The instrument's sticker says what it is. It never says anything about how it reads.

## Instrument id (without a robot's "@...") to its drawing and its color in NotebookSticker.COLOURS.
const INSTRUMENTS: Dictionary[String, Array] = {
	"hygrometer": [&"drop", 2], "humidity_generator": [&"drop", 5],
	"terrarium_thermometer": [&"thermometer", 0], "forge_thermometer": [&"thermometer", 3], "melting_points": [&"thermometer", 4],
	"dome_pressure": [&"dial", 2], "rover_tire_pressure": [&"dial", 1], "pressure_controller": [&"dial", 4], "robot_tank_pressure": [&"dial", 5],
	"rover_fuel_gauge": [&"fuel", 0], "fuel_dipstick": [&"fuel", 3], "fuel_prover": [&"fuel", 1], "pump_meter": [&"fuel", 2],
	"rover_steering_encoder": [&"wheel", 3], "rotary_table": [&"wheel", 4], "robot_joint_encoder": [&"wheel", 5],
	"relay_dish_azimuth": [&"dish", 4],
	"relay_timebase": [&"clock", 2], "rubidium_reference": [&"clock", 3],
	"soil_probe": [&"soil", 1], "robot_soil_probe": [&"soil", 5],
	"field_hanging_scale": [&"balance", 3], "inertial_balance": [&"balance", 5], "carat_balance": [&"balance", 0],
	"reference_mass_set": [&"weights", 2], "carat_weights": [&"weights", 4], "gravimetric_kit": [&"weights", 1],
	"dose_badge": [&"badge", 3], "dose_reference_source": [&"badge", 0],
	"refractometer": [&"lens", 5], "index_glass": [&"lens", 4],
	"facet_gauge": [&"angle", 0], "angle_block": [&"angle", 2],
	"torque_standard": [&"wrench", 2], "robot_grip_torque": [&"hand", 4],
	"field_meter_dc": [&"meter", 3], "multi_source_calibrator": [&"meter", 1],
	"reference_gauge": [&"block", 5], "hardness_block": [&"block", 0],
	"hardness_tester": [&"tip", 2],
}


var _letter: String = ""
var _hop: Tween
var _photo: Texture2D


func _init(kind: StringName, color: Color, width: float = 54.0) -> void:
	super(kind, true, "", width)
	_colour = color


static func of_instrument(id: String, width: float) -> PaperSticker:
	return PaperSticker.new(kind_of(id), color_of(id), width)


static func kind_of(id: String) -> StringName:
	return INSTRUMENTS.get(id.get_slice("@", 0), [&"dial", 2])[0]


static func color_of(id: String) -> Color:
	return NotebookSticker.COLOURS[INSTRUMENTS.get(id.get_slice("@", 0), [&"dial", 2])[1]]


## Who asks or writes: the first letter of the name, in the hand that wrote the notebook.
static func of_person(who: String, color: Color, width: float) -> PaperSticker:
	var out := PaperSticker.new(&"person", color, width)
	out._letter = who.left(1)
	return out


## A picture file, cut round and stuck on like the drawings.
static func of_picture(photo: Texture2D, color: Color, width: float) -> PaperSticker:
	var out := PaperSticker.new(&"photo", color, width)
	out._photo = photo
	return out


func color() -> Color:
	return _colour


func letter(who: String) -> void:
	_letter = who.left(1)
	queue_redraw()


## A small wobble when a page opens.
func greet() -> void:
	if GameSettings.reduced_effects():
		return
	if not is_node_ready():
		await ready
	pivot_offset = custom_minimum_size / 2.0
	var turn: Tween = create_tween()
	for angle: float in [-0.22, 0.16, -0.07, 0.0]:
		turn.tween_property(self, ^"rotation", angle, 0.1).set_trans(Tween.TRANS_SINE)


func show_as(kind: StringName, color: Color) -> void:
	_kind = kind
	_colour = color
	queue_redraw()


## A little hop, to say that this picture is new. Still with reduced effects on.
func hop() -> void:
	if _hop != null:
		_hop.kill()
	scale = Vector2.ONE
	if GameSettings.reduced_effects() or not is_inside_tree():
		return
	pivot_offset = size / 2.0
	scale = Vector2.ONE * 0.7
	_hop = create_tween()
	_hop.tween_property(self, ^"scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _line(points: Array[Vector2], wide: float = 2.0, color: Color = INK) -> void:
	draw_polyline(PackedVector2Array(points), color, wide, true)


func _disc(at: Vector2, radius: float, fill: Color = Color.WHITE) -> void:
	draw_circle(at, radius + 1.0, INK, true, -1.0, true)
	draw_circle(at, radius - 1.0, fill, true, -1.0, true)


## Ticks around a dial, from `from` to `to` in degrees, 0 being to the right.
func _ticks(at: Vector2, inner: float, outer: float, from: float, to: float, count: int) -> void:
	for i: int in count:
		var way: Vector2 = Vector2.from_angle(deg_to_rad(lerpf(from, to, float(i) / (count - 1))))
		draw_line(at + way * inner, at + way * outer, INK, 1.5, true)


func _draw() -> void:
	super()
	var pale: Color = _colour.lightened(0.5)
	var deep: Color = _colour.darkened(0.35)
	match _kind:
		&"person" when _letter == "":  # nobody in particular
			var body: Array[Vector2] = []
			for i: int in 13:
				body.append(Vector2(0, 16) + Vector2.from_angle(PI + PI * i / 12.0) * Vector2(13, 13))
			_shape(body)
			_disc(Vector2(0, -5), 10.0)
			_face(Vector2(0, -5), 4.0)
		&"person":
			var hand: Font = NotebookUI.hand_font()
			var wide: float = hand.get_string_size(_letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
			draw_string(hand, Vector2(-wide / 2.0, 12), _letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, INK)
		&"drop":
			var drop: Array[Vector2] = [Vector2(0, -15)]
			for i: int in 17:
				drop.append(Vector2(0, 4) + Vector2.from_angle(deg_to_rad(-28.0 + 236.0 * i / 16.0)) * 10.0)
			_shape(drop)
			_face(Vector2(0, 3), 4.0)
			_line([Vector2(-6, 6), Vector2(-4, 10)], 1.5, deep)
		&"thermometer":
			_line([Vector2(0, -13), Vector2(0, 7)], 10.0)
			draw_circle(Vector2(0, -13), 5.0, INK, true, -1.0, true)
			_disc(Vector2(0, 9), 7.0, Color.WHITE)
			_line([Vector2(0, -13), Vector2(0, 7)], 6.0, Color.WHITE)
			draw_circle(Vector2(0, -13), 3.0, Color.WHITE, true, -1.0, true)
			draw_circle(Vector2(0, 9), 4.5, ScopeTheme.CARD_ALERT, true, -1.0, true)
			_line([Vector2(0, -4), Vector2(0, 8)], 3.0, ScopeTheme.CARD_ALERT)
			for y: float in [-12.0, -7.0, -2.0]:
				_line([Vector2(7, y), Vector2(11, y)], 1.5)
		&"dial":
			_shape([Vector2(-4, 10), Vector2(4, 10), Vector2(4, 17), Vector2(-4, 17)])
			_disc(Vector2(0, -2), 13.0)
			_ticks(Vector2(0, -2), 8.5, 11.0, 150, 390, 7)
			_line([Vector2(0, -2), Vector2(5, -9)])
			draw_circle(Vector2(0, -2), 2.2, INK, true, -1.0, true)
		&"fuel":
			_shape([Vector2(-11, -9), Vector2(3, -9), Vector2(10, -3), Vector2(10, 14), Vector2(-11, 14)])
			_line([Vector2(-7, -9), Vector2(-7, -14), Vector2(1, -14), Vector2(1, -9)])
			_line([Vector2(8, -6), Vector2(13, -11)], 4.0)
			_oval(Vector2(-1, 5), Vector2(4.5, 5), deep)
			draw_colored_polygon(PackedVector2Array([Vector2(-5, 3), Vector2(3, 3), Vector2(-1, -5)]), deep)
		&"wheel":
			_disc(Vector2.ZERO, 14.0, pale)
			draw_arc(Vector2.ZERO, 9.5, 0, TAU, 40, INK, 1.5, true)
			for turn: float in [90.0, 210.0, 330.0]:
				_line([Vector2.ZERO, Vector2.from_angle(deg_to_rad(turn)) * 9.5], 3.0)
			_disc(Vector2.ZERO, 3.5)
			_ticks(Vector2.ZERO, 11.0, 13.0, 0, 330, 12)
		&"dish":
			var dish: Array[Vector2] = []
			for i: int in 13:
				dish.append(Vector2(1, -2) + Vector2.from_angle(deg_to_rad(45.0 + 180.0 * i / 12.0)) * 12.0)
			_line([Vector2(-3, 4), Vector2(-8, 15), Vector2(4, 15), Vector2(-3, 4)])
			_shape(dish)
			_line([Vector2(-2, -1), Vector2(8, -11)])
			draw_circle(Vector2(8, -11), 2.6, INK, true, -1.0, true)
		&"clock":
			for side: float in [-1.0, 1.0]:
				_line([Vector2(7 * side, 10), Vector2(10 * side, 15)], 3.0)
				draw_circle(Vector2(8 * side, -12), 4.0, INK, true, -1.0, true)
			_disc(Vector2(0, 0), 13.0)
			_ticks(Vector2.ZERO, 9.0, 11.0, 0, 270, 4)
			_line([Vector2(0, -7), Vector2.ZERO, Vector2(5, 3)], 2.5)
		&"soil":
			_shape([Vector2(-15, 5), Vector2(-8, 2), Vector2(8, 2), Vector2(15, 5), Vector2(11, 14), Vector2(-11, 14)])
			_line([Vector2(0, -6), Vector2(0, 10)], 3.0)
			_shape([Vector2(-6, -16), Vector2(6, -16), Vector2(6, -5), Vector2(-6, -5)])
			_line([Vector2(-3, -11), Vector2(3, -11)])
			_line([Vector2(9, 1), Vector2(10, -5)], 2.0, ScopeTheme.CARD_OK)
			_oval(Vector2(12, -7), Vector2(3.5, 2.2), ScopeTheme.CARD_OK)
		&"balance":
			_line([Vector2(0, -14), Vector2(0, 13)], 2.5)
			_line([Vector2(-7, 14), Vector2(7, 14)], 3.0)
			_line([Vector2(-12, -9), Vector2(12, -9)], 2.5)
			for side: float in [-12.0, 12.0]:
				_line([Vector2(side - 5, 3), Vector2(side, -9), Vector2(side + 5, 3)], 1.3)
				_shape([Vector2(side - 6, 3), Vector2(side + 6, 3), Vector2(side + 3, 7), Vector2(side - 3, 7)])
		&"weights":
			for one: Vector3 in [Vector3(-7, 13, 1.0), Vector3(8, 13, 0.68)]:
				var s: float = one.z
				var at := Vector2(one.x, one.y)
				draw_circle(at + Vector2(0, -21) * s, 3.5 * s, INK, true, -1.0, true)
				_shape([at + Vector2(-5, -17) * s, at + Vector2(5, -17) * s, at + Vector2(7, 0) * s, at + Vector2(-7, 0) * s])
			_face(Vector2(-7, 5), 2.5)
		&"badge":
			_line([Vector2(0, -17), Vector2(0, -10)], 4.0)
			_shape([Vector2(-10, -11), Vector2(10, -11), Vector2(10, 14), Vector2(-10, 14)])
			draw_circle(Vector2(0, 0), 2.0, INK, true, -1.0, true)
			for turn: float in [-90.0, 30.0, 150.0]:
				var leaf := PackedVector2Array()
				for part: Vector2 in [Vector2(3.5, -30), Vector2(7.5, -30), Vector2(7.5, 0), Vector2(7.5, 30), Vector2(3.5, 30)]:
					leaf.append(Vector2.from_angle(deg_to_rad(turn + part.y)) * part.x)
				draw_colored_polygon(leaf, INK)
			_line([Vector2(-5, 11), Vector2(5, 11)], 1.5, deep)
		&"lens":
			_line([Vector2(6, 6), Vector2(13, 13)], 5.0)
			_disc(Vector2(-3, -3), 11.0, Color.WHITE)
			_line([Vector2(-10, 0), Vector2(-3, -3), Vector2(1, 6)], 1.8, deep)
			draw_arc(Vector2(-3, -3), 7.0, PI * 1.05, PI * 1.5, 12, deep, 2.0, true)
		&"angle":
			_shape([Vector2(-14, 11), Vector2(14, 11), Vector2(10, -11)])
			draw_arc(Vector2(-14, 11), 13.0, -deg_to_rad(42), 0, 14, INK, 1.5, true)
			_line([Vector2(8, 11), Vector2(8, 6), Vector2(13, 6)], 1.5)
		&"wrench":
			_line([Vector2(-10, 11), Vector2(5, -4)], 8.0)
			_line([Vector2(-10, 11), Vector2(5, -4)], 4.5, pale)
			_disc(Vector2(7, -6), 8.0, pale)
			draw_colored_polygon(PackedVector2Array([Vector2(6, -9), Vector2(10, -5), Vector2(19, -12), Vector2(13, -18)]), _colour)
			_line([Vector2(12, -16), Vector2(6, -9), Vector2(10, -5), Vector2(17, -11)])
		&"hand":
			for x: float in [-7.5, -2.5, 2.5, 7.5]:
				var high: float = -11.0 if absf(x) > 5.0 else -14.0
				_line([Vector2(x, high), Vector2(x, 2)], 6.0)
				draw_circle(Vector2(x, high), 3.0, INK, true, -1.0, true)
			_line([Vector2(-7, 9), Vector2(-14, 1)], 6.0)
			draw_circle(Vector2(-14, 1), 3.0, INK, true, -1.0, true)
			_shape([Vector2(-9.5, 0), Vector2(9.5, 0), Vector2(8.5, 11), Vector2(4, 15), Vector2(-4, 15), Vector2(-8.5, 11)])
			for x: float in [-7.5, -2.5, 2.5, 7.5]:
				_line([Vector2(x, -11.0 if absf(x) > 5.0 else -14.0), Vector2(x, 4)], 3.0, pale)
			_line([Vector2(-6, 9), Vector2(-14, 1)], 3.0, pale)
		&"meter":
			_shape([Vector2(-11, -15), Vector2(11, -15), Vector2(11, 14), Vector2(-11, 14)])
			draw_rect(Rect2(-7.5, -11.5, 15, 8), INK)
			_line([Vector2(-5, -7), Vector2(-2, -9), Vector2(1, -6), Vector2(5, -9)], 1.5, Color.WHITE)
			_disc(Vector2(0, 5), 5.0)
			_line([Vector2(0, 5), Vector2(2.5, 2)])
		&"block":
			_shape([Vector2(-14, -2), Vector2(-6, -9), Vector2(14, -9), Vector2(14, 5), Vector2(6, 12), Vector2(-14, 12)])
			_line([Vector2(-14, -2), Vector2(6, -2), Vector2(14, -9)])
			_line([Vector2(6, -2), Vector2(6, 12)])
			_face(Vector2(-4, 4), 4.0)
		&"tip":
			_shape([Vector2(-6, -16), Vector2(6, -16), Vector2(6, -5), Vector2(-6, -5)])
			_shape([Vector2(-5, -5), Vector2(5, -5), Vector2(0, 5)])
			_shape([Vector2(-14, 6), Vector2(-3, 6), Vector2(0, 8), Vector2(3, 6), Vector2(14, 6), Vector2(14, 14), Vector2(-14, 14)])
		&"tag":
			_line([Vector2(0, -19), Vector2(-3, -13), Vector2(0, -9)], 1.5)
			draw_colored_polygon(PackedVector2Array([Vector2(-5, -12), Vector2(5, -12), Vector2(10, -6), Vector2(10, 15), Vector2(-10, 15), Vector2(-10, -6)]), ScopeTheme.CARD_ALERT)
			draw_circle(Vector2(0, -7), 2.2, Color.WHITE, true, -1.0, true)
			for y: float in [0.0, 5.0, 10.0]:
				_line([Vector2(-6, y), Vector2(3.0 if y > 9.0 else 6.0, y)], 2.0, Color.WHITE)
		&"moon":
			var moon: Array[Vector2] = []
			for i: int in 19:
				moon.append(Vector2.from_angle(deg_to_rad(-60.0 - 260.0 * i / 18.0)) * 14.0)
			for i: int in 11:
				moon.append(Vector2(6, -3) + Vector2.from_angle(deg_to_rad(60.0 + 210.0 * i / 10.0)) * 9.5)
			_shape(moon)
			for dot: Vector2 in [Vector2(5, -5), Vector2(11, 2)]:
				_line([dot + Vector2(-2.5, 0), dot + Vector2(2.5, 0)], 1.5)
				_line([dot + Vector2(0, -2.5), dot + Vector2(0, 2.5)], 1.5)
		&"truck":
			_shape([Vector2(-15, -3), Vector2(-3, -3), Vector2(0, -12), Vector2(9, -12), Vector2(13, -3), Vector2(15, -1), Vector2(15, 7), Vector2(-15, 7)])
			_line([Vector2(2, -3), Vector2(4, -8), Vector2(7, -8), Vector2(9, -3), Vector2(2, -3)], 1.5)
			for x: float in [-8.0, 8.0]:
				_disc(Vector2(x, 8), 5.0)
				draw_circle(Vector2(x, 8), 1.5, INK, true, -1.0, true)
		&"spool":
			_shape([Vector2(-8, -9), Vector2(8, -9), Vector2(8, 9), Vector2(-8, 9)])
			for y: float in [-5.0, -1.5, 2.0, 5.5]:
				_line([Vector2(-7, y + 1), Vector2(7, y - 1)], 1.5, deep)
			for y: float in [-11.0, 11.0]:
				_line([Vector2(-11, y), Vector2(11, y)], 5.0)
			_line([Vector2(8, 4), Vector2(13, 6), Vector2(12, 15)], 1.5)
		&"paper":
			_shape([Vector2(-10, -14), Vector2(10, -14), Vector2(10, 14), Vector2(-10, 14)])
			for y: float in [-7.0, -1.0, 5.0]:
				_line([Vector2(-6, y), Vector2(-3.5, y + 2), Vector2(-1.5, y - 2.5)], 1.8, ScopeTheme.CARD_OK)
				_line([Vector2(1, y), Vector2(7, y)], 1.5)
			draw_circle(Vector2(0, -14), 2.5, ScopeTheme.CARD_ALERT, true, -1.0, true)
		&"panel":
			_shape([Vector2(-11, -12), Vector2(15, -12), Vector2(11, 8), Vector2(-15, 8)])
			_line([Vector2(-13, -2), Vector2(13, -2)], 1.5)
			_line([Vector2(2, -12), Vector2(-2, 8)], 1.5)
			_line([Vector2(0, 8), Vector2(0, 15)], 3.0)
			_line([Vector2(-6, 15), Vector2(6, 15)], 2.5)
		&"letter":
			_shape([Vector2(-14, -9), Vector2(14, -9), Vector2(14, 11), Vector2(-14, 11)])
			_line([Vector2(-14, -9), Vector2(0, 3), Vector2(14, -9)])
			draw_circle(Vector2(0, 3), 3.5, NotebookUI.STAMP_INK, true, -1.0, true)
		&"cup":
			_shape([Vector2(-11, -5), Vector2(7, -5), Vector2(5, 13), Vector2(-9, 13)])
			draw_arc(Vector2(7, 3), 5.5, -PI / 2, PI / 2, 14, INK, 2.5, true)
			for x: float in [-6.0, -1.0]:
				_line([Vector2(x, -9), Vector2(x + 2, -12), Vector2(x, -15), Vector2(x + 2, -18)], 1.5)
			_face(Vector2(-2, 2), 3.5)
		&"bell":
			_line([Vector2(0, -16), Vector2(0, -11)], 3.0)
			draw_circle(Vector2(0, 12), 4.0, INK, true, -1.0, true)
			_shape([Vector2(-4, -12), Vector2(4, -12), Vector2(9, -6), Vector2(10, 4), Vector2(14, 10), Vector2(-14, 10), Vector2(-10, 4), Vector2(-9, -6)])
			_face(Vector2(0, 1), 4.0)
			_line([Vector2(-11, 7), Vector2(11, 7)], 1.5, deep)
		&"kite":
			_line([Vector2(0, 7), Vector2(-5, 11), Vector2(1, 14), Vector2(-4, 18)], 1.8)
			_shape([Vector2(0, -17), Vector2(12, -5), Vector2(0, 8), Vector2(-12, -5)])
			_line([Vector2(0, -17), Vector2(0, 8)], 1.5, deep)
			_line([Vector2(-12, -5), Vector2(12, -5)], 1.5, deep)
			for at: Vector2 in [Vector2(-5, 11), Vector2(1, 14)]:
				_line([at + Vector2(-3, -2), at + Vector2(3, 2)], 3.0, ScopeTheme.CARD_ALERT)
		&"phone":
			_shape([Vector2(-9, -16), Vector2(9, -16), Vector2(9, 16), Vector2(-9, 16)])
			draw_rect(Rect2(-6, -12, 12, 20), Color.WHITE)
			_face(Vector2(0, -3), 3.0)
			draw_circle(Vector2(0, 12), 2.0, INK, true, -1.0, true)
		&"case":
			_line([Vector2(-5, -8), Vector2(-5, -14), Vector2(5, -14), Vector2(5, -8)], 3.0)
			_shape([Vector2(-15, -8), Vector2(15, -8), Vector2(15, 13), Vector2(-15, 13)])
			for x: float in [-10.0, 10.0]:
				_line([Vector2(x, -7), Vector2(x, 12)], 2.5, deep)
			_face(Vector2(0, 2), 4.0)
		&"pad":
			_shape([Vector2(-9, -8), Vector2(9, -8), Vector2(14, -3), Vector2(16, 9), Vector2(11, 11), Vector2(6, 5),
				Vector2(-6, 5), Vector2(-11, 11), Vector2(-16, 9), Vector2(-14, -3)])
			_line([Vector2(-11, -2), Vector2(-5, -2)], 2.5)
			_line([Vector2(-8, -5), Vector2(-8, 1)], 2.5)
			draw_circle(Vector2(6, -4), 2.0, ScopeTheme.CARD_ALERT, true, -1.0, true)
			draw_circle(Vector2(10, 0), 2.0, ScopeTheme.CARD_OK, true, -1.0, true)
		&"map":
			_shape([Vector2(-15, -10), Vector2(-5, -13), Vector2(5, -10), Vector2(15, -13), Vector2(15, 10), Vector2(5, 13), Vector2(-5, 10), Vector2(-15, 13)])
			for x: float in [-5.0, 5.0]:
				_line([Vector2(x, -12), Vector2(x, 11)], 1.5, deep)
			_line([Vector2(-11, 7), Vector2(-7, 2), Vector2(-1, 4), Vector2(3, -1)], 1.8)
			_line([Vector2(7, -7), Vector2(12, -2)], 2.5, ScopeTheme.CARD_ALERT)
			_line([Vector2(12, -7), Vector2(7, -2)], 2.5, ScopeTheme.CARD_ALERT)
		&"rocket":
			_line([Vector2(-3, 11), Vector2(0, 17), Vector2(3, 11)], 3.0, ScopeTheme.CARD_WARN)
			for side: float in [-1.0, 1.0]:
				_shape([Vector2(5 * side, 2), Vector2(12 * side, 11), Vector2(5 * side, 10)])
			_shape([Vector2(0, -17), Vector2(5, -11), Vector2(7, -3), Vector2(6, 11), Vector2(-6, 11), Vector2(-7, -3), Vector2(-5, -11)])
			_disc(Vector2(0, -5), 4.0)
			_line([Vector2(-5, 5), Vector2(5, 5)], 1.5, deep)
		&"coin":
			_disc(Vector2(4, 5), 11.0, pale)
			_disc(Vector2(-4, -4), 12.0, pale)
			draw_arc(Vector2(-4, -4), 8.5, 0, TAU, 32, deep, 1.5, true)
			_face(Vector2(-4, -5), 3.5)
		&"leaf":
			_line([Vector2(0, 14), Vector2(0, 2), Vector2(-1, -3)], 2.5)
			_line([Vector2(-9, 14), Vector2(9, 14)], 3.0)
			_shape([Vector2(-1, -3), Vector2(-9, -3), Vector2(-14, -8), Vector2(-16, -15), Vector2(-8, -15), Vector2(-3, -11)])
			_shape([Vector2(0, 4), Vector2(1, -4), Vector2(6, -9), Vector2(15, -9), Vector2(13, -1), Vector2(8, 4)])
			_line([Vector2(-3, -5), Vector2(-10, -11)], 1.5, deep)
			_line([Vector2(3, 1), Vector2(10, -5)], 1.5, deep)
		&"echo":
			draw_circle(Vector2(-10, 9), 3.5, INK, true, -1.0, true)
			for reach: float in [9.0, 16.0, 23.0]:
				draw_arc(Vector2(-10, 9), reach, -PI * 0.47, -PI * 0.03, 20, INK if reach < 20.0 else deep, 3.0, true)
		&"photo":
			var edge: PackedVector2Array = []
			var cut: PackedVector2Array = []
			for i: int in 32:
				var way: Vector2 = Vector2.from_angle(TAU * i / 32.0)
				edge.append(way * 20.0)
				cut.append(Vector2(0.5, 0.5) + way * 0.44)
			draw_colored_polygon(edge, Color.WHITE, cut, _photo)
			draw_arc(Vector2.ZERO, 20.0, 0, TAU, 40, INK, 1.5, true)
		&"tick":
			_line([Vector2(-11, 1), Vector2(-3, 9), Vector2(12, -9)], 8.0)
			_line([Vector2(-11, 1), Vector2(-3, 9), Vector2(12, -9)], 4.0, Color.WHITE)
		&"cross":
			for wide: float in [8.0, 4.0]:
				for side: float in [-1.0, 1.0]:
					_line([Vector2(-9 * side, -9), Vector2(9 * side, 9)], wide, INK if wide > 5.0 else Color.WHITE)
		&"care":
			_shape([Vector2(-5, -15), Vector2(5, -15), Vector2(3, 4), Vector2(-3, 4)])
			_disc(Vector2(0, 11), 4.0)
		&"pole":
			_line([Vector2(-13, 14), Vector2(11, -13)], 5.0)
			_line([Vector2(-5, 5), Vector2(11, -13)], 2.5, pale)
			_line([Vector2(11, -13), Vector2(13, 3)], 1.5)
			_disc(Vector2(13, 6), 4.0, ScopeTheme.CARD_ALERT)
			_disc(Vector2(-5, 9), 4.5)
		&"treads":
			var belt: Array[Vector2] = []
			for i: int in 24:
				var way: Vector2 = Vector2.from_angle(TAU * i / 24.0)
				belt.append(Vector2(8 * signf(way.x), 0) + way * 9.5)
			_shape(belt)
			_ticks(Vector2(-8, 0), 9.5, 12.5, 90, 270, 6)
			_ticks(Vector2(8, 0), 9.5, 12.5, -90, 90, 6)
			for x: float in [-4.0, 4.0]:
				for side: float in [-1.0, 1.0]:
					_line([Vector2(x, 9.5 * side), Vector2(x, 12.5 * side)], 1.5)
			for x: float in [-8.0, 0.0, 8.0]:
				_disc(Vector2(x, 0), 4.0, deep)
		&"gear":
			for i: int in 8:
				var tooth: Vector2 = Vector2.from_angle(TAU * i / 8.0)
				_line([tooth * 9.0, tooth * 16.0], 7.0)
			_disc(Vector2.ZERO, 11.5)
			_disc(Vector2.ZERO, 4.5, deep)
		&"stone":
			_shape([Vector2(-14, 9), Vector2(-12, -3), Vector2(-3, -11), Vector2(8, -8), Vector2(14, 3), Vector2(12, 11), Vector2(-8, 12)])
			_line([Vector2(-3, -11), Vector2(0, -2), Vector2(14, 3)], 1.5, deep)
			_line([Vector2(0, -2), Vector2(-5, 6)], 1.5, deep)
		&"crystal":
			_shape([Vector2(-13, 13), Vector2(-14, 1), Vector2(-9, -5), Vector2(-4, 2), Vector2(-4, 13)])
			_shape([Vector2(4, 13), Vector2(5, -1), Vector2(10, -6), Vector2(14, 1), Vector2(13, 13)])
			_shape([Vector2(-6, 14), Vector2(-7, -8), Vector2(0, -16), Vector2(7, -8), Vector2(6, 14)])
			_line([Vector2(-7, -8), Vector2(0, -4), Vector2(7, -8)], 1.5, deep)
			_line([Vector2(0, -4), Vector2(0, 13)], 1.5, deep)
		# The house, the keys, the audit report and the handbook (slice 1258).
		&"keycap":
			_shape([Vector2(-11, -13), Vector2(11, -13), Vector2(15, 12), Vector2(-15, 12)])
			_shape([Vector2(-8, -11), Vector2(8, -11), Vector2(10, 5), Vector2(-10, 5)])
			_line([Vector2(-3.5, 2), Vector2(0, -8), Vector2(3.5, 2)], 2.0)
			_line([Vector2(-2, -1.5), Vector2(2, -1.5)], 1.8)
		&"book":
			_shape([Vector2(0, -9), Vector2(-8, -12), Vector2(-16, -10), Vector2(-16, 10), Vector2(-8, 8), Vector2(0, 11)])
			_shape([Vector2(0, -9), Vector2(8, -12), Vector2(16, -10), Vector2(16, 10), Vector2(8, 8), Vector2(0, 11)])
			for y: float in [-5.0, -0.5, 4.0]:
				_line([Vector2(-12.5, y - 1), Vector2(-4, y)], 1.5, deep)
				_line([Vector2(4, y), Vector2(12.5, y - 1)], 1.5, deep)
		&"scene":
			_shape([Vector2(-15, -12), Vector2(15, -12), Vector2(15, 12), Vector2(-15, 12)])
			_line([Vector2(-14, 9), Vector2(-5, -3), Vector2(1, 5), Vector2(6, 0), Vector2(14, 9)], 2.5)
			_disc(Vector2(7, -6), 3.0, ScopeTheme.CARD_ALERT)
		&"door":
			_shape([Vector2(-10, 15), Vector2(-10, -9), Vector2(-6, -14), Vector2(6, -14), Vector2(10, -9), Vector2(10, 15)])
			_disc(Vector2(0, -6), 4.0, pale)
			draw_circle(Vector2(6, 4), 2.0, INK, true, -1.0, true)
			_line([Vector2(-15, 15), Vector2(15, 15)], 2.5)
		&"chain":
			for x: float in [-9.0, 9.0]:
				draw_arc(Vector2(x, 0), 6.5, 0.0, TAU, 24, INK, 6.0, true)
				draw_arc(Vector2(x, 0), 6.5, 0.0, TAU, 24, pale, 2.5, true)
			_line([Vector2(-7, 0), Vector2(7, 0)], 6.0)
			_line([Vector2(-6, 0), Vector2(6, 0)], 2.5, pale)
