class_name HomeDress
extends RefCounted
## Draws what the players chose for a home (HomeDecor) in its tank. A piece is a model of its own under
## the tank, and the part of the home that it replaces is not drawn. The home's own model stays as it is,
## so a home where nothing was chosen looks as it always did.

const PIECE := "res://assets/voxels/decor_%s_%s%s.glb"
const NODE := "Decor_%s"
## Kind -> the part of the home's model that it replaces.
const OWN: Dictionary[String, String] = { HomeDecor.HIDE: "hide", HomeDecor.PLANTS: "plants", HomeDecor.SOIL: "substrate" }


## Makes the pieces in `tank` the ones in `picks` (HomeDecor.picks).
static func dress(tank: ModelSlot, picks: Dictionary) -> void:
	if not tank.has_model():
		return
	var shape: String = TankRoom.shape_of(tank)
	for kind: String in HomeDecor.kinds():
		var id: String = picks.get(kind, "")
		var path: String = "" if id == "" else CuteLook.model_path(PIECE % [kind, id, "" if kind == HomeDecor.HIDE else "_" + shape])
		var old := tank.get_node_or_null(NODE % kind) as Node3D
		if old != null and old.get_meta(&"path") != path:
			tank.remove_child(old)
			old.queue_free()
			old = null
		if old == null and path != "" and ResourceLoader.exists(path):
			old = (load(path) as PackedScene).instantiate() as Node3D
			old.name = NODE % kind
			old.set_meta(&"path", path)
			old.transform = hide_place(tank) if kind == HomeDecor.HIDE else Transform3D(Basis.from_scale(Vector3.ONE * tank.model_scale), Vector3.ZERO)
			tank.add_child(old)
		# A burrow's hide is her silk in the ground, and a climber's is the bark she sits on. Both stay.
		if OWN.has(kind) and (kind != HomeDecor.HIDE or shape == "ground"):
			tank.set_part_visible(OWN[kind], old == null)
	DomePropArt.finish(tank)


## Where a hide stands, in the tank. It is drawn round, so the tank's own stretch is taken out again.
static func hide_place(tank: ModelSlot) -> Transform3D:
	var row: Dictionary = HomeDecor.data.hides[TankRoom.shape_of(tank)]
	var floor_at: float = TankRoom.FLOOR_DEEP if TankRoom.is_deep(tank) else TankRoom.FLOOR
	var round_again := Basis.from_scale(Vector3.ONE / tank.scale.abs())
	var basis: Basis = round_again * Basis(Vector3.UP, deg_to_rad(float(row.turn))) * Basis.from_scale(Vector3.ONE * float(row.size) * tank.model_scale)
	return Transform3D(basis, Vector3(float(row.at[0]), floor_at, float(row.at[1])) * tank.model_scale)


## Dresses a home now, and again whenever somebody changes it. `tank_key` is "main" or a species id.
static func keep(home: Node, tank: ModelSlot, tank_key: String) -> void:
	dress(tank, HomeDecor.picks(GameState, tank_key))
	var again: Callable = func() -> void: dress(tank, HomeDecor.picks(GameState, tank_key))
	GameState.gem_pouch_changed.connect(again)
	home.tree_exiting.connect(func() -> void: GameState.gem_pouch_changed.disconnect(again), CONNECT_ONE_SHOT)
