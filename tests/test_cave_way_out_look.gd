extends RefCounted
## Slice 637: the way home is a small built landing, the floor's edge toward the camera is broken
## rock, and the light through a roof is a soft beam. Looks only: what stops or guides a player is
## compared with numbers written down from the code before the slice.

const SEED: int = 357
const DAY: int = 3
const SCENES: Dictionary[String, String] = {
	"lava_tubes": "basalt_tunnels", "colony_mine": "colony_mine", "flooded_aquifer": "flooded_aquifer",
	"ice_caves": "ice_caves", "olympus_caves": "olympus_caves", "polar_caps": "polar_caps",
	"valles_marineris": "valles_marineris",
}
## Before the slice, with the seed and day above; the solids since B4, which left the sump's split floor,
## hollow and net only in the Lava hub (lava_tubes:0). The rock's bodies: how many, their layers added up, the
## sums of their places and of their sizes in meters. Then the lights in the whole scene. Then the low
## rocks (tops from 0.2 to 1.2 m): how many, the lowest top and the highest.
const BEFORE: Dictionary[String, Array] = {
	"colony_mine:0": [34, 170, 1023.50, 1873.00, 7, 84, 0.342, 0.963],
	"colony_mine:1": [49, 245, 1862.00, 1654.00, 6, 250, 0.342, 1.029],
	"flooded_aquifer:0": [45, 209, 1559.50, 1703.00, 10, 132, 0.342, 1.049],
	"flooded_aquifer:1": [53, 249, 1906.00, 1694.00, 8, 250, 0.342, 1.029],
	"ice_caves:0": [37, 185, 1277.00, 1678.00, 9, 121, 0.342, 1.024],
	"ice_caves:1": [49, 245, 1862.00, 1654.00, 6, 250, 0.342, 1.029],
	"lava_tubes:0": [81, 324, 2971.51, 2062.96, 47, 263, 0.342, 1.060],
	"lava_tubes:1": [58, 290, 2099.00, 1798.00, 48, 290, 0.342, 1.049],
	"olympus_caves:0": [41, 205, 1647.50, 1543.00, 8, 164, 0.342, 1.029],
	"olympus_caves:1": [49, 245, 1796.00, 1576.00, 7, 217, 0.342, 1.029],
	"polar_caps:0": [52, 260, 2237.00, 1546.00, 7, 383, 0.342, 1.060],
	"polar_caps:1": [47, 235, 1941.50, 1477.00, 6, 237, 0.342, 1.029],
	"valles_marineris:0": [39, 195, 1553.00, 1474.00, 7, 184, 0.342, 1.029],
	"valles_marineris:1": [49, 245, 1862.00, 1654.00, 6, 250, 0.342, 1.029],
}
## How bright the floor round the pad is in a gray picture of the game, 0 to 1.
const FLOOR_GRAY: Dictionary[String, float] = { "polar_caps": 193.0 / 255.0, "flooded_aquifer": 88.0 / 255.0 }
## A part of the rim counts as standing out from this much off the floor, and this share of it must.
const STANDS_OUT: float = 0.25
const STANDS_OUT_SHARE: float = 0.2
const OLD_CARD: Array[String] = ["Slab", "EdgeN", "EdgeS", "EdgeE", "EdgeW"]
const MOST_TRIANGLES: int = 30000
const MOST_DRAWS: int = 4


# ------------------------------------------------------------------ helpers

## Calls `check(scene, key)` on every hub and the floor below it; returns the first problem.
func _each_cave(check: Callable) -> String:
	var held: Array = [GameState.rover_zone, GameState.rover_depth, GameState.rover_lent, GameState.world_seed, GameClock.elapsed_days]
	var held_local: Array = [ZoneDepth.local_zone, ZoneDepth.local_depth, ZoneDepth.local_layout, ZoneDepth.arrive_pending]
	GameState.rover_lent = false
	GameState.world_seed = SEED
	GameClock.elapsed_days = GameClock.elapsed_at_hour(DAY, 12.0)
	ZoneDepth.arrive_pending = false
	var problem: String = ""
	for zone: String in SCENES:
		var packed := load("res://scenes/%s.tscn" % SCENES[zone]) as PackedScene
		for depth: int in 2:
			GameState.rover_zone = zone
			GameState.rover_depth = depth
			ZoneDepth.follow(depth, SEED, DAY, zone)
			var scene: Node = packed.instantiate()
			(Engine.get_main_loop() as SceneTree).root.add_child(scene)
			var key: String = "%s:%d" % [zone, depth]
			problem = check.call(scene, key)
			scene.free()
			if problem != "":
				break
		if problem != "":
			break
	GameState.rover_zone = held[0]
	GameState.rover_depth = held[1]
	GameState.rover_lent = held[2]
	GameState.world_seed = held[3]
	GameClock.elapsed_days = held[4]
	ZoneDepth.local_zone = held_local[0]
	ZoneDepth.local_depth = held_local[1]
	ZoneDepth.local_layout = held_local[2]
	ZoneDepth.arrive_pending = held_local[3]
	return problem


func _rock(scene: Node) -> Node3D:
	return scene.find_children("*", "TunnelRock", true, false)[0] as Node3D


func _triangles(mesh: Mesh) -> int:
	return mesh.get_faces().size() / 3


func _spread(values: Array[float]) -> float:
	var mean: float = 0.0
	for value: float in values:
		mean += value / values.size()
	var sum: float = 0.0
	for value: float in values:
		sum += (value - mean) * (value - mean) / values.size()
	return sqrt(sum)


func _shafts(holder: Node3D) -> Array[Node3D]:
	return [OlympusLook.add_skylight(holder, Vector3.ZERO), LavaSkylight.build(holder, Vector3.ZERO)]


# ------------------------------------------------------------------ the way home

func test_every_cave_has_a_landing_on_its_pad_and_no_card() -> String:
	return _each_cave(func(scene: Node, key: String) -> String:
		var pad := scene.get_node("%ExitPad") as Node3D
		var landings: Array[Node] = scene.find_children(CaveLanding.NODE, "MeshInstance3D", true, false)
		if landings.size() != 1 or landings[0].get_parent() != pad:
			return "%s: %d landings, or not on the pad." % [key, landings.size()]
		var landing := landings[0] as MeshInstance3D
		if not landing.is_visible_in_tree() or landing.mesh == null or landing.position != Vector3.ZERO:
			return "%s: the landing isn't drawn at the pad's place." % key
		var box: AABB = landing.mesh.get_aabb()
		var reach: float = maxf(maxf(-box.position.x, box.end.x), maxf(-box.position.z, box.end.z))
		if reach > CaveLanding.REACH_M or box.end.y > CaveLanding.TOP_M or box.position.y < -0.2:
			return "%s: the landing reaches %.2f m out and %.2f m up." % [key, reach, box.end.y]
		if CaveLanding.REACH_M > 2.6 or CaveLanding.TOP_M > 0.5:
			return "The landing's written limits grew."
		if box.size.x < 3.5 or box.end.y < 0.1:
			return "%s: the landing is only %.2f m wide and %.2f m high." % [key, box.size.x, box.end.y]
		if landing.get_child_count() > 0:
			return "%s: something hangs on the landing." % key
		for part: String in OLD_CARD:
			if pad.find_child(part, true, false) != null:
				return "%s: the old card's %s is left." % [key, part]
		if not pad.find_children("*", "CSGShape3D", true, false).is_empty():
			return "%s: a bare box is left on the pad." % key
		var shape := pad.get_node_or_null("Shape") as CollisionShape3D
		if not pad is Area3D or shape == null or shape.shape == null:
			return "%s: the pad lost its area." % key
		return "")


## The rim's own colors against the floor's gray in the palest and the darkest cave.
func test_the_rim_stands_out_in_the_palest_and_the_darkest_cave() -> String:
	for zone: String in FLOOR_GRAY:
		var pad := Node3D.new()
		CaveLanding.add_to(pad, zone)
		var mesh: Mesh = (pad.get_node(CaveLanding.NODE) as MeshInstance3D).mesh
		var all: float = 0.0
		var off: float = 0.0
		for i: int in mesh.get_surface_count():
			var arrays: Array = mesh.surface_get_arrays(i)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var paint: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
			var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(points.size()))
			for j: int in range(0, order.size(), 3):
				var middle: Vector3 = (points[order[j]] + points[order[j + 1]] + points[order[j + 2]]) / 3.0
				var out: float = maxf(absf(middle.x), absf(middle.z))
				if out < CaveLanding.HALF_M - 0.32 or out > CaveLanding.HALF_M or middle.y < 0.05:
					continue
				# Seen from above, since that is where the camera is.
				var area: float = maxf((points[order[j + 2]] - points[order[j]]).cross(points[order[j + 1]] - points[order[j]]).y, 0.0)
				var gray: float = (paint[order[j]].get_luminance() + paint[order[j + 1]].get_luminance() + paint[order[j + 2]].get_luminance()) / 3.0
				all += area
				if absf(gray - FLOOR_GRAY[zone]) > STANDS_OUT:
					off += area
		pad.free()
		if all <= 0.0 or off / all < STANDS_OUT_SHARE:
			return "%s: only %.2f of the rim stands out from the floor." % [zone, off / maxf(all, 0.001)]
	return ""


# ------------------------------------------------------------------ the front ledge

func test_solids_and_lights_are_the_ones_from_before() -> String:
	return _each_cave(func(scene: Node, key: String) -> String:
		var now: Array = [0, 0, 0.0, 0.0]
		for child: Node in _rock(scene).get_children():
			var body := child as StaticBody3D
			if body == null:
				continue
			now[0] += 1
			now[1] += body.collision_layer
			var at: Vector3 = body.position.abs()
			now[2] += at.x + at.y + at.z
			var shape: Shape3D = (body.get_child(0) as CollisionShape3D).shape
			if shape is BoxShape3D:
				var size: Vector3 = (shape as BoxShape3D).size
				now[3] += size.x + size.y + size.z
			elif shape is HeightMapShape3D:
				for high: float in (shape as HeightMapShape3D).map_data:
					now[3] += absf(high)
		var was: Array = BEFORE[key]
		if now[0] != was[0] or now[1] != was[1] or absf(now[2] - was[2]) > 0.02 or absf(now[3] - was[3]) > 0.02:
			return "%s: the rock's solids are %s, not %s." % [key, now, was.slice(0, 4)]
		# A side quest's own small lamp comes with its prop, which stays hidden until that quest starts.
		var lights: int = scene.find_children("*", "Light3D", true, false).filter(func(light: Node) -> bool:
			var prop: Node = light.get_parent()
			return not (prop is GeraldPot or prop is OlympusSwing or prop.get_script() == preload("res://scripts/world/glove_rail.gd")) or (prop as Node3D).visible).size()
		if lights != was[4]:
			return "%s has %d lights, not %d." % [key, lights, was[4]]
		return "")


func test_no_front_rock_is_higher_than_before() -> String:
	return _each_cave(func(scene: Node, key: String) -> String:
		var blocks: Node = _rock(scene).get_node("Blocks")
		var tops: Array[float] = []
		for at: Transform3D in blocks.get_meta(&"blocks", []) as Array[Transform3D]:
			var top: float = at.origin.y + at.basis.y.length() * 0.5
			if top > 0.2 and top < 1.2:
				tops.append(top)
		tops.sort()
		var was: Array = BEFORE[key]
		if tops.size() != was[5] or absf(tops[0] - was[6]) > 0.002 or absf(tops[-1] - was[7]) > 0.002:
			return "%s: %d low rocks with tops from %.3f to %.3f, not %s." % [key, tops.size(), tops[0], tops[-1], was.slice(5)]
		var sags: Array[float] = []
		var front: Dictionary[int, Color] = blocks.get_meta(&"front")
		for index: int in front:
			if front[index].r < 0.0:
				return "%s: a front rock is lifted by %.2f m." % [key, -front[index].r]
			if front[index].r > 0.0:
				sags.append(front[index].r)
		if sags.is_empty() or _spread(sags) < 0.08:
			return "%s: the front rocks all sag alike." % key
		for at: Transform3D in blocks.get_node(CaveLedge.NODE).get_meta(&"rocks") as Array[Transform3D]:
			if at.origin.y + at.basis.y.y * 0.5 > was[6] - 0.1:
				return "%s: a hanging rock comes up to %.2f m." % [key, at.origin.y + at.basis.y.y * 0.5]
		return "")


## Along the side toward the camera's left, where each rock's outer face and foot are.
func test_the_edge_is_broken_and_not_a_straight_cut() -> String:
	return _each_cave(func(scene: Node, key: String) -> String:
		var blocks: Node = _rock(scene).get_node("Blocks")
		var ledge := blocks.get_node_or_null(CaveLedge.NODE) as MultiMeshInstance3D
		if ledge == null or ledge.multimesh.instance_count < 30:
			return "%s has no broken edge." % key
		var faces: Array[float] = []
		var feet: Array[float] = []
		var widths: Array[float] = []
		var rows: float = TunnelRock.at(Vector2i.ZERO).z
		for at: Transform3D in ledge.get_meta(&"rocks") as Array[Transform3D]:
			feet.append(at.origin.y - at.basis.y.y * 0.5)
			if is_equal_approx(at.basis.z.z, 1.5):  # one of the upper ones of the +z side
				widths.append(at.basis.x.x)
				# From the edge of its cell, wherever the cell is.
				faces.append(fposmod(at.origin.z + 0.75 - rows - 1.5 + 1.0, TunnelRock.CELL_M) - 1.0)
		feet.sort()
		if faces.size() < 8 or _spread(faces) < 0.15:
			return "%s: the outline of %d rocks only varies by %.2f m." % [key, faces.size(), _spread(faces)]
		if _spread(widths) < 0.15:
			return "%s: the hanging rocks are all as wide." % key
		if _spread(feet) < 0.3 or feet[-1] - feet[0] < 1.0:
			return "%s: the lowest points only vary by %.2f m." % [key, _spread(feet)]
		if feet[0] < -CaveLedge.LOST_M:
			return "%s: a rock hangs %.2f m down, past where it is lost in the dark." % [key, -feet[0]]
		return "")


func test_each_cave_shades_its_own_rock() -> String:
	var skins: Array[Material] = []
	var problem: String = _each_cave(func(scene: Node, key: String) -> String:
		var blocks := _rock(scene).get_node("Blocks") as MultiMeshInstance3D
		var skin := (blocks.multimesh.mesh as PrimitiveMesh).material as ShaderMaterial
		if skin in skins:
			return "%s shares its rock's material with another cave." % key
		skins.append(skin)
		var sky := scene.find_children("*", "WorldEnvironment", true, false)[0] as WorldEnvironment
		CaveLedge.match_backdrop(blocks)
		if skin.get_shader_parameter("lost_m") != CaveLedge.LOST_M or skin.get_shader_parameter("backdrop") != sky.environment.background_color:
			return "%s: the edge doesn't end in the backdrop's color." % key
		return "")
	return problem


# ------------------------------------------------------------------ the shafts of light

func test_the_light_fades_down_and_aside_and_writes_no_depth() -> String:
	var holder := Node3D.new()
	var problem: String = ""
	for shaft: Node3D in _shafts(holder):
		for part: Node in shaft.get_children():
			var skin: StandardMaterial3D = (part as GeometryInstance3D).material_override as StandardMaterial3D if part is GeometryInstance3D else null
			if part.name in [&"Beam", &"Pool", &"Motes"] and (skin == null or skin.depth_draw_mode != BaseMaterial3D.DEPTH_DRAW_DISABLED \
					or skin.no_depth_test or skin.render_priority >= 0 or skin.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA):
				problem = "%s: the %s writes depth or comes before a label." % [shaft.name, part.name]
		var arrays: Array = (shaft.get_node("Beam") as MeshInstance3D).mesh.surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var paint: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		var across: int = SkyShaft.COLUMNS + 1
		var last: float = 0.0
		var brightest: float = 0.0
		for row: int in SkyShaft.ROWS + 1:
			var mean: float = 0.0
			for column: int in across:
				mean += paint[row * across + column].a / across
			var middle: float = paint[row * across + across / 2].a
			if maxf(paint[row * across].a, paint[row * across + across - 1].a) > 0.01 or paint[row * across + 2].a > middle * 0.6:
				problem = "%s: the beam has a hard side %.1f m up." % [shaft.name, points[row * across].y]
			if row > 0 and row < SkyShaft.ROWS - 2 and mean <= last:
				problem = "%s: the beam doesn't fade toward the floor at %.1f m." % [shaft.name, points[row * across].y]
			last = mean
			brightest = maxf(brightest, mean)
			if row == SkyShaft.ROWS and mean > 0.05:
				problem = "%s: the beam ends in a ruled line at the top." % shaft.name
		if brightest < 0.3 or points[points.size() - 1].x + points[points.size() - across].x < 0.5:
			problem = "%s: the beam is lost or upright." % shaft.name
		var pool: Array = (shaft.get_node("Pool") as MeshInstance3D).mesh.surface_get_arrays(0)
		var pool_points: PackedVector3Array = pool[Mesh.ARRAY_VERTEX]
		var pool_paint: PackedColorArray = pool[Mesh.ARRAY_COLOR]
		for i: int in range(pool_points.size() - 28, pool_points.size()):
			if pool_paint[i].a > 0.01:
				problem = "%s: the pool has a hard edge." % shaft.name
		if pool_paint[0].a < 0.9:
			problem = "%s: the pool has no bright middle." % shaft.name
	holder.free()
	return problem


func test_the_dust_hangs_still_with_reduced_effects() -> String:
	var held: bool = GameSettings.reduced_effects()
	var holder := Node3D.new()
	GameSettings.set_reduced_effects(false)
	(Engine.get_main_loop() as SceneTree).root.add_child(holder)
	var problem: String = ""
	for shaft: Node3D in _shafts(holder):
		var dust := shaft.get_node("Motes") as SkyShaft
		if dust.multimesh.instance_count < 4 or dust.multimesh.instance_count > 40:
			problem = "%s: %d motes of dust." % [shaft.name, dust.multimesh.instance_count]
		if not dust.is_processing():
			problem = "%s: the dust doesn't drift." % shaft.name
		dust._process(2.0)
		if dust.position == Vector3.ZERO or dust.position.length() > 0.25:
			problem = "%s: the dust drifted %.2f m." % [shaft.name, dust.position.length()]
		GameSettings.set_reduced_effects(true)
		dust._process(2.0)
		if dust.is_processing() or dust.position != Vector3.ZERO:
			problem = "%s: the dust moves with reduced effects on." % shaft.name
		GameSettings.set_reduced_effects(false)
	holder.free()
	GameSettings.set_reduced_effects(held)
	return problem


func test_the_rubble_lies_in_loose_groups() -> String:
	var groups: Array[Vector3] = LavaSkylight.RUBBLE_GROUPS
	var counts: Dictionary[float, bool] = {}
	var steps: Array[float] = []
	for i: int in groups.size():
		counts[groups[i].z] = true
		steps.append(fposmod(groups[(i + 1) % groups.size()].x - groups[i].x, 360.0))
	if groups.size() < 3 or counts.size() < 3 or _spread(steps) < 3.0:
		return "The rubble is an even ring."
	var holder := Node3D.new()
	var shaft: Node3D = LavaSkylight.build(holder, Vector3.ZERO)
	var rubble := shaft.get_node("Rubble") as MeshInstance3D
	var box: AABB = rubble.mesh.get_aabb()
	var problem: String = ""
	if rubble.mesh is PrimitiveMesh or box.end.y > 0.4 or box.position.y > 0.0 or maxf(box.end.x, box.end.z) > 1.8:
		problem = "The rubble is bare, floats or spreads too far: %s." % box
	holder.free()
	return problem


# ------------------------------------------------------------------ the budget

## What this slice adds to a cave, all drawn at once. It took five boxes off each pad.
func test_the_new_pieces_stay_in_the_budget() -> String:
	return _each_cave(func(scene: Node, key: String) -> String:
		var landing: Mesh = (scene.find_child(CaveLanding.NODE, true, false) as MeshInstance3D).mesh
		var ledge: MultiMesh = (_rock(scene).get_node("Blocks/" + CaveLedge.NODE) as MultiMeshInstance3D).multimesh
		var draws: int = landing.get_surface_count() + ledge.mesh.get_surface_count() - OLD_CARD.size()
		var triangles: int = _triangles(landing) + _triangles(ledge.mesh) * ledge.instance_count
		var shaft: Node = scene.find_child("*Skylight", true, false)
		if shaft != null:
			for part: Node in shaft.get_children():
				if part is MeshInstance3D:
					draws += (part as MeshInstance3D).mesh.get_surface_count()
					triangles += _triangles((part as MeshInstance3D).mesh)
				elif part is MultiMeshInstance3D:
					draws += 1
					triangles += _triangles((part as MultiMeshInstance3D).multimesh.mesh) * (part as MultiMeshInstance3D).multimesh.instance_count
		if draws > MOST_DRAWS or triangles > MOST_TRIANGLES:
			return "%s: %d more draws and %d more triangles." % [key, draws, triangles]
		return "")
