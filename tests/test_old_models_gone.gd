extends RefCounted
## The old copy of 140 models went out: the game draws the file of the same name in the drawn folder, and nothing
## stands in for it any more. The names are written out here, so a file that comes back or goes missing is found.

## The checks load models, so the runner drops them after each test.
const FRESH_MODELS_EACH_TEST := true
const OLD := "res://assets/voxels/"
const DRAWN := "res://assets/voxels_cute/"
const GONE_COUNT: int = 140
const GONE: Array[String] = [
	# Boulders and their seasons.
	"boulder_a", "boulder_a_mossy", "boulder_a_overrun", "boulder_a_rain", "boulder_a_snow", "boulder_b",
	"boulder_b_mossy", "boulder_b_overrun", "boulder_b_rain", "boulder_b_snow", "boulder_c", "boulder_c_mossy",
	"boulder_c_overrun", "boulder_c_rain", "boulder_c_snow", "boulder_d", "boulder_d_mossy", "boulder_d_overrun",
	"boulder_d_rain", "boulder_d_snow",
	# Crops and plateau dressing.
	"crop_stage_0", "crop_stage_1", "crop_stage_2", "crop_stage_3", "crop_stage_wilted", "env_basalt_rubble_variant",
	"env_crater_rim_small", "env_dust_devil_track", "env_dust_drift", "env_frost_patch", "env_frost_rock",
	"env_greenhouse_moss_patch", "env_greenhouse_moss_patch_dormant", "env_hematite_blueberries", "env_ice_cliff_chunk",
	"env_layered_outcrop", "env_ventifact_rock", "env_ventifact_rock_b", "env_wind_sock_mast", "tuber_stage_0",
	"tuber_stage_1", "tuber_stage_2", "tuber_stage_3", "tuber_stage_wilted",
	# Zone stones and ore.
	"basalt_arch", "basalt_column_cluster", "basalt_fault", "basalt_organ", "cavern_crystal_grotto",
	"crystal_ore_fissure", "crystal_ore_fissure_depleted", "polar_frost_drift", "polar_ice_spire",
	"zone_aquifer_mineral_crust", "zone_basalt_pillar_stub", "zone_belt_ore_chunk", "zone_lava_glass_shard",
	"zone_moon_regolith_boulder", "zone_olympus_lava_bomb", "zone_phobos_grooved_rock", "zone_polar_co2_slab",
	"zone_salt_crust", "zone_valles_layered_slab",
	# Farm machines, coffee and wells.
	"cal_pad_sign", "cal_station", "coffee_cup", "coffee_stop", "coffee_truck", "coffee_vendor", "coffee_wheel",
	"dome_hvac_chiller", "field_hanging_scale", "field_survey_tripod", "fuel_can", "geodesic_lab", "river_pump_house",
	"river_pump_wheel", "soil_moisture_probe", "steering_encoder_jig", "tractor", "tractor_wide", "well_gauge",
	"well_rig",
	# Places and things, A.
	"aud1t", "bitterberry_shrub", "bram_bay", "brazilian_black", "city_farm_pumping_engine", "cobalt_body", "cobalt_leg",
	"cracked_crater", "dome_bench", "dome_room", "drop_pod", "dry_gulch_straight", "frozen_pond", "gulch_bend_corner",
	"gulch_culvert_bridge", "harvest_crate", "irrigation_junction", "lab_quarter_antenna", "env_lichen_crust_rock",
	"env_old_lander_debris", "env_storm_marker_beacon", "env_survey_stake_flag",
	# Places and things, B.
	"lab_quarter_pad", "live_tarantula", "mesa_arch_span", "mesa_butte_stack", "mesa_dry_stump", "mesa_scrub_bush",
	"mexican_redknee", "ore_fissure", "ore_sorting_skip", "plateau_poppy", "plateau_rim_corner", "plateau_rim_straight",
	"plateau_weather_mast", "portable_core_drill", "px1_rotary_table", "relay_mast", "retaining_wall_endcap",
	"rim_inner_corner",
	# Terraces and storage.
	"rim_overhang_shelf", "rover_docking_pad", "scatter_pebbles_cluster", "seismic_thumper", "shipping_pallet",
	"snow_pebbles", "solar_array_skid", "steam_vent", "sub_sump_cistern", "terrace_mid_deck", "terrace_ramp_block",
	"terrace_switchback_block", "terrace_upper_bluff", "terrarium", "twin_column_air_dryer", "water_cistern",
	"woodlands_generator",
]
## These have a drawn file too, and the old one stays for now: a pet loads it, the mural painter
## falls back to it, and the model gallery shows the spider. The new farm drawings shed and the patch keep their sources for comparison.
const HELD_BESIDE: Array[String] = [
	"bram_bench", "bram_fuel_stand", "buying_meter", "check_post", "claim_board", "claim_stake", "curlyhair",
	"farm_fuel_pump", "farm_fuel_tank", "barrel_beam", "barrel_pump", "barrel_tank", "barrel_weight", "curlyhair", "field_meter_fm3",
	"marmalade_rover", "maybe_cannon", "maybe_choir", "maybe_chute", "maybe_door", "maybe_heater", "maybe_kettle",
	"maybe_old_thermometer", "maybe_robot", "maybe_scale", "maybe_shed", "patch_sign", "river_bridge_wall",
	"river_flow_meter", "river_leaper", "river_outfall", "river_pebbles", "river_pipe", "river_pipe_dive",
	"river_pipe_tee", "river_plant_drum", "river_plant_filter", "river_plant_panel", "river_plant_tank",
	"river_reeds", "river_sedge", "river_spout", "river_weigh_tank", "sighting_mark", "well_pipe",
]
## The remaining originals, grouped by where to look for them.
const HELD_ALONE: Array[String] = [
	# Marmalade Patch, from Roz's survey to the wax well. The weight also stands at Bram's buying meter.
	"marmalade_rover", "sighting_mark", "well_pipe", "barrel_beam", "barrel_pump", "barrel_tank", "barrel_weight",
	# Tractor tank and farm fuel pump.
	"fuel_dipstick", "prover_can",
	# Farm soil tile sources and seasonal rock and shrub variants.
	"soil_tilled", "soil_untilled", "basalt_column_cluster_mossy", "basalt_column_cluster_overrun",
	"basalt_column_cluster_rain", "basalt_column_cluster_snow", "bitterberry_shrub_mossy",
	"bitterberry_shrub_overrun", "bitterberry_shrub_rain", "bitterberry_shrub_snow",
	# The Maybe shed, including Tibby's bench. The scale is also beside Bram's buying meter.
	"field_meter_fm3", "maybe_cannon", "maybe_choir", "maybe_chute", "maybe_door", "maybe_heater",
	"maybe_kettle", "maybe_old_thermometer", "maybe_scale",
	# Dome calibration bench and instruments.
	"chilled_mirror_hygrometer", "dry_well_calibrator", "env_chamber_cart", "fm3_field_meter_case",
	"basalt_column_cluster_mossy", "basalt_column_cluster_overrun", "basalt_column_cluster_rain",
	"basalt_column_cluster_snow", "bitterberry_shrub_mossy", "bitterberry_shrub_overrun",
	"bitterberry_shrub_rain", "bitterberry_shrub_snow", "bram_bench", "bram_fuel_stand", "buying_meter",
	"check_post", "chilled_mirror_hygrometer", "claim_board", "claim_stake", "dry_well_calibrator",
	"env_chamber_cart", "farm_fuel_pump", "farm_fuel_tank", "fm3_field_meter_case", "fuel_dipstick",
	"lab_calibration_bench", "md2p_humidity_generator", "mug_ring", "ref_meter_ls85",
	# Dome terrariums, mister tray and silk bench.
	"sentinel_crib", "silk_winding_spool", "substrate_frontier_moss", "substrate_frontier_moss_crib",
	"substrate_rust_sand", "substrate_rust_sand_crib", "tarantula_exuvia", "tarantula_silk_skein",
	"terrarium_mister_kit",
	# Tunnel walls and vaults, return pads, flooded aquifer walkway and ice cave pools.
	"sub_crystal_seam_wall", "sub_pillar_vault", "way_up_beacon_post",
	"river_bridge_wall", "river_flow_meter", "river_leaper", "river_outfall", "river_pebbles", "river_pipe",
	"river_pipe_dive", "river_pipe_tee", "river_plant_drum", "river_plant_filter", "river_plant_panel",
	"river_plant_tank", "river_reeds", "river_sedge", "river_spout", "river_weigh_tank", "sentinel_crib",
	"silk_winding_spool", "soil_tilled", "soil_untilled", "sub_crystal_seam_wall", "sub_pillar_vault",
	"sub_shale_tunnel", "substrate_frontier_moss", "substrate_frontier_moss_crib", "substrate_rust_sand",
	"substrate_rust_sand_crib", "tarantula_exuvia", "tarantula_silk_skein", "terrarium_mister_kit",
	"way_up_beacon_post", "zone_aquifer_walkway", "zone_cave_drip_pool",
	# No current placement for the straight drift or the ceiling rock.
	"sub_shale_tunnel", "zone_ice_stalactite",
]
const SEASONS: Array[StringName] = [&"spring", &"summer", &"autumn", &"winter"]
const CROP_STAGES: Array[String] = ["0", "1", "2", "3", "wilted"]
## The fewest different paths the search below has to find, so an empty search cannot pass.
const LEAST_ASKED: int = 137  # The three farm drawings now have their own checks in test_soft_paws.
const LEAST_KINDS: int = 25


func test_the_lists_are_whole() -> String:
	if GONE.size() != GONE_COUNT:
		return "%d names are written out as gone, not %d." % [GONE.size(), GONE_COUNT]
	var seen: Dictionary[String, bool] = {}
	for name: String in GONE + HELD_BESIDE + HELD_ALONE:
		if seen.has(name):
			return "%s is written out twice." % name
		seen[name] = true
	return ""


func test_the_old_folder_holds_only_what_is_still_needed() -> String:
	var held: Array[String] = HELD_BESIDE + HELD_ALONE
	var found: Array[String] = []
	for file: String in DirAccess.get_files_at(OLD):
		var name: String = file.trim_suffix(".import")
		if name.get_extension() != "glb":
			continue
		name = name.get_basename()
		if name in GONE:
			return "%s is back in the old folder." % file
		if name not in held:
			return "%s is new in the old folder; new models go in the drawn one." % file
		if file.ends_with(".glb"):
			found.append(name)
	for name: String in held:
		if name not in found or not ResourceLoader.exists(OLD + name + ".glb"):
			return "%s went from the old folder, and it is still needed." % name
	for name: String in GONE:
		if ResourceLoader.exists(OLD + name + ".glb"):
			return "The old %s can still be loaded." % name
	return ""


## "" when the model at `path` has a shape that shows.
func _shows(path: String) -> String:
	if not ResourceLoader.exists(path):
		return "There is no %s." % path
	var scene := load(path) as PackedScene
	if scene == null:
		return "%s is not a scene." % path
	var root: Node = scene.instantiate()
	var nodes: Array[Node] = root.find_children("*", "MeshInstance3D", true, false)
	nodes.append(root)
	var shows: bool = false
	for node: Node in nodes:
		var part := node as MeshInstance3D
		if part != null and part.visible and part.mesh != null and part.mesh.get_surface_count() > 0:
			shows = shows or part.mesh.get_aabb().size.length() > 0.0
	root.free()
	return "" if shows else "%s has no shape to see." % path


func test_every_model_that_went_is_drawn_from_its_own_file() -> String:
	for name: String in GONE:
		if CuteLook.model_path(OLD + name + ".glb") != DRAWN + name + ".glb":
			return "%s is drawn from %s." % [name, CuteLook.model_path(OLD + name + ".glb")]
		# The import cache can outlive a file, so the file itself is looked for too.
		if not FileAccess.file_exists(DRAWN + name + ".glb"):
			return "The file %s.glb is not in the drawn folder." % name
		var problem: String = _shows(DRAWN + name + ".glb")
		if problem != "":
			return problem
	return ""


func _files(folder: String, endings: Array[String]) -> Array[String]:
	var found: Array[String] = []
	for file: String in DirAccess.get_files_at(folder):
		if file.get_extension() in endings:
			found.append(folder.path_join(file))
	for inner: String in DirAccess.get_directories_at(folder):
		found.append_array(_files(folder.path_join(inner), endings))
	return found


## Every old path the game can ask for, with where it comes from: written out in a script, a scene or data, or
## put together from a table, a season or a crop.
func _asked() -> Dictionary[String, String]:
	var asked: Dictionary[String, String] = {}
	var written := RegEx.create_from_string("res://assets/voxels/[A-Za-z0-9_]+\\.glb")
	for folder: String in ["res://scripts", "res://scenes", "res://data"]:
		for file: String in _files(folder, ["gd", "tscn", "tres", "json"]):
			for hit: RegExMatch in written.search_all(FileAccess.get_file_as_string(file)):
				asked[hit.get_string()] = file
	var named: Array = []
	for files: Array in BigScatter.STONE_MODELS.values() + RelayArchLandmarks.CLUTTER_FILE.values():
		named.append_array(files)
	for piece: Array in TunnelRock.PIECES.values() + Array(BeltHub.DRESS_PROPS):
		named.append(piece[0])
	for bit: Dictionary in BasaltDressing.FLOW_BITS:
		named.append(bit["file"])
	named.append_array(LandingDressing.CARGO_FILES)
	named.append(LabTowerKinds.LATTICE_MODEL)
	for name: String in named:
		asked[OLD + name + ".glb"] = "a table of files"
	for model: StringName in EnvScatter.ALLOWED_MODELS:
		for season: StringName in SEASONS:
			for drift: bool in [false, true]:
				asked[EnvScatter.variant_path(EnvScatter.model_path(model), season, drift)] = "%s, drift %s" % [season, drift]
	var sets: Dictionary[String, bool] = {FarmGrid.DEFAULT_CROP_MODEL_SET: true}
	for crop: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://data/crops.json")):
		sets[str(crop.get("model", FarmGrid.DEFAULT_CROP_MODEL_SET))] = true
	for one: String in sets:
		for stage: String in CROP_STAGES:
			asked[FarmGrid.CROP_MODEL % [one, stage]] = "the crops"
	return asked


func test_every_path_the_game_can_ask_for_is_drawn() -> String:
	var asked: Dictionary[String, String] = _asked()
	for path: String in asked:
		var problem: String = _shows(CuteLook.model_path(path))
		if problem != "":
			return "%s asks for %s: %s" % [asked[path], path.get_file(), problem]
	return "" if asked.size() >= LEAST_ASKED else "Only %d paths were found." % asked.size()


## A kind with a model must show that model, not the plain shape that stands in for a missing one.
func test_every_scattered_kind_shows_its_model() -> String:
	var kinds: int = 0
	for kind: StringName in ZoneScatter.RECIPES:
		var recipe: Array = ZoneScatter.RECIPES[kind]
		if recipe.size() <= 3:
			continue
		kinds += 1
		var file: String = CuteLook.model_path(recipe[3])
		if ZoneScatter._model_mesh(kind, recipe[3]) == null or ZoneScatter._model_sources[kind] != file:
			return "%s does not show %s." % [kind, file]
	return "" if kinds >= LEAST_KINDS else "Only %d kinds have a model." % kinds
