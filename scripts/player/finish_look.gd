class_name FinishLook
extends RefCounted
## Finishes: paint for the tractor and cloth for the suit, bought in the picker for looks
## only (data/finishes.json). GameState keeps who owns and wears what, in player_loadouts;
## this has their data and puts them on a model. Every word here is a [PLACEHOLDER].

const TRACTOR: StringName = &"tractor"
const SUIT: StringName = &"suit"
const KINDS: Array[StringName] = [TRACTOR, SUIT]
## What takes a finish off again: free, and everybody has it. Never stored.
const PLAIN: Dictionary[StringName, String] = { TRACTOR: "tractor_plain", SUIT: "suit_plain" }
const PLAIN_NAMES: Dictionary[StringName, String] = { TRACTOR: "Factory Orange", SUIT: "Your Own Color" }
const PLAIN_LINES: Dictionary[StringName, String] = {
	TRACTOR: "As it came off the shuttle.", SUIT: "The one your friends know you by.",
}
## The keys of a player's record in player_loadouts: what they own, and what is on.
const OWNED_KEY: String = "finishes"
const WORN_KEYS: Dictionary[StringName, String] = { TRACTOR: "tractor_finish", SUIT: "suit_finish" }
## A save may list this many at most, each id this long, known or not.
const MOST_OWNED: int = 64
const MOST_LETTERS: int = 64

const UNKNOWN_TEXT: String = "Nobody sells that finish."
const OWNED_TEXT: String = "You have that finish already."
const NOT_OWNED_TEXT: String = "You don't have that finish yet."
const SHORT_TEXT: String = "%s costs %s CR; the farm's wallet holds %s."
const BOUGHT_TEXT: String = "%s bought the %s finish for their %s, %s CR."

## The tractor's materials by the part they paint, named by their color as in the glb, in small letters: first the
## cute model's, then the classic one's. Glass, tires, lamps and the face stay as they are.
const TRACTOR_PARTS: Dictionary[String, Dictionary] = {
	"body": { "ff8748": "paint", "c85a2a": "paint", "ffc857": "trim", "c9962e": "trim" },
	"wheels": { "f7f8f4": "rims", "ffc857": "rims", "8c96a6": "discs", "e4ebf3": "discs" },
}
const MATTE: float = 0.85

## Paint with one stripe along the tractor, wherever its body is that wide. Painted by place and
## not as a box on top, so it follows both models' shapes.
const STRIPE_CODE: String = "
shader_type spatial;
uniform vec4 paint : source_color;
uniform vec4 stripe : source_color;
uniform float center;
uniform float half_wide;
uniform float metal;
uniform float rough;
varying float across;
void vertex() { across = VERTEX.x; }
void fragment() {
	ALBEDO = abs(across - center) < half_wide ? stripe.rgb : paint.rgb;
	METALLIC = metal;
	ROUGHNESS = rough;
}
"
static var _stripe_shader: Shader = null


static func all() -> Array[Dictionary]:
	return DataManager.get_records(&"finishes", "finishes")


## The finish `id`, or an empty dictionary for the plain one and for one this game doesn't know.
static func entry(id: String) -> Dictionary:
	return DataManager.get_record(&"finishes", StringName(id), "finishes") if DataManager.has_record(&"finishes", StringName(id), "finishes") else {}


## Every id of a kind as the picker turns through them, the plain one first.
static func ids_of(kind: StringName) -> Array[String]:
	var out: Array[String] = [PLAIN[kind]]
	for one: Dictionary in all():
		if str(one["kind"]) == String(kind):
			out.append(str(one["id"]))
	return out


## The kind of a finish, the plain ones too, or "" for an unknown id.
static func kind_of(id: String) -> StringName:
	for kind: StringName in KINDS:
		if PLAIN[kind] == id:
			return kind
	return StringName(str(entry(id).get("kind", "")))


static func shown_name(id: String) -> String:
	return PLAIN_NAMES[kind_of(id)] if entry(id).is_empty() and kind_of(id) != &"" else str(entry(id).get("name", ""))


static func line(id: String) -> String:
	return PLAIN_LINES[kind_of(id)] if entry(id).is_empty() and kind_of(id) != &"" else str(entry(id).get("line", ""))


static func price(id: String) -> int:
	return int(entry(id).get("price", 0))


## "" or why a stored record's finishes can't be loaded. An id this game doesn't know is no
## problem: it shows as the plain one and stays in the record for the game that knows it.
static func problem(record: Dictionary) -> String:
	var owned: Variant = record.get(OWNED_KEY, [])
	if not owned is Array or (owned as Array).size() > MOST_OWNED:
		return "a loadout with a bad list of finishes"
	for id: Variant in owned:
		if not id is String or (id as String).length() > MOST_LETTERS:
			return "a loadout with a finish that is not text"
	for kind: StringName in KINDS:
		var worn: Variant = record.get(WORN_KEYS[kind], "")
		if not worn is String or (worn as String).length() > MOST_LETTERS:
			return "a loadout with a bad %s" % WORN_KEYS[kind]
	return ""


## Paints a tractor model, either look, in finish `id`; the plain or an unknown one takes the
## paint off. The model's own materials are shared by every tractor, so each gets its own copy.
static func paint_tractor(model: Node, id: String) -> void:
	if model == null:
		return
	var look: Dictionary = entry(id) if kind_of(id) == TRACTOR else {}
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		if part.mesh == null or not TRACTOR_PARTS.has(String(part.name)):
			continue
		if part.owner != null and part.owner.is_queued_for_deletion():
			continue  # The model the wide treads just took the place of.
		for surface: int in part.mesh.get_surface_count():
			var stock := part.mesh.surface_get_material(surface) as BaseMaterial3D
			var role: String = str(TRACTOR_PARTS[String(part.name)].get(stock.resource_name.to_lower(), "")) if stock != null else ""
			if role != "":
				part.set_surface_override_material(surface, _painted(stock, look, role) if look.has(role) else null)


static func _painted(stock: BaseMaterial3D, look: Dictionary, role: String) -> Material:
	var coat: Dictionary = look[role]
	if role == "paint" and look.has("stripe"):
		return _striped(coat, look["stripe"])
	var own := stock.duplicate() as BaseMaterial3D
	apply(own, coat, MATTE)
	return own


static func _striped(coat: Dictionary, stripe: Dictionary) -> ShaderMaterial:
	if _stripe_shader == null:
		_stripe_shader = Shader.new()
		_stripe_shader.code = STRIPE_CODE
	var own := ShaderMaterial.new()
	own.shader = _stripe_shader
	own.set_shader_parameter(&"paint", Color(str(coat["color"])))
	own.set_shader_parameter(&"stripe", Color(str(stripe["color"])))
	own.set_shader_parameter(&"center", float(stripe["center"]))
	own.set_shader_parameter(&"half_wide", float(stripe["half"]))
	own.set_shader_parameter(&"metal", float(coat.get("metallic", 0.0)))
	own.set_shader_parameter(&"rough", float(coat.get("roughness", MATTE)))
	return own


## Gives a material of one's own a coat's color, metal and roughness (`matte` when it has none).
static func apply(material: BaseMaterial3D, coat: Dictionary, matte: float) -> void:
	material.albedo_color = Color(str(coat["color"]))
	material.metallic = float(coat.get("metallic", 0.0))
	material.roughness = float(coat.get("roughness", matte))
