# ship_piece_spawner.gd
# Nodo inyector: crea la pieza de la nave en el mapa ya generado por DungeonBuilder.
# No toca el generador BSP: solo recibe una sala (BSPRoom) y el TileMapLayer.
class_name ShipPieceSpawner
extends Node2D

## Se emite cuando la pieza que creó este spawner es recolectada.
signal piece_collected
## Se emite cada vez que se crea una pieza nueva.
signal piece_spawned(piece: Node2D)

@export var piece_scene: PackedScene
@export var piece_z_index: int = 10
## Solo para pruebas: si corres esta escena sola (F6), crea una pieza en SpawnMarker.
@export var test_spawn_when_run_alone: bool = true

@onready var spawn_marker: Marker2D = get_node_or_null("SpawnMarker") as Marker2D

## Pieza actualmente en el mapa (null si no hay o ya fue recolectada).
var current_piece: Node2D = null

func _ready() -> void:
	if test_spawn_when_run_alone and spawn_marker != null and get_tree().current_scene == self:
		spawn_at_position.call_deferred(spawn_marker.global_position)

## Instancia la pieza en el centro transitable de la sala indicada.
## Devuelve la pieza creada, o null si no se pudo.
func spawn_piece_in_room(target_room: BSPRoom, tilemap: TileMapLayer) -> Node2D:
	if target_room == null or tilemap == null:
		push_warning("ShipPieceSpawner: se necesita una sala (BSPRoom) y un TileMapLayer.")
		return null
	var cell: Vector2i = _find_walkable_center(target_room)
	var world_pos: Vector2 = tilemap.to_global(tilemap.map_to_local(cell))
	return spawn_at_position(world_pos)

## Instancia la pieza en una posición global (en píxeles).
func spawn_at_position(world_pos: Vector2) -> Node2D:
	if piece_scene == null:
		push_error("ShipPieceSpawner: 'piece_scene' no está asignada en el Inspector.")
		return null

	# Al regenerar el nivel, primero se limpia cualquier pieza anterior.
	clear_piece()

	var piece := piece_scene.instantiate() as Node2D
	if piece == null:
		push_error("ShipPieceSpawner: 'piece_scene' no es un Node2D.")
		return null

	add_child(piece)
	piece.global_position = world_pos
	piece.z_index = piece_z_index
	current_piece = piece

	if piece.has_signal("piece_collected"):
		piece.connect("piece_collected", _on_piece_collected)

	piece_spawned.emit(piece)
	return piece

## Elimina la pieza anterior (la de este spawner y cualquier otra del grupo "ship_piece").
func clear_piece() -> void:
	if is_instance_valid(current_piece) and not current_piece.is_queued_for_deletion():
		current_piece.queue_free()
	current_piece = null

	for old in get_tree().get_nodes_in_group("ship_piece"):
		if is_instance_valid(old) and not old.is_queued_for_deletion():
			old.queue_free()

func _on_piece_collected() -> void:
	current_piece = null
	piece_collected.emit()

## Celda de suelo más cercana al centro de la sala que no sea un pilar/obstáculo.
func _find_walkable_center(room: BSPRoom) -> Vector2i:
	var center: Vector2i = room.get_center()
	var best: Vector2i = center
	var best_dist: int = -1

	for cell in room.floor_positions:
		if room.obstacle_positions.has(cell):
			continue
		var d: int = (cell - center).length_squared()
		if best_dist == -1 or d < best_dist:
			best_dist = d
			best = cell

	if best_dist == -1:
		push_warning("ShipPieceSpawner: la sala no tiene suelo libre; se usa el centro de sus bounds.")
	return best
