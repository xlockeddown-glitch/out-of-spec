extends RefCounted

const TEMP_SETTINGS: String = "user://test_storm_look_settings.cfg"


func test_look_on_truth_table() -> String:
	if not StormLook.look_on(true, false):
		return "Storm above ground should show the look"
	if StormLook.look_on(true, true) or StormLook.look_on(false, false) or StormLook.look_on(false, true):
		return "Look was on without a storm or while underground"
	return ""


func test_underground_at_cases() -> String:
	if StormLook.underground_at(5.0, 5.0) or StormLook.underground_at(4.6, 5.0):
		return "Standing on or just under natural ground counted as underground"
	if not StormLook.underground_at(3.0, 5.0):
		return "Well below natural ground was not underground"
	if StormLook.underground_at(8.0, 5.0):
		return "Above natural ground counted as underground"
	return ""


func test_fog_energy_dims_at_night() -> String:
	if not is_equal_approx(StormLook.fog_energy_for(0.0), DayNight.MOON_FLOOR) or not is_equal_approx(StormLook.fog_energy_for(1.0), 1.0):
		return "Fog energy was not clamped to the moon floor..1"
	return ""


func test_storm_night_is_no_darker_than_clear_night() -> String:
	var level: float = 0.0
	while level <= 1.0:
		var lit: float = StormLook.fog_energy_for(level)
		if lit < DayNight.MOON_FLOOR - 0.0001:
			return "Storm light %.3f fell under the clear-night floor at level %.2f" % [lit, level]
		if StormLook.fog_density_for(level) > StormLook.FOG_DENSITY + 0.0001:
			return "Storm haze thicker than the day haze at level %.2f" % level
		level += 0.05
	# The night haze is thinner than the day haze, and not darker than the floor in colour.
	if StormLook.fog_density_for(0.0) >= StormLook.fog_density_for(1.0):
		return "Night haze was not thinner than day haze"
	var night: Color = StormLook.fog_color_for(0.0) * StormLook.fog_energy_for(0.0)
	var moon_ambient: float = DayNight.MOON_FLOOR * 0.5
	if night.get_luminance() < moon_ambient * 0.5:
		return "Night haze was darker than the clear-night light"
	return ""


func test_moon_floor_raised() -> String:
	if DayNight.MOON_FLOOR <= 0.25:
		return "The clear-night floor was not raised above 0.25"
	var sun := DayNight.new()
	var floor_ok: bool = is_equal_approx(sun.min_ambient, DayNight.MOON_FLOOR)
	sun.free()
	return "" if floor_ok else "DayNight.min_ambient did not use the moon floor"


func test_haze_starts_at_focus_and_dust_drifts_low_along_wind() -> String:
	if not is_equal_approx(StormLook.fog_begin_for(40.0), 37.0) or StormLook.fog_begin_for(1.0) != 0.0:
		return "Haze did not start just in front of the camera focus"
	var rig: Dictionary = _rig()
	var look: StormLook = rig.look
	var dust := look.get_node("Dust") as CPUParticles3D
	var problem: String = ""
	if dust.particle_flag_align_y:
		problem = "Dust is still aligned into streaks"
	elif dust.direction.normalized().dot(StormLook.WIND_DIRECTION.normalized()) < 0.99 or dust.flatness < 0.99:
		problem = "Dust did not drift flat along the wind"
	elif dust.emission_box_extents.y * 2.0 > StormLook.HAZE_MAX_M - StormLook.HAZE_MIN_M + 0.001 or StormLook.HAZE_MAX_M > 1.0 or StormLook.HAZE_MIN_M < 0.0:
		problem = "Ground haze slab was not thin and low"
	elif StormLook.DUST_SPEED_MAX > 6.0:
		problem = "Dust flew too fast to read as blown dust"
	elif not (look.get_node("DustSheets") is Node3D) or not (look.get_node("DustDevil") is CPUParticles3D):
		problem = "Dust sheets or dust devil node missing"
	elif look.get_node("DustSheets").get_child_count() != StormLook.SHEET_COUNT:
		problem = "Wrong number of dust sheets"
	(rig.holder as Node).free()
	return problem


func test_no_tall_thin_dust_meshes() -> String:
	var rig: Dictionary = _rig()
	var look: StormLook = rig.look
	var problem: String = ""
	for path: String in ["Dust", "DustDevil"]:
		var parts := look.get_node(path) as CPUParticles3D
		var size: Vector3 = parts.mesh.get_aabb().size
		var dims: Array = [size.x, size.y, size.z].filter(func(v: float) -> bool: return v > 0.0001)
		if parts.mesh is BoxMesh or dims.max() / dims.min() >= 3.0:
			problem = "%s mesh is a thin streak (%s)" % [path, str(size)]
			break
		var mat := (parts.mesh as PrimitiveMesh).material as StandardMaterial3D
		if mat.billboard_mode != BaseMaterial3D.BILLBOARD_PARTICLES or mat.albedo_texture == null:
			problem = "%s puffs are not soft billboards" % path
			break
	if problem.is_empty():
		for sheet: Node in look.get_node("DustSheets").get_children():
			var quad := (sheet as MeshInstance3D).mesh as QuadMesh
			if quad.size.x <= quad.size.y or quad.size.y < StormLook.SHEET_HEIGHT_MIN_M - 0.001 or quad.size.y > StormLook.SHEET_HEIGHT_MAX_M + 0.001:
				problem = "Dust sheet %s is not a wide low band" % sheet.name
				break
	(rig.holder as Node).free()
	return problem


func test_dust_is_tan_by_day_lilac_by_night_never_white() -> String:
	for level: float in [0.0, 0.5, 1.0]:
		var c: Color = StormLook.fog_color_for(level)
		if c.r > 0.95 and c.g > 0.95 and c.b > 0.95:
			return "Dust went white at level %.1f" % level
	var day: Color = StormLook.fog_color_for(1.0)
	var night: Color = StormLook.fog_color_for(0.0)
	if not (day.r > day.g and day.g > day.b):
		return "Day dust is not tan/pink-brown"
	if night.b < night.r:
		return "Night dust is not grey-lilac"
	var rig: Dictionary = _rig()
	var dust := (rig.look as StormLook).get_node("Dust") as CPUParticles3D
	var tint: Color = dust.color
	(rig.holder as Node).free()
	if not tint.is_equal_approx(Color(day * 0.85, StormLook.DUST_ALPHA)):
		return "Haze did not use the dimmed daytime dust tint (%s)" % str(tint)
	return ""


func test_gust_envelope_swells_and_returns() -> String:
	if StormLook.gust_envelope(-0.1) != 0.0 or StormLook.gust_envelope(0.0) != 0.0 or StormLook.gust_envelope(StormLook.GUST_LENGTH_S) != 0.0 or StormLook.gust_envelope(StormLook.GUST_LENGTH_S + 5.0) != 0.0:
		return "Gust was not zero outside its window"
	var peak: float = 0.0
	var t: float = 0.0
	while t <= StormLook.GUST_LENGTH_S + 1.0:
		var g: float = StormLook.gust_envelope(t)
		if g < 0.0 or g > 1.0:
			return "Gust left 0..1 at %.2f s (%.3f)" % [t, g]
		peak = maxf(peak, g)
		t += 0.05
	if peak < 0.95:
		return "Gust never reached full strength"
	if not is_equal_approx(StormLook.gust_level(10.0, 10.0 - StormLook.GUST_LENGTH_S * 0.5), 1.0) or StormLook.gust_level(5.0, -INF) != 0.0:
		return "gust_level did not follow the gust start"
	for roll: float in [0.0, 0.5, 1.0]:
		var gap: float = StormLook.gust_gap(roll) - StormLook.GUST_LENGTH_S
		if gap < 6.0 - 0.001 or gap > 14.0 + 0.001:
			return "Gust gap %.1f outside 6-14 s" % gap
	return ""


func test_dust_devil_fades_in_and_out_and_crosses() -> String:
	var life: float = 10.0
	if StormLook.devil_fade(0.0, life) != 0.0 or StormLook.devil_fade(life, life) != 0.0 or StormLook.devil_fade(-1.0, life) != 0.0 or StormLook.devil_fade(life + 1.0, life) != 0.0:
		return "Devil showed outside its visit"
	if StormLook.devil_fade(0.3, life) >= StormLook.devil_fade(StormLook.DEVIL_FADE_IN_S, life):
		return "Devil did not fade in"
	if not is_equal_approx(StormLook.devil_fade(life * 0.5, life), 1.0):
		return "Devil was not full mid-visit"
	if StormLook.devil_fade(life - 0.3, life) >= StormLook.devil_fade(life - StormLook.DEVIL_FADE_OUT_S - 0.5, life):
		return "Devil did not fade out"
	var start: Vector2 = StormLook.devil_offset(0.0, life, 0.0)
	var end: Vector2 = StormLook.devil_offset(life, life, 0.0)
	if start.distance_to(end) < StormLook.DEVIL_TRAVEL_M * 0.8:
		return "Devil did not wander across the box"
	var t: float = 0.0
	while t <= life:
		if StormLook.devil_offset(t, life, 1.3).length() > StormLook.DUST_BOX_HALF_M:
			return "Devil left the dust box"
		t += 0.5
	return ""


func test_sheets_loop_and_fade_at_edges() -> String:
	var travel: float = -50.0
	while travel < 50.0:
		for i: int in StormLook.SHEET_COUNT:
			var along: float = StormLook.sheet_along(travel, i)
			if absf(along) > StormLook.DUST_BOX_HALF_M + 0.001:
				return "Sheet left the box"
			var fade: float = StormLook.sheet_edge_fade(along)
			if fade < 0.0 or fade > 1.0:
				return "Sheet fade out of 0..1"
		travel += 0.7
	if StormLook.sheet_edge_fade(StormLook.DUST_BOX_HALF_M) > 0.01 or StormLook.sheet_edge_fade(-StormLook.DUST_BOX_HALF_M) > 0.01 or StormLook.sheet_edge_fade(0.0) < 0.99:
		return "Sheets did not fade at the box edges"
	return ""


func test_dust_on_only_while_look_on() -> String:
	var want_sheets: bool = StormLook.sheet_count(GameSettings.reduced_effects()) > 0
	var rig: Dictionary = _rig()
	var look: StormLook = rig.look
	var dust := look.get_node("Dust") as CPUParticles3D
	var devil := look.get_node("DustDevil") as CPUParticles3D
	var sheets: Array[Node] = look.get_node("DustSheets").get_children()
	var problem: String = ""
	if dust.emitting or devil.emitting or sheets.any(func(s: Node) -> bool: return (s as Node3D).visible):
		problem = "Dust showed before any storm"
	look.apply(true)
	if problem.is_empty() and (not dust.emitting or sheets.all(func(s: Node) -> bool: return (s as Node3D).visible) != want_sheets):
		problem = "Dust or sheets did not come on with the storm"
	look.apply(false)
	if problem.is_empty() and (dust.emitting or devil.emitting or sheets.any(func(s: Node) -> bool: return (s as Node3D).visible)):
		problem = "Dust stayed on after the storm"
	# Storm on above ground, then the focus drops below ground: the dust must go off.
	look.apply(true)
	if problem.is_empty() and not dust.emitting:
		problem = "Dust did not come back on for the second storm check"
	if problem.is_empty() and not StormLook.underground_at(0.0, 5.0):
		problem = "A focus 5 m under the ground did not count as underground"
	look.apply(StormLook.look_on(true, true))
	if problem.is_empty() and (dust.emitting or devil.emitting or sheets.any(func(s: Node) -> bool: return (s as Node3D).visible)):
		problem = "Dust stayed on underground"
	(rig.holder as Node).free()
	return problem


func test_sheets_placed_at_focus_on_switch_on() -> String:
	if StormLook.sheet_count(GameSettings.reduced_effects()) == 0:
		return ""
	var rig: Dictionary = _rig()
	var look: StormLook = rig.look
	look._focus_ground = Vector3(200.0, 3.0, -150.0)
	look.apply(true)
	var problem: String = ""
	for s: Node in look.get_node("DustSheets").get_children():
		var p: Vector3 = (s as Node3D).global_position
		if Vector2(p.x - 200.0, p.z + 150.0).length() > StormLook.DUST_BOX_HALF_M + StormLook.SHEET_LANE_HALF_M + 2.0:
			problem = "Sheet %s sat at %s, not near the focus, on the first frame" % [s.name, p]
			break
	look.apply(false)
	(rig.holder as Node).free()
	return problem


func test_devil_emits_when_started_and_stops_after_storm() -> String:
	var old_path: String = GameSettings.path
	var old_reduced: bool = GameSettings.reduced_effects()
	GameSettings.path = TEMP_SETTINGS
	GameSettings.reset()
	DirAccess.remove_absolute(TEMP_SETTINGS)
	var rig: Dictionary = _rig()
	var look: StormLook = rig.look
	var devil := look.get_node("DustDevil") as CPUParticles3D
	var mat := (devil.mesh as QuadMesh).material as StandardMaterial3D
	var problem: String = ""
	look.start_devil()
	if devil.emitting:
		problem = "Devil started while the look was off"
	look.apply(true)
	look.start_devil()
	if problem.is_empty() and (not devil.emitting or not devil.visible):
		problem = "Devil did not emit when started under normal effects"
	if problem.is_empty() and mat.albedo_color.a > 0.001:
		problem = "Devil was not faded out at the start of its visit"
	look._animate(StormLook.DEVIL_FADE_IN_S + 0.1)
	if problem.is_empty() and mat.albedo_color.a < 0.99:
		problem = "Devil did not fade in at node level (alpha %.2f)" % mat.albedo_color.a
	look.apply(false)
	if problem.is_empty() and (devil.emitting or devil.visible or mat.albedo_color.a > 0.0):
		problem = "Devil stayed on after the storm"
	(rig.holder as Node).free()
	DirAccess.remove_absolute(TEMP_SETTINGS)
	GameSettings.path = old_path
	GameSettings.reset()
	if old_reduced != GameSettings.reduced_effects():
		GameSettings.set_reduced_effects(old_reduced)
	return problem


func test_look_is_only_a_look() -> String:
	var stone: int = GameState.stone
	var credits: int = GameState.credits
	var rig: Dictionary = _rig()
	(rig.look as StormLook).apply(true)
	(rig.look as StormLook).apply(false)
	(rig.holder as Node).free()
	return "" if stone == GameState.stone and credits == GameState.credits else "The storm look changed game state"


func test_apply_tints_and_restores_exactly() -> String:
	var rig: Dictionary = _rig()
	var look: StormLook = rig.look
	var env: Environment = rig.env
	var sky: ProceduralSkyMaterial = rig.sky
	var top: Color = sky.sky_top_color
	var horizon: Color = sky.sky_horizon_color
	var ground: Color = sky.ground_horizon_color
	var bottom: Color = sky.ground_bottom_color
	var fog_color: Color = env.fog_light_color
	var problem: String = ""
	look.apply(true)
	look.apply(true)
	if not env.fog_enabled or env.fog_mode != Environment.FOG_MODE_DEPTH or env.fog_density <= 0.0 or not env.adjustment_enabled:
		problem = "apply(true) did not turn fog on"
	elif sky.sky_top_color == top or sky.sky_horizon_color == horizon or sky.ground_horizon_color == ground:
		problem = "apply(true) did not change the sky colours"
	look.apply(false)
	look.apply(false)
	if problem.is_empty():
		problem = _check_restored(rig, top, horizon, ground, bottom, fog_color)
	(rig.holder as Node).free()
	return problem


func test_exit_while_tinted_restores() -> String:
	var rig: Dictionary = _rig()
	var look: StormLook = rig.look
	var sky: ProceduralSkyMaterial = rig.sky
	var top: Color = sky.sky_top_color
	var horizon: Color = sky.sky_horizon_color
	var ground: Color = sky.ground_horizon_color
	var bottom: Color = sky.ground_bottom_color
	var fog_color: Color = (rig.env as Environment).fog_light_color
	look.apply(true)
	look.get_parent().remove_child(look)
	var problem: String = _check_restored(rig, top, horizon, ground, bottom, fog_color)
	look.free()
	(rig.holder as Node).free()
	return problem


func test_apply_with_null_sky() -> String:
	var rig: Dictionary = _rig()
	var env: Environment = rig.env
	env.sky = null
	var look: StormLook = rig.look
	look.apply(true)
	var problem: String = "Fog did not turn on with no sky" if not env.fog_enabled else ""
	look.apply(false)
	if problem.is_empty() and (env.fog_enabled or not is_equal_approx(env.fog_density, 0.07)):
		problem = "Null-sky restore was not exact"
	(rig.holder as Node).free()
	return problem


func test_underground_leaves_fog_off() -> String:
	var rig: Dictionary = _rig()
	var env: Environment = rig.env
	var look: StormLook = rig.look
	look.apply(StormLook.look_on(true, StormLook.underground_at(0.0, 5.0)))
	var problem: String = "Fog came on underground" if env.fog_enabled else ""
	(rig.holder as Node).free()
	return problem


func _check_restored(rig: Dictionary, top: Color, horizon: Color, ground: Color, bottom: Color, fog_color: Color) -> String:
	var env: Environment = rig.env
	var sky: ProceduralSkyMaterial = rig.sky
	if env.fog_enabled or not is_equal_approx(env.fog_density, 0.07) or not is_equal_approx(env.fog_sky_affect, 0.3) or env.fog_light_color != fog_color or not is_equal_approx(env.fog_light_energy, 0.6):
		return "Fog values were not restored exactly (en %s dens %s sky %s col %s e %s)" % [env.fog_enabled, env.fog_density, env.fog_sky_affect, env.fog_light_color, env.fog_light_energy]
	if env.fog_mode != Environment.FOG_MODE_EXPONENTIAL or not is_equal_approx(env.fog_depth_begin, 12.0) or not is_equal_approx(env.fog_depth_end, 90.0) or not is_equal_approx(env.fog_depth_curve, 1.7) or not env.adjustment_enabled or not is_equal_approx(env.adjustment_saturation, 1.4):
		return "Fog depth not restored (mode %s b %s e %s c %s adj %s sat %s)" % [env.fog_mode, env.fog_depth_begin, env.fog_depth_end, env.fog_depth_curve, env.adjustment_enabled, env.adjustment_saturation]
	if sky.sky_top_color != top or sky.sky_horizon_color != horizon or sky.ground_horizon_color != ground or sky.ground_bottom_color != bottom:
		return "Sky colours were not restored exactly"
	return ""


func test_reduced_effects_uses_fewer_dust_specks() -> String:
	var old_path: String = GameSettings.path
	var old_reduced: bool = GameSettings.reduced_effects()
	GameSettings.path = TEMP_SETTINGS
	GameSettings.reset()
	DirAccess.remove_absolute(TEMP_SETTINGS)
	var rig: Dictionary = _rig()
	var look: StormLook = rig.look
	var dust := look.get_node("Dust") as CPUParticles3D
	var sheets: Array[Node] = look.get_node("DustSheets").get_children()
	look.apply(true)
	var normal: int = dust.amount
	var sheets_normal: bool = sheets.all(func(s: Node) -> bool: return (s as Node3D).visible)
	GameSettings.set_reduced_effects(true)
	var reduced: int = dust.amount
	var sheets_reduced: bool = sheets.any(func(s: Node) -> bool: return (s as Node3D).visible)
	var devil_reduced: bool = (look.get_node("DustDevil") as CPUParticles3D).emitting
	GameSettings.set_reduced_effects(false)
	var back: int = dust.amount
	var sheets_back: bool = sheets.all(func(s: Node) -> bool: return (s as Node3D).visible)
	var cast_off: bool = dust.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	look.apply(false)
	(rig.holder as Node).free()
	DirAccess.remove_absolute(TEMP_SETTINGS)
	GameSettings.path = old_path
	GameSettings.reset()
	if old_reduced != GameSettings.reduced_effects():
		GameSettings.set_reduced_effects(old_reduced)
	if not sheets_normal or sheets_reduced or devil_reduced or not sheets_back:
		return "Reduced effects did not drop the sheets and devil (%s %s %s %s)" % [sheets_normal, sheets_reduced, devil_reduced, sheets_back]
	if StormLook.sheet_count(true) != 0 or StormLook.devils_on(true) or not StormLook.devils_on(false):
		return "Reduced-effects counts wrong"
	if normal != StormLook.DUST_COUNT or reduced != StormLook.DUST_COUNT_REDUCED or back != normal:
		return "Dust amount did not follow reduced effects (%d, %d, %d)" % [normal, reduced, back]
	if reduced >= normal or not cast_off:
		return "Reduced dust was not smaller, or dust cast shadows"
	return ""


func _rig() -> Dictionary:
	var holder := Node3D.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(holder)
	var sky := ProceduralSkyMaterial.new()
	var sky_res := Sky.new()
	sky_res.sky_material = sky
	var env := Environment.new()
	env.sky = sky_res
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_enabled = false
	env.fog_density = 0.07
	env.fog_light_color = Color(0.2, 0.4, 0.9)
	env.fog_sky_affect = 0.3
	env.fog_light_energy = 0.6
	env.fog_depth_begin = 12.0
	env.fog_depth_end = 90.0
	env.fog_depth_curve = 1.7
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.4
	sky.ground_bottom_color = Color(0.1, 0.7, 0.2)
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	holder.add_child(world_env)
	var look := StormLook.new()
	look.environment_node = world_env
	holder.add_child(look)
	return {"holder": holder, "look": look, "env": env, "sky": sky}
