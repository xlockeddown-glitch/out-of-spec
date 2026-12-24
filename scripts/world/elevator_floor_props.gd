class_name ElevatorFloorProps
extends Node3D
## The slowest elevator's five floors and the room at the top (slice 541b): ElevatorFloorProps.make("f1").
## A floor is a set: its own odds and ends, its named pieces in their places, its lamps, and markers where
## ElevatorProps' shared pieces go. Its origin is the middle of the room's floor, north is -Z. A piece by
## itself has its origin on the floor and its front at +Z; what is in HANGS has the wall behind it instead.
## Nothing here is part of the game's rules: whoever places a floor also tells it what state it is in.

## Ground covered, in metres, with the origin in the middle. A floor covers its room, wall to wall.
const SIZES: Dictionary[String, Vector2] = {
	"f1": Vector2(14, 8), "f2": Vector2(18, 10), "f3": Vector2(14, 8), "f4": Vector2(14, 8), "f5": Vector2(14, 8), "top": Vector2(14, 8),
	"wall_lamp": Vector2(0.30, 0.54),
	"seed_trays": Vector2(3.6, 1.45), "watering_can": Vector2(0.84, 0.38), "bean_wall": Vector2(2.6, 0.5), "planter": Vector2(3.08, 1.27),
	"front_desk": Vector2(3.82, 1.46), "hotel_window": Vector2(4.32, 0.90), "armchair": Vector2(0.98, 0.98), "towel_shelf": Vector2(2.0, 0.54),
	"key_cabinet": Vector2(2.22, 0.5), "hotel_sign": Vector2(2.3, 0.2),
	"trunk_wall": Vector2(4.24, 0.46), "luggage_desk": Vector2(2.76, 0.90), "tips_jar": Vector2(0.24, 0.24), "bell_case": Vector2(1.22, 0.64),
	"padded_door": Vector2(2.5, 0.44), "music_stands": Vector2(2.5, 1.42), "instrument_cases": Vector2(2.24, 0.68),
	"aerial": Vector2(1.56, 1.70), "radio_bench": Vector2(2.76, 0.86), "headphones": Vector2(0.38, 0.14),
	"sunrise_window": Vector2(4.28, 0.84), "love_seat": Vector2(1.62, 0.94), "kettle": Vector2(0.96, 0.72), "cups": Vector2(0.66, 0.66),
	"bed": Vector2(1.74, 2.14), "lamp": Vector2(0.48, 0.48),
	"seed_trunk": Vector2(1.02, 0.60), "horn_case": Vector2(0.80, 0.46), "slide_case": Vector2(1.20, 0.46),
	"fiddle_case": Vector2(0.60, 0.46), "music_stand": Vector2(0.41, 0.42),
}
const HANGS: Array[String] = ["wall_lamp", "hotel_sign", "headphones"]
## Each piece's moving or lit parts, and the joint each turns on. Every piece has a "body" too.
const PARTS: Dictionary[String, Dictionary] = {
	"seed_trays": {"lamps": Vector3.ZERO},
	"hotel_window": {"view": Vector3.ZERO},
	"tips_jar": {"glass": Vector3.ZERO},
	"bell_case": {"glass": Vector3.ZERO, "bulb": Vector3.ZERO, "lid": Vector3(0, 0.655, -0.285)},
	"padded_door": {"light": Vector3.ZERO},
	"sunrise_window": {"sky": Vector3.ZERO, "land": Vector3.ZERO, "homes": Vector3.ZERO},
	"kettle": {"steam": Vector3(0.195, 1.145, 0.02)},
	"lamp": {"shade": Vector3.ZERO, "bulb": Vector3.ZERO},
}
## Where things go: the place and the turn. A floor's wall markers take ElevatorProps' pieces as they are.
## "Aurelia" and "Leopold" are standing figures' origins; "Soil" is the middle of the case's clear, level ground.
const MARKERS: Dictionary[String, Dictionary] = {
	"f1": SMALL_ROOM, "f3": SMALL_ROOM, "f4": SMALL_ROOM, "f5": SMALL_ROOM, "top": SMALL_ROOM,
	"f2": {
		"Landing": [Vector3(0, 0, -4.70), Vector3.ZERO], "Stairs": [Vector3(-8.95, 0, 0), Vector3(0, PI / 2, 0)],
		"Port": [Vector3(-8, 1.30, -5), Vector3.ZERO], "Gauge": [Vector3(-4, 1.50, -5), Vector3.ZERO], "Plate": [Vector3(4, 1.80, -5), Vector3.ZERO],
		"Call": [Vector3(8, 1.15, -5), Vector3.ZERO], "Tube": [Vector3(6, 1.40, -5), Vector3.ZERO],
	},
	"front_desk": {
		"Aurelia": [Vector3(-0.62, 0, -1.10), Vector3.ZERO], "Leopold": [Vector3(0.62, 0, -1.10), Vector3.ZERO],
		"Book": [Vector3(0.66, 1.048, 0.31), Vector3(0, 0.30, 0)],
	},
	"hotel_sign": {"Words": [Vector3(0, 0, 0.074), Vector3.ZERO]},
	"luggage_desk": {"Case": [Vector3(-0.52, 0.896, 0), Vector3.ZERO], "Jar": [Vector3(0.62, 0.896, 0.12), Vector3.ZERO]},
	"tips_jar": {"Words": [Vector3(0, 0.113, 0.1155), Vector3.ZERO]},
	"bell_case": {"Soil": [Vector3(0, 0.183, 0), Vector3.ZERO]},
	"radio_bench": {"Headphones": [Vector3(0.70, 1.186, 0.270), Vector3.ZERO]},
}
const SMALL_ROOM: Dictionary[String, Array] = {
	"Landing": [Vector3(0, 0, -3.70), Vector3.ZERO], "Stairs": [Vector3(-6.95, 0, 1), Vector3(0, PI / 2, 0)],
	"Port": [Vector3(-6, 1.30, -4), Vector3.ZERO], "Gauge": [Vector3(-2, 1.50, -4), Vector3.ZERO], "Plate": [Vector3(2, 1.80, -4), Vector3.ZERO],
	"Call": [Vector3(6, 1.15, -4), Vector3.ZERO], "Tube": [Vector3(4, 1.40, -4), Vector3.ZERO],
}
## A piece's flat board in its own plane, for Label3Ds: how wide and high the words may be.
const BOARDS: Dictionary[String, Vector2] = {"hotel_sign": Vector2(1.70, 0.27), "tips_jar": Vector2(0.10, 0.055)}
## What stands where on each floor: the piece, its place, its turn about Y, and the marker of an earlier piece it goes on.
const SETS: Dictionary[String, Array] = {
	"f1": [
		["seed_trays", Vector3(1.0, 0, -0.90), 0.0], ["watering_can", Vector3(-1.35, 0, -0.35), 0.5], ["bean_wall", Vector3(-4, 0, -3.74), 0.0],
		["planter", Vector3(-3.55, 0, 2.75), 0.0], ["planter", Vector3(4.2, 0, 2.2), PI], ["wall_lamp", Vector3(5.1, 2.16, -4), 0.0],
		["wall_lamp", Vector3(-7, 2.16, -0.10), PI / 2], ["wall_lamp", Vector3(-7, 2.16, 2.3), PI / 2],
	],
	"f2": [
		["hotel_window", Vector3(-8.55, 0, -2.84), PI / 2], ["armchair", Vector3(-5.75, 0, -3.95), -1.05], ["armchair", Vector3(-5.6, 0, -1.10), -2.1],
		["towel_shelf", Vector3(-2.30, 0, -4.73), 0.0], ["key_cabinet", Vector3(2.34, 0, -4.76), 0.0], ["hotel_sign", Vector3(2.34, 2.36, -5), 0.0],
		["front_desk", Vector3(3.0, 0, -1.0), 0.0], ["wall_lamp", Vector3(-5.6, 2.16, -5), 0.0], ["wall_lamp", Vector3(7.0, 2.16, -5), 0.0],
		["wall_lamp", Vector3(-9, 2.16, 1.2), PI / 2], ["wall_lamp", Vector3(-9, 2.16, 3.6), PI / 2],
		# The chairs face the middle of the rug (turn 0 looks +Z). Cups and the lamp are given no turn.
		["love_seat", Vector3(-2.6, 0, -0.1), 0.0], ["cups", Vector3(-1.2, 0, -0.1), 0.0], ["lamp", Vector3(-3.75, 0, -0.2), 0.0],
		["armchair", Vector3(-4.15, 0, 1.2), PI / 2], ["armchair", Vector3(-1.15, 0, 1.2), -PI / 2],
	],
	"f3": [
		["trunk_wall", Vector3(-6.77, 0, -1.86), PI / 2], ["luggage_desk", Vector3(3.0, 0, -1.0), 0.0], ["bell_case", Vector3.ZERO, 0.0, "Case"],
		["tips_jar", Vector3.ZERO, 0.0, "Jar"], ["wall_lamp", Vector3(-5.35, 2.16, -4), 0.0], ["wall_lamp", Vector3(5.1, 2.16, -4), 0.0],
		["wall_lamp", Vector3(-7, 2.16, 2.0), PI / 2],
	],
	"f4": [
		["padded_door", Vector3(-4, 0, -3.84), 0.0], ["music_stands", Vector3(1.0, 0, -0.75), 0.0], ["instrument_cases", Vector3(-6.52, 0, -1.55), PI / 2],
		["wall_lamp", Vector3(-5.45, 2.16, -4), 0.0], ["wall_lamp", Vector3(5.1, 2.16, -4), 0.0], ["wall_lamp", Vector3(-7, 2.16, 2.3), PI / 2],
	],
	"f5": [
		["aerial", Vector3(-4, 0, -3.50), 0.0], ["radio_bench", Vector3(3.0, 0, -1.10), 0.0], ["headphones", Vector3.ZERO, 0.0, "Headphones"],
		["wall_lamp", Vector3(-5.35, 2.16, -4), 0.0], ["wall_lamp", Vector3(5.1, 2.16, -4), 0.0], ["wall_lamp", Vector3(-7, 2.16, 2.3), PI / 2],
	],
	"top": [
		["sunrise_window", Vector3(-6.985, 0, -1.86), PI / 2], ["love_seat", Vector3(-4.35, 0, -1.85), -PI / 2], ["cups", Vector3(-4.75, 0, -0.62), -PI / 2],
		["lamp", Vector3(-4.95, 0, -2.98), 0.0], ["kettle", Vector3(-3.5, 0, -3.68), 0.0], ["bed", Vector3(4.0, 0, -1.20), 0.0],
		["wall_lamp", Vector3(5.1, 2.16, -4), 0.0], ["wall_lamp", Vector3(-7, 2.16, 2.3), PI / 2],
	],
}
## The room's own light, (place, color, energy, reach): one warm pool by the wall lamps and one over the floor's best corner.
const LIGHTS: Dictionary[String, Array] = {
	"f1": [[Vector3(-4, 2.4, -1.0), WARM, 0.9, 6.5], [Vector3(4.0, 2.4, 0.5), WARM, 0.7, 6.0]],
	"f2": [[Vector3(-5.5, 2.5, -2.0), WARM, 0.9, 7.0], [Vector3(3.0, 2.6, -2.2), WARM, 1.0, 7.0], [Vector3(-1.0, 2.5, 2.8), WARM, 0.5, 7.0]],
	"f3": [[Vector3(-4.6, 2.4, -1.2), WARM, 1.0, 6.5], [Vector3(3.6, 2.4, 0.6), WARM, 0.7, 6.0]],
	"f4": [[Vector3(-4.4, 2.4, -1.4), WARM, 0.9, 6.5], [Vector3(3.0, 2.4, 0.4), WARM, 0.8, 6.0]],
	"f5": [[Vector3(-4.2, 2.6, -1.0), WARM, 0.9, 6.5], [Vector3(3.2, 2.4, 0.3), WARM, 0.8, 6.0]],
	"top": [[Vector3(3.8, 2.4, -0.6), WARM, 0.7, 6.5], [Vector3(-3.4, 2.4, 1.4), WARM, 0.45, 6.0]],
}
## The blocks that stand in for a piece's parts when its model cannot be read, where one block as big as the
## piece would hide a lit part, a marker or whoever sits there. In the piece's own frame.
const BLOCKS: Dictionary[String, Dictionary] = {
	"wall_lamp": {"body": [AABB(Vector3(-0.13, -0.20, 0), Vector3(0.26, 0.40, 0.25))]},
	"seed_trays": {
		"body": [
			AABB(Vector3(-1.78, 0, -0.70), Vector3(3.56, 0.80, 1.38)), AABB(Vector3(-1.46, 0.7, -0.19), Vector3(0.12, 1.45, 0.12)),
			AABB(Vector3(1.34, 0.7, -0.19), Vector3(0.12, 1.45, 0.12)),
		],
		"lamps": [AABB(Vector3(-1.35, 1.68, -0.23), Vector3(2.70, 0.23, 0.20))],
	},
	"hotel_window": {
		"body": [
			AABB(Vector3(-2.12, 0, -0.44), Vector3(4.24, 0.42, 0.44)), AABB(Vector3(-2.12, 2.25, -0.44), Vector3(4.24, 0.40, 0.61)),
			AABB(Vector3(-2.12, 0.3, -0.44), Vector3(0.22, 2.1, 0.20)), AABB(Vector3(1.90, 0.3, -0.44), Vector3(0.22, 2.1, 0.20)),
		],
		"view": [AABB(Vector3(-1.92, 0.38, -0.40), Vector3(3.84, 1.88, 0.05))],
	},
	"armchair": {"body": [AABB(Vector3(-0.47, 0, -0.47), Vector3(0.94, 0.42, 0.88)), AABB(Vector3(-0.47, 0.3, -0.47), Vector3(0.94, 0.74, 0.22))]},
	"love_seat": {"body": [AABB(Vector3(-0.80, 0, -0.46), Vector3(1.60, 0.42, 0.84)), AABB(Vector3(-0.80, 0.3, -0.46), Vector3(1.60, 0.50, 0.22))]},
	"bed": {"body": [AABB(Vector3(-0.85, 0, -1.05), Vector3(1.70, 0.55, 2.10)), AABB(Vector3(-0.85, 0.4, -1.05), Vector3(1.70, 0.61, 0.14))]},
	"hotel_sign": {"body": [AABB(Vector3(-1.14, -0.29, 0), Vector3(2.28, 0.65, 0.07))]},
	"tips_jar": {
		"body": [AABB(Vector3(-0.115, 0, -0.115), Vector3(0.23, 0.03, 0.23)), AABB(Vector3(-0.065, 0.075, 0.10), Vector3(0.13, 0.076, 0.012))],
		"glass": [AABB(Vector3(-0.105, 0.02, -0.105), Vector3(0.21, 0.225, 0.21))],
	},
	# Four panes and no top: whoever lives in it has the space inside, also with the lid up.
	"bell_case": {
		"body": [AABB(Vector3(-0.60, 0, -0.30), Vector3(1.20, 0.183, 0.60))],
		"glass": [
			AABB(Vector3(-0.59, 0.17, 0.27), Vector3(1.18, 0.47, 0.02)), AABB(Vector3(-0.59, 0.17, -0.29), Vector3(1.18, 0.47, 0.02)),
			AABB(Vector3(-0.59, 0.17, -0.27), Vector3(0.02, 0.47, 0.54)), AABB(Vector3(0.57, 0.17, -0.27), Vector3(0.02, 0.47, 0.54)),
		],
		"bulb": [AABB(Vector3(0.30, 0.636, -0.15), Vector3(0.16, 0.045, 0.16))],
		"lid": [AABB(Vector3(-0.60, 0.65, -0.30), Vector3(1.20, 0.10, 0.60))],
	},
	"padded_door": {
		"body": [
			AABB(Vector3(-1.24, 0.09, -0.15), Vector3(2.48, 2.24, 0.34)), AABB(Vector3(-1.24, 0, -0.15), Vector3(0.24, 0.2, 0.34)),
			AABB(Vector3(1.00, 0, -0.15), Vector3(0.24, 0.2, 0.34)),
		],
		"light": [AABB(Vector3(-1.02, 0.03, 0), Vector3(2.04, 0.07, 0.05))],
	},
	"instrument_cases": {"body": [AABB(Vector3(-1.09, 0, -0.33), Vector3(2.18, 1.86, 0.54))]},
	"radio_bench": {"body": [AABB(Vector3(-1.37, 0, -0.40), Vector3(2.74, 0.80, 0.82)), AABB(Vector3(-1.37, 0.7, -0.40), Vector3(2.74, 0.94, 0.605))]},
	"headphones": {"body": [AABB(Vector3(-0.174, -0.375, -0.064), Vector3(0.348, 0.385, 0.128))]},
	"sunrise_window": {
		"body": [
			AABB(Vector3(-2.12, 0, -0.01), Vector3(4.24, 0.54, 0.42)), AABB(Vector3(-2.12, 2.70, -0.01), Vector3(4.24, 0.17, 0.30)),
			AABB(Vector3(-2.12, 0.4, -0.01), Vector3(0.20, 2.4, 0.30)), AABB(Vector3(1.92, 0.4, -0.01), Vector3(0.20, 2.4, 0.30)),
		],
		"sky": [AABB(Vector3(-1.94, 0.52, 0), Vector3(3.88, 2.20, 0.012))],
		"land": [AABB(Vector3(-1.93, 0.52, 0.01), Vector3(3.86, 0.60, 0.05))],
		"homes": [AABB(Vector3(-0.41, 0.755, 0.05), Vector3(0.88, 0.066, 0.02))],
	},
	"kettle": {
		"body": [AABB(Vector3(-0.47, 0, -0.31), Vector3(0.94, 0.72, 0.66)), AABB(Vector3(-0.20, 0.70, -0.16), Vector3(0.42, 0.53, 0.36))],
		"steam": [AABB(Vector3(0.195, 1.14, -0.06), Vector3(0.24, 0.36, 0.14))],
	},
	# The bulb looks out under the shade.
	"lamp": {
		"body": [AABB(Vector3(-0.23, 0, -0.23), Vector3(0.46, 0.05, 0.46)), AABB(Vector3(-0.03, 0, -0.03), Vector3(0.06, 1.61, 0.06))],
		"shade": [AABB(Vector3(-0.225, 1.235, -0.225), Vector3(0.45, 0.30, 0.45))],
		"bulb": [AABB(Vector3(-0.05, 1.18, -0.05), Vector3(0.10, 0.14, 0.10))],
	},
}
## How high one block stands, where ElevatorFurniture has no height or a marker is lower on the piece.
const BLOCK_HIGH: Dictionary[String, float] = {
	"front_desk": 1.045, "watering_can": 0.51, "seed_trunk": 0.72, "horn_case": 0.47, "slide_case": 0.47, "fiddle_case": 0.45, "music_stand": 1.31,
}
const BLOCK_BODY := Color("#a9744a")
const BLOCK_PART := Color("#efddbb")
const WARM := Color("#ffca81")
const DAWN := Color("#8fc4ff")
const LAMP_LIT := Color("#ffe3a6")
const LAMP_OUT := Color("#8d7f6c")
const SHADE_LIT := Color("#ffd58c")
const LAND_NIGHT := Color(0.13, 0.15, 0.30)
const LAND_DAWN := Color(0.96, 0.95, 1.0)
const STEAM := Color(0.70, 0.81, 0.96, 0.76)  # Bluer than steam is: the wall behind it is white.
const LID_TURN: float = -1.25
const BELL_LIGHT := Vector3(0.30, 0.52, 0)
const STEAM_PACE: float = 1.6
const FINISHES: Dictionary[String, float] = {"cloth": 0.88, "satin": 0.50, "metal": 0.36, "gloss": 0.28, "glow": 0.5, "glass": 0.12}
const SKY: String = """shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float dawn = 0.0;
varying vec2 at;
void vertex() { at = VERTEX.xy; }
vec3 lin(vec3 c) { return pow(c, vec3(2.2)); }
float speck(vec2 cell) { return fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	vec2 sun = vec2(-0.42, mix(0.80, 1.42, dawn));
	float d = distance(at, sun);
	float up = clamp((at.y - 0.9) / 1.8, 0.0, 1.0);
	vec3 night = mix(vec3(0.17, 0.20, 0.42), vec3(0.055, 0.075, 0.20), up);
	vec2 grid = at * 9.0;
	vec2 cell = floor(grid);
	vec2 spot = vec2(speck(cell), speck(cell + 7.0)) * 0.7 + 0.15;
	float size = 0.05 + 0.09 * speck(cell + 3.0);
	float star = (1.0 - smoothstep(size * 0.5, size, distance(fract(grid), spot))) * step(0.52, speck(cell + 13.0));
	night += vec3(0.95, 0.93, 0.85) * star * (0.4 + 0.6 * speck(cell + 5.0)) * clamp(1.0 - dawn * 1.8, 0.0, 1.0);
	vec3 dust = mix(vec3(0.89, 0.70, 0.62), vec3(0.56, 0.49, 0.66), up);
	vec3 day = mix(dust, vec3(0.33, 0.60, 0.95), 1.0 - smoothstep(1.0, 3.2, d));
	day = mix(day, vec3(0.72, 0.89, 1.0), 1.0 - smoothstep(0.30, 1.35, d));
	day = mix(day, vec3(0.97, 0.99, 1.0), 1.0 - smoothstep(0.10, 0.46, d));
	float here = smoothstep(0.0, 1.0, dawn * 1.7 - 0.7 * clamp(d / 2.4, 0.0, 1.0));
	vec3 sky = mix(night, day, here);
	sky = mix(sky, vec3(1.0), (1.0 - smoothstep(0.100, 0.112, d)) * smoothstep(0.12, 0.4, dawn));
	ALBEDO = lin(sky);
}"""

## Where the models lie. A test points this somewhere empty, or at something broken.
static var folder: String = "res://assets/voxels_cute/"
static var _shared: Dictionary[String, StandardMaterial3D] = {}  # One a finish: never more.
static var _sky: Shader = null

var id: String
var parts: Dictionary[String, MeshInstance3D] = {}
var pieces: Array[ElevatorFloorProps] = []  # What a floor is set with.
var lighted: float = 1.0
var steaming: bool = false
var dawn: float = 0.0
var opened: float = 0.0
var _own: Dictionary[String, StandardMaterial3D] = {}  # This piece's lamps, each a color of its own.
var _air: ShaderMaterial = null
var _glow: Array[Light3D] = []
var _time: float = 0.0


static func make(prop_id: String) -> ElevatorFloorProps:
	var prop := ElevatorFloorProps.new()
	prop.id = prop_id
	prop.name = prop_id.to_pascal_case() if prop_id != "" else "Prop"
	if not prop._modelled():
		prop._stand_in()
	var places: Dictionary = MARKERS.get(prop_id, {})
	for title: String in places:
		var marker := Marker3D.new()
		marker.name = title
		marker.position = places[title][0]
		marker.rotation = places[title][1]
		prop.add_child(marker)
	for row: Array in SETS.get(prop_id, []):
		prop._set_down(row)
	for row: Array in LIGHTS.get(prop_id, []):
		prop._hang_light(row[0], row[1], row[2], row[3])
	match prop_id:
		"seed_trays":
			prop._hang_light(Vector3(0, 1.62, 0.1), WARM, 1.3, 3.2, true)
			prop.lights(1.0)
		"padded_door":
			prop._hang_light(Vector3(0, 0.40, 0.75), WARM, 0.8, 2.4, true)
			prop.lights(1.0)
		"bell_case":
			prop._hang_light(BELL_LIGHT, WARM, 0.8, 0.9, true)
			prop.dim(1.0)
		"lamp":
			prop._hang_light(Vector3(0, 1.30, 0), WARM, 1.2, 4.5, true)
			prop.lit(0.0)
		"kettle":
			prop._flat("steam", STEAM)
			prop.steam(false)
		"sunrise_window":
			prop._hang_light(Vector3(0.3, 1.5, 1.8), DAWN, 1.1, 6.0, true)
			prop.sky(0.0)
	return prop


## The engine starts every _process when a node enters the tree; only what moves by itself may keep it.
func _ready() -> void:
	set_process(_moving())


## The first of a floor's pieces with this id, or null.
func piece(prop_id: String) -> ElevatorFloorProps:
	for one: ElevatorFloorProps in pieces:
		if one.id == prop_id:
			return one
	return null


## The seedlings' lamps, or the light under the band room's door: 0 is out, 1 is full.
func lights(value: float) -> void:
	for one: ElevatorFloorProps in pieces:
		one.lights(value)
	if id == "seed_trays":
		_shine("lamps", value, LAMP_LIT)
	elif id == "padded_door":
		_shine("light", value, LAMP_LIT)


## Mrs. Bell's lamp: 0 is out, 1 is full.
func dim(value: float) -> void:
	for one: ElevatorFloorProps in pieces:
		one.dim(value)
	if id == "bell_case":
		_shine("bulb", value, LAMP_LIT)


## The lid of her case: 0 is shut, 1 leans back open.
func lid(value: float) -> void:
	for one: ElevatorFloorProps in pieces:
		one.lid(value)
	if id == "bell_case":
		opened = clampf(value, 0.0, 1.0)
		parts["lid"].rotation.x = LID_TURN * opened
		# The bulb and its light are set in the lid, and turn with it.
		var hinge: Vector3 = PARTS[id]["lid"]
		var turn := Basis(Vector3.RIGHT, LID_TURN * opened)
		parts["bulb"].transform = Transform3D(turn, hinge + turn * (PARTS[id]["bulb"] - hinge))
		_glow[0].position = hinge + turn * (BELL_LIGHT - hinge)


## The lamp by the chair for two: 0 as Constance left it, 1 is lit.
func lit(value: float) -> void:
	for one: ElevatorFloorProps in pieces:
		one.lit(value)
	if id == "lamp":
		_shine("bulb", value, LAMP_LIT)
		_tint("shade", Color.WHITE.lerp(SHADE_LIT, lighted), SHADE_LIT * 0.55 * lighted)


## The kettle boils, or stands.
func steam(on: bool) -> void:
	for one: ElevatorFloorProps in pieces:
		one.steam(on)
	if id == "kettle":
		steaming = on
		parts["steam"].visible = on
		parts["steam"].scale = Vector3.ONE
		parts["steam"].rotation = Vector3.ZERO
		set_process(_moving())


## The sky over Mars, seen from the top: 0 is night with its stars, 1 is the blue sunrise.
func sky(value: float) -> void:
	for one: ElevatorFloorProps in pieces:
		one.sky(value)
	if id != "sunrise_window":
		return
	dawn = clampf(value, 0.0, 1.0)
	if _air == null:
		if _sky == null:
			_sky = Shader.new()
			_sky.code = SKY
		_air = ShaderMaterial.new()
		_air.shader = _sky
		parts["sky"].material_override = _air
	_air.set_shader_parameter("dawn", dawn)
	_flat("land", LAND_NIGHT.lerp(LAND_DAWN, dawn))
	_flat("homes", Color(1.0, 1.0, 1.0).lerp(Color(0.92, 0.88, 0.95), dawn))
	for light: Light3D in _glow:
		light.light_energy = light.get_meta("full") * dawn
		light.visible = dawn > 0.0


func _moving() -> bool:
	return steaming


func _process(delta: float) -> void:
	advance(delta)


## Moves what moves by itself: the steam. With reduced effects it hangs still.
func advance(delta: float) -> void:
	if not steaming:
		set_process(false)
	elif not GameSettings.reduced_effects():
		_time = fmod(_time + delta * STEAM_PACE, TAU)
		parts["steam"].scale = Vector3(1.0 + 0.10 * sin(_time * 2.0), 1.0 + 0.07 * sin(_time), 1.0)
		parts["steam"].rotation.z = 0.06 * sin(_time)


func _set_down(row: Array) -> void:
	var one: ElevatorFloorProps = make(row[0])
	one.position = row[1]
	one.rotation.y = row[2]
	var place: Node = self  # Without a marker of that name it stands on the floor itself.
	if row.size() > 3:
		for host: ElevatorFloorProps in pieces:
			if host.has_node(row[3]):
				place = host.get_node(row[3])
				break
	place.add_child(one, true)
	pieces.append(one)


func _hang_light(at: Vector3, tint: Color, energy: float, reach: float, own: bool = false) -> void:
	var light := OmniLight3D.new()
	light.name = "Light"
	light.position = at
	light.light_color = tint
	light.light_energy = energy
	light.omni_range = reach
	light.light_specular = 0.0
	light.set_meta("full", energy)
	add_child(light, true)
	if own:
		_glow.append(light)


## Turns a lamp of this piece's up or down, with the light it gives.
func _shine(part: String, value: float, color: Color) -> void:
	lighted = clampf(value, 0.0, 1.0)
	_flat(part, LAMP_OUT.lerp(color, lighted))
	for light: Light3D in _glow:
		light.light_energy = light.get_meta("full") * lighted
		light.visible = lighted > 0.0


## A part that is its own light: the color it has, whatever falls on it.
func _flat(part: String, tint: Color) -> void:
	if not _own.has(part):
		var finish := StandardMaterial3D.new()
		finish.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		finish.vertex_color_use_as_albedo = part in ["land", "homes"]
		finish.vertex_color_is_srgb = true
		if tint.a < 1.0:
			finish.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_own[part] = finish
		parts[part].material_override = finish
	_own[part].albedo_color = tint


func _tint(part: String, tint: Color, glow: Color) -> void:
	if not _own.has(part):
		var finish := StandardMaterial3D.new()
		finish.vertex_color_use_as_albedo = true
		finish.vertex_color_is_srgb = true
		finish.roughness = 0.9
		finish.emission_enabled = true
		_own[part] = finish
		parts[part].material_override = finish
	_own[part].albedo_color = tint
	_own[part].emission = glow


static func _wanted(prop_id: String) -> Array:
	return ["body"] + (PARTS.get(prop_id, {}) as Dictionary).keys()


func _modelled() -> bool:
	var path: String = folder + "elevator_%s.glb" % id
	var scene := load(path) as PackedScene if SIZES.has(id) and ResourceLoader.exists(path) else null
	if scene == null or not scene.can_instantiate():
		return false
	var model: Node = scene.instantiate()
	var found: Array[Node] = model.find_children("*", "MeshInstance3D", true, false)
	var titles: Array = found.map(func(one: MeshInstance3D) -> String: return String(one.name) if one.mesh != null else "")
	# Only a whole model is used, so nothing of a broken one has to be taken away again.
	if "" in titles or not _wanted(id).all(func(part: String) -> bool: return part in titles):
		model.free()
		return false
	for one: MeshInstance3D in found:
		for surface: int in one.mesh.get_surface_count():
			var finish: Material = one.mesh.surface_get_material(surface)
			if finish != null and FINISHES.has(finish.resource_name):
				one.mesh.surface_set_material(surface, _finish(finish.resource_name))
		_piece(String(one.name), one.mesh, one.position)
	model.free()
	return true


## What takes the place of a model that is missing or cannot be read: soft blocks of the right size, on the same joints.
func _stand_in() -> void:
	for part: String in _wanted(id):
		var at: Vector3 = (PARTS.get(id, {}) as Dictionary).get(part, Vector3.ZERO)
		var clay := StoryClay.new()
		clay.place = Transform3D(Basis.IDENTITY, -at / StoryClay.UNIT_M)
		for box: AABB in _blocks(id, part):
			clay.ball(box.get_center() / StoryClay.UNIT_M, box.size / StoryClay.UNIT_M, BLOCK_BODY if part == "body" else BLOCK_PART, Vector3.ZERO, 12, 0.12)
		_piece(part, clay.mesh(), at)
		if part == "glass":
			parts[part].material_override = _finish("glass")


## The blocks of a part. A body that BLOCKS does not name fills the boxes a walker bumps into; a floor is a low mat.
static func _blocks(prop_id: String, part: String) -> Array:
	if BLOCKS.has(prop_id):
		return BLOCKS[prop_id][part]
	if not SIZES.has(prop_id):
		return [AABB(Vector3(-0.25, 0, -0.25), Vector3.ONE * 0.5)]
	if SETS.has(prop_id):
		var mat: Vector2 = SIZES[prop_id] - Vector2.ONE * 0.6
		return [AABB(Vector3(-mat.x / 2, 0, -mat.y / 2), Vector3(mat.x, 0.02, mat.y))]
	var high: float = BLOCK_HIGH.get(prop_id, ElevatorFurniture.HEIGHTS.get(prop_id, 0.5))
	return ElevatorFurniture.shapes(prop_id).map(func(foot: Rect2) -> AABB:
		return AABB(Vector3(foot.position.x, 0, foot.position.y), Vector3(foot.size.x, high, foot.size.y)))


func _piece(part: String, mesh: Mesh, at: Vector3) -> void:
	var node := MeshInstance3D.new()
	node.name = part.to_pascal_case()
	node.mesh = mesh
	node.position = at
	add_child(node)
	parts[part] = node


static func _finish(title: String) -> StandardMaterial3D:
	if not _shared.has(title):
		var finish := StandardMaterial3D.new()
		finish.resource_name = title
		finish.vertex_color_use_as_albedo = true
		finish.vertex_color_is_srgb = true
		finish.roughness = FINISHES[title]
		if title == "glass":
			finish.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			finish.albedo_color = Color(1, 1, 1, 0.16)
		elif title == "glow":
			finish.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		else:
			OperatorArt.edged(finish)
		_shared[title] = finish
	return _shared[title]
