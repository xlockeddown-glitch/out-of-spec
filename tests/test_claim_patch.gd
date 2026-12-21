extends RefCounted
## The Marmalade Patch on the surface (slice 381): where it stands, what it keeps clear,
## its models and solids, and the lines and stake drawn from the claim.

const FarmScript := preload("res://scripts/autoload/GameState.gd")
const MODELS: Array[String] = ["marmalade_rover", "claim_board", "sighting_mark", "check_post", "patch_sign", "claim_stake"]


func _feet() -> Array[Rect2]:
	var out: Array[Rect2] = []
	out.append_array(ClaimPatch.landmark_footprints().values())
	return out


## Every other landmark's footprint the roads and clutter know of.
func _others() -> Dictionary[String, Rect2]:
	var out: Dictionary[String, Rect2] = {}
	var lists: Array[Dictionary] = [LabQuarterDressing.landmark_footprints(), FrostDressing.landmark_footprints(),
			LandingDressing.landmark_footprints(), BasaltDressing.landmark_footprints(),
			BasaltDressing.landmark_footprints(SurfaceScatter.SMALL_BASALT_LANE), FarmYard.landmark_footprints(),
			RelayArchLandmarks.landmark_footprints(), ColonyRuin.landmark_footprints(), MaybeShed.landmark_footprints()]
	for i: int in lists.size():
		for label: String in lists[i]:
			out["%d %s" % [i, label]] = lists[i][label]
	return out


func test_the_footprint_is_clear_of_everything_and_inside_the_map() -> String:
	var edge: float = float(Terrain.HALF_M)
	for foot: Rect2 in _feet():
		if absf(foot.position.x) >= edge or absf(foot.end.x) >= edge or absf(foot.position.y) >= edge or absf(foot.end.y) >= edge:
			return "The patch footprint %s leaves the map." % foot
		var others: Dictionary[String, Rect2] = _others()
		for label: String in others:
			if foot.intersects(others[label]):
				return "The patch footprint %s overlaps the landmark %s." % [foot, label]
		for x: int in range(floori(foot.position.x), ceili(foot.end.x) + 1):
			for z: int in range(floori(foot.position.y), ceili(foot.end.y) + 1):
				var at := Vector2(x, z)
				if BiomeData.road_gap(at) <= BiomeData.ROAD_HALF_M + 1.0:
					return "A road runs through the patch at %s." % at
				var cell: Vector2i = Terrain.cell_at(at)
				if BiomeMarkers.is_pad_cell(cell) or BiomeMarkers.is_blocked_cell(cell):
					return "A biome pad is on the patch at %s." % at
	for rock: Vector2i in HillDressing.rocks():
		if ClaimPatch.covers(Vector2(rock), maxf(HillDressing.rock_half_m(rock).x, HillDressing.rock_half_m(rock).y)):
			return "A hill rock stands on the patch at %s." % rock
	for world_seed: int in range(1, 51):
		for cell: Vector2i in OrePocket.cells(world_seed):
			if ClaimPatch.on_footprint(cell):
				return "Seed %d has an ore pocket under the patch at %s." % [world_seed, cell]
	OrePocket.reset()
	if StationLayout.to_dict().has("ClaimPatch"):
		return "The patch is not on the road network."
	return ""


func test_every_prop_is_on_the_props_footprint() -> String:
	for spot: Vector2 in [ClaimCase.ROVER_AT, ClaimCase.BOARD_AT, ClaimCase.ROZ_AT, ClaimCase.FLAG_AT, ClaimCase.MARK_AT, ClaimCase.POST_AT]:
		if not ClaimPatch.covers(spot):
			return "%s is off the footprint." % spot
	if not ClaimPatch.on_footprint(Terrain.cell_at(ClaimCase.POST_AT)) or ClaimPatch.on_footprint(Terrain.cell_at(ClaimCase.POST_AT + Vector2(-4, 0))):
		return "The post's square is wrong."
	if ClaimPatch.on_footprint(Vector2i(ClaimPatch.CENTER)):
		return "The footprint confused cells and meters."
	return ""


func test_the_post_is_18_m_from_the_mark_at_300() -> String:
	var gap: Vector2 = ClaimCase.POST_AT - ClaimCase.MARK_AT
	if absf(gap.length() - 18.0) > 1e-4 or absf(OrePocket.bearing_deg(ClaimCase.MARK_AT, ClaimCase.POST_AT) - 300.0) > 1e-4:
		return "The post is %s m at %s° from the mark." % [gap.length(), OrePocket.bearing_deg(ClaimCase.MARK_AT, ClaimCase.POST_AT)]
	var patch: ClaimPatch = ClaimPatch.build()
	var mark := patch.get_node("SightingMark") as Node3D
	var arrow: Vector3 = -mark.basis.z
	var problem: String = ""
	if not Vector2(arrow.x, arrow.z).normalized().is_equal_approx(gap.normalized()):
		problem = "The mark's arrow points %s, not at the post %s." % [Vector2(arrow.x, arrow.z), gap.normalized()]
	var post := patch.get_node("CheckPost") as Node3D
	var bullseye: Vector3 = post.basis.z
	if problem == "" and not Vector2(bullseye.x, bullseye.z).normalized().is_equal_approx(-gap.normalized()):
		problem = "The check post's bullseye does not face the mark."
	var plate := mark.get_node("MarkText") as Label3D
	if problem == "" and not plate.text.contains(SP811.number(300.0, 1) + "°"):
		problem = "The mark's plate should say the painted bearing, got %s." % plate.text
	var sign := patch.get_node("PatchSign/SignText") as Label3D
	if problem == "" and sign.text.replace("\n", " ") != "THE MARMALADE PATCH":
		problem = "The sign reads %s." % sign.text
	patch.free()
	return problem


func test_seams_of_50_seeds_are_off_every_footprint() -> String:
	var others: Dictionary[String, Rect2] = _others()
	for world_seed: int in range(1, 51):
		var seams: Array = ClaimCase.draw_secret(world_seed).seams
		if seams.size() != ClaimCase.SEAM_COUNT:
			return "Seed %d drew %d seams." % [world_seed, seams.size()]
		for pair: Variant in seams:
			var at := Vector2(float(pair[0]), float(pair[1]))
			if ClaimPatch.covers(at, ClaimCase.SEAM_CLEAR - 0.01):
				return "Seed %d has a seam on the patch at %s." % [world_seed, at]
			for label: String in others:
				if others[label].has_point(at):
					return "Seed %d has a seam under %s." % [world_seed, label]
	return ""


func test_dig_and_build_are_refused() -> String:
	var farm := FarmScript.new()
	farm.build_registry()
	var problem := ""
	for spot: Vector2 in [ClaimCase.CENTER, ClaimCase.MARK_AT, ClaimCase.POST_AT, ClaimCase.CENTER + Vector2(9.0, -8.0)]:
		var cell := Terrain.cell_at(spot)
		var at := Vector3i(cell.x, 0, cell.y)
		if not ClaimPatch.on_footprint(cell) or farm.dig_problem(cell) != ClaimPatch.DIG_REFUSAL:
			problem = "The patch ground at %s can be dug: %s" % [spot, farm.dig_problem(cell)]
		elif Terrain.dig_problem(cell, {}, farm.world_seed, {}) != ClaimPatch.DIG_REFUSAL:
			problem = "Terrain lets the patch at %s be dug." % spot
		for answer: String in [farm.place_stone(at, StonePieces.PAD), farm.preview_structure(at, "fence", 0), farm.place_structure(at, "fence", 0)]:
			if problem == "" and answer != ClaimPatch.DIG_REFUSAL:
				problem = "Building on the patch at %s returned %s" % [spot, answer]
	var open := Terrain.cell_at(ClaimCase.CENTER + Vector2(14.0, 0.0))
	if problem == "" and ClaimPatch.on_footprint(open):
		problem = "The field round the patch should stay open ground."
	farm.free()
	return problem


func test_models_exist_or_fall_back() -> String:
	for file: String in MODELS:
		if not ResourceLoader.exists("res://assets/voxels/%s.glb" % file):
			return "assets/voxels/%s.glb is missing." % file
	var patch: ClaimPatch = ClaimPatch.build()
	var problem: String = ""
	for piece: String in ["RozRover", "ClaimBoard", "PatchSign", "SightingMark", "CheckPost"]:
		var node := patch.get_node(piece) as Node3D
		if node.get_child_count() == 0 or node.find_child("Fallback", false, false) != null:
			problem = "%s did not load its model." % piece
		var ground: float = Terrain.height(Vector2(node.position.x, node.position.z), {}, true)
		if problem == "" and absf(node.position.y - ground) > 1e-3:
			problem = "%s floats off the ground." % piece
	var solids: Array[String] = []
	for body: Node in patch.find_children("*", "StaticBody3D", true, false):
		solids.append(str(body.get_parent().name))
		if problem == "" and (body as StaticBody3D).collision_layer != BigScatter.WORLD_LAYER:
			problem = "The %s's body is on the wrong layer." % body.get_parent().name
	solids.sort()
	if problem == "" and solids != ["CheckPost", "ClaimBoard", "PatchSign", "RozRover"]:
		problem = "Only the rover, board, sign and post are solid, got %s." % [solids]
	if problem == "" and patch.roz == null or problem == "" and patch.roz.npc_id != "roz":
		problem = "Roz should stand at her claim."
	if problem == "" and Vector2(patch.roz.position.x, patch.roz.position.z) != ClaimCase.ROZ_AT:
		problem = "Roz stands in the wrong place."
	patch.free()
	if problem != "":
		return problem
	var holder := Node3D.new()
	var box: Node3D = ClaimPatch.model(holder, "no_such_model", 0.05, Vector3(1, 2, 1))
	if box == null or box.name != "Fallback":
		problem = "A missing model should fall back to a box."
	holder.free()
	return problem


func test_lines_ring_and_stake_follow_the_claim() -> String:
	var held: Dictionary = GameState.claim_state.duplicate(true)
	var tree := Engine.get_main_loop() as SceneTree
	var lines := ClaimLines.new()
	var told: Array[String] = []
	tree.root.add_child(lines)
	lines.stake_judged.connect(func(text: String) -> void: told.append(text))
	var problem: String = ""
	var state: Dictionary = ClaimCase.clean()
	state.met = true
	state.scooped = true
	state.weighed = true
	state.hook = ["empty", "tin"]
	state.readings = {"empty": 0.2, "tin": 1.9}
	state.lines = [{"from": [-100.0, 78.0], "bearing": 90.0}]
	GameState.claim_state = state
	GameState.claim_changed.emit()
	var ribbons: Array[Node] = lines.find_children("*", "MeshInstance3D", false, false)
	var stake := lines.get_node("ClaimStake") as Node3D
	if ribbons.size() != 3 or not (ribbons[0] as Node3D).visible or (ribbons[1] as Node3D).visible or (ribbons[2] as Node3D).visible:
		problem = "One line shows one ribbon and no ring."
	state.lines.append({"from": [-90.0, 95.0], "bearing": 0.0})
	GameState.claim_changed.emit()
	if problem == "" and not ((ribbons[1] as Node3D).visible and (ribbons[2] as Node3D).visible) or stake.visible:
		problem = "Two crossing lines show both ribbons and the ring, no stake yet."
	state.stake = {"at": [-90.5, 78.0], "miss": 3.0, "cause": "encoder", "good": false}
	state.tries = 1
	GameState.claim_changed.emit()
	if problem == "" and (not stake.visible or told != [ClaimCase.stake_line(state.stake)]):
		problem = "A new stake shows and Roz's verdict is told once, got %s." % [told]
	GameState.terrain_changed.emit()
	if problem == "" and told.size() != 1:
		problem = "The ground changing must not tell the verdict again."
	state.stake = {"at": [-90.0, 78.0], "miss": 0.4, "cause": "", "good": true, "seam": [-90.0, 78.4], "true_bearings": [90.0, 0.0]}
	state.tries = 2
	GameState.claim_changed.emit()
	if problem == "" and ((ribbons[0] as Node3D).visible or (ribbons[1] as Node3D).visible or (ribbons[2] as Node3D).visible or not stake.visible):
		problem = "A good stake hides the lines and ring and keeps the stake."
	var points: PackedVector2Array = ClaimLines.line_points(Vector2(-110.0, 0.0), 270.0)
	if problem == "" and (points.size() >= 45 or absf(points[points.size() - 1].x) >= Terrain.HALF_M):
		problem = "A line toward the edge stops at the map's edge."
	if problem == "" and ClaimLines.line_points(ClaimCase.CENTER, 0.0).size() != 91:
		problem = "A line is 45 m long."
	lines.free()
	GameState.claim_state = held
	return problem
