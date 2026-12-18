extends RefCounted
## Slice 347: the Lava Tubes get their own name on the phone, and the surface area
## check stays silent underground.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const ZONE: String = "lava_tubes"


func _state() -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(424242)
	gs.rover_transforms[gs.ROVER] = Transform3D(Basis.IDENTITY, gs.TUNNEL_PAD)
	gs.zones_unlocked.append(ZONE)
	return gs


func _enter(gs: GameStateScript, who: String = "") -> String:
	var held: float = GameClock.elapsed_days
	GameClock.elapsed_days = TunnelRecall.at_hour(1, 12.0)
	var problem: String = gs.move_rover(true, who if who != "" else gs.local_player_id)
	GameClock.elapsed_days = held
	return problem


func test_entering_the_tubes_posts_one_lava_tubes_line() -> String:
	var gs: GameStateScript = _state()
	var problem: String = _enter(gs)
	var log: Array = gs.phone_log.duplicate()
	gs.free()
	if problem != "":
		return "Entry refused: %s" % problem
	return "" if log == ["Entering Lava Tubes."] else "Expected one Lava Tubes line, got %s" % [log]


func test_leaving_the_tubes_posts_the_surface_name() -> String:
	var gs: GameStateScript = _state()
	if _enter(gs) != "":
		gs.free()
		return "Entry refused"
	gs.phone_log.clear()
	gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, gs.TUNNEL_EXIT)
	var problem: String = gs.move_rover(false, gs.local_player_id)
	var log: Array = gs.phone_log.duplicate()
	var mouth: Vector3 = gs.TUNNEL_PAD
	var want: String = "Entering %s." % BiomeData.display_name(BiomeData.biome_at(Vector2(mouth.x, mouth.z)))
	gs.free()
	if problem != "":
		return "Leaving refused: %s" % problem
	return "" if log == [want] else "Expected %s, got %s" % [[want], log]


func test_a_guest_taking_the_mouth_posts_the_line_too() -> String:
	var gs: GameStateScript = _state()
	var problem: String = _enter(gs, "player_2")
	var log: Array = gs.phone_log.duplicate()
	gs.free()
	if problem != "":
		return "Guest entry refused: %s" % problem
	return "" if log == ["Entering Lava Tubes."] else "Expected one line for a guest's trip, got %s" % [log]


func test_another_zone_posts_its_own_name() -> String:
	var gs: GameStateScript = _state()
	gs.zones_unlocked.append(AquiferDepth.ZONE)
	gs.rover_transforms[gs.ROVER] = Transform3D(Basis.IDENTITY, gs.AQUIFER_PAD)
	var held: float = GameClock.elapsed_days
	GameClock.elapsed_days = TunnelRecall.at_hour(1, 12.0)
	var problem: String = gs.move_rover_aquifer(true, gs.local_player_id)
	GameClock.elapsed_days = held
	var log: Array = gs.phone_log.duplicate()
	gs.free()
	if problem != "":
		return "Aquifer entry refused: %s" % problem
	return "" if log == ["Entering Flooded Aquifer."] else "Expected the Aquifer's name, got %s" % [log]


func test_an_unnamed_zone_posts_nothing() -> String:
	var gs: GameStateScript = _state()
	var line: String = gs._crossing_line("no_such_zone", true)
	gs.free()
	return "" if line == "" else "An unnamed zone made a line: %s" % line
