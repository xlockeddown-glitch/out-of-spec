extends RefCounted

const Passenger := preload("res://scripts/walker/tractor_passenger.gd")
const Walkers := preload("res://scripts/autoload/CoopWalkers.gd")
const CREW: Array[String] = ["player_1", "player_2", "player_3", "player_4"]


func test_crew_keeps_places_on_every_screen() -> String:
	var host: Node = Walkers.new()
	var late: Node = Walkers.new()
	var before: Array[String] = CoopSession.players
	CoopSession.players = CREW.duplicate()
	var problem: String = ""
	for screen: Node in [host, late]:
		screen.farm = GameState
		screen.session = CoopSession
	for who: String in CREW.slice(1):
		host.riding[who] = GameState.ROVER
	var second: int = host.seat_index(CREW[2])
	var third: int = host.seat_index(CREW[3])
	if second == third or host.seat_index(CREW[1]) in [second, third]:
		problem = "Two riders share one seat."
	host.riding.erase(CREW[1])
	late.riding = {CREW[3]: GameState.ROVER, CREW[2]: GameState.ROVER}
	for screen: Node in [host, late]:
		if screen.seat_index(CREW[2]) != second or screen.seat_index(CREW[3]) != third:
			problem = "The first hop off moved a friend or the late guest disagreed."
	CoopSession.players = before
	host.free()
	late.free()
	return problem


func test_seat_lifetime_and_triangle_budget() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var before: Array[String] = CoopSession.players
	CoopSession.players = CREW.duplicate()
	var stage := Node3D.new()
	tree.root.add_child(stage)
	var rover := RoverController.new()
	var visual := ModelSlot.new()
	visual.name = &"VisualRoot"
	visual.model_path = "res://assets/voxels/tractor.glb"
	visual.model_scale = 0.1
	rover.add_child(visual)
	stage.add_child(rover)
	rover.set_physics_process(false)
	var walkers := FarmWalkers.new()
	walkers.rover = rover
	walkers.camera = IsoCamera.new()
	stage.add_child(walkers.camera)
	stage.add_child(walkers)
	await tree.physics_frame
	await tree.physics_frame
	var problem: String = ""
	if stage.find_child("JumpSeat", true, false) != null:
		problem = "The empty tractor shows a seat."
	for who: String in CREW.slice(1):
		CoopWalkers.riding[who] = rover.rover_id
	await tree.physics_frame
	await tree.physics_frame
	walkers._process(0.016)
	if walkers._riders.size() != 3:
		problem = "Missing riders."
	for rider: Passenger in walkers._riders.values():
		var triangles: int = 0
		for part: MeshInstance3D in rider.seat.find_children("*", "MeshInstance3D", true, false):
			triangles += part.mesh.get_faces().size() / 3
		if triangles == 0 or triangles > 600:
			problem = "Seat has %d triangles." % triangles
	GameState.farm_loaded.emit()
	await tree.process_frame
	await tree.process_frame
	if not walkers._riders.is_empty() or stage.find_child("JumpSeat", true, false) != null:
		problem = "The old crew survived a load."
	stage.free()
	CoopSession.players = before
	CoopWalkers.forget()
	return problem
