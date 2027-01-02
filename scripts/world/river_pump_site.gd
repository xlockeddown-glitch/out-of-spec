class_name RiverPumpSite
extends Node3D
## The river pump station on the west bank and the clean water plant on its pad
## (slices 389-390): pump house with spinning wheel, before/after gauges, pipe run with a 3 m
## walker/rover gap, flow meter with live digits, weigh tank under the filling spout,
## outfall with four distinct flow states; and on PLANT_PAD the filter, control panel, clean
## tank and waste drum, fed by a half-buried tee in the gap, with live instruments that show
## only what the plant's own instruments say (WaterPlant.view).
## Positions, sizes, colours and copy are [PLACEHOLDER].

const STATION := Rect2(-41.0, 9.7, 17.0, 5.9)
const PLANT_PAD := Rect2(-32.0, 5.0, 10.0, 5.6)
## How far past the station and the plant pad a road signpost keeps away (m).
const SIGN_CLEAR_M: float = 3.0  # [PLACEHOLDER]
## Slice 390: where a destination's road signpost is tried first, as (metres along its road,
## metres to the side; a negative side is the other side). The Polar caps sign stands on the
## bank before the bridge, north of the road: clear of the pump house, the plant and the road lamp.
const SIGN_FIRST_TRY: Dictionary[StringName, Vector2] = {&"polar_caps": Vector2(4.0, 6.5)}  # [PLACEHOLDER]
const DIG_REFUSAL: String = "Leave the ground by the river pump clear."  # [PLACEHOLDER]

const HOUSE_AT := Vector2(-38.0, 11.3)  # [PLACEHOLDER]
const GAUGE_BEFORE_AT := Vector2(-39.4, 12.45)  # [PLACEHOLDER]
const GAUGE_AFTER_AT := Vector2(-36.6, 12.45)  # [PLACEHOLDER]
const PIPE_Z: float = 12.0  # [PLACEHOLDER]
const DIVE_WEST_X: float = -40.5  # [PLACEHOLDER]
const PIPE_MID_X: float = -35.0  # [PLACEHOLDER]
const DIVE_GAP_WEST_X: float = -33.5  # [PLACEHOLDER]
const DIVE_GAP_EAST_X: float = -29.5  # [PLACEHOLDER]
const METER_X: float = -28.5  # [PLACEHOLDER]
const PIPE_EAST_X: float = -27.0  # [PLACEHOLDER]
const SPOUT_X: float = -26.4  # [PLACEHOLDER]
const TANK_AT := Vector2(-26.4, 14.4)  # [PLACEHOLDER]
const OUTFALL_X: float = -25.2  # [PLACEHOLDER]

## Wheel centre in pump-house local coordinates (build_river_pump.py MOUNT).
const WHEEL_MOUNT := Vector3(-0.675, 0.900, -0.150)  # [PLACEHOLDER]
const WHEEL_SPIN_RAD_S: float = 3.2  # [PLACEHOLDER]
## Flow meter digit window in local coordinates (build_river_pipes.py).
const METER_WINDOW_AT := Vector3(0.0, 0.85, -0.26)  # [PLACEHOLDER]
## Outfall mouth and basin water level in local coordinates (build_river_pipes.py).
const OUTFALL_MOUTH := Vector3(0.20, 1.00, 0.0)  # [PLACEHOLDER]
const BASIN_WATER_Y: float = 0.075  # [PLACEHOLDER]
## Relief steam puff position in pump-house local coordinates.
const RELIEF_STEAM_AT := Vector3(0.0, 2.9, -0.5)  # [PLACEHOLDER]
const RELIEF_PUFF_RISE_M: float = 0.9  # [PLACEHOLDER]
const RELIEF_PUFF_SPEED: float = 0.55  # [PLACEHOLDER]

const WATER_COLOR := Color("#2f7fb3")  # [PLACEHOLDER]
const STEAM_COLOR := Color("#f5f7f8")  # [PLACEHOLDER]
const METER_TEXT_COLOR := Color("#2b1c12")  # [PLACEHOLDER]

const HOUSE_SIZE := Vector3(3.7, 2.8, 2.3)  # [PLACEHOLDER]
const HOUSE_SOLID_AT := Vector3(0.0, 0.0, 0.30)  # [PLACEHOLDER]
const DIVE_SIZE := Vector3(1.0, 0.6, 0.6)  # [PLACEHOLDER]
const PIPE_SIZE := Vector3(2.0, 0.6, 0.6)  # [PLACEHOLDER]
const METER_SIZE := Vector3(1.0, 1.2, 0.7)  # [PLACEHOLDER]
const TANK_SIZE := Vector3(1.8, 2.1, 1.8)  # [PLACEHOLDER]
const OUTFALL_SIZE := Vector3(1.6, 1.3, 1.4)  # [PLACEHOLDER]

# --- Slice 390: the clean water plant on PLANT_PAD. Each model faces its standing spot. ---
## Filter centre and yaw: north of WaterPlant.FILTER_AT, dial facing south to the player.
const FILTER_AT := Vector2(-30.4, 9.3)  # [PLACEHOLDER]
const FILTER_YAW: float = 0.0  # [PLACEHOLDER]
const FILTER_SIZE := Vector3(1.0, 1.9, 0.87)  # [PLACEHOLDER]
## Control panel cabinet: north of WaterPlant.PANEL_AT, screen facing south.
const PANEL_AT := Vector2(-27.0, 7.55)  # [PLACEHOLDER]
const PANEL_YAW: float = 0.0  # [PLACEHOLDER]
const PANEL_SIZE := Vector3(1.1, 1.9, 0.55)  # [PLACEHOLDER]
## Clean tank: west of WaterPlant.TANK_AT, level window facing east.
const CLEAN_TANK_AT := Vector2(-24.95, 8.6)  # [PLACEHOLDER]
const CLEAN_TANK_YAW: float = 90.0  # [PLACEHOLDER]
const CLEAN_TANK_SIZE := Vector3(1.85, 2.3, 1.9)  # [PLACEHOLDER]
## Waste drum beside the filter, scale facing south; its hose flange (+X) toward the filter.
const DRUM_AT := Vector2(-31.55, 8.0)  # [PLACEHOLDER]
const DRUM_YAW: float = 0.0  # [PLACEHOLDER]
const DRUM_SIZE := Vector3(0.7, 1.0, 0.7)  # [PLACEHOLDER]
## The feed tee sits in the pipe gap, sunk so walkers and rovers cross it (no collider).
const TEE_X: float = -31.5  # [PLACEHOLDER]
const TEE_SINK_M: float = 0.25  # [PLACEHOLDER]
const TEE_SIZE := Vector3(1.0, 0.45, 1.5)  # [PLACEHOLDER]
## The feed rises from under the pad into the filter inlet, which faces west at local
## (-0.50, 0.25, 0.15) m (README); the dive's flange meets it.
const FEED_DIVE_AT := Vector2(FILTER_AT.x - 1.0, FILTER_AT.y + 0.15)  # [PLACEHOLDER]
## Filter outlet (local (0.50, 0.25, 0) m) to the tank's west face: two straight 2 m lengths.
const CLEAN_PIPE_XS: Array[float] = [FILTER_AT.x + 1.5, FILTER_AT.x + 3.5]  # [PLACEHOLDER]
## Waste hose from the drum's flange (local (0.35, 0.2, -0.25) m) to the filter's west foot.
const HOSE_FROM := Vector3(DRUM_AT.x + 0.35, 0.2, DRUM_AT.y - 0.25)  # [PLACEHOLDER]
const HOSE_TO := Vector3(FILTER_AT.x - 0.5, 0.2, FILTER_AT.y - 0.3)  # [PLACEHOLDER]
const HOSE_RADIUS_M: float = 0.04  # [PLACEHOLDER]
const HOSE_COLOR := Color("#3b3f45")  # [PLACEHOLDER]

## Filter pressure-drop dial in local coordinates (README) and its scale.
const FILTER_DIAL_AT := Vector3(0.0, 1.30, -0.42)  # [PLACEHOLDER]
const FILTER_DIAL_FULL_KPA: float = 40.0  # [PLACEHOLDER]
const FILTER_NEEDLE_SIZE := Vector3(0.13, 0.02, 0.015)  # [PLACEHOLDER]
const FILTER_LIMIT_MARK_SIZE := Vector3(0.04, 0.025, 0.012)  # [PLACEHOLDER]
const FILTER_LIMIT_MARK_R_M: float = 0.135  # [PLACEHOLDER]
const NEEDLE_COLOR := Color("#943e2b")  # [PLACEHOLDER]
const LIMIT_MARK_COLOR := Color("#d23c2a")  # [PLACEHOLDER]
## Panel screen and mA window in local coordinates (README).
const PANEL_SCREEN_AT := Vector3(0.0, 1.35, -0.28)  # [PLACEHOLDER]
const PANEL_MA_WINDOW_AT := Vector3(0.0, 0.70, -0.28)  # [PLACEHOLDER]
const SCREEN_TEXT_COLOR := Color("#bfe8ff")  # [PLACEHOLDER]
const SCREEN_OK_COLOR := Color("#4cd964")  # [PLACEHOLDER]
const SCREEN_WAIT_COLOR := Color("#ffb340")  # [PLACEHOLDER]
const STATUS_OK: String = "ALL OK"  # [PLACEHOLDER]
const STATUS_WAIT: String = "SET-UP PENDING"  # [PLACEHOLDER]
const NO_READING: String = "--"  # [PLACEHOLDER]
## Tank level window in local coordinates (README); the bar fills it from the bottom.
const LEVEL_WINDOW_AT := Vector3(0.0, 1.10, -0.82)  # [PLACEHOLDER]
const LEVEL_BAR_SIZE := Vector3(0.10, 0.17, 0.02)  # [PLACEHOLDER]
const LEVEL_BAR_COLOR := Color("#2f7fb3")  # [PLACEHOLDER]

## Rick Stewart by the pump house (slice 391), turned to the nearest player.
var rill: NpcFigure = null
var _look_left_s: float = 0.0
var _look_at: Variant = null
var _wheel: Node3D
var _rick_shelf: Node3D
var _rick_tape: Label3D
var _needle_before: Node3D
var _needle_after: Node3D
var _meter_digits: Label3D
var _stream_dribble: MeshInstance3D
var _stream_steady: MeshInstance3D
var _relief_steam: Node3D
var _steam_on: bool = false
var _steam_age: float = 0.0
var _pump_on: bool = false
var _filter_needle: Node3D
var _ma_window: Label3D
var _screen_lines: Label3D
var _screen_status: Label3D
var _level_bar: MeshInstance3D
var _drum_water: Node3D


static func footprints() -> Array[Rect2]:
	return [STATION, PLANT_PAD]


static func landmark_footprints() -> Dictionary[String, Rect2]:
	return {"RiverPumpStation": STATION, "RiverPlantPad": PLANT_PAD}


## True when `at` lies on STATION or PLANT_PAD grown by `grow` metres.
static func covers(at: Vector2, grow: float = 0.0) -> bool:
	return STATION.grow(grow).has_point(at) or PLANT_PAD.grow(grow).has_point(at)


## True when a road signpost must not stand at `at` (slice 390): the ground round the
## pump house and the plant keeps a margin free so no board hides behind them.
static func sign_blocked(at: Vector2) -> bool:
	return covers(at, SIGN_CLEAR_M)


## True when any part of Terrain cell `cell` intersects STATION or PLANT_PAD.
static func on_footprint(cell: Vector2i) -> bool:
	var square := Rect2(Vector2(cell) * Terrain.CELL_M, Vector2.ONE * Terrain.CELL_M)
	return square.intersects(STATION) or square.intersects(PLANT_PAD)


static func _place(parent: Node3D, node_name: String, at: Vector2, yaw_deg: float) -> Node3D:
	var node := Node3D.new()
	node.name = node_name
	node.position = Vector3(at.x, 0.0, at.y)
	node.rotation.y = ClaimPatch.yaw_for(yaw_deg)
	parent.add_child(node)
	return node


static func _build_gauge(parent: Node3D, node_name: String, at: Vector2, sign_text: String) -> Node3D:
	var gauge: Node3D = _place(parent, node_name, at, 180.0)
	ClaimPatch.model(gauge, "well_gauge", 0.05, WellSite.GAUGE_SIZE)
	ClaimPatch.solid(gauge, WellSite.GAUGE_SIZE)
	var needle := Node3D.new()
	needle.name = "Needle"
	needle.position = WellSite.DIAL_AT + Vector3(0.0, 0.0, -0.03)
	needle.rotation.y = PI
	gauge.add_child(needle)
	var stick := TunnelLook.part(TunnelLook.box(WellSite.NEEDLE_SIZE), Vector3(WellSite.NEEDLE_SIZE.x * 0.5, 0.0, 0.0), TunnelLook.flat_mat(Color("#943e2b")))
	stick.name = "NeedleStick"
	needle.add_child(stick)
	var sign_label := ClaimPatch.label(sign_text, 28, 0.004)
	sign_label.name = "Sign"
	sign_label.position = Vector3(0.0, 0.55, -0.26)
	sign_label.rotation.y = PI
	gauge.add_child(sign_label)
	return needle


static func build() -> RiverPumpSite:
	var site := RiverPumpSite.new()
	site.name = "RiverPumpSite"

	var dive_west: Node3D = _place(site, "PipeWestDive", Vector2(DIVE_WEST_X, PIPE_Z), 180.0)
	ClaimPatch.model(dive_west, "river_pipe_dive", 0.05, DIVE_SIZE)
	ClaimPatch.solid(dive_west, DIVE_SIZE)

	var house: Node3D = _place(site, "PumpHouse", HOUSE_AT, 180.0)
	ClaimPatch.model(house, "river_pump_house", 0.05, HOUSE_SIZE)
	ClaimPatch.solid(house, HOUSE_SIZE, HOUSE_SOLID_AT)
	site._build_rick_shelf(house)

	site._wheel = Node3D.new()
	site._wheel.name = "PumpWheel"
	site._wheel.position = WHEEL_MOUNT
	house.add_child(site._wheel)
	ClaimPatch.model(site._wheel, "river_pump_wheel", 0.05, Vector3(0.2, 0.6, 0.6))

	site._relief_steam = Node3D.new()
	site._relief_steam.name = "ReliefSteam"
	site._relief_steam.position = RELIEF_STEAM_AT
	site._relief_steam.visible = false
	house.add_child(site._relief_steam)
	for i: int in 3:
		var puff_mesh: SphereMesh = TunnelLook.sphere(0.18 + i * 0.04)
		puff_mesh.radial_segments = 10
		puff_mesh.rings = 5
		var puff := TunnelLook.part(puff_mesh, Vector3(0.0, i * 0.28, 0.0), TunnelLook.flat_mat(STEAM_COLOR))
		puff.name = "Puff%d" % i
		site._relief_steam.add_child(puff)

	site._needle_before = _build_gauge(site, "GaugeBefore", GAUGE_BEFORE_AT, "BEFORE")
	site._needle_after = _build_gauge(site, "GaugeAfter", GAUGE_AFTER_AT, "AFTER")

	var pipe_mid: Node3D = _place(site, "PipeMid", Vector2(PIPE_MID_X, PIPE_Z), 0.0)
	ClaimPatch.model(pipe_mid, "river_pipe", 0.05, PIPE_SIZE)
	ClaimPatch.solid(pipe_mid, PIPE_SIZE)

	var dive_gap_west: Node3D = _place(site, "PipeGapWestDive", Vector2(DIVE_GAP_WEST_X, PIPE_Z), 0.0)
	ClaimPatch.model(dive_gap_west, "river_pipe_dive", 0.05, DIVE_SIZE)
	ClaimPatch.solid(dive_gap_west, DIVE_SIZE)

	var dive_gap_east: Node3D = _place(site, "PipeGapEastDive", Vector2(DIVE_GAP_EAST_X, PIPE_Z), 180.0)
	ClaimPatch.model(dive_gap_east, "river_pipe_dive", 0.05, DIVE_SIZE)
	ClaimPatch.solid(dive_gap_east, DIVE_SIZE)

	var meter: Node3D = _place(site, "FlowMeter", Vector2(METER_X, PIPE_Z), 180.0)
	ClaimPatch.model(meter, "river_flow_meter", 0.05, METER_SIZE)
	ClaimPatch.solid(meter, METER_SIZE)

	site._meter_digits = Label3D.new()
	site._meter_digits.name = "MeterDigits"
	site._meter_digits.text = "0.0"
	site._meter_digits.font_size = 36
	site._meter_digits.pixel_size = 0.0025
	site._meter_digits.outline_size = 0
	site._meter_digits.modulate = METER_TEXT_COLOR
	site._meter_digits.double_sided = false
	site._meter_digits.position = METER_WINDOW_AT + Vector3(0.0, 0.025, 0.0)
	site._meter_digits.rotation.y = PI
	meter.add_child(site._meter_digits)

	var meter_unit := Label3D.new()
	meter_unit.name = "MeterUnit"
	meter_unit.text = "L/min"
	meter_unit.font_size = 20
	meter_unit.pixel_size = 0.002
	meter_unit.outline_size = 0
	meter_unit.modulate = METER_TEXT_COLOR
	meter_unit.double_sided = false
	meter_unit.position = METER_WINDOW_AT + Vector3(0.0, -0.045, 0.0)
	meter_unit.rotation.y = PI
	meter.add_child(meter_unit)

	var pipe_east: Node3D = _place(site, "PipeEast", Vector2(PIPE_EAST_X, PIPE_Z), 0.0)
	ClaimPatch.model(pipe_east, "river_pipe", 0.05, PIPE_SIZE)
	ClaimPatch.solid(pipe_east, PIPE_SIZE)

	var spout: Node3D = _place(site, "Spout", Vector2(SPOUT_X, PIPE_Z), 180.0)
	ClaimPatch.model(spout, "river_spout", 0.05, Vector3(0.4, 1.4, 2.5))

	var tank: Node3D = _place(site, "WeighTank", TANK_AT, 180.0)
	ClaimPatch.model(tank, "river_weigh_tank", 0.05, TANK_SIZE)
	ClaimPatch.solid(tank, TANK_SIZE)

	var outfall: Node3D = _place(site, "Outfall", Vector2(OUTFALL_X, PIPE_Z), 0.0)
	ClaimPatch.model(outfall, "river_outfall", 0.05, OUTFALL_SIZE)
	ClaimPatch.solid(outfall, OUTFALL_SIZE)

	var stream_h: float = OUTFALL_MOUTH.y - BASIN_WATER_Y
	var stream_at := Vector3(OUTFALL_MOUTH.x, BASIN_WATER_Y + stream_h * 0.5, OUTFALL_MOUTH.z)
	var water_mat: StandardMaterial3D = TunnelLook.flat_mat(WATER_COLOR)
	site._stream_dribble = TunnelLook.part(TunnelLook.cylinder(0.02, stream_h), stream_at, water_mat)
	site._stream_dribble.name = "StreamDribble"
	site._stream_dribble.visible = false
	outfall.add_child(site._stream_dribble)

	site._stream_steady = TunnelLook.part(TunnelLook.cylinder(0.09, stream_h), stream_at, water_mat)
	site._stream_steady.name = "StreamSteady"
	site._stream_steady.visible = false
	outfall.add_child(site._stream_steady)

	# Slice 391: Rick Stewart, who keeps the pump and the plant.
	site.rill = NpcFigure.make(DownstreamCase.NPC)
	site.rill.name = "Rick"
	site.rill.position = ClaimPatch.ground(DownstreamCase.RILL_AT)
	site.rill.rotation.y = ClaimPatch.yaw_for(ClaimPatch.FACE_VIEW_DEG)
	site.add_child(site.rill)

	site._build_plant()
	site.refresh({})
	site.refresh_plant({})
	return site


## Slice 390: the clean water plant on PLANT_PAD, its feed off the river pipe and its instruments.
func _build_plant() -> void:
	var plant := Node3D.new()
	plant.name = "WaterPlant"
	add_child(plant)

	# The tee is half sunk in the walker/rover gap, so it takes no collider.
	var tee: Node3D = _place(plant, "PlantFeedTee", Vector2(TEE_X, PIPE_Z), 0.0)
	tee.position.y = -TEE_SINK_M
	ClaimPatch.model(tee, "river_pipe_tee", 0.05, TEE_SIZE)

	# The feed runs under the pad and rises into the filter's west inlet.
	var feed: Node3D = _place(plant, "PlantFeedDive", FEED_DIVE_AT, 180.0)
	ClaimPatch.model(feed, "river_pipe_dive", 0.05, DIVE_SIZE)
	ClaimPatch.solid(feed, DIVE_SIZE)

	var filter: Node3D = _place(plant, "PlantFilter", FILTER_AT, FILTER_YAW)
	ClaimPatch.model(filter, "river_plant_filter", 0.05, FILTER_SIZE)
	ClaimPatch.solid(filter, FILTER_SIZE)
	_filter_needle = Node3D.new()
	_filter_needle.name = "Needle"
	_filter_needle.position = FILTER_DIAL_AT + Vector3(0.0, 0.0, -0.03)
	_filter_needle.rotation.y = PI
	filter.add_child(_filter_needle)
	var stick := TunnelLook.part(TunnelLook.box(FILTER_NEEDLE_SIZE), Vector3(FILTER_NEEDLE_SIZE.x * 0.5, 0.0, 0.0), TunnelLook.flat_mat(NEEDLE_COLOR))
	stick.name = "NeedleStick"
	_filter_needle.add_child(stick)
	var limit := Node3D.new()
	limit.name = "LimitMark"
	limit.position = FILTER_DIAL_AT + Vector3(0.0, 0.0, -0.02)
	limit.rotation.y = PI
	limit.rotation.z = filter_roll(WaterPlant.num("DP_LIMIT_KPA"))
	filter.add_child(limit)
	var tick := TunnelLook.part(TunnelLook.box(FILTER_LIMIT_MARK_SIZE), Vector3(FILTER_LIMIT_MARK_R_M, 0.0, 0.0), TunnelLook.flat_mat(LIMIT_MARK_COLOR))
	tick.name = "LimitTick"
	limit.add_child(tick)

	for i: int in CLEAN_PIPE_XS.size():
		var pipe: Node3D = _place(plant, "PlantCleanPipe%d" % i, Vector2(CLEAN_PIPE_XS[i], FILTER_AT.y), 0.0)
		ClaimPatch.model(pipe, "river_pipe", 0.05, PIPE_SIZE)
		ClaimPatch.solid(pipe, PIPE_SIZE)

	# The tee sits at ground level. Each leg turns under the path and rises into a dive.
	RoundKit.node(plant, "BuriedFeed", "river_buried_feed", func(art: RoundKit) -> void:
		for side: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD]:
			var branch: bool = side == Vector3.FORWARD
			var start: Vector3 = tee.position + Vector3.UP * TEE_SINK_M + side * (0.75 if branch else 0.5)
			var end := Vector3(TEE_X, 0, PIPE_Z) + side * 1.8
			if branch:
				end = feed.position + Vector3.LEFT * 0.2
			# Dip away from the tee little by little, never above its flange.
			var path: Array[Vector3] = RoundKit.curve([start, start + side * 0.1,
				start + side * 0.24 + Vector3.DOWN * 0.05, start + side * 0.42 + Vector3.DOWN * 0.2,
				start + side * 0.62 + Vector3.DOWN * 0.34, end - side * 0.35 + Vector3.DOWN * 0.39,
				end + Vector3.DOWN * 0.21, end])
			for i: int in path.size():
				path[i].y = minf(path[i].y, 0.0)
			path[-2] = end + Vector3.DOWN * 0.04
			# Open ends meet the flanges without a flat cap flickering on the dirt.
			var rows: Array[PackedVector3Array] = []
			var across: Vector3 = side.cross(Vector3.UP)
			for i: int in path.size():
				var axis: Vector3 = (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
				across = across.slide(axis).normalized()
				var row := PackedVector3Array()
				for j: int in 20:
					row.append(path[i] + across.rotated(axis, -TAU * j / 20.0) * 0.15)
				rows.append(row)
			art.skin(rows, [Color("#ffdba5")]))
	# The tank's back is inset from its solid. Seat the last flange on the inlet.
	RoundKit.node(plant, "TankCoupling", "river_tank_coupling", func(art: RoundKit) -> void:
		var end := Vector3(CLEAN_PIPE_XS.back() + 1.0, 0.25, FILTER_AT.y)
		# Open at both ends: a cap here would lie in the same plane as the flange it meets.
		var rows: Array[PackedVector3Array] = []
		for x: float in [0.0, 0.1]:
			var row := PackedVector3Array()
			for j: int in 20:
				row.append(end + Vector3.RIGHT * x + Vector3.UP.rotated(Vector3.RIGHT, TAU * j / 20.0) * 0.176)
			rows.append(row)
		art.skin(rows, [Color("#e7983e")]))

	var panel: Node3D = _place(plant, "PlantPanel", PANEL_AT, PANEL_YAW)
	ClaimPatch.model(panel, "river_plant_panel", 0.05, PANEL_SIZE)
	ClaimPatch.solid(panel, PANEL_SIZE)
	_screen_lines = _plant_text("ScreenLines", 20, 0.0022, SCREEN_TEXT_COLOR, PANEL_SCREEN_AT + Vector3(0.0, 0.03, -0.01))
	panel.add_child(_screen_lines)
	_screen_status = _plant_text("ScreenStatus", 26, 0.0024, SCREEN_WAIT_COLOR, PANEL_SCREEN_AT + Vector3(0.0, -0.12, -0.01))
	panel.add_child(_screen_status)
	_ma_window = _plant_text("MaWindow", 20, 0.002, SCREEN_TEXT_COLOR, PANEL_MA_WINDOW_AT + Vector3(0.0, 0.0, -0.01))
	panel.add_child(_ma_window)

	var tank: Node3D = _place(plant, "PlantCleanTank", CLEAN_TANK_AT, CLEAN_TANK_YAW)
	ClaimPatch.model(tank, "river_plant_tank", 0.05, CLEAN_TANK_SIZE)
	ClaimPatch.solid(tank, CLEAN_TANK_SIZE)
	_level_bar = TunnelLook.part(TunnelLook.box(LEVEL_BAR_SIZE), LEVEL_WINDOW_AT + Vector3(0.0, 0.0, -0.02), TunnelLook.flat_mat(LEVEL_BAR_COLOR))
	_level_bar.name = "LevelBar"
	tank.add_child(_level_bar)

	var drum: Node3D = _place(plant, "PlantWasteDrum", DRUM_AT, DRUM_YAW)
	ClaimPatch.model(drum, "river_plant_drum", 0.05, DRUM_SIZE)
	ClaimPatch.solid(drum, DRUM_SIZE)
	_drum_water = drum.find_child("water*", true, false) as Node3D

	var hose_len: float = HOSE_FROM.distance_to(HOSE_TO)
	var hose_mesh: CylinderMesh = TunnelLook.cylinder(HOSE_RADIUS_M, hose_len)
	var hose := TunnelLook.part(hose_mesh, (HOSE_FROM + HOSE_TO) * 0.5, TunnelLook.flat_mat(HOSE_COLOR))
	hose.name = "PlantWasteHose"
	hose.basis = Basis(Quaternion(Vector3.UP, (HOSE_TO - HOSE_FROM).normalized()))
	plant.add_child(hose)


static func _plant_text(node_name: String, font_size: int, pixel: float, tint: Color, at: Vector3) -> Label3D:
	var text := Label3D.new()
	text.name = node_name
	text.text = NO_READING
	text.font_size = font_size
	text.pixel_size = pixel
	text.outline_size = 0
	text.modulate = tint
	text.double_sided = false
	text.position = at
	text.rotation.y = PI
	return text


## The filter needle's roll for a reading on its 0..FILTER_DIAL_FULL_KPA dial.
static func filter_roll(kpa: float) -> float:
	return -PressureDial.angle_for(kpa, FILTER_DIAL_FULL_KPA)


func _build_rick_shelf(house: Node3D) -> void:
	_rick_shelf = Node3D.new()
	_rick_shelf.name = "RickReversalShelf1307"
	_rick_shelf.position = Vector3(-1.86, 1.28, 0.35)
	_rick_shelf.rotation.y = PI * 0.5
	house.add_child(_rick_shelf)
	RoundKit.node(_rick_shelf, "Shelf", "rick_reversal_shelf_1307", func(kit: RoundKit) -> void:
		kit.box(Vector3(0.88, 0.1, 0.28), Color.BURLYWOOD, Vector3.ZERO)
		kit.can(0.08, 0.087, 0.16, Color.SEA_GREEN, Vector3(0.29, 0.13, -0.024))
		kit.ring(0.044, 0.014, Color.SEA_GREEN, Vector3(0.383, 0.14, -0.024), Vector3(90, 0, 0))
		kit.box(Vector3(0.46, 0.07, 0.115), Color.GOLDENROD, Vector3(-0.17, 0.086, 0))
		kit.box(Vector3(0.34, 0.059, 0.02), Color.WHEAT, Vector3(-0.17, 0.083, -0.062)))
	_rick_tape = ClaimPatch.label("", 32, 0.0011)
	_rick_tape.position = Vector3(-0.17, 0.085, -0.075)
	_rick_tape.rotation_degrees.y = 180
	_rick_shelf.add_child(_rick_tape)


func _refresh_rick_shelf() -> void:
	var row: Dictionary = GameState.side_state[RickLevelQuest.ID]
	_rick_shelf.visible = row.stage in ["tape", "done"]
	_rick_tape.text = RickLevelQuest.tape_text(row.pick) if row.pick in RickLevelQuest.TAPE else ""


func _ready() -> void:
	GameState.river_changed.connect(_on_changed)
	GameState.side_changed.connect(_on_changed)  # what it says about the river
	GameState.side_changed.connect(_refresh_rick_shelf)
	GameState.farm_loaded.connect(_refresh_rick_shelf)
	GameState.farm_loaded.connect(_wake_and_refresh)
	GameState.npc_moods_changed.connect(_mood)
	GameSettings.bus().reduced_effects_changed.connect(_show_steam)
	_mood()
	_wake_and_refresh()
	_refresh_rick_shelf()


func _mood() -> void:
	rill.set_mood(NpcTalk.mood_of(DownstreamCase.NPC))


func _wake_and_refresh() -> void:
	if not FarmCommands.guest:
		RiverPump.wake(GameState)
	refresh(GameState.river_state)
	refresh_plant(WaterPlant.view(GameState))


func _on_changed() -> void:
	refresh(GameState.river_state)
	refresh_plant(WaterPlant.view(GameState))


func _process(delta: float) -> void:
	if GameClock.paused:
		return
	_look_left_s -= delta
	if _look_left_s <= 0.0:
		_look_left_s = ClaimPatch.LOOK_EVERY_S
		_look_at = ClaimPatch.nearest_player(DownstreamCase.RILL_AT)
	ClaimPatch.turn_to(rill, _look_at, delta)
	if GameSettings.reduced_effects():
		return
	if _pump_on and is_instance_valid(_wheel):
		_wheel.rotate_x(WHEEL_SPIN_RAD_S * delta)
	if _relief_steam != null and _relief_steam.visible:
		_steam_age = fmod(_steam_age + delta * RELIEF_PUFF_SPEED, 1.0)
		for i: int in _relief_steam.get_child_count():
			var puff := _relief_steam.get_child(i) as Node3D
			var t: float = fmod(_steam_age + float(i) / _relief_steam.get_child_count(), 1.0)
			puff.position = Vector3(t * 0.25, t * RELIEF_PUFF_RISE_M, 0.0)
			puff.scale = Vector3.ONE * sin(PI * t)


## Updates needles, wheel spin, flow meter digits and outfall water from `state`.
func refresh(state: Dictionary) -> void:
	_pump_on = bool(state.get("on", false))
	_needle_before.rotation.z = WellSite.needle_roll(float(state.get("dial_before", 0.0)))
	_needle_after.rotation.z = WellSite.needle_roll(float(state.get("dial_after", 0.0)))
	_meter_digits.text = SP811.number(float(state.get("meter_lpm", 0.0)), 1)
	var flowing: String = str(state.get("flowing", "none"))
	_stream_dribble.visible = flowing == "dribble"
	_stream_steady.visible = flowing == "steady" or flowing == "relief"
	_steam_on = flowing == "relief"
	_show_steam(GameSettings.reduced_effects())


## Steam that cannot move is hidden, not left hanging in the air.
func _show_steam(reduced: bool) -> void:
	_relief_steam.visible = _steam_on and not reduced


## Slice 390: the plant's instruments from a WaterPlant.view (shown values only; {} = a fresh
## plant). The screen trusts its instruments: "ALL OK" while the plant runs, whatever they hide.
func refresh_plant(view: Dictionary) -> void:
	var plant: Dictionary = view.get("plant", {})
	if plant.is_empty():
		plant = WaterPlant.clean()
	var filter: Dictionary = plant.get("filter", {})
	var level: Dictionary = plant.get("level", {})
	var gauge: float = float(filter.get("gauge", 0.0))
	_filter_needle.rotation.z = filter_roll(gauge)

	var points: Dictionary = (plant.get("panel", {}) as Dictionary).get("points", {})
	var last_ma: String = str(points.keys().back()) if not points.is_empty() else ""
	var ma_flow: String = SP811.number(float(points[last_ma]), 1) if last_ma != "" else NO_READING
	_ma_window.text = "%s L/min" % ma_flow

	var balance: Dictionary = plant.get("balance", {})
	var flow: String = NO_READING
	if balance.has("in"):
		flow = SP811.number(float(balance["in"]) / maxf(WaterPlant.num("BALANCE_HOURS") * 60.0, 0.01), 1)
	var shown_l: float = float(view.get("level_shown", level.get("shown", 0.0)))
	_screen_lines.text = "FILTER dP %s kPa\nFLOW %s L/min\nLEVEL %s L" % [SP811.number(gauge, 1), flow, SP811.number(shown_l, 1)]
	var river: String = RiverSpeedQuest.screen_line(GameState)
	if river != "":
		_screen_lines.text += "\n" + river
	var running: bool = bool(view.get("running", false))
	_screen_status.text = "STATUS %s" % (STATUS_OK if running else STATUS_WAIT)
	_screen_status.modulate = SCREEN_OK_COLOR if running else SCREEN_WAIT_COLOR

	var cap: float = float(view.get("tank_cap_l", WaterPlant.num("TANK_CAP_L")))
	var fill: float = clampf(shown_l / cap, 0.0, 1.0) if cap > 0.0 else 0.0
	_level_bar.visible = fill > 0.0
	_level_bar.scale = Vector3(1.0, maxf(fill, 0.001), 1.0)
	_level_bar.position = LEVEL_WINDOW_AT + Vector3(0.0, (fill - 1.0) * LEVEL_BAR_SIZE.y * 0.5, -0.02)

	if _drum_water != null:
		_drum_water.visible = float(plant.get("total", 0.0)) > 0.0 or not balance.is_empty()


## The E use on foot at `at`: {"spot": "pump"|"meter"|"filter"|"panel"|"tank", "at": Vector2,
## "verb": String} for the nearest spot within RiverPump.REACH_M, or {}.
static func use_at(at: Vector2) -> Dictionary:
	var spots: Array[Dictionary] = [
		{"spot": "pump", "at": RiverPump.PUMP_AT, "verb": RiverPump.line("verb_pump")},
		{"spot": "meter", "at": RiverPump.METER_AT, "verb": RiverPump.line("verb_meter")},
		{"spot": "filter", "at": WaterPlant.FILTER_AT, "verb": WaterPlant.line("verb_filter")},
		{"spot": "panel", "at": WaterPlant.PANEL_AT, "verb": WaterPlant.line("verb_panel")},
		{"spot": "tank", "at": WaterPlant.TANK_AT, "verb": WaterPlant.line("verb_tank")},
	]
	var best: Dictionary = {}
	var best_m: float = RiverPump.REACH_M
	for spot: Dictionary in spots:
		var dist: float = at.distance_to(spot["at"])
		if dist <= best_m and (best.is_empty() or dist < best_m):
			best = spot
			best_m = dist
	return best
