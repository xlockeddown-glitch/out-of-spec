extends RefCounted
## Slice 480. A guest rebuilds the same ground and never settles the host's farm.

const ProtocolPin: GDScript = preload("res://tests/helpers/protocol_pin.gd")


func test_protocol_is_pinned() -> String:
	return "" if CoopSession.PROTOCOL == ProtocolPin.EXPECTED else "Pucker requires protocol %d, got %d." % [ProtocolPin.EXPECTED, CoopSession.PROTOCOL]


func test_pucker_ground_is_shared() -> String:
	Terrain.natural(Vector2i.ZERO)
	var host: PackedFloat32Array = Terrain._natural
	var blocks: Array[Rect2] = PuckerLake.blocks().duplicate()
	var saved: Dictionary[Vector2i, int] = GameState.stone_pieces
	GameState.stone_pieces = saved.duplicate()
	GameState.stone_pieces[Terrain.cell_at(PuckerLake.CENTER)] = StonePieces.WALL
	var before: Dictionary = GameState.farm_to_dict()
	var was_guest: bool = FarmCommands.guest
	FarmCommands.guest = true
	Terrain._natural = PackedFloat32Array()
	PuckerLake._blocks = []
	Terrain.natural(Vector2i.ZERO)
	var moved: int = RiverSave.settle(GameState)
	var same: bool = Terrain._natural == host and PuckerLake.blocks() == blocks and GameState.farm_to_dict() == before
	FarmCommands.guest = was_guest
	GameState.stone_pieces = saved
	return "" if same and moved == 0 and not blocks.is_empty() else "The guest changed the farm or disagreed about the ground."
