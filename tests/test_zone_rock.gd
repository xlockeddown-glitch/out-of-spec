extends RefCounted
## The rock of every underground zone, built side by side: each in its own colors with its own
## material, solid where the map has rock and nowhere else.

const SEED: int = 424242
const ZONES: Dictionary[String, String] = {
	"lava_tubes": "tunnel_rock", "colony_mine": "mine_rock", "ice_caves": "ice_rock", "flooded_aquifer": "aquifer_rock",
	"olympus_caves": "olympus_rock", "polar_caps": "polar_rock", "valles_marineris": "valles_rock",
}
## Every kind of solid body the rock is made of. Anything else that is solid is a fault.
const BODIES: Array[String] = ["Floor", "Hollow", "Net", "Rock", "Low", "Arch", "Pillar", "Piece"]
const WORLD: int = TunnelRock.LAYER_WORLD
const SIGNAL: int = TunnelRock.LAYER_WORLD | TunnelRock.LAYER_OCCLUDER


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


## `check` is given the rock of each zone and depth as [zone, depth, rock], `copies` of each, all
## standing at once, and the map each one was built from. Returns what it returns.
func _with_rocks(depths: Array[int], copies: int, check: Callable) -> String:
	var was: Array = [GameState.rover_zone, GameState.rover_depth, GameState.world_seed, ZoneDepth.local_zone,
		ZoneDepth.local_depth, ZoneDepth.local_layout, ZoneDepth.arrive_pending]
	GameState.world_seed = SEED
	var built: Array[Array] = []
	for zone: String in ZONES:
		for depth: int in depths:
			for copy: int in copies:
				GameState.rover_zone = zone
				GameState.rover_depth = depth
				var rock: TunnelRock = (load("res://scripts/world/%s.gd" % ZONES[zone]) as GDScript).new()
				# Each in a world of its own, so none finds another's lights.
				var world := Node3D.new()
				world.add_child(rock)
				_root().add_child(world)
				built.append([zone, depth, rock, rock.grid().duplicate()])
	var problem: String = check.call(built)
	for entry: Array in built:
		var world: Node = (entry[2] as Node).get_parent()
		_root().remove_child(world)
		world.free()
	GameState.rover_zone = was[0]
	GameState.rover_depth = was[1]
	GameState.world_seed = was[2]
	ZoneDepth.local_zone = was[3]
	ZoneDepth.local_depth = was[4]
	ZoneDepth.local_layout = was[5]
	ZoneDepth.arrive_pending = was[6]
	return problem


func test_every_zone_keeps_its_own_rock_and_material_beside_the_others() -> String:
	return _with_rocks([0, 1], 2, _material_problem)


## `repainted` is false for rock whose zone colors a rebuild has taken off.
func _material_problem(built: Array[Array], repainted: bool = true) -> String:
	var owners: Dictionary[Material, String] = {}
	var arches: int = 0
	var unpainted: PackedStringArray = []  # every one at once: each mean is measured by a run
	for entry: Array in built:
		var rock: TunnelRock = entry[2]
		var who: String = "%s depth %d" % [entry[0], entry[1]]
		var wrong: String = RockLook.skin_problem(rock, entry[0])
		# The Lava Tubes paint while they build, so theirs must always be right.
		if wrong != "":
			return "Depth %d, %s" % [entry[1], wrong]
		if repainted or entry[0] == "lava_tubes":
			var off: String = "Depth %d, %s" % [entry[1], RockLook.paint_problem(rock, entry[0], entry[1])]
			if not off.ends_with(", ") and not off in unpainted:
				unpainted.append(off)
		var mine: Array[Material] = [RockLook.skin(rock)]
		for middle: Vector3 in rock._lintels:
			mine.append_array([rock._lintels[middle], rock._lintel_trims[middle]] as Array[Material])
		for material: Material in mine:
			if owners.has(material):
				return "%s shares a material with %s." % [who, owners[material]]
			owners[material] = who
		arches += rock._lintels.size()
	if not unpainted.is_empty():
		return " | ".join(unpainted)
	return "" if arches > 0 else "No arch was built, so the arch colors prove nothing."


func test_no_two_zones_are_painted_alike() -> String:
	for zone: String in ZONES:
		for other: String in ZONES:
			for wall: int in 2:
				for at: Array in [[0, 0], [0, 1], [1, 0], [1, 1]]:
					var gap: float = RockLook.apart(RockLook.painted(zone, at[0], wall), RockLook.painted(other, at[1], wall))
					# Ten times what RockLook lets a mean be off.
					if zone != other and gap < 0.03:
						return "%s and %s are %.3f apart (wall %d, depths %s)." % [zone, other, gap, wall, at]
	return "" if RockLook.PAINT_TOLERANCE <= 0.003 else "RockLook lets the colors be too far off."


func test_only_the_rock_blocks_wear_the_rock_shader() -> String:
	return _with_rocks([0, 1], 1, _shader_problem)


## Why anything but the rock blocks wears the rock shader, or "".
func _shader_problem(built: Array[Array]) -> String:
	var magma: int = 0
	var ledges: int = 0
	for entry: Array in built:
		var rock: TunnelRock = entry[2]
		for node: Node in rock.find_children("*", "GeometryInstance3D", true, false):
			if node.name == "Blocks" and node.get_parent() == rock:
				continue
			for material: Material in _materials(node as GeometryInstance3D):
				# The rocks under the drawn edge are more of the same rock.
				if rock.get_path_to(node) == ^"Blocks/Ledge" and material == RockLook.skin(rock):
					ledges += 1
					continue
				var shader: Shader = (material as ShaderMaterial).shader if material is ShaderMaterial else null
				if shader != null and shader.resource_path == RockLook.SHADER:
					return "%s depth %d: %s wears the rock shader." % [entry[0], entry[1], rock.get_path_to(node)]
		var pool: MultiMeshInstance3D = rock.get_node_or_null("Magma") as MultiMeshInstance3D
		if pool == null:
			return "%s depth %d has no Magma group." % [entry[0], entry[1]]
		if entry[0] == "lava_tubes":
			var molten := (pool.multimesh.mesh as PrimitiveMesh).material as ShaderMaterial
			if molten == null or molten.shader.resource_path != "res://assets/shaders/magma.gdshader":
				return "Lava Tubes depth %d: the magma has lost its shader." % entry[1]
			magma += pool.multimesh.instance_count
	return "" if magma > 0 and ledges > 0 else "Too little was built: %d magma blocks, %d ledges." % [magma, ledges]


func _materials(node: GeometryInstance3D) -> Array[Material]:
	var out: Array[Material] = [node.material_override]
	var mesh: Mesh = null
	if node is MeshInstance3D:
		mesh = (node as MeshInstance3D).mesh
		for i: int in (node as MeshInstance3D).get_surface_override_material_count():
			out.append((node as MeshInstance3D).get_surface_override_material(i))
	elif node is MultiMeshInstance3D and (node as MultiMeshInstance3D).multimesh != null:
		mesh = (node as MultiMeshInstance3D).multimesh.mesh
	if mesh != null:
		for i: int in mesh.get_surface_count():
			out.append(mesh.surface_get_material(i))
	return out


func test_the_rock_is_solid_where_the_map_says_and_nowhere_else() -> String:
	return _with_rocks([0, 1], 1, _body_problem)


## Why any of the rocks is not solid where its map says, or "".
func _body_problem(built: Array[Array]) -> String:
	for entry: Array in built:
		var wrong: String = _solid_problem(entry[2], entry[3])
		if wrong != "":
			return "%s depth %d: %s" % [entry[0], entry[1], wrong]
	return ""


## A passage that opens rebuilds the rock in place. In the game that happens only in the Lava Tubes.
func test_a_rebuilt_rock_is_still_the_rock_of_its_zone() -> String:
	return _with_rocks([0, 1], 1, func(built: Array[Array]) -> String:
		for entry: Array in built:
			var rock: TunnelRock = entry[2]
			GameState.rover_zone = entry[0]
			GameState.rover_depth = entry[1]
			rock._enter_tree()  # the map is the last built rock's: back to this one's
			var before: Node = rock.get_node("Blocks")
			var many: int = (before as MultiMeshInstance3D).multimesh.instance_count
			rock.rebuild_from_layout()
			if is_instance_valid(before) or (rock.get_node("Blocks") as MultiMeshInstance3D).multimesh.instance_count != many:
				return "%s depth %d: the blocks were not built again, all %d." % [entry[0], entry[1], many]
		for wrong: String in [_material_problem(built, false), _shader_problem(built), _body_problem(built)]:
			if wrong != "":
				return "Rebuilt. " + wrong
		return "")


func _solid_problem(rock: TunnelRock, grid: PackedStringArray) -> String:
	for node: Node in rock.find_children("*", "CollisionObject3D", true, false):
		if node.get_parent() != rock or not String(node.name).rstrip("0123456789") in BODIES:
			return "%s is solid, and should not be." % rock.get_path_to(node)
	# Each cell of rock (or low rock) must be filled by one box of its own kind, full height, right layers.
	var boxes: Dictionary[String, Array] = { "Rock": [], "Low": [] }
	for body: Node in rock.get_children():
		var kind: String = String(body.name).rstrip("0123456789")
		if not body is StaticBody3D or not boxes.has(kind):
			continue
		var holder := body.get_child(0) as CollisionShape3D
		if holder.disabled or (body as StaticBody3D).collision_layer != (SIGNAL if kind == "Rock" else WORLD):
			return "%s is switched off or on the wrong layers." % body.name
		var size: Vector3 = (holder.shape as BoxShape3D).size
		boxes[kind].append(AABB((body as Node3D).position - size * 0.5, size))
	var walls: int = 0
	for y: int in grid.size():
		for x: int in grid[y].length():
			var letter: String = grid[y][x]
			var middle: Vector3 = TunnelRock.at_in(grid, Vector2i(x, y))
			for kind: String in boxes:
				var high_m: float = TunnelRock.ROCK_M if kind == "Rock" else 1.0
				var cell := AABB(middle - Vector3(TunnelRock.CELL_M, 0.0, TunnelRock.CELL_M) * 0.5, Vector3(TunnelRock.CELL_M, high_m, TunnelRock.CELL_M))
				var filled: int = 0
				for box: AABB in boxes[kind]:
					if box.grow(0.001).encloses(cell):
						filled += 1
					elif box.grow(-0.01).intersects(cell):
						return "a %s box only covers part of cell (%d, %d)." % [kind, x, y]
				if filled != int(letter == "#" if kind == "Rock" else letter in "*~w"):
					return "cell (%d, %d) '%s' has %d %s boxes." % [x, y, letter, filled, kind]
			walls += int(letter == "#")
	return "" if walls > 100 else "only %d wall cells were looked at." % walls
