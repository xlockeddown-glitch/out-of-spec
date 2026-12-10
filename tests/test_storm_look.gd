extends RefCounted

const TEMP_SETTINGS: String = "user://test_storm_look_settings.cfg"


func test_look_on_truth_table() -> String:
	if not StormLook.look_on(true, false):
		return "Storm above ground should show the look"
	if StormLook.look_on(true, true) or StormLook.look_on(false, false) or StormLook.look_on(false, true):
		return "Look was on without a storm or while underground"
	return ""


func test_apply_tints_and_restores_exactly() -> String:
	var rig: Dictionary = _rig()
	var look: StormLook = rig.look
	var env: Environment = rig.env
	var sky: ProceduralSkyMaterial = rig.sky
	var top: Color = sky.sky_top_color
	var horizon: Color = sky.sky_horizon_color
	var ground: Color = sky.ground_horizon_color
	var problem: String = ""
	look.apply(true)
	look.apply(true)
	if not env.fog_enabled or env.fog_density <= 0.0:
		problem = "apply(true) did not turn fog on"
	elif sky.sky_top_color == top or sky.sky_horizon_color == horizon or sky.ground_horizon_color == ground:
		problem = "apply(true) did not change the sky colours"
	look.apply(false)
	look.apply(false)
	if problem.is_empty():
		if env.fog_enabled:
			problem = "apply(false) left fog on"
		elif sky.sky_top_color != top or sky.sky_horizon_color != horizon or sky.ground_horizon_color != ground:
			problem = "apply(false) did not restore the sky colours exactly"
	(rig.holder as Node).free()
	return problem


func test_underground_leaves_fog_off() -> String:
	var rig: Dictionary = _rig()
	var env: Environment = rig.env
	var look: StormLook = rig.look
	look.apply(StormLook.look_on(true, true))
	var problem: String = "Fog came on underground" if env.fog_enabled else ""
	(rig.holder as Node).free()
	return problem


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
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	holder.add_child(world_env)
	var look := StormLook.new()
	look.environment_node = world_env
	holder.add_child(look)
	return {"holder": holder, "look": look, "env": env, "sky": sky}
