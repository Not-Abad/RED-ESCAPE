# res://modules/map/spawn_room.gd
@tool
class_name SpawnRoom extends Node2D

@onready var spawn_point: Marker2D = get_node_or_null("SpawnPoint")

func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		queue_redraw()

## Guía visual solo visible dentro del editor de Godot
func _draw() -> void:
	if not Engine.is_editor_hint():
		return

	var tm := get_node_or_null("TileMapLayer") as TileMapLayer
	if tm == null or tm.tile_set == null:
		return

	var used: Rect2i = tm.get_used_rect()
	if used.size == Vector2i.ZERO:
		return

	var ts := Vector2(tm.tile_set.tile_size)
	var rect_px := Rect2(Vector2(used.position) * ts, Vector2(used.size) * ts)

	# Contorno cian del área exacta que reservará el generador BSP
	draw_rect(rect_px, Color(0.0, 1.0, 0.85, 0.9), false, 1.5)

	# Cruz amarilla en el SpawnPoint
	var sp := get_node_or_null("SpawnPoint") as Marker2D
	if sp:
		draw_circle(sp.position, 3.0, Color(1.0, 0.9, 0.1, 0.9))

## Devuelve el rectángulo ocupado en baldosas (funciona incluso antes de add_child)
func get_used_tile_rect() -> Rect2i:
	var tm := get_node_or_null("TileMapLayer") as TileMapLayer
	if tm:
		var used: Rect2i = tm.get_used_rect()
		if used.size != Vector2i.ZERO:
			return used
	return Rect2i(Vector2i.ZERO, Vector2i(12, 10))

## Devuelve la coordenada global exacta donde debe aparecer el jugador
func get_spawn_global_position() -> Vector2:
	var sp := get_node_or_null("SpawnPoint") as Marker2D
	if sp:
		return sp.global_position
	return global_position

## Borra los muros del TileMapLayer propio en las celdas donde conecta el pasillo
func carve_hallway_openings(hallways: Array[Rect2i], main_tilemap: TileMapLayer) -> void:
	var tm := get_node_or_null("TileMapLayer") as TileMapLayer
	if tm == null or main_tilemap == null:
		return

	for hall in hallways:
		for x in range(hall.position.x, hall.end.x):
			for y in range(hall.position.y, hall.end.y):
				var hall_cell := Vector2i(x, y)
				var global_pos: Vector2 = main_tilemap.to_global(main_tilemap.map_to_local(hall_cell))
				var local_in_spawn: Vector2 = tm.to_local(global_pos)
				var spawn_cell: Vector2i = tm.local_to_map(local_in_spawn)
				tm.erase_cell(spawn_cell)
