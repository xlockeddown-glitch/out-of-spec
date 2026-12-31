class_name ZoneDepthProps
extends Node3D
## The props of the depths (ZoneDepth): a way down (hatch under a support-beam arch), the lift stations
## (repaired timber-and-steel frame or broken with rubble), ore-vein / ice-seam
## find markers, and cracked thermal vents. Shows only; no rules.
## Palette and sizes are [PLACEHOLDER].

const DeepFindArt = preload("res://scripts/world/deep_find_art.gd")
const CuteProps = preload("res://scripts/world/cute_props.gd")

## The lift's gantry posts, and where the right one lies in a broken lift.
const POST_LEFT := Vector3(-1.0, 1.4, -1.0)
const POST_RIGHT := Vector3(1.0, 1.4, -1.0)
const POST_DOWN := Vector3(1.5, 1.0, -1.0)
const POST_W: float = 0.36
const POST_DOWN_W: float = 0.8
const ORE: Color = TunnelLook.CRYSTAL
const MINERAL: Color = TunnelLook.BRASS
const SAMPLE: Color = TunnelLook.ICE

## Hatch framing arch dimensions, in metres [PLACEHOLDER].
const HATCH_ARCH_SPAN_M: float = 3.0
const HATCH_ARCH_HEIGHT_M: float = 2.5
## Vent heat emission multiplier [PLACEHOLDER].
const VENT_GLOW_SCALE: float = 3.0

## Find id -> the node that shows it.
var _finds: Dictionary[String, Node3D] = {}
## Vent id -> { "vent": the vent, "glow": the material of its glowing grate }.
var _vents: Dictionary = {}


## A low hatch with folding pulls under the timber arch.
func build_hatch(depth: int = 0, zone: String = ZoneDepth.ZONE) -> void:
	var hatch := Node3D.new()
	hatch.name = "Hatch"
	hatch.position = MineDepth.hatch_position() if depth == 0 and zone == MineDepth.ZONE else ZoneDepth.descent_position(depth, zone)
	add_child(hatch)
	# Valles and Olympus stand their own stone posts behind the hub's hatch.
	var own_posts: bool = depth == 0 and zone in [VallesDepth.ZONE, OlympusDepth.ZONE]
	DeepFindArt.hatch(hatch, HATCH_ARCH_SPAN_M, HATCH_ARCH_HEIGHT_M, not own_posts)
	hatch.add_child(TunnelLook.label("WAY DOWN", Vector3(0.0, 1.5, 0.0)))


## The lift station at `depth` (0, the hub's, or the depth that has one): stepped
## steel deck, steel-and-timber gantry with brass gussets (or leaning broken
## frame with rubble and a red strip). Drawn again when the farm's repair changes.
func build_lift(depth: int, repaired: bool) -> void:
	var old: Node = get_node_or_null("Lift")
	if old != null:
		remove_child(old)
		old.queue_free()
	var lift := Node3D.new()
	lift.name = "Lift"
	lift.position = ZoneDepth.lift_position(depth)
	add_child(lift)
	LiftBeacon.add_to_lift(lift, repaired)
	CuteProps.lift(lift, repaired)
	_lift_colliders(lift, repaired)


## The two gantry posts stop walkers; a post that is down is wider.
static func _lift_colliders(lift: Node3D, repaired: bool) -> void:
	if ZoneDepth.local_zone in CoopWalkers.WALK_ZONES:
		TunnelWalker.prop_box(lift, POST_LEFT, Vector3(POST_W, 2.8, POST_W))
		TunnelWalker.prop_box(lift, POST_RIGHT if repaired else POST_DOWN, Vector3(POST_W if repaired else POST_DOWN_W, 2.6, POST_W))


## The day's rockfall of a deep depth: a big rubble pile in the floor cell beside the blocked
## passage, pushed up against the fallen rock; or a few small stones at `beside` once
## cleared. Nothing when the layout has none.
func build_rockfall(layout_data: Dictionary) -> void:
	var old: Node = get_node_or_null("Rockfall")
	if old != null:
		remove_child(old)
		old.queue_free()
	var fall: Dictionary = layout_data.get("fall", {})
	var blocked: Array = fall.get("cells", [])
	if blocked.is_empty():
		return
	var grid: PackedStringArray = layout_data["grid"]
	var beside: Vector3 = TunnelRock.at_in(grid, fall["beside"])
	if bool(fall.get("cleared", false)):
		var cleared_node := Node3D.new()
		cleared_node.name = "Rockfall"
		cleared_node.position = Vector3(beside.x, 0.0, beside.z)
		add_child(cleared_node)
		DeepFindArt.chips(cleared_node)
		return
	var middle := Vector3.ZERO
	for cell: Vector2i in blocked:
		middle += TunnelRock.at_in(grid, cell)
	middle /= float(blocked.size())
	var at: Vector3 = beside.lerp(middle, 0.45)
	var pile: Node3D = DeepFindArt.rockfall(self, at, beside, grid, blocked)
	pile.add_child(TunnelLook.label("LOOSE BASALT", Vector3(0.0, 1.6, 0.0)))


## Below: a marker for each of the layout's finds not in `taken`.
## `names`: the zone's find kind -> display name; a kind with none is shown without underscores.
func build_finds(layout_data: Dictionary, taken: Array, names: Dictionary = ZoneDepth.NAMES) -> void:
	_find_names = names
	for find: Dictionary in layout_data.get("finds", []):
		var node := Node3D.new()
		node.name = "Find_" + str(find["id"])
		node.position = TunnelRock.at(find["cell"])
		add_child(node)
		_finds[str(find["id"])] = node
		_draw_find(node, find)
	show_taken(taken)


## Only the finds not taken are seen.
func show_taken(taken: Array) -> void:
	for find_id: String in _finds:
		_finds[find_id].visible = not find_id in taken


## Below: a vent prop for each of the day's vents (ZoneHazards): a cracked basalt
## & scorched regolith rim around a slatted grate that glows by its cycle
## (show_heat). A look only: a vent never blocks.
func build_vents(vents: Array) -> void:
	for vent: Dictionary in vents:
		var node := Node3D.new()
		node.name = "Vent_" + str(vent["id"])
		node.position = TunnelRock.at(vent["cell"])
		add_child(node)
		var grate: StandardMaterial3D = TunnelLook.glow_mat(TunnelLook.vent_hot_color(), 0.0, false)
		_vents[str(vent["id"])] = DeepFindArt.vent(node, vent, grate)
		node.add_child(TunnelLook.warning("VENT", Vector3(0.0, 1.5, 0.0), TunnelLook.CRYSTAL))


## Light each vent by the clock (days, GameClock.elapsed_days): bright while hot,
## half just before, a dull glow while cool. Zero per-frame allocation.
func show_heat(elapsed_days: float) -> void:
	for id: String in _vents:
		var entry: Dictionary = _vents[id]
		var material: StandardMaterial3D = entry["glow"]
		var heat: float = ZoneHazards.glow(entry["vent"], elapsed_days)
		material.emission_energy_multiplier = heat * VENT_GLOW_SCALE
		DeepFindArt.show_slots(entry, heat)


var _find_names: Dictionary = ZoneDepth.NAMES


func find_node(find_id: String) -> Node3D:
	return _finds.get(find_id)


func _draw_find(node: Node3D, find: Dictionary) -> void:
	var kind: String = str(find["kind"])
	var deposit: Dictionary = find.get("node", {})
	var layer: int = int(find.get("band", find.get("vein", -1)))
	DeepFindArt.find_art(node, kind, layer, deposit.get("kind", ""))
	var title: String = deposit.get("display_name", "")
	if title == "":
		title = str(_find_names.get(kind, kind.replace("_", " ")))
	var tint: Color = MineLook.CRATE_LABEL if kind in [MineDepth.CASE, "lost_gear", "robot_parts"] else TunnelLook.CRYSTAL
	node.add_child(TunnelLook.label(title, Vector3(0.0, 1.5, 0.0), tint))
