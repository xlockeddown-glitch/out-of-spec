extends RefCounted

const G := preload("res://scripts/world/lower_gallery.gd")
const Finds := preload("res://tests/test_room_finds.gd")
const Yard := preload("res://tests/test_maybe_yard.gd")
const POOL: String = "gallery_pool"
const CELL := Vector2i(13, 9)


func test_clear_floor_and_routes_even_around_the_pool() -> String:
	var hall: WalkArea = WalkArea.get_area(G.ID)
	if hall.fishing_spots != [{"id": POOL, "cell": CELL}] or Fishing.spot_for_area(G.ID) != POOL:
		return "Expected one Listening pool."
	var keep_clear: Array[Vector2i] = [G.UP, G.OUT, G.RADIO]
	keep_clear.append_array(G.CELLS.values())
	keep_clear.append_array(Meetings.ROOMS.gallery_goat.cells)
	for other: Vector2i in keep_clear:
		if CELL.distance_to(other) < 2.0:
			return "Too close to %s." % other
	for node: Dictionary in hall.nodes:
		if CELL.distance_to(node.cell) * WalkArea.CELL_M <= 2 * WalkArea.REACH_M:
			return "Overlaps " + node.id
	# Check all floor even if walkers go around the water and the pits.
	var dry := Finds.Occupied.new(hall)
	var seen: Dictionary = dry.reachable(hall.spawn_cell)
	if not seen.erase(CELL):
		return "Cannot reach the water."
	dry.closed.append(CELL)
	if dry.reachable(hall.spawn_cell) != seen:
		return "The pool cuts off a route."
	for y: int in hall.height():
		for x: int in hall.width():
			var cell := Vector2i(x, y)
			if CELL.distance_to(cell) < 2 and hall.char_at(cell) != WalkArea.FLOOR:
				return "The pool needs clear floor on every side."
			if cell != CELL and hall.char_at(cell) == WalkArea.FLOOR and not seen.has(cell):
				return "Unreachable floor at %s." % cell
	return ""


func test_gallery_cast_prompt_and_camera() -> String:
	var yard := Yard.new()
	return await yard._held(func() -> String:
		var hall: WalkAreaScene = yard._scene(G.ID, CELL)
		await yard._physics()
		var problem: String = _check_prompt(hall)
		hall.free()
		return problem)


func _check_prompt(hall: WalkAreaScene) -> String:
	var at: Vector3 = hall.area.cell_to_world(CELL)
	var ray := PhysicsRayQueryParameters3D.create(at + hall.camera.global_basis.z * 40, at, 8)
	ray.collide_with_areas = true
	var target: Array = hall._interactions["fish:" + POOL]
	if hall.get_world_3d().direct_space_state.intersect_ray(ray).get("collider") != target[1]:
		return "The camera cannot pick the water."
	for offset: float in [-0.01, 0.01]:
		hall.walker.position = at + Vector3.LEFT * (WalkArea.REACH_M + offset)
		if (hall.nearest_target().get("call") == target[0]) != (offset < 0):
			return "Wrong prompt at the edge of reach."
	# Stand closer to the water while the goat is still in reach.
	var view := hall.cave_meeting
	view.meeting = {"id": "gallery_goat", "kind": "gallery_goat"}
	view.position = hall.area.cell_to_world(Meetings.ROOMS.gallery_goat.cells[0])
	view.set_process(true)
	hall.walker.position = at.lerp(view.position, 0.45)
	if view.target().is_empty() or hall.nearest_target() != view.target():
		return "Fishing took the goat's prompt."
	return ""


const Deep := preload("res://tests/test_deep_water.gd")
const Catches := preload("res://tests/test_pucker_fishing.gd")
const State := preload("res://scripts/autoload/GameState.gd")
const ME: String = GameState.HOST_PLAYER_ID
const PRIZE: String = "fish_deep_complete"
const FISH: Array[String] = ["hush_minnow", "lamp_darter", "humming_loach"]


func test_gallery_fish_bite_only_here() -> String:
	if Fishing.gate_reason(POOL, 7).is_empty() or Fishing.gate_reason(POOL, 8) != "":
		return "The Listening pool opens at level 8."
	var levels: Array[int] = [8, 18, 26]
	var kinds: Array[String] = ["common", "uncommon", "rare"]
	for i: int in FISH.size():
		var row: Dictionary = Fishing.species(FISH[i])
		if row.spots != [POOL] or row.page != "deep" or row.rarity != kinds[i]:
			return "Wrong water, page or rarity for " + FISH[i]
		if Fishing.eligible(POOL, levels[i] - 1) != FISH.slice(0, i) or Fishing.eligible(POOL, levels[i]) != FISH.slice(0, i + 1):
			return "Wrong first bite for " + FISH[i]
	for spot: StringName in Fishing.spot_ids():
		var bites: Array[String] = Fishing.eligible(spot, 99)
		for id: String in FISH:
			if (id in bites) != (spot == POOL):
				return "%s at %s." % [id, spot]
	return "" if Fishing.eligible(POOL, 99) == FISH else "Unexpected bite in the gallery."


func test_best_hour_against_both_open_neighbours() -> String:
	var deep := Deep.new()
	for level: int in range(8, 100):
		var pay: int = deep._hour(POOL, level)
		var aquifer: int = deep._hour("aquifer_pool", level)
		var seep: int = deep._hour("seep_pool", level)
		var expected: int = 101 if level < 18 else (254 if level < 26 else 605)
		if level in [8, 15, 18, 26]:
			print("Fishing %d, gallery %d CR, aquifer %d CR, seep %d CR" % [level, pay, aquifer, seep])
		if pay != expected or pay > aquifer or (level >= 15 and pay > seep):
			return "Wrong best hour at level %d, %d CR against %d and %d CR." % [level, pay, aquifer, seep]
	return ""


func test_nine_old_fish_keep_the_prize_but_leave_three_hints() -> String:
	var prior: State = Catches.new()._farm()
	var loaded: State = Catches.new()._farm()
	var problems: Array[String] = []
	for spot: String in ["seep_pool", "drill_well", "vent_pool"]:
		for id: String in Deep.KINDS[spot]:
			Fishing.reel(prior, ME, {"ok": true, "spot": spot, "species": id}, 700)
	for paid: bool in [false, true]:
		if paid:
			prior.fish_paid.get_or_add(ME, {})[PRIZE] = true
			prior.add_skill_xp(ME, Fishing.SKILL, 60, PRIZE)
		var save: Dictionary = bytes_to_var(var_to_bytes(prior.farm_to_dict()))
		var why: String = loaded.farm_from_dict(save)
		var sections: Array[Dictionary] = Notebook.sections(Notebook.DEEP, loaded, ME)
		if why != "" or Notebook.tally(sections) != [9, 12]:
			problems.append("Could not reopen the nine-fish page. " + why)
			continue
		for row: Dictionary in sections[0].rows:
			if row.id in FISH and (row.found or row.name != "???" or row.text != "Listening pool"):
				problems.append("Spoiled " + row.id)
		for id: String in FISH + ["lamp_darter"]:
			if not Fishing.reel(loaded, ME, {"ok": true, "spot": POOL, "species": id}, 700).ok:
				problems.append("Could not reel in " + id)
			var complete: bool = paid or not Fishing.log_entry(loaded, ME, FISH.back()).is_empty()
			if loaded.action_xp(PRIZE, ME) != (60 if complete else 0) or loaded.fish_paid.get(ME, {}).has(PRIZE) != complete:
				problems.append("Early, lost or repeated prize at " + id)
		if Notebook.tally(Notebook.sections(Notebook.DEEP, loaded, ME)) != [12, 12]:
			problems.append("The three new cards did not finish the page.")
	prior.free()
	loaded.free()
	return "\n".join(problems)


## Mounted fish take their colour from the species' place in the file (decor_look_furniture),
## so every species that existed before the gallery fish must keep its place.
const OLD_ORDER: Array[String] = [
	"tilapia",
	"channel_catfish",
	"whiteleg_shrimp",
	"red_claw_crayfish",
	"koi_carp",
	"sunrise_guppy",
	"spotted_pleco",
	"lantern_koi",
	"gilded_koi",
	"blind_cave_loach",
	"brine_shrimp",
	"aquifer_crab",
	"pale_cave_eel",
	"ghost_tetra",
	"pump_house_barbel",
	"mars_axolotl",
	"glass_catfish",
	"old_mother_eel",
	"dripstone_loach",
	"sump_crayfish",
	"amber_cave_shrimp",
	"lamp_eye_cavefish",
	"mine_water_gar",
	"quartz_trout",
	"ice_pool_copepod_swarm",
	"glacier_char",
	"frost_blenny",
	"clear_icefish",
	"rime_grayling",
	"ice_ghost_pike",
	"frost_flat_smelt",
	"salt_ice_amphipod",
	"rime_pike",
	"aurora_whitefish",
	"thermal_vent_shrimp",
	"basalt_blindfish",
	"ember_carp",
	"glow_worm_eel",
	"obsidian_lamprey",
	"lava_lamp_leviathan",
	"red_mud_minnow",
	"canal_chub",
	"ford_dace",
	"reed_darter",
	"two_moon_loach",
	"lantern_perch",
	"silt_sturgeon",
	"canal_king",
	"meltwater_bleak",
	"sunbank_gudgeon",
	"copper_rudd",
	"cold_bed_bream",
	"long_night_burbot",
	"dust_wake_skimmer",
	"stormglass_eel",
	"pucker_dace",
	"rustwhisker_mudminnow",
	"grumble_tetra",
	"dribble_goby",
	"pickle_eel",
	"bathing_cap_bream",
	"towel_stripe_darter",
	"waterwing_sunfish",
	"parasol_char",
	"blue_hour_trout",
	"seep_minnow",
	"ledge_loach",
	"echo_perch",
	"core_shrimp",
	"slow_char",
	"long_sleep_eel",
	"vent_guppy",
	"kettle_carp",
	"soot_catfish",
]


func test_old_species_keep_their_place_in_the_list() -> String:
	var all: Array = Fishing.all_species_ids()
	for i: int in OLD_ORDER.size():
		if all[i] != StringName(OLD_ORDER[i]):
			return "%s moved from place %d." % [OLD_ORDER[i], i]
	return "" if all.size() >= OLD_ORDER.size() + FISH.size() else "A species went missing."


const Q := preload("res://scripts/quest/gallery_quests.gd")
const LINES: Array[String] = [
	"Did it hum? Mine hummed.",
	"You have to be very quiet. I was quiet for a WHOLE minute.",
	"I named that one. You can't tell which. It's a secret.",
]


# A farm seed whose fifth cast here would hook a boot instead of a fish.
const BOOT_SEED: int = 490991


func test_pim_only_after_a_catch_once_per_day() -> String:
	var yard := Yard.new()
	return await Deep.Book.new()._on_a_new_farm(func() -> String:
		GameState.world_seed = BOOT_SEED
		GameState.side_state[Q.ID].stage = "found"
		GameState.second_state = {SomewhereCase.KEY: {"choice": "stay"}}
		GameState.player_skill_xp[ME] = {Fishing.SKILL: GameState.xp_for_level(8)}
		var problem: String = await yard._held(_talk.bind(yard))
		GameState.new_farm()
		if LowerGalleryRoom._told_day != -1:
			return "Pim remembered the other farm."
		return problem)


func _talk(yard: Yard) -> String:
	GameState.fishing_poles[ME] = {"kind": "spare"}
	var hall: WalkAreaScene = yard._scene(G.ID, CELL)
	var room: LowerGalleryRoom = hall._root.get_node("LowerGalleryRoom")
	var problems: Array[String] = []
	var heard: Array[String] = []
	for day: int in [1, 2, 3]:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 12)
		var nook: String = str(Q.daily_nook(GameState, day))
		FarmCommands.answered.emit(&"fish_reel", [0], {"ok": false, "spot": POOL})
		FarmCommands.answered.emit(&"fish_reel", [750], {"ok": true, "spot": "seep_pool"})
		FarmCommands.answered.emit(&"fish_reel", [750], {"ok": true, "junk": "You caught an old boot. It's just your size."})
		room.use(nook)
		if hall._hint.text != Q.line("stay"):
			problems.append("Pim heard a fish without a gallery catch today.")
		for attempt: int in 2:
			if attempt == 1 and day == 2:
				hall.free()
				hall = yard._scene(G.ID, CELL)
				room = hall._root.get_node("LowerGalleryRoom")
			CoopWalkers.area_moved(G.ID, hall.area.cell_to_world(CELL), 0.0, 0.0)
			GameState._fish_last_bite.erase(ME)
			# As if one just slipped off, so the sixth cast can't.
			GameState.action_counts.get_or_add(ME, {})["fish_last_escape"] = {"count": GameState.action_count("fish_cast", ME), "xp": 0}
			# As if a boot just came up, so this cast is a fish: two boots never come in a row.
			GameState._angling.get_or_add(ME, {"spot": POOL})["last"] = "junk"
			var bite: Variant = await FarmCommands.request(&"fish_bite", [POOL])
			if not bite is Dictionary or not bite.get("ok", false):
				problems.append("No gallery bite for Pim. %s" % [bite])
				continue
			GameState._fish_bites[ME].t -= Fishing.MIN_REEL_MSEC
			var got: Variant = await FarmCommands.request(&"fish_reel", [750])
			if not got is Dictionary or not got.get("ok", false):
				problems.append("Lost the fish for Pim.")
			room.use(str(int(nook) % 9 + 1))
			if hall._hint.text != Q.line("empty"):
				problems.append("Pim spoke from the wrong nook.")
			room.use(nook)
			if attempt == 0:
				if hall._hint.text not in LINES:
					problems.append("No fish talk after a catch.")
				elif hall._hint.text not in heard:
					heard.append(hall._hint.text)
				room.use(nook)
			if hall._hint.text != Q.line("stay"):
				problems.append("Pim repeated the line or lost the usual talk.")
	if heard.size() != 3:
		problems.append("Pim missed a line.")
	hall.free()
	return "\n".join(problems)


func test_pim_edges_next_day_guest_catch_and_new_farm() -> String:
	var yard := Yard.new()
	return await Deep.Book.new()._on_a_new_farm(func() -> String:
		GameState.side_state[Q.ID].stage = "found"
		GameState.second_state = {SomewhereCase.KEY: {"choice": "stay"}}
		GameState.player_skill_xp[ME] = {Fishing.SKILL: GameState.xp_for_level(8)}
		var problem: String = await yard._held(_edges.bind(yard))
		FarmCommands.guest = false
		GameState.new_farm()
		return problem)


func _edges(yard: Yard) -> String:
	var hall: WalkAreaScene = yard._scene(G.ID, CELL)
	var room: LowerGalleryRoom = hall._root.get_node("LowerGalleryRoom")
	var problems: Array[String] = []
	var caught: Dictionary = {"ok": true, "spot": POOL}
	GameClock.elapsed_days = GameClock.elapsed_at_hour(1, 12)
	FarmCommands.answered.emit(&"fish_reel", [750], caught)
	GameClock.elapsed_days = GameClock.elapsed_at_hour(2, 12)
	room.use(str(Q.daily_nook(GameState, 2)))
	if hall._hint.text != Q.line("stay"):
		problems.append("A catch from yesterday still got a line.")
	# A guest's own reply is the only catch its screen hears.
	FarmCommands.guest = true
	GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 12)
	FarmCommands.answered.emit(&"fish_reel", [750], caught)
	room.use(str(Q.daily_nook(GameState, 3)))
	if hall._hint.text not in LINES:
		problems.append("A guest's own catch gave no line.")
	# Talk before the clocks agree, then catch again on the same host day.
	for host_day: int in [4, 5]:
		var local_day := 3 if host_day == 4 else 6
		GameClock.elapsed_days = GameClock.elapsed_at_hour(local_day, 12)
		var nook := str(Q.daily_nook(GameState, local_day))
		FarmCommands.answered.emit(&"fish_reel", [750], {"ok": true, "spot": POOL, "tired": [host_day, 1]})
		room.use(nook)
		if hall._hint.text != LINES[(host_day - 1) % 3]:
			problems.append("Guest on day %d missed the host's day %d line." % [local_day, host_day])
		FarmCommands.answered.emit(&"fish_reel", [750], {"ok": true, "spot": POOL, "tired": [host_day, 2]})
		room.use(nook)
		if hall._hint.text != Q.line("stay"):
			problems.append("Pim repeated the host day's line.")
		GameClock.elapsed_days = GameClock.elapsed_at_hour(host_day, 12)
		room.use(str(Q.daily_nook(GameState, host_day)))
		if hall._hint.text != Q.line("stay"):
			problems.append("Clock sync repeated the host day's line.")
	# Both clocks agree at the catch. Wait until tomorrow to talk to Pim.
	GameClock.elapsed_days = GameClock.elapsed_at_hour(6, 12)
	FarmCommands.answered.emit(&"fish_reel", [750], {"ok": true, "spot": POOL, "tired": [6, 1]})
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 12)
	room.use(str(Q.daily_nook(GameState, 7)))
	if hall._hint.text != Q.line("stay"):
		problems.append("A guest's catch from yesterday still got a line.")
	GameClock.elapsed_days = GameClock.elapsed_at_hour(4, 12)
	for bad: Variant in [null, "5", {}, [], [5], [5, 1, 2], ["5", 1], [0, 1], [5, -1], [5, "1"], [5.5, 1]]:
		room._forget_catch()
		FarmCommands.answered.emit(&"fish_reel", [750], {"ok": true, "spot": POOL, "tired": bad})
		if room._caught_day != 4:
			problems.append("A malformed catch lost the local day.")
	FarmCommands.guest = false
	# Opening another farm forgets a catch that was not yet talked about.
	GameClock.elapsed_days = GameClock.elapsed_at_hour(4, 12)
	FarmCommands.answered.emit(&"fish_reel", [750], caught)
	if room._caught_day != GameClock.get_day_index():
		problems.append("The catch was not noted.")
	GameState.farm_loaded.emit()
	if room._caught_day != -1:
		problems.append("A new farm kept the catch.")
	room.use(str(Q.daily_nook(GameState, 4)))
	if hall._hint.text != Q.line("stay"):
		problems.append("A new farm still got a line.")
	hall.free()
	return "\n".join(problems)


func test_pool_form_and_still_water() -> String:
	var yard := Yard.new()
	var held: bool = GameSettings.reduced_effects()
	var problem: String = await yard._held(func() -> String:
		var hall: WalkAreaScene = yard._scene(G.ID, CELL)
		await yard._physics()
		var why: String = _check_pool(hall)
		hall.free()
		return why)
	GameSettings.set_reduced_effects(held)
	return problem


func _check_pool(hall: WalkAreaScene) -> String:
	var basin: MeshInstance3D = hall._ripple_pool
	if basin == null or basin.position != hall.area.cell_to_world(CELL) or basin.mesh.get_surface_count() != 1:
		return "Expected one pool surface on its own cell."
	var mesh := basin.mesh as ArrayMesh
	var triangles: int = mesh.surface_get_array_index_len(0) / 3
	print("Listening pool %d triangles, %d surface." % [triangles, mesh.get_surface_count()])
	if triangles <= 0 or triangles > 3500 or mesh.get_blend_shape_count() != 1:
		return "Wrong pool budget or missing ripples."
	var ground: TriangleMesh = hall._root.get_node("CrawlGround").mesh.generate_triangle_mesh()
	var parts: Array = mesh.surface_get_arrays(0)
	var points: PackedVector3Array = parts[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = parts[Mesh.ARRAY_COLOR]
	var tips: Array[Vector3] = []
	var rim: Dictionary = {}
	for i: int in points.size():
		var p: Vector3 = points[i]
		var radius := Vector2(p.x, p.z).length()
		if radius >= WalkArea.CELL_M / 2 or not p.is_finite():
			return "Pool extends beyond its cell."
		if radius > 0.6 and p.y > 0.07 and colors[i].r > colors[i].b:
			rim[roundi(atan2(p.z, p.x) * 8 / PI)] = true
		if p.y > 0.2 and colors[i].to_html(false) == LowerGalleryRoom.Form.PALE.to_html(false) and p not in tips:
			tips.append(p)
		if p.y < 0:
			var hit: Dictionary = ground.intersect_ray(basin.position + p + Vector3.UP, Vector3.DOWN)
			if hit.is_empty() or hit.position.y < p.y - 0.001:
				return "Floating edge at %s." % p
	if tips.size() != 2 or rim.size() < 16:
		return "Expected two gallery crystals and a round stone lip."
	for still: bool in [false, true]:
		GameSettings.set_reduced_effects(still)
		var before: float = basin.get_blend_shape_value(0)
		hall._process(0.3)
		if (before == basin.get_blend_shape_value(0)) != still:
			return "Ripple motion ignored reduced effects."
	return ""
