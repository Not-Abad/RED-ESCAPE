class_name BSPGenerator extends Node

@export_group("Configuración del Mapa")
@export var map_size: Vector2i = Vector2i(120, 100)
@export var min_rooms: int = 14
@export var max_rooms: int = 24
@export var min_room_size: Vector2i = Vector2i(8, 8)
@export_range(1, 4) var corridor_width: int = 2
@export var extra_loop_count: int = 2

@export_group("Sala de Spawn Externa")
@export var enable_custom_spawn: bool = true
@export var spawn_room_size: Vector2i = Vector2i(12, 10)
@export_range(4, 16) var spawn_margin: int = 6 ## Margen mínimo para muros/techos 2.5D
@export_enum("Esquina Superior Derecha", "Perímetro Aleatorio") var spawn_placement: int = 0

var partitioner: BSPPartitioner
var shaper: BSPRoomShaper
var hallway_generator: BSPHallwayGenerator
var spawn_handler: BSPSpawnRoomHandler

func _init() -> void:
	partitioner = BSPPartitioner.new()
	shaper = BSPRoomShaper.new()
	spawn_handler = BSPSpawnRoomHandler.new()

func generate_dungeon() -> BSPDungeonInfo:
	var info := BSPDungeonInfo.new()
	hallway_generator = BSPHallwayGenerator.new(corridor_width, extra_loop_count)

	var current_max_rooms = randi_range(min_rooms, max_rooms)

	# FASE 1: Árbol BSP dentro del área (0,0) a map_size
	var root_area := Rect2i(Vector2i.ZERO, map_size)
	info.root = BSPRoomNode.new(root_area)
	var leaves = partitioner.partition(info.root, current_max_rooms, min_room_size)

	# FASE 2: Esculpir salas rectangulares simples
	info.rooms = shaper.process_rooms(leaves, min_room_size)

	# FASE 3: Pasillos principales entre salas del árbol
	var all_rects = info.get_room_rects()
	info.hallways = hallway_generator.generate_hallways(info.root, all_rects)

	# FASE 4: Crear sala de Spawn FUERA del perímetro de map_size
	if enable_custom_spawn:
		var spawn_pos := _get_perimeter_spawn_position()
		var spawn_room := spawn_handler.create_spawn_room(spawn_pos, spawn_room_size)

		info.rooms.append(spawn_room)
		all_rects.append(spawn_room.bounds)

		# FASE 5: Conectar con la sala más cercana que tenga ruta libre
		_connect_spawn_to_nearest_room(spawn_room, info, all_rects)

	return info

func _get_perimeter_spawn_position() -> Vector2i:
	if spawn_placement == 0:
		# Siempre fuera del borde derecho, alineado arriba
		return Vector2i(map_size.x + spawn_margin, 0)

	# 0 = Derecha, 1 = Izquierda, 2 = Arriba, 3 = Abajo (siempre fuera de 0..map_size)
	var side := randi() % 4
	var max_x := maxi(0, map_size.x - spawn_room_size.x)
	var max_y := maxi(0, map_size.y - spawn_room_size.y)

	match side:
		0: return Vector2i(map_size.x + spawn_margin, randi_range(0, max_y))
		1: return Vector2i(-spawn_room_size.x - spawn_margin, randi_range(0, max_y))
		2: return Vector2i(randi_range(0, max_x), -spawn_room_size.y - spawn_margin)
		_: return Vector2i(randi_range(0, max_x), map_size.y + spawn_margin)

func _connect_spawn_to_nearest_room(spawn_room: BSPRoom, info: BSPDungeonInfo, all_rects: Array[Rect2i]) -> void:
	var spawn_idx := all_rects.find(spawn_room.bounds)
	if spawn_idx == -1:
		return

	var spawn_center := Vector2(spawn_room.bounds.position + spawn_room.bounds.size / 2)
	var candidates: Array[Dictionary] = []

	for i in range(all_rects.size()):
		if i == spawn_idx:
			continue
		var room_center := Vector2(all_rects[i].position + all_rects[i].size / 2)
		candidates.append({
			"idx": i,
			"dist": spawn_center.distance_squared_to(room_center)
		})

	# Ordenar de la sala más cercana a la más lejana
	candidates.sort_custom(func(a, b): return a["dist"] < b["dist"])

	var connected_pairs: Array[Vector2i] = []
	var room_doors: Dictionary = {}

	# Probar en orden de cercanía hasta lograr una conexión válida sin cruzar otras salas
	for cand in candidates:
		var connection := hallway_generator._try_connect_rooms(
			spawn_idx, cand["idx"], all_rects, connected_pairs, room_doors
		)
		if not connection.is_empty():
			info.hallways.append_array(connection)
			break
