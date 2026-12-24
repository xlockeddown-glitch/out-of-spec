class_name ElevatorFurniture
extends RefCounted
## Puts one floor's set into its room (slice 543). Picture and walls only: nothing here is used.
## The set's own markers are renamed on the way in. The room already has Stairs, Landing and the rest,
## and the site test wants exactly one of each.

const MIN_H: float = 0.6
## How tall each solid piece is. The watering can's own figure is 0.51, raised to MIN_H so a walker
## cannot step onto it. The others are already at least that tall. Same boxes in both looks.
const HEIGHTS: Dictionary[String, float] = {
	"seed_trays": 2.15, "watering_can": 0.60, "bean_wall": 2.44, "planter": 0.83, "front_desk": 1.45,
	"hotel_window": 2.65, "armchair": 1.04, "towel_shelf": 2.16, "key_cabinet": 1.92, "trunk_wall": 2.43,
	"luggage_desk": 0.90, "padded_door": 2.33, "music_stands": 1.26, "instrument_cases": 1.87,
	"aerial": 3.30, "radio_bench": 1.64, "sunrise_window": 2.87, "love_seat": 0.80, "cups": 0.60,
	"lamp": 1.61, "kettle": 1.23, "bed": 1.01,
}
## What gets a wall. wall_lamp, hotel_sign, headphones, bell_case, tips_jar, the rug and Mrs. Bell do not.
const SOLID: Array[String] = [
	"seed_trays", "watering_can", "bean_wall", "planter", "front_desk", "hotel_window", "armchair",
	"towel_shelf", "key_cabinet", "trunk_wall", "luggage_desk", "padded_door", "music_stands",
	"instrument_cases", "aerial", "radio_bench", "sunrise_window", "love_seat", "cups", "lamp", "kettle", "bed",
]
## What a piece's box is when its whole footprint would leave air to bump into: (x, z, width, depth) in
## the piece's own frame, measured on both looks between 0.05 and 1.6 m up. One list for both looks, or a
## guest could stand where the host draws something. The others are boxed as ElevatorFloorProps.SIZES has them.
const SHAPES: Dictionary[String, Array] = {
	# Bowed: the middle stands forward, the ends reach back. In steps from the middle out.
	"front_desk": [
		Rect2(-0.80, -0.12, 1.60, 0.82), Rect2(-0.95, -0.24, 0.15, 0.84), Rect2(0.80, -0.24, 0.15, 0.84),
		Rect2(-1.25, -0.45, 0.30, 0.97), Rect2(0.95, -0.45, 0.30, 0.97), Rect2(-1.55, -0.56, 0.30, 0.89),
		Rect2(1.25, -0.56, 0.30, 0.89), Rect2(-1.75, -0.50, 0.20, 0.68), Rect2(1.55, -0.50, 0.20, 0.68),
		Rect2(-1.90, -0.40, 0.15, 0.48), Rect2(1.75, -0.40, 0.15, 0.48),
	],
	# The sill and its board. Only the awning, overhead, comes further out.
	"hotel_window": [Rect2(-2.16, -0.45, 4.32, 0.45)],
	# The foot, and the round dish that reaches out in front of it.
	"aerial": [Rect2(-0.70, -0.45, 1.40, 0.90), Rect2(-0.30, 0.45, 0.94, 0.15), Rect2(-0.30, 0.60, 0.84, 0.11), Rect2(-0.30, 0.71, 0.60, 0.11)],
	# The middle stand is further back than the two beside it, and a stool is before each.
	"music_stands": [Rect2(-0.40, -0.65, 0.80, 1.15), Rect2(-1.25, -0.49, 0.85, 1.12), Rect2(0.40, -0.49, 0.85, 1.12)],
}
## The set's markers, renamed so they are not a second Stairs, Landing, Tube, Port, Gauge, Plate or Call.
const MARKERS: Array[String] = ["Landing", "Stairs", "Port", "Gauge", "Plate", "Call", "Tube"]
## Cells later slices stand on (536a to 538b). The name is what the cell is for.
const KEEP_FREE: Dictionary[String, Dictionary] = {
	"f1": {"tube": Vector2i(6, 1), "trunk": Vector2i(7, 3)},
	"f2": {"desk": Vector2i(6, 3), "talk": Vector2i(7, 3)},
	"f3": {"case": Vector2i(5, 3)},
	"f4": {"tube": Vector2i(6, 1)},
	"top": {"seat": Vector2i(2, 2), "person": Vector2i(3, 2)},
}
## Floor 1's trunk (ElevatorRoom draws it, from stage "top" on): against the east wall, 0.6 m deep, a
## metre long, centred here.
const TRUNK_AT := Vector2(6.65, 0.9)
const TRUNK_SIZE := Vector2(0.6, 1.0)
## Where people will stand, and no box may. Floor 2 is the Penhallows, behind the desk, close together and
## wide apart. Top is Merritt.
const STOOD: Dictionary[String, Array] = {
	"f2": [Vector2(1.8, -2.05), Vector2(2.38, -2.05), Vector2(3.62, -2.05), Vector2(4.2, -2.05)],
	"top": [Vector2(-2.9, -1.6)],
}
const RUG_AT := Vector3(-2.6, 0.0, 0.9)
const RUG_SIZE := Vector3(4.4, 0.026, 3.0)
## Bottom of the border. The cute floor rises only to 0, so this clears it. The field sits on the
## border and the top stays under 0.05. A corner lies over the room's oval rug, whose top is at 0.027:
## the border's top clears that by a centimetre, or the two would flicker.
const RUG_FIELD_M: float = 0.010
const RUG_LIFT: float = 0.012
const RUG_EDGE: float = 0.25
const BORDER := Color(0.40, 0.28, 0.20)
const FIELD := Color(0.58, 0.48, 0.36)
const SIGN_KEY: String = "summit"
const TIPS_KEY: String = "tips"


## The floor's set, with its origin on the room's middle. Adds itself to `room`.
static func furnish(room: Node3D, place: String) -> ElevatorFloorProps:
	var things := ElevatorFloorProps.make(place)
	things.name = "Furniture"
	for title: String in MARKERS:
		var marker: Node = things.get_node_or_null(title)
		if marker != null:
			marker.name = "Spot" + title
	_words(things)
	if place == "f2":
		_rug(things)
	elif place == "f3":
		_tenant(things)
	elif place == "top":
		# Night, and the kettle cold. Nothing else on any floor says the room is up there.
		things.sky(0.0)
		things.steam(false)
	room.add_child(things)
	return things


## The boxes of each solid piece: one of its footprint, or its SHAPES. Size, turn and centre are in the
## set's frame. No bodies are made here. What the models sink into a wall is cut off at the wall, which is solid already.
static func solid(things: ElevatorFloorProps) -> Array[Dictionary]:
	var boxes: Array[Dictionary] = []
	var seen: Dictionary[String, int] = {}
	var half: Vector2 = ElevatorFloorProps.SIZES[things.id] / 2.0
	for one: ElevatorFloorProps in things.pieces:
		if one.id not in SOLID:
			continue
		var count: int = int(seen.get(one.id, 0)) + 1
		seen[one.id] = count
		var height: float = HEIGHTS[one.id]
		var pose: Transform3D = _pose(things, one)
		var turn: float = pose.basis.get_euler().y
		var c: float = absf(cos(turn))
		var s: float = absf(sin(turn))
		var title: String = "Solid" + one.id.to_pascal_case() + ("" if count == 1 else str(count))
		var part: int = 0
		for shape: Rect2 in shapes(one.id):
			part += 1
			var foot: Vector2 = shape.size
			var center: Vector3 = pose * Vector3(shape.get_center().x, 0.0, shape.get_center().y)
			var middle := Vector2(center.x, center.z)
			if c * s < 0.001:
				var reach := Vector2(c * foot.x + s * foot.y, s * foot.x + c * foot.y) / 2.0
				var low: Vector2 = (middle - reach).max(-half)
				var high: Vector2 = (middle + reach).min(half)
				middle = (low + high) / 2.0
				foot = high - low if c > 0.5 else Vector2(high.y - low.y, high.x - low.x)
			boxes.append({
				"id": one.id,
				"name": title + ("" if part == 1 else "Part%d" % part),
				"size": Vector3(foot.x, height, foot.y),
				"at": Vector3(middle.x, pose.origin.y + height * 0.5, middle.y),
				"turn": turn,
			})
	return boxes


## A piece's boxes from above, in its own frame.
static func shapes(id: String) -> Array:
	var foot: Vector2 = ElevatorFloorProps.SIZES[id]
	return SHAPES.get(id, [Rect2(-foot / 2.0, foot)])


static func _pose(root: Node3D, node: Node3D) -> Transform3D:
	var at: Transform3D = node.transform
	var up: Node = node.get_parent()
	while up != root and up is Node3D:
		at = (up as Node3D).transform * at
		up = up.get_parent()
	return at


static func _words(things: ElevatorFloorProps) -> void:
	var board: ElevatorFloorProps = things.piece("hotel_sign")
	if board != null:
		# About 1.5 m of letters on the board's 1.7.
		_letter(board, SIGN_KEY, 0.004, 40)
	var jar: ElevatorFloorProps = things.piece("tips_jar")
	if jar != null:
		_letter(jar, TIPS_KEY, 0.001, 32)


static func _letter(host: ElevatorFloorProps, key: String, pixel: float, size: int) -> void:
	var letters := Label3D.new()
	letters.name = "Letter"
	letters.text = ElevatorRooms.word(key)
	letters.pixel_size = pixel
	letters.font_size = size
	letters.outline_size = 0
	letters.modulate = ElevatorRoom.DARK
	letters.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	letters.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	(host.get_node(^"Words") as Node3D).add_child(letters)


## Two flat colours and a border. No body: it is a rug, and a walker crosses it.
static func _rug(things: Node3D) -> void:
	var rug := Node3D.new()
	rug.name = "Rug"
	rug.position = RUG_AT
	var border := TunnelLook.part(TunnelLook.box(RUG_SIZE), Vector3(0.0, RUG_LIFT + RUG_SIZE.y * 0.5, 0.0), TunnelLook.flat_mat(BORDER))
	border.name = "Border"
	var field_size := Vector3(RUG_SIZE.x - RUG_EDGE * 2.0, RUG_FIELD_M, RUG_SIZE.z - RUG_EDGE * 2.0)
	var field := TunnelLook.part(TunnelLook.box(field_size), Vector3(0.0, RUG_LIFT + RUG_SIZE.y + field_size.y * 0.5, 0.0), TunnelLook.flat_mat(FIELD))
	field.name = "Field"
	border.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	field.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rug.add_child(border)
	rug.add_child(field)
	things.add_child(rug)


## An empty case would be a question. She sits on the soil, lid shut, and has nothing to say.
static func _tenant(things: ElevatorFloorProps) -> void:
	var box: ElevatorFloorProps = things.piece("bell_case")
	box.lid(0.0)
	var who := MrsBell.make()
	who.name = "CaseTenant"
	# She is drawn with her front toward -z; the case and the room look toward +z.
	who.rotation.y = PI
	who.pose("bark")
	(box.get_node(^"Soil") as Node3D).add_child(who)
