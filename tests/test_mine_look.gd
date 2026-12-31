extends RefCounted
## Colony Mine look (feat/mine-look): MineLook builders, Mine scene hub and
## depth 1 visual dressing and rock tinting, Lava Tubes isolation, zero added
## collision on decorations, and clean teardown with restored GameState.

const SEED: int = 424242


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


func _free(node: Node) -> void:
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	node.free()


func _has_collision(node: Node) -> bool:
	# The mine cart's own blocks, on a layer nothing else reads, don't count.
	if node is CollisionObject3D and (node as CollisionObject3D).collision_layer != MineCart.PROP_LAYER:
		return true
	for child: Node in node.get_children():
		if _has_collision(child):
			return true
	return false


func _count_type(node: Node, script_type: String) -> int:
	var n: int = 1 if node.get_class() == script_type else 0
	for child: Node in node.get_children():
		n += _count_type(child, script_type)
	return n


## The prop is a single model: its parts and its size.
func _is_drawn(prop: Node3D, wide_m: float, parts: Array[String] = []) -> bool:
	var art: Node3D = prop.get_node_or_null("Art") as Node3D
	if art == null:
		return false
	for part: String in parts + (["Body"] as Array[String]):
		if art.get_node_or_null(part) as MeshInstance3D == null:
			return false
	var size: Vector3 = (art.get_node("Body") as MeshInstance3D).get_aabb().size
	return size.x >= wide_m and size.x <= wide_m * 2.0


func _count_named_prefix(node: Node, prefix: String) -> int:
	var n: int = 1 if String(node.name).begins_with(prefix) else 0
	for child: Node in node.get_children():
		n += _count_named_prefix(child, prefix)
	return n


## The scene's depth props, or null if the property is missing, unset or holds nothing:
## callers fail on null instead of crashing or checking an empty set.
func _props_of(scene: Node) -> ZoneDepthProps:
	if scene == null:
		return null
	var raw: Variant = scene.get(&"_depth_props")
	if not is_instance_valid(raw):
		return null
	var props: ZoneDepthProps = raw as ZoneDepthProps
	if props == null or not props.is_inside_tree() or props.get_child_count() == 0:
		return null
	return props


func _save_state() -> Dictionary:
	return {
		"rover_zone": GameState.rover_zone,
		"rover_depth": GameState.rover_depth,
		"rover_lent": GameState.rover_lent,
		"world_seed": GameState.world_seed,
		"rooms_shored": GameState.rooms_shored.duplicate(true),
		"finds_taken": GameState.finds_taken.duplicate(true),
		"local_zone": ZoneDepth.local_zone,
		"local_depth": ZoneDepth.local_depth,
		"local_layout": ZoneDepth.local_layout.duplicate(true),
		"arrive_pending": ZoneDepth.arrive_pending,
	}


func _restore_state(saved: Dictionary) -> void:
	GameState.rover_zone = str(saved["rover_zone"])
	GameState.rover_depth = int(saved["rover_depth"])
	GameState.rover_lent = bool(saved["rover_lent"])
	GameState.world_seed = int(saved["world_seed"])
	GameState.rooms_shored = (saved["rooms_shored"] as Dictionary).duplicate(true)
	GameState.finds_taken = (saved["finds_taken"] as Dictionary).duplicate(true)
	ZoneDepth.local_zone = str(saved["local_zone"])
	ZoneDepth.local_depth = int(saved["local_depth"])
	ZoneDepth.local_layout = (saved["local_layout"] as Dictionary).duplicate(true)
	ZoneDepth.arrive_pending = bool(saved["arrive_pending"])


func test_mine_look_builders_create_visual_nodes_without_collision() -> String:
	var host := Node3D.new()
	var timber: Node3D = MineLook.add_timber_set(host, Vector3.ZERO, 5.4, 2.9, 0.0, true)
	var rail: Node3D = MineLook.add_rail_track(host, Vector3(0.0, 0.0, 2.0), 6.0, 0.0, true)
	var lamp: Node3D = MineLook.add_dead_lamp(host, Vector3(0.0, 2.8, 0.0))
	var sign_node: Node3D = MineLook.add_stencil_sign(host, Vector3(2.0, 0.0, 0.0))
	var rubble: Node3D = MineLook.add_mine_rubble(host, Vector3(-2.0, 0.0, 0.0), 1.5)
	var arch: Node3D = MineLook.add_shored_arch(host, Vector3(-4.0, 0.0, 0.0), 3.0, 2.2)
	var crate: Node3D = MineLook.build_prop_crate(Vector3(4.0, 0.0, 0.0))
	host.add_child(crate)

	var problem: String = ""
	if _count_type(timber, "MeshInstance3D") < 10 or _count_named_prefix(timber, "DeadLamp") != 1:
		problem = "TimberSet missing expected meshes or hanging dead lamp."
	elif _count_type(rail, "MeshInstance3D") < 10:
		problem = "RailTrack missing expected sleepers/rails."
	elif not _is_drawn(lamp, 0.4, ["Rod", "Hook"]) or _count_type(lamp, "OmniLight3D") != 0:
		problem = "DeadLamp must have meshes and zero OmniLight3D nodes."
	elif _count_type(sign_node, "MeshInstance3D") < 6 or _count_type(sign_node, "Label3D") < 2:
		problem = "StencilSign missing backing meshes or stencil labels."
	elif _count_type(rubble, "MeshInstance3D") < 8:
		problem = "Mine rubble missing expected boulders/timbers."
	elif _count_type(arch, "MeshInstance3D") < 10:
		problem = "Shored arch missing expected timber posts/beams."
	elif crate.name != "PropCrate" or not _is_drawn(crate, 0.8) or _count_type(crate, "Label3D") != 1:
		problem = "PropCrate missing expected name, meshes, or label."
	elif _has_collision(host):
		problem = "MineLook visual builders must never add collision bodies."

	_free(host)
	return problem


func test_colony_mine_scene_builds_with_mine_look_in_hub_and_depth_one() -> String:
	var saved: Dictionary = _save_state()
	var problem: String = ""
	var packed: PackedScene = load("res://scenes/colony_mine.tscn") as PackedScene

	# 1. Hub (depth 0)
	GameState.world_seed = SEED
	GameState.rover_zone = MineDepth.ZONE
	GameState.rover_depth = 0
	GameState.rover_lent = true
	var hub: ColonyMine = packed.instantiate() as ColonyMine
	_root().add_child(hub)
	var hub_world: Node3D = hub.get_node("WorldView/WorldViewport/World") as Node3D
	var hub_rock: MineRock = hub_world.get_node("Rock") as MineRock
	var hub_rock_problem: String = RockLook.problem(hub_rock, MineDepth.ZONE)
	var hub_decor: Node3D = hub_world.get_node_or_null("MineDecor") as Node3D
	var hub_props: ZoneDepthProps = _props_of(hub)
	var hub_crate: Node3D = hub_props.get_node_or_null("PropCrate") as Node3D if hub_props != null else null
	var hub_sign: Node3D = hub_props.get_node_or_null("NoticeSign") as Node3D if hub_props != null else null
	var hub_hatch: Node3D = hub_props.get_node_or_null("Hatch") as Node3D if hub_props != null else null

	if hub_props == null:
		problem = "Hub _depth_props is missing, null or empty."
	elif hub_rock_problem != "":
		problem = hub_rock_problem
	elif hub_decor == null or _count_named_prefix(hub_decor, "TimberSet") < 3 \
			or _count_named_prefix(hub_decor, "RailTrack") < 1 \
			or _count_named_prefix(hub_decor, "DeadLamp") < 1 \
			or _count_named_prefix(hub_decor, "StencilSign") < 1 \
			or not hub_decor.has_node("HeadFrame") or not hub_decor.has_node("WinchHouse"):
		problem = "Hub MineDecor is missing the head-frame, winch house, or passage dressing."
	elif _has_collision(hub_decor):
		problem = "Hub MineDecor added collision bodies."
	elif hub_crate == null or hub_crate.position != MineDepth.crate_position():
		problem = "Hub PropCrate missing or moved."
	elif hub_sign == null or hub_sign.position != MineDepth.sign_position():
		problem = "Hub NoticeSign missing or moved."
	elif hub_hatch == null or hub_hatch.position != MineDepth.hatch_position():
		problem = "Hub Hatch is missing or at the wrong cell."
	_free(hub)

	# 2. Depth 1 (with one shored room and at least one unshored rockfall if available)
	if problem == "":
		var day: int = GameClock.get_day_index()
		var layout: Dictionary = MineDepth.layout(SEED, 1, day)
		var first_id: String = str((layout["rockfalls"][0] as Dictionary)["id"])
		GameState.rooms_shored = ZoneDepth.with_taken({}, MineDepth.ZONE, day, first_id)
		GameState.rover_depth = 1
		var depth_scene: ColonyMine = packed.instantiate() as ColonyMine
		_root().add_child(depth_scene)
		var d_world: Node3D = depth_scene.get_node("WorldView/WorldViewport/World") as Node3D
		var d_rock: MineRock = d_world.get_node("Rock") as MineRock
		var d_rock_problem: String = RockLook.problem(d_rock, MineDepth.ZONE, 1)
		var d_decor: Node3D = d_world.get_node_or_null("MineDecor") as Node3D
		var d_falls: Node3D = d_world.get_node_or_null("Rockfalls") as Node3D

		if d_rock_problem != "":
			problem = d_rock_problem
		elif d_decor == null or _count_named_prefix(d_decor, "TimberSet") < 2 \
				or _count_named_prefix(d_decor, "RailTrack") < 1 \
				or _count_named_prefix(d_decor, "StencilSign") < 1:
			problem = "Depth 1 MineDecor missing timber sets, rail track, or stencil sign."
		elif _has_collision(d_decor) or _has_collision(d_falls):
			problem = "Depth 1 MineDecor or Rockfalls added collision bodies."
		elif _count_named_prefix(d_falls, "SupportArch") < 1:
			problem = "Depth 1 shored room did not build a SupportArch."
		_free(depth_scene)

	_restore_state(saved)
	return problem


func _specimen_problem(node: Node3D, kind: String, node_kind: String = "") -> String:
	var expected := Node3D.new()
	ZoneDepthProps.DeepFindArt.find_art(expected, kind, -1, node_kind)
	var same: bool = _count_type(node, "MeshInstance3D") == expected.get_child_count()
	for part: MeshInstance3D in expected.get_children():
		var piece := node.get_node_or_null(NodePath(part.name)) as MeshInstance3D
		if piece == null or not piece.visible or piece.mesh != part.mesh:
			same = false
	expected.free()
	return "" if same else "Replaced the %s drawing." % kind


func test_colony_mine_draws_lost_gear_and_robot_parts_with_their_own_look() -> String:
	var saved: Dictionary = _save_state()
	var held_days: float = GameClock.elapsed_days
	var depth: int = 3
	var day: int = -1
	for candidate: int in range(1, 80):
		var kinds: Array[String] = []
		for find: Dictionary in MineDepth.layout(SEED, depth, candidate).get("finds", []):
			kinds.append(str(find["kind"]))
		if "lost_gear" in kinds and "robot_parts" in kinds and MineDepth.CASE in kinds:
			day = candidate
			break
	if day < 0:
		return "No day with lost gear, a case and robot parts to build."
	GameClock.elapsed_days = float(day - 1) + 0.25
	GameState.world_seed = SEED
	GameState.rover_zone = MineDepth.ZONE
	GameState.rover_depth = depth
	GameState.rover_lent = true
	var packed: PackedScene = load("res://scenes/colony_mine.tscn") as PackedScene
	var scene: ColonyMine = packed.instantiate() as ColonyMine
	_root().add_child(scene)
	var problem: String = ""
	var seen: Dictionary = {}
	var props: ZoneDepthProps = _props_of(scene)
	if props == null or scene._seams.is_empty():
		problem = "Missing depth props or seams."
	else:
		for seam: Dictionary in scene._seams:
			var marker: Node3D = props.find_node(seam.id)
			if marker == null:
				problem = "Missing seam " + str(seam.id)
				break
			problem = _specimen_problem(marker, seam.kind, seam.node.kind)
			if problem != "":
				break
			var toward: Vector3 = marker.position - TunnelRock.at(seam.cell)
			var side := Vector2i(roundi(toward.x), roundi(toward.z))
			# Behind a wall the camera looks over, the seam stands clear of the drawn rock.
			var out_m: float = TunnelRock.CELL_M * 0.5 - 0.45
			if side.x + side.y > 0:
				out_m -= MineRock.SEAM_CLEAR_M
			if not is_equal_approx(toward.length(), out_m) \
					or not HandMining._rock_at(TunnelRock.grid(), seam.cell + side) \
					or not marker.basis.z.is_equal_approx(-toward.normalized()):
				problem = "Seam %s moved away from its wall." % seam.id
				break
	for find: Dictionary in ZoneDepth.local_layout.get("finds", []):
		var kind: String = str(find["kind"])
		if problem != "" or not kind in ["lost_gear", "robot_parts", MineDepth.CASE]:
			continue
		var node: Node3D = props.find_node(str(find["id"]))
		if node == null:
			problem = "No marker for %s." % kind
			break
		var label: Label3D = null
		for child: Node in node.get_children():
			if child is Label3D:
				label = child as Label3D
		if label == null or label.text != str(MineDepth.NAMES[kind]):
			problem = "%s marker lost its label." % kind
			break
		if not label.modulate.is_equal_approx(ZoomLabel.letters(MineLook.CRATE_LABEL)):
			problem = "%s marker lost its amber lettering." % kind
			break
		# The cute look stands one modelled heap here (slice 494) instead of a pile of boxes.
		var modelled: bool = kind == "robot_parts" and RobotArt.available(RobotArt.PARTS)
		if modelled:
			for part: String in ["Frame", "Eyes"]:
				var piece: MeshInstance3D = node.get_node_or_null(part) as MeshInstance3D
				if piece == null or piece.mesh == null:
					problem = "The robot parts heap has no %s." % part
		else:
			problem = _specimen_problem(node, kind)
		if kind == "robot_parts" and problem == "":
			problem = PropBounds.heap_problem(node, props.global_transform * TunnelRock.at(find["cell"]))
		if problem != "":
			break
		if _has_collision(node):
			problem = "%s marker added a collider." % kind
			break
		seen[kind] = true
	if problem == "" and seen.size() < 3:
		problem = "Built scene did not hold all three kinds (%s)." % str(seen.keys())
	_free(scene)
	GameClock.elapsed_days = held_days
	_restore_state(saved)
	return problem


func test_colony_mine_hides_taken_gear_find() -> String:
	var saved: Dictionary = _save_state()
	var held_days: float = GameClock.elapsed_days
	var depth: int = 3
	var day: int = -1
	var gear_id: String = ""
	var parts_id: String = ""
	for candidate: int in range(1, 80):
		var g_id: String = ""
		var p_id: String = ""
		for find: Dictionary in MineDepth.layout(SEED, depth, candidate).get("finds", []):
			var kind: String = str(find["kind"])
			if kind == "lost_gear" and g_id == "":
				g_id = str(find["id"])
			elif kind == "robot_parts" and p_id == "":
				p_id = str(find["id"])
		if g_id != "" and p_id != "":
			day = candidate
			gear_id = g_id
			parts_id = p_id
			break
	if day < 0:
		return "No day with both lost gear and robot parts to build."
	GameClock.elapsed_days = float(day - 1) + 0.25
	GameState.world_seed = SEED
	GameState.rover_zone = MineDepth.ZONE
	GameState.rover_depth = depth
	GameState.rover_lent = true
	GameState.finds_taken = {}
	ZoneDepth.local_zone = MineDepth.ZONE
	ZoneDepth.local_depth = depth
	ZoneDepth.local_layout = MineDepth.layout(SEED, depth, day)
	var packed: PackedScene = load("res://scenes/colony_mine.tscn") as PackedScene
	var scene: ColonyMine = packed.instantiate() as ColonyMine if packed != null else null
	var problem: String = ""
	var gear_node: Node3D = null
	var parts_node: Node3D = null
	if scene == null:
		problem = "Could not load or instantiate colony_mine.tscn."
	else:
		_root().add_child(scene)
		var props: ZoneDepthProps = _props_of(scene)
		if props == null:
			problem = "Depth _depth_props is missing, null or empty."
		else:
			gear_node = props.find_node(gear_id)
			parts_node = props.find_node(parts_id)
	if problem != "":
		pass
	elif gear_node == null or parts_node == null:
		problem = "Missing gear or robot_parts node in scene."
	elif not gear_node.visible or not parts_node.visible:
		problem = "Untaken gear or robot_parts node started hidden."
	else:
		GameState.finds_taken = ZoneDepth.with_taken({}, MineDepth.ZONE, day, gear_id)
		GameState.finds_changed.emit()
		if gear_node.visible:
			problem = "Taken lost_gear node stayed visible after finds_changed."
		elif not parts_node.visible:
			problem = "Untaken robot_parts node was hidden when lost_gear was taken."
	if scene != null:
		_free(scene)
	GameClock.elapsed_days = held_days
	_restore_state(saved)
	return problem


func test_lava_tubes_does_not_get_mine_look() -> String:
	var saved: Dictionary = _save_state()
	var brass_before: Color = TunnelLook.flat_mat(TunnelLook.BRASS).albedo_color
	GameState.world_seed = SEED
	GameState.rover_zone = ZoneDepth.ZONE
	GameState.rover_depth = 0
	GameState.rover_lent = true

	var packed: PackedScene = load("res://scenes/basalt_tunnels.tscn") as PackedScene
	var tubes: Node = packed.instantiate()
	_root().add_child(tubes)
	var world: Node3D = tubes.get_node("WorldView/WorldViewport/World") as Node3D
	var rock: TunnelRock = world.get_node("Rock") as TunnelRock
	var rock_problem: String = RockLook.problem(rock, ZoneDepth.ZONE)
	var mine_decor: Node = world.get_node_or_null("MineDecor")

	var problem: String = ""
	if rock is MineRock:
		problem = "Lava Tubes Rock must not be a MineRock."
	elif rock_problem != "":
		problem = rock_problem
	elif mine_decor != null:
		problem = "Lava Tubes scene must not have MineDecor."
	elif not TunnelLook.flat_mat(TunnelLook.BRASS).albedo_color.is_equal_approx(brass_before):
		problem = "TunnelLook shared brass material was mutated."

	_free(tubes)
	_restore_state(saved)
	return problem
