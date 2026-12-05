extends RefCounted

const OPEN_FROST := Vector2(-5.5, -81.0)


func test_wind_only_on_open_frost_ground() -> String:
	if not FrostWind.wind_on(OPEN_FROST):
		return "Grade-1 Frost Flats did not get wind"
	for at: Vector2 in [Vector2(12, -110), Vector2.ZERO, Vector2(0, -300)]:
		if FrostWind.wind_on(at):
			return "Wind was allowed at %s" % at
	return ""


func test_dressing_keeps_one_visual_emitter_through_rebuild() -> String:
	var dressing := FrostDressing.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(dressing)
	var wind := dressing.get_node_or_null("Wind") as FrostWind
	var problem: String = _emitter_problem(dressing, wind)
	var dug: Dictionary[Vector2i, int] = {}
	dressing.build(dug)
	if problem.is_empty():
		problem = _emitter_problem(dressing, wind)
	dressing.free()
	return problem


func _emitter_problem(dressing: FrostDressing, wind: FrostWind) -> String:
	var wind_count: int = 0
	for child: Node in dressing.get_children():
		if child is FrostWind:
			wind_count += 1
	if wind == null or wind_count != 1 or wind.get_parent() != dressing:
		return "Expected the same single Wind child of FrostDressing"
	var drift := wind.get_node_or_null("Drift") as CPUParticles3D
	if drift == null or wind.find_children("*", "CPUParticles3D", true, false).size() != 1:
		return "Expected one Drift emitter"
	if drift.amount > 40 or drift.local_coords or drift.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
		return "Drift exceeded its budget, moved live particles, or cast shadows"
	for node: Node in wind.find_children("*", "", true, false):
		if node is CollisionShape3D or node is PhysicsBody3D or node is Light3D or node is GPUParticles3D:
			return "Unexpected node under Wind: %s" % node.name
	return ""


func test_emission_tracks_camera_target_at_check_intervals() -> String:
	var viewport := SubViewport.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(viewport)
	var wind := FrostWind.new()
	viewport.add_child(wind)
	var drift := wind.get_node("Drift") as CPUParticles3D
	wind._process(0.0)
	var off_without_camera: bool = not drift.emitting
	var target := Node3D.new()
	target.position = Vector3(OPEN_FROST.x, 0.0, OPEN_FROST.y)
	viewport.add_child(target)
	var camera := IsoCamera.new()
	camera.target = target
	viewport.add_child(camera)
	camera.make_current()

	wind._process(FrostWind.CHECK_INTERVAL_S)
	var on_in_frost: bool = drift.emitting
	var follows_focus: bool = Vector2(drift.global_position.x, drift.global_position.z).is_equal_approx(OPEN_FROST)
	target.position = Vector3.ZERO
	var half_interval: float = FrostWind.CHECK_INTERVAL_S * 0.5
	wind._process(half_interval)
	var stayed_on_between_checks: bool = drift.emitting
	wind._process(half_interval)
	var off_on_farm: bool = not drift.emitting
	viewport.free()
	if not off_without_camera or not on_in_frost or not follows_focus or not off_on_farm:
		return "Drift did not follow the active camera and open Frost ground"
	if not stayed_on_between_checks:
		return "Wind rechecked before the interval elapsed"
	return ""


func test_untargeted_camera_uses_the_centre_ray() -> String:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(320, 180)
	(Engine.get_main_loop() as SceneTree).root.add_child(viewport)
	var camera := IsoCamera.new()
	viewport.add_child(camera)
	var expected := Vector3(OPEN_FROST.x, 0.0, OPEN_FROST.y)
	camera.global_position = expected + camera.global_transform.basis.z * 40.0
	var focus: Variant = FrostWind.focus_of(camera)
	camera.rotation = Vector3.ZERO
	var no_hit: Variant = FrostWind.focus_of(camera)
	viewport.free()
	if not focus is Vector3 or not (focus as Vector3).is_equal_approx(expected):
		return "Untargeted camera did not focus where the centre ray hit the ground plane"
	if no_hit != null:
		return "A level camera above ground found a ground intersection"
	return ""
