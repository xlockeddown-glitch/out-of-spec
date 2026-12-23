class_name PuckerFish
extends Node3D
## The ten fish of Pucker Lake, as swimming art (slice 490). `PuckerFish.make(id)` gives one that
## swims on the spot: tail, fins and a small bob. It looks along -Z and its belly rests on the origin.
## `PuckerFish.picture(id)` is its see-through catch-card picture. Nothing here is part of the game's rules.

const IDS: Array[String] = [
	"pucker_dace", "rustwhisker_mudminnow", "grumble_tetra", "dribble_goby", "pickle_eel",
	"bathing_cap_bream", "towel_stripe_darter", "waterwing_sunfish", "parasol_char", "blue_hour_trout",
]
const MODEL_DIR: String = "res://assets/voxels_cute/fish_%s.glb"
const PICTURE_DIR: String = "res://assets/ui/pucker_fish/%s.png"
## Every fish has these; a few have more (see EXTRA_PARTS).
const PARTS: Array[String] = ["body", "dorsal", "tail", "fin_l", "fin_r"]
const EXTRA_PARTS: Dictionary[String, Array] = {
	"rustwhisker_mudminnow": ["scarf", "whisker_l", "whisker_r"],
	"dribble_goby": ["drip_a", "drip_b"],
	"blue_hour_trout": ["body__Lights"],
}
## All motion is a whole number of beats in this many seconds, so the loop closes and time never grows.
const CYCLE_S: float = 12.0
const BOB_M: float = 0.012
const DRIP_EVERY_BEATS: float = 4.0
## How much the lights shine at glow 0 and at glow 1 (the strength of the glow in the model's lamp finish).
const LAMP_DIM: float = 0.15
const LAMP_FULL: float = 2.4

## How brightly the trout's lights shine, 0 (dark) to 1 (full). The other fish ignore it.
var glow: float = 1.0:
	set = set_glow

var fish_id: String = ""
var _fish: Node3D
var _parts: Dictionary[String, Node3D] = {}
var _rest: Dictionary[String, Vector3] = {}
var _lamp: StandardMaterial3D
var _modelled_flag: bool = false
var _time: float = 0.0


## A fish for `id`. An id that is not one of the ten gives a plain generic fish. `model_path` is for tests.
static func make(id: String, model_path: String = "") -> PuckerFish:
	var fish := PuckerFish.new()
	fish.fish_id = id if IDS.has(id) else "unknown"
	fish.name = "Fish_" + fish.fish_id
	fish._fish = Node3D.new()
	fish._fish.name = "Fish"
	fish.add_child(fish._fish)
	if not (IDS.has(id) and CuteLook.enabled() and fish._modelled(model_path if model_path != "" else MODEL_DIR % id, id)):
		PuckerFishPlain.build(fish, fish.fish_id)
	fish._ready_parts()
	fish.advance(0.0)
	return fish


## The catch-card picture (256x160, see-through), or null for an unknown id or a missing file.
static func picture(id: String) -> Texture2D:
	if not IDS.has(id):
		return null
	var path: String = PICTURE_DIR % id
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


static func parts_for(id: String) -> Array[String]:
	var out: Array[String] = PARTS.duplicate()
	out.append_array(EXTRA_PARTS.get(id, []))
	return out


## The part called `part_id` ("tail", "fin_l" ...), or null.
func part(part_id: String) -> Node3D:
	return _parts.get(part_id)


## True when the fish is drawn from its model, false for the plain pieces.
func is_modelled() -> bool:
	return _modelled_flag


func set_glow(value: float) -> void:
	glow = clampf(value, 0.0, 1.0)
	if _lamp != null:
		_lamp.emission_energy_multiplier = lerpf(LAMP_DIM, LAMP_FULL, glow)
		_lamp.albedo_color = Color.WHITE.darkened(0.5 * (1.0 - glow))


func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	if GameSettings.reduced_effects():  # It floats still.
		_time = 0.0
	else:
		_time = fposmod(_time + delta, CYCLE_S)
	var beat: float = TAU * _time / CYCLE_S  # one turn is one cycle; every motion below is a whole number of them
	_fish.position = Vector3(0.0, BOB_M * (0.5 - 0.5 * cos(beat * 2.0)), 0.0)
	_fish.rotation = Vector3(0.03 * sin(beat * 2.0), 0.0, 0.035 * sin(beat * 3.0))
	var wag: float = 0.34
	var flap: float = 0.28
	match fish_id:
		"pickle_eel", "parasol_char":
			wag = 0.46
		"grumble_tetra":
			_fish.position.x = 0.0015 * sin(beat * 37.0)  # a shiver
			flap = 0.45
		"waterwing_sunfish":
			flap = 0.42
	_parts["tail"].rotation.y = wag * sin(beat * 5.0)
	_parts["dorsal"].rotation.z = 0.07 * sin(beat * 3.0)
	_parts["fin_l"].rotation = Vector3(0, flap * sin(beat * 7.0), -0.4 * flap * sin(beat * 7.0))
	_parts["fin_r"].rotation = Vector3(0, -flap * sin(beat * 7.0), 0.4 * flap * sin(beat * 7.0))
	match fish_id:
		"towel_stripe_darter":  # it props itself up and pads along on its fins
			_parts["fin_l"].rotation = Vector3(0.5 * sin(beat * 6.0), 0, 0)
			_parts["fin_r"].rotation = Vector3(-0.5 * sin(beat * 6.0), 0, 0)
			_fish.rotation.z = 0.04 * sin(beat * 6.0)
		"parasol_char":  # the parasol opens and shuts, slowly
			var open: float = smoothstep(0.0, 1.0, 0.5 + 0.5 * cos(beat))
			_parts["dorsal"].scale = Vector3(lerpf(0.3, 1.0, open), lerpf(0.92, 1.0, open), lerpf(0.3, 1.0, open))
		"rustwhisker_mudminnow":
			_parts["scarf"].rotation = Vector3(0.12 * sin(beat * 6.0), 0.30 * sin(beat * 4.0 + 1.0), 0.0)
			_parts["whisker_l"].rotation.z = 0.20 * sin(beat * 4.0)
			_parts["whisker_r"].rotation.z = 0.20 * sin(beat * 4.0 + PI)
		"dribble_goby":
			_drip("drip_a", 0.0, beat)
			_drip("drip_b", 0.5, beat)


## One drip: it swells on the belly, lets go, falls and is gone, then the next one swells.
func _drip(key: String, offset: float, beat: float) -> void:
	var drip: Node3D = _parts[key]
	var age: float = fposmod(beat / TAU * DRIP_EVERY_BEATS + offset, 1.0)
	if GameSettings.reduced_effects():
		age = 0.35 + offset * 0.3  # held still, hanging
	var home: Vector3 = _rest[key]
	var fall: float = maxf(age - 0.45, 0.0) / 0.55
	drip.visible = age < 0.97
	drip.scale = Vector3.ONE * (0.25 + 0.75 * smoothstep(0.0, 0.4, age))
	drip.position = home + Vector3(0, -0.14 * fall * fall, 0)


func _ready_parts() -> void:
	for id: String in parts_for(fish_id):
		assert(_parts.has(id), "fish part missing: " + id)
	for key: String in _parts:
		_rest[key] = _parts[key].position
	var lamps: Node3D = _parts.get("body__Lights")
	if lamps != null:
		_lamp_from(lamps)
		set_glow(glow)


## Gives the lamps a finish of their own, so that glow on one trout does not light the others.
func _lamp_from(lamps: Node3D) -> void:
	var piece := lamps as MeshInstance3D
	if piece.material_override != null:
		_lamp = (piece.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
		piece.material_override = _lamp
	elif piece.mesh != null and piece.mesh.get_surface_count() > 0:
		_lamp = (piece.mesh.surface_get_material(0) as StandardMaterial3D).duplicate() as StandardMaterial3D
		piece.set_surface_override_material(0, _lamp)
	if _lamp != null and not _lamp.emission_enabled:  # the plain look's lamps
		_lamp.emission_enabled = true
		_lamp.emission = Color("#8df3ff")


## Reads the model: one flat MeshInstance3D a part, each where the model has its joint.
func _modelled(path: String, id: String) -> bool:
	var scene := load(path) as PackedScene if ResourceLoader.exists(path) else null
	if scene == null:
		return false
	var model: Node = scene.instantiate()
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var piece := node as MeshInstance3D
		for surface: int in piece.mesh.get_surface_count():
			var finish := piece.mesh.surface_get_material(surface) as StandardMaterial3D
			if finish != null:
				if (piece.mesh as ArrayMesh).surface_get_format(surface) & Mesh.ARRAY_FORMAT_COLOR:
					finish.vertex_color_use_as_albedo = true
					finish.vertex_color_is_srgb = true
				if finish.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
					OperatorArt.edged(finish)
		var piece_copy := MeshInstance3D.new()
		piece_copy.name = String(piece.name).get_slice("__", 1) if "__" in piece.name else String(piece.name).to_pascal_case()
		piece_copy.mesh = piece.mesh
		piece_copy.position = piece.position
		_fish.add_child(piece_copy)
		_parts[String(piece.name)] = piece_copy
	model.free()
	if _parts.has_all(parts_for(id)):
		_modelled_flag = true
		return true
	for piece: Node3D in _parts.values():
		piece.free()
	_parts.clear()
	return false


## Adds one plain-look piece (used by PuckerFishPlain).
func piece(id: String, part_name: String, clay: StoryClay, at: Vector3, glassy: bool = false) -> void:
	var node := MeshInstance3D.new()
	node.name = part_name
	node.mesh = clay.mesh()
	node.position = at
	if glassy:
		node.material_override = StoryClay.glass()
	_fish.add_child(node)
	_parts[id] = node
