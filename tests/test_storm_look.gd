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
	if not is_equal_approx(StormLook.fog_energy_for(0.0), 0.25) or not is_equal_approx(StormLook.fog_energy_for(1.0), 1.0):
		return "Fog energy was not clamped to 0.25..1"
	return ""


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
	if not env.fog_enabled or not is_equal_approx(env.fog_density, StormLook.FOG_DENSITY):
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
		return "Fog values were not restored exactly"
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
	var dust := (rig.look as StormLook).get_node("Dust") as CPUParticles3D
	var normal: int = dust.amount
	GameSettings.set_reduced_effects(true)
	var reduced: int = dust.amount
	GameSettings.set_reduced_effects(false)
	var back: int = dust.amount
	var cast_off: bool = dust.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(rig.holder as Node).free()
	DirAccess.remove_absolute(TEMP_SETTINGS)
	GameSettings.path = old_path
	GameSettings.reset()
	if old_reduced != GameSettings.reduced_effects():
		GameSettings.set_reduced_effects(old_reduced)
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
	env.fog_enabled = false
	env.fog_density = 0.07
	env.fog_light_color = Color(0.2, 0.4, 0.9)
	env.fog_sky_affect = 0.3
	env.fog_light_energy = 0.6
	sky.ground_bottom_color = Color(0.1, 0.7, 0.2)
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	holder.add_child(world_env)
	var look := StormLook.new()
	look.environment_node = world_env
	holder.add_child(look)
	return {"holder": holder, "look": look, "env": env, "sky": sky}
