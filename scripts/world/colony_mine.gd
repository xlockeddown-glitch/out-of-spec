class_name ColonyMine
extends "res://scripts/basalt_tunnels.gd"
## The Abandoned Colony Mine's scene (zones step 14): the Lava Tubes' scene with the Mine's
## hub (the way down, a notice board, the crate that sells shoring props) and its depths 1
## to 6 (rooms, finds, rockfalls, lifts at 3 and 6). Built in code from primitives; the rules are MineDepth's and
## the host's. A look [PLACEHOLDER]: no art yet.

## Where `_build_hub_decor` stands its timber set and stencil sign (world x, z); the camp test keeps clear of them.
const DECOR_TIMBER_AT := Vector3(-1.5, 0.0, 24.8)
const DECOR_STENCIL_AT := Vector3(2.4, 0.0, 23.4)
const CRATE: String = "crate"
## The hatch down into the vent maze (slice 325).
const VENT: String = "vent_hatch"
## The hatch down into the on-foot crawlspace (slice 320).
const CRAWL: String = "crawl_hatch"
const FAN_CRATE: String = "fan_crate"
const SIGN: String = "sign"
const ROCKFALL: String = "rockfall"
const BAD_AIR: String = "bad_air"
const CHARGE: String = "old_charge"
## Bad-air haze colour & height [PLACEHOLDER].
const BAD_AIR_HAZE_COLOR := Color(0.68, 0.82, 0.22, 0.22)
const BAD_AIR_HAZE_HEIGHT_M: float = 2.6
## Old charge colours [PLACEHOLDER].
const CHARGE_DULL_RED := Color(0.55, 0.16, 0.14)
const CHARGE_SAFE_GREY := Color(0.45, 0.47, 0.50)

## Rockfall and prop look [PLACEHOLDER].
const RUBBLE_SCALE: float = 2.2
## How far north of its cell's middle a floor plan's sign stands [PLACEHOLDER].
const PLAN_SIGN_BACK_M: float = 1.0
## How far a seam's middle stands from the rock, and its lumps: along the rock, out from it, scale [PLACEHOLDER].
const SEAM_OUT_M: float = 0.45
const SEAM_LUMPS: Array[Vector3] = [Vector3(0.0, 0.0, 2.1), Vector3(-0.85, 0.12, 1.4), Vector3(0.8, 0.2, 1.2)]
const ARCH_SPAN_M: float = 3.0
const ARCH_HEIGHT_M: float = 2.2
## Each depth below 1 is this much darker, to a floor [PLACEHOLDER].
const DIM_PER_LEVEL: float = 0.08
const DIM_FLOOR: float = 0.5

## The rooms shored, bad-air pockets cleared, and old charges made safe when this scene was built;
## changing them rebuilds in place.
var _built_shored: Array = []
var _built_air_cleared: Array = []
var _built_charges_safe: Array = []
var _rockfalls: Node3D
var _bad_air: Node3D
var _charges: Node3D
var _decor: Node3D
var _ambience: MineAmbience
## True while a walker stands at the mine gate and has been told to get back in the rover.
var _told_gate: bool = false


func _zone_id() -> String:
	return MineDepth.ZONE


func _build_zone() -> void:
	_below = ZoneDepth.local_depth > 0 and not ZoneDepth.local_layout.is_empty()
	_built_depth = ZoneDepth.local_depth if _below else 0
	_built_day = GameClock.get_day_index()
	_built_shored = MineDepth.shored_today(GameState.rooms_shored, _built_day, _built_depth)
	_built_air_cleared = MineDepth.air_cleared_today(GameState.air_cleared, _built_day, _built_depth)
	_built_charges_safe = MineDepth.charges_safe_today(GameState.charges_safe, _built_day, _built_depth)
	GameClock.day_started.connect(_on_new_day)
	_depth_props = ZoneDepthProps.new()
	_rover.get_parent().add_child(_depth_props)
	WayUpBeacon.add_to_pad(_exit_pad, _built_depth)
	_rockfalls = Node3D.new()
	_rockfalls.name = "Rockfalls"
	_rover.get_parent().add_child(_rockfalls)
	_bad_air = Node3D.new()
	_bad_air.name = "BadAir"
	_rover.get_parent().add_child(_bad_air)
	_charges = Node3D.new()
	_charges.name = "OldCharges"
	_rover.get_parent().add_child(_charges)
	_decor = Node3D.new()
	_decor.name = "MineDecor"
	_rover.get_parent().add_child(_decor)
	if _below:
		_seams = HandMining.zone_seams(MineDepth.ZONE, GameState.world_seed, _built_depth, _built_day)
		_depth_props.build_finds({"finds": ZoneDepth.local_layout.finds + _seams}, _taken_today(), MineDepth.NAMES)
		for seam: Dictionary in _seams:
			_set_against_rock(seam)
		_build_cases(ZoneDepth.local_layout)
		_build_gear(ZoneDepth.local_layout)
		for fall: Dictionary in ZoneDepth.local_layout.get("rockfalls", []):
			_draw_rockfall(fall)
		_draw_bad_air(ZoneDepth.local_layout.get("bad_air", {}))
		for charge: Dictionary in ZoneDepth.local_layout.get("charges", []):
			_draw_charge(charge)
		_build_depth_decor()
		if ZoneDepth.has_way_down(_built_depth):
			_depth_props.build_hatch(_built_depth)
		GameState.finds_changed.connect(_on_finds_changed)
	else:
		_depth_props.build_hatch(0, MineDepth.ZONE)
		_draw_crate()
		_draw_sign()
		_build_hub_decor()
		_rover.get_parent().add_child(CampProps.new(MineDepth.ZONE))
	# The lift station: at the hub, and at the depths that have one (3 and 6). Broken until repaired.
	if ZoneDepth.is_lift_depth(_built_depth, _zone_id()) or _built_depth == 0:
		_depth_props.build_lift(_built_depth, GameState.is_lift_repaired(MineDepth.ZONE, _lift_depth()))
		GameState.lifts_changed.connect(_on_lifts_changed)
	_add_scatter()
	_build_mood()
	var headlights: RoverLights = _rover.get_node_or_null("Headlights") as RoverLights
	if headlights == null:
		push_warning("ColonyMine: rover has no Headlights node; skipping mine ambience")
		return
	var ambience: MineAmbience = _rover.get_parent().get_node_or_null("MineAmbience") as MineAmbience
	if ambience == null:
		ambience = MineAmbience.new()
		ambience.name = &"MineAmbience"
		_rover.get_parent().add_child(ambience)
	_ambience = ambience
	_ambience.apply(_built_depth, headlights)


## The hazards too: rockfalls, old charges and bad air. And the seams still to mine.
func _mood_spots() -> Array[Vector3]:
	var data: Dictionary = ZoneDepth.local_layout
	var spots: Array[Vector3] = super()
	var things: Array = data.get("rockfalls", []) + data.get("charges", [])
	if not (data.get("bad_air", {}) as Dictionary).is_empty():
		things.append(data["bad_air"])
	var taken: Array = _taken_today()
	things += _seams.filter(func(seam: Dictionary) -> bool: return not seam.id in taken)
	for thing: Dictionary in things:
		spots.append(TunnelRock.at_in(data["grid"], thing["cell"]))
	return spots


## Where this floor's timber sets carry a lamp.
func _hung_lamps() -> Array[Vector3]:
	var plan: Dictionary = MinePlans.plan_of(ZoneDepth.local_layout)
	if plan.is_empty():
		return [Vector3(0.0, 0.0, 10.5), Vector3(0.0, 0.0, -10.5)]
	var timber: Array = plan["timber"]
	return [MinePlans.middle_of(timber[0]), MinePlans.middle_of(timber[-1])]


## Head-frame yard dressing [PLACEHOLDER]. All meshes are visual only.
func _build_hub_decor() -> void:
	var shaft: Vector3 = MineDepth.hatch_position()
	MineLook.add_head_frame(_decor, shaft)
	MineLook.add_winch_house(_decor, TunnelRock.at_in(MineDepth.hub_grid(), MineDepth.WINCH_CELL), 180.0)  # shutter faces north, into the yard
	MineLook.add_timber_set(_decor, DECOR_TIMBER_AT, 7.8, 3.0, 0.0, true)
	MineLook.add_rail_track(_decor, shaft + Vector3(0.0, 0.0, -5.1), 4.0, 0.0, true)
	MineLook.add_stencil_sign(_decor, DECOR_STENCIL_AT, "COLONY MINE 01", "ORE DRIFT // KEEP CLEAR", -90.0)
	_build_crawl_hatch()
	_build_crawl_hatch(VentMaze.hub_position(), "VENT HATCH")


## A plate of dark boards with a brass rim and a label over the crawlspace hatch [PLACEHOLDER].
func _build_crawl_hatch(at: Vector3 = MineCrawl.hub_position(), caption: String = "CRAWLSPACE") -> void:
	_decor.add_child(TunnelLook.part(TunnelLook.box(Vector3(1.8, 0.08, 1.8)), at + Vector3(0.0, 0.04, 0.0), TunnelLook.flat_mat(Color(0.45, 0.36, 0.14))))
	_decor.add_child(TunnelLook.part(TunnelLook.box(Vector3(1.4, 0.10, 1.4)), at + Vector3(0.0, 0.06, 0.0), TunnelLook.flat_mat(Color(0.10, 0.09, 0.08))))
	_decor.add_child(TunnelLook.label(caption, at + Vector3(0.0, 1.0, 0.0), MineLook.CRATE_LABEL))


## Depth dressing (every depth below the hub): timber sets along the main north-south trunk, a short
## abandoned rail track, dead hanging lamps, and a faded stencil sign tucked
## against the landing wall (visual only, zero collision) [PLACEHOLDER].
func _build_depth_decor() -> void:
	var plan: Dictionary = MinePlans.plan_of(ZoneDepth.local_layout)
	if not plan.is_empty():
		_build_plan_decor(plan)
		_darken_decor()
		return
	# Nothing stands on the hatch (x -1.5, z 7.5, a 1.4 m disc): the first set is beyond it.
	MineLook.add_timber_set(_decor, Vector3(0.0, 0.0, 10.5), 5.4, 2.9, 0.0, true)
	MineLook.add_timber_set(_decor, Vector3(0.0, 0.0, -1.5), 5.4, 2.9, 0.0, false)
	MineLook.add_timber_set(_decor, Vector3(0.0, 0.0, -10.5), 5.4, 2.9, 0.0, true)
	MineLook.add_rail_track(_decor, Vector3(0.0, 0.0, -2.0), 14.0, 0.0, true)
	MineLook.add_stencil_sign(_decor, Vector3(9.6, 0.0, 13.5), "LEVEL %02d DRIFT" % _built_depth, "SHORE BEFORE ENTRY", -90.0)
	_darken_decor()


## The same dressing on a floor plan (MinePlans), where the plan says it fits: a timber set across each
## passage, a track that runs as far as the ore did, and two stencil signs.
func _build_plan_decor(plan: Dictionary) -> void:
	var timber: Array = plan["timber"]
	for index: int in timber.size():
		var area: Rect2i = timber[index]
		var turn: float = 0.0 if area.size.x > area.size.y else 90.0
		MineLook.add_timber_set(_decor, MinePlans.middle_of(area), 5.4, 2.9, turn, index == 0 or index == timber.size() - 1)
	var rail: Rect2i = plan["rail"]
	var along_x: bool = rail.size.x > rail.size.y
	var length_m: float = maxi(rail.size.x, rail.size.y) * TunnelRock.CELL_M - 1.0
	MineLook.add_rail_track(_decor, MinePlans.middle_of(rail), length_m, 90.0 if along_x else 0.0, true)
	MineLook.add_stencil_sign(_decor, Vector3(9.6, 0.0, 13.5), "LEVEL %02d DRIFT" % _built_depth, "SHORE BEFORE ENTRY", -90.0)
	# Against the rock on its cell's north side, facing the camera.
	var sign_at: Vector3 = TunnelRock.at_in(ZoneDepth._blank(), plan["sign"]) + Vector3(0.0, 0.0, -PLAN_SIGN_BACK_M)
	MineLook.add_stencil_sign(_decor, sign_at, plan["title"], plan["line"], 0.0)


## A little darker each depth [PLACEHOLDER]: a dark slab laid over the floor decor would be
## new art, so the decor is dimmed through the material's own albedo, and no light is added
## (the Mine has none). Only the decor is dimmed, not the rock or the labels. Depth 1 is as it was.
func _darken_decor() -> void:
	var keep: float = depth_dim(_built_depth)
	if keep >= 1.0:
		return
	for node: Node in _decor.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = node as MeshInstance3D
		if mesh.material_override is StandardMaterial3D:
			var dimmed: StandardMaterial3D = (mesh.material_override as StandardMaterial3D).duplicate()
			dimmed.albedo_color = dimmed.albedo_color.darkened(1.0 - keep)
			mesh.material_override = dimmed


## How much of depth 1's brightness a depth keeps: 8 % less a level, to a floor of 50 %
## [PLACEHOLDER] (as the Aquifer's lamps).
static func depth_dim(depth: int) -> float:
	return maxf(DIM_FLOOR, 1.0 - DIM_PER_LEVEL * maxi(depth - 1, 0))


## A rockfall: an ore-stained rubble pile in the side room's mouth; once shored,
## a wedged mine timber arch stands there instead and the room is open [PLACEHOLDER].
func _draw_rockfall(fall: Dictionary) -> void:
	var at: Vector3 = MineDepth.rockfall_position(fall)
	var id: String = str(fall["id"])
	if bool(fall["shored"]):
		# On a floor plan the arch stands across the mouth, whichever way the mouth runs.
		var turned: bool = ZoneDepth.local_layout.has("plan") and MineDepth.across_of(ZoneDepth.local_layout, int(fall["room"])).y != 0
		MineLook.add_shored_arch(_rockfalls, at, ARCH_SPAN_M, ARCH_HEIGHT_M, 90.0 if turned else 0.0)
		_rockfalls.add_child(TunnelLook.label("%s SHORED" % id.to_upper(), at + Vector3(0.0, 2.7, 0.0), TunnelLook.CRYSTAL))
	else:
		MineLook.add_mine_rubble(_rockfalls, at, RUBBLE_SCALE)
		_rockfalls.add_child(TunnelLook.warning("%s ROCKFALL" % id.to_upper(), at + Vector3(0.0, 1.9, 0.0), TunnelLook.BROKEN_RED))


## The crate that sells shoring props, with the fan crate beside it [PLACEHOLDER].
func _draw_crate() -> void:
	_depth_props.add_child(MineLook.build_prop_crate(MineDepth.crate_position()))
	_draw_fan_crate(MineDepth.fan_crate_position())


func _draw_fan_crate(at: Vector3) -> void:
	var crate := Node3D.new()
	crate.name = "FanCrate"
	crate.position = at
	crate.add_child(TunnelLook.part(TunnelLook.box(Vector3(0.74, 0.44, 0.62)), Vector3(0.0, 0.22, 0.0), MineLook.flat_mat(MineLook.IRON_DARK)))
	crate.add_child(TunnelLook.part(TunnelLook.box(Vector3(0.78, 0.06, 0.66)), Vector3(0.0, 0.44, 0.0), MineLook.flat_mat(MineLook.RUST_IRON)))
	var fan_ring := TunnelLook.cylinder(0.20, 0.14)
	crate.add_child(TunnelLook.part(fan_ring, Vector3(0.0, 0.56, 0.0), MineLook.flat_mat(MineLook.LAMP_BRASS), Vector3(90.0, 0.0, 0.0)))
	crate.add_child(TunnelLook.label("FAN CRATE", Vector3(0.0, 1.75, 0.0), MineLook.CRATE_LABEL))
	_depth_props.add_child(crate)


## Draws the day's bad-air pocket haze (when uncleared) or a small fan prop (when cleared).
## Primitives only, zero colliders [PLACEHOLDER].
func _draw_bad_air(pocket: Variant) -> void:
	if not pocket is Dictionary or (pocket as Dictionary).is_empty():
		return
	var p: Dictionary = pocket as Dictionary
	var edge: Vector3 = MineDepth.pocket_position(p)
	if bool(p.get("cleared", false)):
		var fan := Node3D.new()
		fan.name = "PocketFan"
		fan.position = edge
		fan.add_child(TunnelLook.part(TunnelLook.box(Vector3(0.56, 0.10, 0.56)), Vector3(0.0, 0.05, 0.0), MineLook.flat_mat(MineLook.IRON_DARK)))
		fan.add_child(TunnelLook.part(TunnelLook.cylinder(0.26, 0.18), Vector3(0.0, 0.36, 0.0), MineLook.flat_mat(MineLook.RAIL_STEEL), Vector3(90.0, 0.0, 0.0)))
		fan.add_child(TunnelLook.part(TunnelLook.box(Vector3(0.42, 0.06, 0.08)), Vector3(0.0, 0.36, 0.10), MineLook.flat_mat(MineLook.LAMP_BRASS), Vector3(0.0, 0.0, 25.0)))
		fan.add_child(TunnelLook.part(TunnelLook.box(Vector3(0.08, 0.42, 0.06)), Vector3(0.0, 0.36, 0.10), MineLook.flat_mat(MineLook.LAMP_BRASS), Vector3(0.0, 0.0, 25.0)))
		fan.add_child(TunnelLook.label("FAN RUNNING", Vector3(0.0, 1.4, 0.0), TunnelLook.CRYSTAL))
		_bad_air.add_child(fan)
		return
	var rect: Rect2i = MineDepth.pocket_rect(ZoneDepth.local_layout)
	if rect.size != Vector2i.ZERO:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = BAD_AIR_HAZE_COLOR
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		var center: Vector3 = MinePlans.middle_of(rect) + Vector3(0.0, BAD_AIR_HAZE_HEIGHT_M * 0.5, 0.0)
		var haze: MeshInstance3D = TunnelLook.part(_haze_mesh(rect), center, mat)
		haze.name = &"BadAirHaze"
		haze.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_bad_air.add_child(haze)
	_bad_air.add_child(TunnelLook.warning("BAD AIR", edge + Vector3(0.0, 1.9, 0.0), TunnelLook.BRASS))


## The bad air's shape: a box over a square room, and only the open floor of a room on a floor plan
## (a box would lie over the rock between it and the passage).
func _haze_mesh(rect: Rect2i) -> Mesh:
	var size := Vector3(rect.size.x * TunnelRock.CELL_M, BAD_AIR_HAZE_HEIGHT_M, rect.size.y * TunnelRock.CELL_M)
	if not ZoneDepth.local_layout.has("plan"):
		return TunnelLook.box(size)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var grid: PackedStringArray = ZoneDepth.local_layout["grid"]
	var middle: Vector3 = MinePlans.middle_of(rect)
	var half: float = TunnelRock.CELL_M * 0.5
	var top: float = BAD_AIR_HAZE_HEIGHT_M * 0.5
	for cell: Vector2i in ZoneDepth._floor_cells(grid, rect):
		var at: Vector3 = TunnelRock.at_in(grid, cell) - middle
		var quads: Array = [[Vector3(-half, top, -half), Vector3(half, top, -half), Vector3(half, top, half), Vector3(-half, top, half)]]
		for side: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var next: Vector2i = cell + side
			if rect.has_point(next) and grid[next.y][next.x] == ".":
				continue
			var out := Vector3(side.x, 0.0, side.y) * half
			var along := Vector3(-side.y, 0.0, side.x) * half
			quads.append([out - along + Vector3.UP * top, out + along + Vector3.UP * top, out + along - Vector3.UP * top, out - along - Vector3.UP * top])
		for quad: Array in quads:
			for corner: int in [0, 1, 2, 0, 2, 3]:
				tool.add_vertex(at + (quad[corner] as Vector3))
	return tool.commit()


## Draws one old charge: a small dull-red cylinder bundle with a wire stub when unsafe,
## or a grey capped bundle once safe. Primitives only, zero colliders [PLACEHOLDER].
func _draw_charge(charge: Dictionary) -> void:
	var at: Vector3 = MineDepth.charge_position(charge)
	var safe: bool = bool(charge.get("safe", false))
	var node := Node3D.new()
	node.name = "Charge_%s" % str(charge.get("id", "c0"))
	node.position = at
	var body_mat: StandardMaterial3D = MineLook.flat_mat(CHARGE_SAFE_GREY if safe else CHARGE_DULL_RED)
	for offset: Vector3 in [Vector3(-0.07, 0.08, 0.0), Vector3(0.07, 0.08, 0.0), Vector3(0.0, 0.17, 0.0)]:
		node.add_child(TunnelLook.part(TunnelLook.cylinder(0.055, 0.34), offset, body_mat, Vector3(90.0, 0.0, 0.0)))
	if safe:
		var cap_mat: StandardMaterial3D = MineLook.flat_mat(MineLook.IRON_DARK)
		for z_off: float in [-0.18, 0.18]:
			node.add_child(TunnelLook.part(TunnelLook.box(Vector3(0.24, 0.20, 0.05)), Vector3(0.0, 0.12, z_off), cap_mat))
	else:
		node.add_child(TunnelLook.part(TunnelLook.box(Vector3(0.025, 0.025, 0.24)), Vector3(0.0, 0.17, 0.25), MineLook.flat_mat(MineLook.LAMP_BRASS)))
	var sign_at := Vector3(0.0, 1.3, 0.0)
	node.add_child(TunnelLook.label("SAFE CHARGE", sign_at) if safe else TunnelLook.warning("OLD CHARGE", sign_at, TunnelLook.BROKEN_RED))
	_charges.add_child(node)


## Replaces the default find marker on any colonist's case with a small latched
## crate built from primitives (visual only, no collision) [PLACEHOLDER].
func _build_cases(layout_data: Dictionary) -> void:
	for find: Dictionary in layout_data.get("finds", []):
		if str(find.get("kind", "")) != MineDepth.CASE:
			continue
		var node: Node3D = _depth_props.find_node(str(find.get("id", "")))
		if node == null:
			continue
		for child: Node in node.get_children():
			node.remove_child(child)
			child.free()
		_draw_colonist_case(node)


## Replaces the default marker on each lost gear and robot parts find (slice 186) with a small
## primitive pile and its own name label: gear is a slumped pack with a rust strap, robot
## parts a grey casing, an arm stub and a teal sensor eye (in the cute look a modelled heap). Visual only, no collision [PLACEHOLDER].
func _build_gear(layout_data: Dictionary) -> void:
	for find: Dictionary in layout_data.get("finds", []):
		var kind: String = str(find.get("kind", ""))
		if kind != "lost_gear" and kind != "robot_parts":
			continue
		var node: Node3D = _depth_props.find_node(str(find.get("id", "")))
		if node == null:
			continue
		for child: Node in node.get_children():
			node.remove_child(child)
			child.free()
		var modelled: bool = kind == "robot_parts" and RobotArt.available(RobotArt.PARTS)
		if not modelled:
			node.add_child(TunnelLook.part(TunnelLook.box(Vector3(0.84, 0.08, 0.7)), Vector3(0.0, 0.04, 0.0), MineLook.flat_mat(MineLook.ORE_DARK)))
		if modelled:
			RobotArt.add_parts(node)
		elif kind == "lost_gear":
			node.add_child(TunnelLook.part(TunnelLook.box(Vector3(0.52, 0.34, 0.30)), Vector3(0.0, 0.25, 0.0), MineLook.flat_mat(MineLook.CRATE_BODY), Vector3(0.0, 14.0, 6.0)))
			node.add_child(TunnelLook.part(TunnelLook.box(Vector3(0.56, 0.06, 0.34)), Vector3(0.0, 0.26, 0.0), MineLook.flat_mat(MineLook.RUST_IRON), Vector3(0.0, 14.0, 6.0)))
			node.add_child(TunnelLook.part(TunnelLook.cylinder(0.07, 0.5), Vector3(0.3, 0.14, 0.2), MineLook.flat_mat(MineLook.LAMP_BRASS, 0.65), Vector3(0.0, 0.0, 80.0)))
		else:
			node.add_child(TunnelLook.part(TunnelLook.box(Vector3(0.5, 0.3, 0.4)), Vector3(0.0, 0.23, 0.0), MineLook.flat_mat(TunnelLook.STEEL), Vector3(0.0, -18.0, 0.0)))
			node.add_child(TunnelLook.part(TunnelLook.box(Vector3(0.12, 0.12, 0.5)), Vector3(0.34, 0.14, 0.12), MineLook.flat_mat(MineLook.RUST_IRON), Vector3(0.0, 28.0, 0.0)))
			node.add_child(TunnelLook.part(TunnelLook.box(Vector3(0.16, 0.08, 0.04)), Vector3(0.0, 0.3, 0.21), TunnelLook.glow_mat(TunnelLook.CRYSTAL, 0.9), Vector3(0.0, -18.0, 0.0)))
		node.add_child(TunnelLook.label(str(MineDepth.NAMES.get(kind, kind)), Vector3(0.0, 1.5, 0.0), MineLook.CRATE_LABEL))


func _draw_colonist_case(node: Node3D) -> void:
	node.add_child(TunnelLook.part(TunnelLook.box(Vector3(0.84, 0.10, 0.64)), Vector3(0.0, 0.05, 0.0), MineLook.flat_mat(MineLook.ORE_DARK)))
	node.add_child(TunnelLook.part(TunnelLook.box(Vector3(0.68, 0.28, 0.48)), Vector3(0.0, 0.24, 0.0), MineLook.flat_mat(MineLook.CRATE_BODY)))
	node.add_child(TunnelLook.part(TunnelLook.box(Vector3(0.72, 0.07, 0.52)), Vector3(0.0, 0.415, 0.0), MineLook.flat_mat(MineLook.TIMBER_SPLIT)))
	for x_off: float in [-0.24, 0.24]:
		node.add_child(TunnelLook.part(TunnelLook.box(Vector3(0.06, 0.36, 0.54)), Vector3(x_off, 0.25, 0.0), MineLook.flat_mat(MineLook.RUST_IRON)))
	var latch: MeshInstance3D = TunnelLook.part(TunnelLook.box(Vector3(0.14, 0.12, 0.04)), Vector3(0.0, 0.36, 0.27), MineLook.flat_mat(MineLook.LAMP_BRASS, 0.65))
	latch.name = &"CaseLatch"
	node.add_child(latch)
	node.add_child(TunnelLook.part(TunnelLook.box(Vector3(0.06, 0.08, 0.05)), Vector3(0.0, 0.34, 0.29), TunnelLook.glow_mat(TunnelLook.BRASS, 0.85)))
	node.add_child(TunnelLook.label(MineDepth.NAMES[MineDepth.CASE], Vector3(0.0, 1.5, 0.0), MineLook.CRATE_LABEL))


## The notice board: the Lava hub's with mine-weathered trim and Bram's Mine notices [PLACEHOLDER].
func _draw_sign() -> void:
	var board: Node3D = LavaHubProps.board_node("NOTICE BOARD")
	board.name = "NoticeSign"
	board.position = MineDepth.sign_position()
	_depth_props.add_child(board)
	MineLook.add_sign_trim(board)


func _process(_delta: float) -> void:
	_track_walker()
	_resync_depth()
	_hud.set_clock(GameClock.format_now())
	_hud.set_molt(GameState.molt_text() if GameState.has_skill_unlock("molt_on_phone") else "")
	_hud.set_storm_badge(StormForecast.badge_now())
	_in_reach = false  # no Sentinel here
	var at: Vector3 = _actor_at()
	_hub_near = _mine_near() if _rover.away_text() == "" and at.is_finite() else {}
	_tell_hub()
	_tell_gate(at)
	if _ambience != null and is_instance_valid(_ambience):
		_ambience.set_bad_air(_below and _rover.away_text() == "" and MineDepth.in_pocket(ZoneDepth.local_layout, at))


## A walker at the gate cannot drive out: once on arriving, the phone says to get back in.
func _tell_gate(at: Vector3) -> void:
	var here: bool = at.is_finite() and _walker_at_gate()
	if here and not _told_gate:
		_hud.push_log("MINE GATE: get back in the rover (%s) to drive out." % Controls.prompt(&"get_out_in"))
	_told_gate = here


## A walker stands at the gate. A trip rover is lent (rover_lent) for the whole trip, so unlike
## the Lava Tubes' exit check this does not ask whether it is.
func _walker_at_gate() -> bool:
	return _on_foot() and not _below and GameState.within_reach(_actor_at(), GameState.TUNNEL_EXIT)


## The gate also counts for a walker beside a lent rover, so E there reaches _leave_tunnels.
func _at_exit() -> bool:
	return _walker_at_gate() or super._at_exit()


## The gate offers a walker nothing: the rover drives out, not the person.
func verb_target() -> Dictionary:
	if _walker_at_gate():
		return {}
	var target: Dictionary = super.verb_target()
	if _hub_near.get("kind") != "seam" or not target.has("action"):
		return target
	if _on_foot():
		if _seam_problem(_hub_near.id) != "":
			target.action = &""  # A reason, with no key to press.
	elif Controls.shown_pad():
		# Aboard, the pad's button for this works the lights. Getting out is in the actions menu.
		target.verb = "[%s] %s" % [ActionsMenuUI.CHORD_TEXT, target.verb]
		target.action = &""
	else:
		target.action = &"get_out_in"
	return target


## What the walker still needs to mine this seam, or "".
func _seam_problem(seam_id: String) -> String:
	for seam: Dictionary in _seams:
		if seam.id == seam_id:
			return HandMining.problem(GameState, seam.node, GameState.local_player_id)
	return ""


## The way down, the lift, the vent hatch or the crawl hatch nearest to `at`, or "".
## Where two reaches overlap the closer one wins, so the vent hatch is not hidden by the
## lift check or by being tested before the crawl hatch. A tie keeps the earlier kind.
static func nearest_hub_hatch(at: Vector3) -> String:
	var best: String = ""
	var best_d: float = ZoneDepth.REACH_M
	var places: Array[Vector3] = [
		MineDepth.hatch_position(),
		ZoneDepth.lift_position(0),
		VentMaze.hub_position(),
		MineCrawl.hub_position(),
	]
	var kinds: Array[String] = [HATCH, LIFT, VENT, CRAWL]
	for i: int in places.size():
		var there: Vector3 = places[i]
		var d: float = Vector2(there.x - at.x, there.z - at.z).length()
		if d <= ZoneDepth.REACH_M and (best == "" or d < best_d):
			best = kinds[i]
			best_d = d
	return best


## Draws a seam as the crawlspace's own deposit, three lumps of it at the foot of the rock beside it.
## Look only: nothing here has a collision.
func _set_against_rock(seam: Dictionary) -> void:
	var node: Node3D = _depth_props.find_node(seam.id)
	for part: Node in node.get_children():
		if part is MeshInstance3D:
			part.free()
	for side: Vector2i in [Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN]:
		if HandMining._rock_at(ZoneDepth.local_layout.grid, seam.cell + side):
			var out := Vector3(-side.x, 0.0, -side.y)
			node.position -= out * (TunnelRock.CELL_M * 0.5 - SEAM_OUT_M)
			for lump: Vector3 in SEAM_LUMPS:
				var at: Vector3 = out.cross(Vector3.UP) * lump.x + out * lump.y
				var mesh: MeshInstance3D = MoonProps.place(node, "Deposit", CrawlMarks.ore(seam.node.kind), at, 140.0 * lump.x)
				mesh.scale = Vector3.ONE * lump.z
			return


## The way down, the crate or the sign at the hub; below, the nearest find, else the
## nearest rockfall still standing: or {}.
func _mine_near() -> Dictionary:
	var at: Vector3 = _actor_at()
	if not _below:
		var kind: String = nearest_hub_hatch(at)
		if kind == LIFT:
			return { "kind": LIFT, "id": "repaired" if GameState.is_lift_repaired(_zone_id(), _lift_depth()) else "broken" }
		if kind != "":
			return { "kind": kind, "id": "" }
		var crate_kind: String = MineDepth.crate_kind_near(at)
		if crate_kind == "fan":
			return { "kind": FAN_CRATE, "id": "" }
		if crate_kind == "prop":
			return { "kind": CRATE, "id": "" }
		if MineDepth.near_sign(at):
			return { "kind": SIGN, "id": "" }
		return _camp_near()
	if ZoneDepth.has_way_down(_built_depth) and ZoneDepth.near_descent(at, _built_depth):
		return { "kind": HATCH, "id": "" }
	var found: Dictionary = _nearest_find()
	var fall_near: Dictionary = _rockfall_near(at)
	var air_near: Dictionary = _bad_air_near(at)
	var charge_near: Dictionary = _charge_near(at)
	if found.get("kind") == "seam":
		var stuck: bool = not _on_foot() or _seam_problem(found.id) != ""
		if stuck:
			# A seam that cannot be mined from here must not hide a find that can be taken.
			var other: Dictionary = _nearest_find(false)
			found = other if not other.is_empty() else found
		if found.get("kind") == "seam" and (not fall_near.is_empty() or not air_near.is_empty() or not charge_near.is_empty()
				or (stuck and _near_station(at)) or (not _on_foot() and _rover.is_flat())):
			found = {}  # Nor a hazard, the lift, or the tow for an empty tractor.
	# A find in a buried, bad-air, or charged room cannot be taken yet: the hazard in reach is the better prompt.
	if not found.is_empty() and not MineDepth.prefer_rockfall(ZoneDepth.local_layout, str(found.get("id", "")), not fall_near.is_empty()) and not MineDepth.prefer_bad_air(ZoneDepth.local_layout, str(found.get("id", "")), not air_near.is_empty()) and not MineDepth.prefer_charge(ZoneDepth.local_layout, str(found.get("id", "")), not charge_near.is_empty()):
		return found  # a find beside the lift wins over the lift
	if _near_station(at):
		return _station_near()
	match MineDepth.hazard_kind(not fall_near.is_empty(), not air_near.is_empty(), not charge_near.is_empty()):
		"rockfall":
			return fall_near
		"bad_air":
			return air_near
		"charge":
			return charge_near
	return {}


func _near_station(at: Vector3) -> bool:
	return ZoneDepth.is_lift_depth(_built_depth, _zone_id()) and ZoneDepth.near_lift(at, _built_depth)


## The nearest unsafe old charge within reach of `at`, or {}.
func _charge_near(at: Vector3) -> Dictionary:
	var id: String = MineDepth.charge_in_reach(ZoneDepth.local_layout, at)
	return { "kind": CHARGE, "id": id } if id != "" else {}


## The uncleared bad-air pocket within reach of `at`, or {}.
func _bad_air_near(at: Vector3) -> Dictionary:
	if not MineDepth.pocket_in_reach(ZoneDepth.local_layout, at):
		return {}
	return { "kind": BAD_AIR, "id": str((ZoneDepth.local_layout["bad_air"] as Dictionary)["id"]) }


## The nearest rockfall still standing within shoring reach of `at`, or {}.
func _rockfall_near(at: Vector3) -> Dictionary:
	for fall: Dictionary in ZoneDepth.local_layout.get("rockfalls", []):
		if not bool(fall["shored"]):
			var there: Vector3 = MineDepth.rockfall_position(fall)
			if Vector2(there.x - at.x, there.z - at.z).length() <= MineDepth.SHORE_REACH_M:
				return { "kind": ROCKFALL, "id": str(fall["id"]) }
	return {}


func _tell_hub() -> void:
	var key: String = "%s:%s" % [_hub_near.get("kind", ""), _hub_near.get("id", "")] if not _hub_near.is_empty() else ""
	if key == _told_hub:
		return
	_told_hub = key
	match _hub_near.get("kind", ""):
		HATCH:
			var shut: String = GameState.deep_problem(MineDepth.ZONE) if ZoneDepth.is_deep(_built_depth + 1) else ""
			_hud.push_log("WAY DOWN: press " + Controls.prompt(&"interact") + " to go down." if shut == "" else "WAY DOWN: " + shut)
		LIFT:
			_hud.push_log(_lift_prompt())
		FIND:
			_hud.push_log("FIND: press " + Controls.prompt(&"interact") + " to take it.")
		VENT:
			_hud.push_log("VENT HATCH: press %s to climb in on foot." % Controls.prompt(&"interact") if _crawl_problem() == "" else "VENT HATCH: " + _crawl_problem())
		CRAWL:
			var shut_crawl: String = _crawl_problem()
			_hud.push_log("CRAWLSPACE: press %s to climb in on foot." % Controls.prompt(&"interact") if shut_crawl == "" else "CRAWLSPACE: " + shut_crawl)
		CRATE:
			_hud.push_log("PROP CRATE: a shoring prop costs %d crystal ore (the farm has %s). Press %s to buy one." % [
				MineDepth.PROP_COST_ORE, MineDepth.counted(GameState.mine_props, "prop"), Controls.prompt(&"interact")])
		FAN_CRATE:
			_hud.push_log("FAN CRATE: a fan costs %d CR (the farm has %s). Press %s to buy one." % [
				MineDepth.FAN_COST_CREDITS, MineDepth.counted(GameState.mine_fans, "fan"), Controls.prompt(&"interact")])
		SIGN:
			_hud.push_log("NOTICE SIGN: press " + Controls.prompt(&"interact") + " to read it.")
		CAMP:
			_tell_camp()
		ROCKFALL:
			_hud.push_log("ROCKFALL: press %s to shore it for today (the farm has %s)." % [Controls.prompt(&"interact"), MineDepth.counted(GameState.mine_props, "prop")])
			_tell_tip(&"rockfall")
		BAD_AIR:
			_hud.push_log("BAD AIR: press %s to run a fan (%d held)." % [Controls.prompt(&"interact"), GameState.mine_fans])
			_tell_tip(&"bad_air")
		CHARGE:
			_hud.push_log("OLD CHARGE: press %s to make it safe." % Controls.prompt(&"interact"))
			_tell_tip(&"charge")


func _hub_verb(target: Dictionary) -> String:
	match target.get("kind", ""):
		"seam":
			if not _on_foot():
				return "Get out to mine this"
			var reason: String = _seam_problem(target.id)
			if reason != "":
				return reason
		VENT:
			return "Climb into the vent maze" if _crawl_problem() == "" else ""
		CRAWL:
			return "Climb into the crawlspace" if _crawl_problem() == "" else ""
		CRATE:
			return "Buy a prop"
		FAN_CRATE:
			return "Buy a fan (%d CR)" % MineDepth.FAN_COST_CREDITS
		ROCKFALL:
			return "Shore it up"
		BAD_AIR:
			return "Run a fan (%d held)" % GameState.mine_fans
		CHARGE:
			return "Make the old charge safe"
	return super._hub_verb(target)


func _use_hub(target: Dictionary) -> void:
	match target["kind"]:
		VENT:
			_go_crawl(VentMaze.ID)
		CRAWL:
			_go_crawl()
		CRATE:
			_use_crate()
		FAN_CRATE:
			_use_fan_crate()
		SIGN:
			for line: String in MineDepth.board_lines(QuestEngine.quests(), GameState.quest_state,
					GameState.player_quest_state.get(GameState.local_player_id, {})):
				_hud.push_log(line)
		ROCKFALL:
			_use_shore(str(target["id"]))
		BAD_AIR:
			_use_fan(str(target["id"]))
		CHARGE:
			_use_charge(str(target["id"]))
		_:
			super._use_hub(target)


## "" or why an on-foot hatch is shut. The vent maze and the crawlspace share this:
## the rover must be parked (stopped), unless the player is already out of it.
func _crawl_problem() -> String:
	if not _on_foot() and not _rover.is_stopped():
		return "Park the rover first."
	return ""


## Climbs down on foot. The rover stays where it is (GameState's tunnel rover is not touched);
## the area's exit puts the scene back with the rover at this pose (ZoneDepth.arrive_at).
func _go_crawl(id: String = MineCrawl.ID) -> void:
	if _crawl_problem() != "":
		_hud.push_log(("VENT HATCH: " if id == VentMaze.ID else "CRAWLSPACE: ") + _crawl_problem())
		return
	_prepare_crawl(id)
	SceneSwitcher.go_to(WalkAreaScene.SCENE_PATH)


func _prepare_crawl(id: String = MineCrawl.ID) -> void:
	CoopWalkers.note_hatch(GameState.local_player_id, id)
	_rover.keep_parked_on_exit = true
	WalkAreaScene.begin(id, _rover.global_transform)


func _use_crate() -> void:
	var problem: String = await FarmCommands.request(&"buy_mine_props", [])
	if not is_inside_tree():
		return
	_told_hub = ""
	_hud.push_log("PROP CRATE: " + (problem if problem != "" else "the farm bought a shoring prop for %d crystal ore." % MineDepth.PROP_COST_ORE))


func _use_fan_crate() -> void:
	var problem: String = await FarmCommands.request(&"buy_mine_fan", [])
	if not is_inside_tree():
		return
	_told_hub = ""
	_hud.push_log("FAN CRATE: " + (problem if problem != "" else "the farm bought a fan for %d CR." % MineDepth.FAN_COST_CREDITS))


func _use_shore(rockfall_id: String) -> void:
	var problem: String = await FarmCommands.request(&"shore_room", [rockfall_id, int(ZoneDepth.local_layout.get("day", 0))])
	if not is_inside_tree():
		return
	_told_hub = ""
	_hud.push_log("ROCKFALL: " + (problem if problem != "" else "%s shored for today." % rockfall_id.to_upper()))


func _use_fan(pocket_id: String) -> void:
	var problem: String = await FarmCommands.request(&"clear_bad_air", [pocket_id, int(ZoneDepth.local_layout.get("day", 0))])
	if not is_inside_tree():
		return
	_told_hub = ""
	_hud.push_log("BAD AIR: " + (problem if problem != "" else "the fan clears the pocket for today."))


func _use_charge(charge_id: String) -> void:
	var problem: String = await FarmCommands.request(&"make_charge_safe", [charge_id, int(ZoneDepth.local_layout.get("day", 0))])
	if not is_inside_tree():
		return
	_told_hub = ""
	_hud.push_log("OLD CHARGE: " + (problem if problem != "" else "made it safe; recovered a spent detonator (+%d CR)." % MineDepth.charge_reward_credits(_built_depth)))


func _taken_today() -> Array:
	return ZoneDepth.taken_today(GameState.finds_taken, MineDepth.ZONE, GameClock.get_day_index())


func _use_find(find_id: String) -> void:
	if "_seam" in find_id:
		await super._use_find(find_id)
		return
	var reply: String = await FarmCommands.request(&"take_find", [find_id, int(ZoneDepth.local_layout.get("day", 0))])
	if not is_inside_tree():
		return
	if reply != "" and not MineDepth.is_case_fallback_reply(reply):
		_hud.push_log("FIND: " + reply)
		return
	var find: Dictionary = ZoneDepth.find_in(ZoneDepth.local_layout, find_id)
	_hud.push_log("FIND: " + (reply if reply != "" else MineDepth.reward_text(str(find.get("kind", "")), _built_depth)))


## A room was shored (here or by a friend): the rockfalls are redrawn in place, so the
## scene (and a co-op driver's rover, and the HUD's lines) stays as it is.
func _resync_depth() -> void:
	super._resync_depth()
	if _below and not SceneSwitcher.is_busy() and GameState.rover_zone == MineDepth.ZONE and _rover.away_text() == "" and not _moving:
		var now: Array = MineDepth.shored_today(GameState.rooms_shored, _built_day, _built_depth)
		if now.size() != _built_shored.size() or now.any(func(id: Variant) -> bool: return not id in _built_shored):
			_rebuild_rockfalls(now)
		var now_air: Array = MineDepth.air_cleared_today(GameState.air_cleared, _built_day, _built_depth)
		if now_air.size() != _built_air_cleared.size() or now_air.any(func(id: Variant) -> bool: return not id in _built_air_cleared):
			_rebuild_bad_air(now_air)
		var now_charges: Array = MineDepth.charges_safe_today(GameState.charges_safe, _built_day, _built_depth)
		if now_charges.size() != _built_charges_safe.size() or now_charges.any(func(id: Variant) -> bool: return not id in _built_charges_safe):
			_rebuild_charges(now_charges)


## Draws this depth's rockfalls again from `shored` (the ids shored today), and marks them
## in the local layout so the prompts see the same.
func _rebuild_rockfalls(shored: Array) -> void:
	_built_shored = shored
	for child: Node in _rockfalls.get_children():
		_rockfalls.remove_child(child)
		child.free()
	for fall: Variant in ZoneDepth.local_layout.get("rockfalls", []):
		if fall is Dictionary:
			fall["shored"] = str(fall["id"]) in shored
			_draw_rockfall(fall)
	_add_trail({"shored": shored})
	_told_hub = ""


## Draws this depth's bad-air pocket again from `cleared`, and marks it in the local layout.
func _rebuild_bad_air(cleared: Array) -> void:
	_built_air_cleared = cleared
	for child: Node in _bad_air.get_children():
		_bad_air.remove_child(child)
		child.free()
	var pocket: Variant = ZoneDepth.local_layout.get("bad_air", {})
	if pocket is Dictionary and not (pocket as Dictionary).is_empty():
		(pocket as Dictionary)["cleared"] = str((pocket as Dictionary)["id"]) in cleared
		_draw_bad_air(pocket)
	_told_hub = ""


## Draws this depth's old charges again from `safe`, and marks them in the local layout.
func _rebuild_charges(safe: Array) -> void:
	_built_charges_safe = safe
	for child: Node in _charges.get_children():
		_charges.remove_child(child)
		child.free()
	for charge: Variant in ZoneDepth.local_layout.get("charges", []):
		if charge is Dictionary:
			(charge as Dictionary)["safe"] = str((charge as Dictionary)["id"]) in safe
			_draw_charge(charge as Dictionary)
	_told_hub = ""


func _on_rover_entered_exit() -> void:
	_hud.push_log("WAY UP: press " + Controls.prompt(&"interact") + " to go up." if _below else "MINE GATE: press " + Controls.prompt(&"interact") + " to drive out.")


## Takes the rover out of the gate and goes with it.
func _leave_tunnels() -> void:
	if _moving:
		return
	if _on_foot():
		_hud.push_log("MINE GATE: " + CoopWalkers.REFUSAL, true)
		return
	_moving = true
	if not GameState.rover_lent:
		# A field rover (the dome console's): the way home is the dome.
		var left: String = await FarmCommands.request(&"leave_zone")
		if not is_inside_tree():
			return
		if left != "":
			_moving = false
			_hud.push_log("MINE GATE: " + left)
			return
		SceneSwitcher.outside = SceneSwitcher.FARM_SCENE
		SceneSwitcher.go_to(SceneSwitcher.DOME_SCENE)
		return
	var problem: String = await FarmCommands.request(&"move_rover_mine", [false])
	if not is_inside_tree():
		return
	if problem != "":
		_moving = false
		_hud.push_log("MINE GATE: " + problem)
		return
	_move_granted = true
	_on_rover_place_changed()
