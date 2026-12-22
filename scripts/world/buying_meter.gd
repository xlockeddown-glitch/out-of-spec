class_name BuyingMeter
extends Node3D
## Short Measure (slice 407): BNH's buying meter, Bram's own scale, his rack and, later, his bench.
## Everything shown follows the shared state. Sizes and colours are [PLACEHOLDER].
## It stands in the farm yard by the notice board: beside Bram's stall the dome or the stall
## would hide the sticker. No boulder, digging or scatter reaches this ground in any world.

const METER_AT := Vector2(-7.6, 16.4)
const SCALE_AT := Vector2(-6.3, 15.1)
const WEIGHT_AT := Vector2(-6.65, 16.05)
const RACK_AT: Array[Vector2] = [Vector2(-5.75, 13.9), Vector2(-5.65, 13.05)]
const BENCH_AT := Vector2(-8.1, 18.7)
const METER_SIZE := Vector3(1.6, 2.2, 1.0)
const SCALE_SIZE := Vector3(1.4, 1.6, 1.2)
const WEIGHT_SIZE := Vector3(0.3, 0.4, 0.3)
const DRUM_SIZE := Vector3(0.7, 1.0, 0.7)
const BENCH_SIZE := Vector3(1.8, 1.2, 0.7)
const STICKER_SIZE := Vector3(1.4, 1.2, 0.04)
const STICKER_AT := Vector3(0, 1.0, -0.53)
const BORDER_SIZE := Vector3(1.5, 1.28, 0.04)
const BORDER_AT := Vector3(0, 1.0, -0.52)
const CREAM := Color("#fff1d3")
const INK := Color("#3a2414")
const PLAQUE_SIZE := Vector3(1.36, 0.31, 0.02)
const PLAQUE_AT := Vector3(0, 0.9, 0.09)
const STICKER_RED := Color("#c8321f")
## No player building goes here, whether or not the meter has come yet. Figures and players
## may walk in it: only solid_rects() is solid.
const FOOTPRINT := Rect2(-9.0, 12.6, 3.9, 7.0)

var _meter: Node3D
var _bench: Node3D
var _big: Label3D
var _small: Label3D
var _solids: Array[StaticBody3D] = []
var _bench_solid: StaticBody3D


static func build() -> BuyingMeter:
	var site := BuyingMeter.new()
	site.name = "BuyingMeter"
	site._meter = Node3D.new()
	site._meter.name = "Bay"
	site.add_child(site._meter)
	var meter: Node3D = _piece(site._meter, "Meter", METER_AT, "buying_meter", METER_SIZE)
	var border: MeshInstance3D = TunnelLook.part(TunnelLook.box(BORDER_SIZE), BORDER_AT, TunnelLook.flat_mat(STICKER_RED))
	border.name = "StickerBorder"
	meter.add_child(border)
	var paper: StandardMaterial3D = TunnelLook.flat_mat_unique(CREAM)
	paper.emission_enabled = true  # The front is in shade for most of the day, and would look grey.
	paper.emission = CREAM
	paper.emission_energy_multiplier = 0.35
	var sticker: MeshInstance3D = TunnelLook.part(TunnelLook.box(STICKER_SIZE), STICKER_AT, paper)
	sticker.name = "Sticker"
	meter.add_child(sticker)
	_label(meter, "Name", ShortCase.line("mark_meter"), Vector3(0, 1.8, -0.53), 0.006)
	site._big = _label(meter, "Big", "", STICKER_AT + Vector3(0, 0.12, -0.03), 0.0065, INK)
	site._small = _label(meter, "Small", ShortCase.line("mark_small"), STICKER_AT + Vector3(0, -0.5, -0.03), 0.0022, INK)
	_piece(site._meter, "BramScale", SCALE_AT, "maybe_scale", SCALE_SIZE)
	_piece(site._meter, "Weight", WEIGHT_AT, "barrel_weight", WEIGHT_SIZE)
	for at: Vector2 in RACK_AT:
		_piece(site._meter, "RackDrum", at, "river_plant_drum", DRUM_SIZE)
	site._bench = _piece(site, "Bench", BENCH_AT, "bram_bench", BENCH_SIZE)
	var plate: MeshInstance3D = TunnelLook.part(TunnelLook.box(PLAQUE_SIZE), PLAQUE_AT, paper)
	plate.name = "PlaquePlate"
	site._bench.add_child(plate)
	_label(site._bench, "Plaque", ShortCase.line("mark_plaque"), PLAQUE_AT + Vector3(0, 0, -0.02), 0.0028, INK)
	site.refresh("", {}, 0)
	return site


## What a figure has to walk round, as ground rects.
static func solid_rects() -> Array[Rect2]:
	var turn := Basis(Vector3.UP, ClaimPatch.yaw_for(ClaimPatch.FACE_VIEW_DEG))
	var out: Array[Rect2] = []
	for row: Array in [[METER_AT, METER_SIZE], [SCALE_AT, SCALE_SIZE], [BENCH_AT, BENCH_SIZE]]:
		var wide: Vector3 = (turn.x * row[1].x).abs() + (turn.z * row[1].z).abs()
		out.append(Rect2(row[0] - Vector2(wide.x, wide.z) * 0.5, Vector2(wide.x, wide.z)))
	for at: Vector2 in RACK_AT:  # Round, so turning changes nothing.
		out.append(Rect2(at - Vector2(DRUM_SIZE.x, DRUM_SIZE.z) * 0.5, Vector2(DRUM_SIZE.x, DRUM_SIZE.z)))
	return out


static func _piece(parent: Node3D, node_name: String, at: Vector2, file: String, size: Vector3) -> Node3D:
	var piece := Node3D.new()
	piece.name = node_name
	piece.position = ClaimPatch.ground(at)
	piece.rotation.y = ClaimPatch.yaw_for(ClaimPatch.FACE_VIEW_DEG)
	parent.add_child(piece, true)
	ClaimPatch.model(piece, file, 0.05, size)
	return piece


static func _label(parent: Node3D, node_name: String, text: String, at: Vector3, pixel: float, ink: Color = CREAM) -> Label3D:
	var label: Label3D = ClaimPatch.label(text, 40, pixel)
	label.name = node_name
	label.position = at
	label.rotation.y = PI  # The pieces face -Z.
	if ink != CREAM:
		label.modulate = ink
		label.outline_size = 0
	parent.add_child(label)
	return label


func _ready() -> void:
	GameState.short_changed.connect(_on_changed)
	GameState.marmalade_changed.connect(_on_changed)
	GameClock.day_started.connect(_on_changed.unbind(1))
	_on_changed()


func _on_changed() -> void:
	refresh(GameState.short_stage, GameState.short_state, GameClock.get_day_index())


## Hidden pieces are not solid.
func refresh(stage: String, state: Dictionary, day: int) -> void:
	_meter.visible = stage != ""
	_bench.visible = stage != "" and ShortCase.bench_here(state, day)
	var vance: bool = stage == "vance"
	_big.text = ShortCase.line("mark_new") % ["0", SP811.number(ShortCase.num("CAL_KG"), 0)] if vance else ShortCase.line("mark_big")
	_small.visible = not vance
	if _meter.visible and _solids.is_empty():
		_solids = [_solid("Meter", METER_SIZE), _solid("BramScale", SCALE_SIZE), _solid("RackDrum", DRUM_SIZE), _solid("RackDrum2", DRUM_SIZE)]
	elif not _meter.visible:
		for body: StaticBody3D in _solids:
			body.free()
		_solids.clear()
	if _bench.visible and _bench_solid == null:
		_bench_solid = ClaimPatch.solid(_bench, BENCH_SIZE)
	elif not _bench.visible and _bench_solid != null:
		_bench_solid.free()
		_bench_solid = null


func _solid(piece: String, size: Vector3) -> StaticBody3D:
	return ClaimPatch.solid(_meter.get_node(piece), size)


## What E does on foot by the meter: { at, verb }, or {}.
static func use_at(stage: String, at: Vector2) -> Dictionary:
	if stage == "" or not at.is_finite() or at.distance_to(ShortCase.SPOT) > ShortCase.REACH_M:
		return {}
	var verb: String = "verb_ask" if stage == "ready" else ("verb_look" if stage in ShortCase.ENDINGS else "verb_use")
	return { "at": ShortCase.SPOT, "verb": ShortCase.line(verb) }
