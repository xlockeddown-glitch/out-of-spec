extends RefCounted
## Measure real meshes in the scene, including every transform above the joints.

const Passenger := preload("res://scripts/walker/tractor_passenger.gd")
const ADULTS: Array[String] = ["bram", "lin", "kestrel", "ondine", "bunting", "fizz", "pru", "odile", "merritt", "aurelia", "leopold"]


func test_adult_height() -> String:
	var stage := Node3D.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(stage)
	var heights: Array[float] = []
	var widest_head: float = 0.0
	var widths: Array[float] = []
	for id: String in ADULTS:
		var adult := NpcFigure.make(id)
		stage.add_child(adult)
		# Props such as the top hat are siblings of the head mesh.
		var head: AABB = _bounds(adult.get_node("Body/Upper/Head/Head"))
		heights.append(head.end.y)
		widest_head = maxf(widest_head, head.size.x)
		widths.append(_bounds(adult.get_node("Body/Upper/Torso")).size.x)
		adult.free()
	heights.sort()
	var middle: float = heights[heights.size() / 2]
	var player := WalkerModel.new(GameState.local_player_id)
	stage.add_child(player)
	var problem: String = _outfits(player, middle)
	var width: float = _bounds(player._upper.get_node("TorsoSuit")).size.x
	if problem == "" and (width < widths.min() or width > widths.max() or _bounds(player._head.get_node("HeadDetail")).size.x > widest_head * 1.03):
		problem = "Check torso and head widths against the adults."
	stage.free()
	return problem


func _outfits(player: WalkerModel, middle: float) -> String:
	var head: MeshInstance3D = player._head.get_node("HeadDetail")
	for suit: Color in [WalkerModel.SUIT] + WalkerModel.GUEST_SUITS:
		player.set_suit(suit)
		for finish: String in FinishLook.ids_of(FinishLook.SUIT):
			player.set_suit_finish(finish)
			for upper: Dictionary in Loadout.parts_of(Loadout.UPPER):
				for lower: Dictionary in Loadout.parts_of(Loadout.LOWER):
					player.set_loadout({Loadout.UPPER: upper.id, Loadout.LOWER: lower.id})
					var skull: AABB = _bounds(head)
					if absf(skull.end.y - middle) > middle * 0.03:
						return "%s %s %s head %.3f m, adult median %.3f m." % [finish, upper.id, lower.id, skull.end.y, middle]
					if absf(_bounds(player._head).end.y - middle) > middle * 0.03:
						return "Goggles put the player outside the adult range."
	return ""


func _bounds(node: Node3D) -> AABB:
	var box := AABB()
	var meshes: Array[Node] = node.find_children("*", "MeshInstance3D", true, false)
	if node is MeshInstance3D:
		meshes.append(node)
	for mesh: MeshInstance3D in meshes:
		if mesh.is_visible_in_tree():
			var world: AABB = mesh.global_transform * mesh.get_aabb()
			box = box.merge(world) if box.has_volume() else world
	return box


func test_friend_matches_local_walker() -> String:
	var farm := FarmWalkers.new()
	var local := Walker.new()
	farm.add_child(local)
	(Engine.get_main_loop() as SceneTree).root.add_child(farm)
	farm._show_friend("player_2", [2.0, 0.0, 0.0, 0.0, 0.0], 0.1)
	var friend: WalkerModel = farm._friends["player_2"]
	var here: AABB = _bounds(local.model._head)
	var there: AABB = _bounds(friend._head)
	farm.free()
	if not here.size.is_equal_approx(there.size) or not is_equal_approx(here.end.y, there.end.y):
		return "Friend's head %s does not match local head %s." % [there, here]
	return ""


func test_boot_contact() -> String:
	var model := WalkerModel.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(model)
	var problem: String = ""
	for speed: float in [0.0, Walker.SPEED_MPS * Terrain.WATER_SPEED, Walker.SPEED_MPS, Walker.SPEED_MPS * Walker.RUN_MULTIPLIER]:
		model.speed_mps = speed
		for frame: int in 90:
			model._process(1.0 / 60.0)
			var left: float = _bounds(model._legs[0].get_child(1)).position.y
			var right: float = _bounds(model._legs[1].get_child(1)).position.y
			if absf(minf(left, right)) > 0.01 or (speed == 0.0 and absf(maxf(left, right)) > 0.01):
				problem = "Soles at %.3f and %.3f m at %.2f m/s on frame %d." % [left, right, speed, frame]
				break
		if problem != "":
			break
	model.free()
	return problem


func test_planted_boot_keeps_pace() -> String:
	var model := WalkerModel.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(model)
	var problem: String = ""
	for speed: float in [Walker.SPEED_MPS, Walker.SPEED_MPS * Walker.RUN_MULTIPLIER]:
		model.speed_mps = speed
		model._process(1.0)
		var last: AABB = _bounds(model._legs[0].get_child(1))
		var contacts: int = 0
		for frame: int in 60:
			model.position.z -= speed / 60.0
			model._process(1.0 / 60.0)
			var foot: AABB = _bounds(model._legs[0].get_child(1))
			if foot.position.y < 0.001 and last.position.y < 0.001:
				contacts += 1
				if absf(foot.get_center().z - last.get_center().z) > 0.002:
					problem = "The planted foot slid at %.2f m/s." % speed
			last = foot
		if contacts < 10:
			problem = "Too few grounded frames at %.2f m/s." % speed
	model.free()
	return problem


func test_carried_gear_meets_the_gloves() -> String:
	var before: Dictionary = GameState.fuel_in_hand
	GameState.fuel_in_hand = {"carrier": 3.0}
	var model := WalkerModel.new("carrier")
	(Engine.get_main_loop() as SceneTree).root.add_child(model)
	model.show_finder(true)
	model.speed_mps = Walker.SPEED_MPS
	var problem: String = ""
	for frame: int in 30:
		model._process(1.0 / 60.0)
		if not _bounds(model._fuel_can).grow(0.05).has_point(model._hands[1].global_position):
			problem = "Fuel can away from glove on frame %d." % frame
		if not _bounds(model._finder).grow(0.05).has_point(model._hands[0].global_position):
			problem = "Finder away from glove on frame %d." % frame
	model.show_finder(false)
	model.show_meter(true)
	if not _bounds(model._meter).grow(0.05).has_point(model._hands[0].global_position):
		problem = "Meter away from glove."
	model.free()
	GameState.fuel_in_hand = before
	return problem


func test_jump_seats() -> String:
	var stage := Node3D.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(stage)
	var rover := RoverController.new()
	rover.satellite_relay = SatelliteRelay.new()
	stage.add_child(rover.satellite_relay)
	var visual := ModelSlot.new()
	visual.name = &"VisualRoot"
	visual.model_path = "res://assets/voxels/tractor.glb"
	visual.model_scale = 0.1
	rover.add_child(visual)
	stage.add_child(rover)
	rover.set_physics_process(false)
	var rider := Passenger.new()
	stage.add_child(rider)
	rider.set_name_tag("Pat")
	var problem: String = ""
	for path: String in [visual.model_path, rover.wide_tread_model_path]:
		if not visual.swap_model(path):
			problem = "Missing tractor %s." % path
			break
		for slot: int in CoopWalkers.CREW_SEATS:
			rider.follow(rover, slot)
			var hip: AABB = _bounds(rider._upper.get_node("TorsoSuit"))
			var cushion: AABB = _bounds(rider.seat.get_node("Cushion"))
			if absf(hip.position.y - cushion.end.y) > 0.02:
				problem = "Hips off cushion in %s seat %d." % [path, slot]
			# All three seats are outside the cab. Check the whole cab, roof included.
			for hat: Dictionary in Loadout.parts_of(Loadout.HEAD):
				rider.set_loadout({Loadout.HEAD: hat.id})
				var head: AABB = _bounds(rider._head)
				if head.end.y >= rider._name_tag.global_position.y - rider._name_tag.pixel_size * rider._name_tag.font_size * 0.5:
					problem = "Name covered by %s." % hat.id
				for mesh: MeshInstance3D in visual._model.find_children("*", "MeshInstance3D", true, false):
					if mesh.is_visible_in_tree() and head.intersects(mesh.global_transform * mesh.get_aabb()):
						problem = "Head through %s in %s seat %d." % [mesh.name, path, slot]
	stage.free()
	return problem


func test_tags_clear_moving_hats() -> String:
	var problem: String = ""
	for close: bool in [false, true]:
		var player := WalkerModel.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(player)
		player.set_name_tag("Pat", close)
		var tag: NameTag = player._name_tag
		for hat: Dictionary in Loadout.parts_of(Loadout.HEAD):
			player.set_loadout({Loadout.HEAD: hat.id})
			for seated: bool in [false, true]:
				player.set_seated(seated)
				player.speed_mps = Walker.SPEED_MPS
				for frame: int in 30:
					player._process(1.0 / 60.0)
					var top: float = _bounds(player._head).end.y
					if top >= tag.global_position.y - tag.pixel_size * tag.font_size * 0.5:
						problem = "%s at %.3f m reaches the tag at %.3f m." % [hat.id, top, tag.global_position.y]
			player.set_seated(false)
		player.free()
	return problem


func test_dyed_coat_stays_on_the_body() -> String:
	var problem: String = ""
	var player := WalkerModel.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(player)
	player.set_coat_color("teal")
	for seated: bool in [false, true]:
		player.set_seated(seated)
		player.speed_mps = 0.0 if seated else Walker.SPEED_MPS
		for frame: int in 30:
			player._process(1.0 / 60.0)
			if not player._coat_root.global_transform.is_equal_approx(player._hem.global_transform):
				problem = "The dyed coat left the body %s." % ("seated" if seated else "walking")
	player.free()
	return problem
