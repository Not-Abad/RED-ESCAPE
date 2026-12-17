# ammo_spawner.gd
# Nodo inyector: coloca un cargador en cada sala del mapa generado por DungeonBuilder.
# No toca el generador BSP: solo recibe la lista de salas y el TileMapLayer.
class_name AmmoSpawner
extends Node2D

## Se emite cuando se recoge cualquiera de los cargadores creados por este spawner.
signal ammo_collected(amount: int)

@export var ammo_scene: PackedScene
@export var ammo_z_index: int = 10
## Cargadores por sala.
@export var ammo_per_room: int = 1
## Distancia mínima (en baldosas) al centro de la sala, donde suele ir la pieza de la nave.
@export var min_distance_from_center: int = 2
## Solo para pruebas: si corres esta escena sola (F6), crea un cargador en SpawnMarker.
@export var test_spawn_when_run_alone: bool = true

@onready var spawn_marker: Marker2D = get_node_or_null("SpawnMarker") as Marker2D

func _ready() -> void:
	if test_spawn_when_run_alone and spawn_marker != null and get_tree().current_scene == self:
		spawn_at_position.call_deferred(spawn_marker.global_position)

## Crea cargadores en todas las salas indicadas. Limpia los anteriores primero.
## 'skip_rooms' permite omitir salas (por ejemplo la del jugador).
func spawn_in_rooms(rooms: Array, tilemap: TileMapLayer, skip_rooms: Array = []) -> Array[Node2D]:
	clear_ammo()
	var created: Array[Node2D] = []
	for room in rooms:
		if skip_rooms.has(room):
			continue
		created.append_array(_spawn_in_room(room, tilemap))
	return created

## Crea cargadores en una sola sala (sin limpiar los de las demás).
func spawn_ammo_in_room(target_room: BSPRoom, tilemap: TileMapLayer) -> Array[Node2D]:
	return _spawn_in_room(target_room, tilemap)

## Crea un cargador en una posición global. No limpia los demás.
func spawn_at_position(world_pos: Vector2) -> Node2D:
	if ammo_scene == null:
		push_error("AmmoSpawner: 'ammo_scene' no está asignada en el Inspector.")
		return null
	var ammo := ammo_scene.instantiate() as Node2D
	if ammo == null:
		push_error("AmmoSpawner: 'ammo_scene' no es un Node2D.")
		return null
	add_child(ammo)
	ammo.global_position = world_pos
	ammo.z_index = ammo_z_index
	if ammo.has_signal("ammo_collected"):
		ammo.connect("ammo_collected", _on_ammo_collected)
	return ammo

## Elimina todos los cargadores del mapa (al regenerar el nivel).
func clear_ammo() -> void:
	for old in get_tree().get_nodes_in_group("ammo_pickup"):
		if is_instance_valid(old) and not old.is_queued_for_deletion():
			old.queue_free()

func _spawn_in_room(room: BSPRoom, tilemap: TileMapLayer) -> Array[Node2D]:
	var created: Array[Node2D] = []
	if room == null or tilemap == null:
		push_warning("AmmoSpawner: se necesita una sala (BSPRoom) y un TileMapLayer.")
		return created

	var center: Vector2i = room.get_center()
	var free_cells: Array[Vector2i] = []
	var far_cells: Array[Vector2i] = []
	for cell in room.floor_positions:
		if room.obstacle_positions.has(cell):
			continue
		free_cells.append(cell)
		if maxi(absi(cell.x - center.x), absi(cell.y - center.y)) >= min_distance_from_center:
			far_cells.append(cell)

	var pool: Array[Vector2i] = far_cells if not far_cells.is_empty() else free_cells
	if pool.is_empty():
		return created
	pool.shuffle()

	var count: int = mini(ammo_per_room, pool.size())
	for i in range(count):
		var world_pos: Vector2 = tilemap.to_global(tilemap.map_to_local(pool[i]))
		var ammo := spawn_at_position(world_pos)
		if ammo != null:
			created.append(ammo)
	return created

func _on_ammo_collected(amount: int) -> void:
	ammo_collected.emit(amount)
