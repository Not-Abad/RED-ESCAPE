# dungeon_builder.gd
extends Node2D

@export var tilemap_layer: TileMapLayer
@export var bsp_generator: BSPGenerator

@export_group("Entidades")
@export var player_scene: PackedScene

@export var source_id: int = 0

@export_group("Suelos")
@export var base_floor_tile := Vector2i(0, 0)
@export var variation_floor_tiles: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 0), 
	Vector2i(2, 1), Vector2i(3, 0), Vector2i(3, 1), Vector2i(4, 0), 
	Vector2i(4, 1), Vector2i(5, 0), Vector2i(5, 1)
]
@export_range(0.0, 1.0) var floor_variation_chance: float = 0.55
@export_range(0.0, 1.0) var variation_chance: float = 0.55

@export_group("Muros Norte (Fachada y Techo Superior)")
@export var base_wall_front_tile := Vector2i(0, 2)            ## Fachada del muro norte
@export var wall_top_tile := Vector2i(0, 2)                    ## Alias de fachada norte
@export var variation_wall_front_tiles: Array[Vector2i] = [
	Vector2i(1, 2), Vector2i(0, 3), Vector2i(1, 3)
]
@export_range(0.0, 1.0) var wall_variation_chance: float = 0.25
@export var wall_roof_top_outline := Vector2i(2, 5)            ## Contorno SUPERIOR / Loza horizontal

@export_group("Muro Sur (Contorno Inferior)")
@export var wall_bottom_tile := Vector2i(2, 4)                ## Contorno INFERIOR horizontal

@export_group("Muros Laterales")
@export var wall_left_tile := Vector2i(0, 4)                  ## Contorno vertical izquierdo
@export var wall_side_left := Vector2i(0, 4)                  ## Alias
@export var wall_right_tile := Vector2i(0, 5)                 ## Contorno vertical derecho

@export_group("Las 4 Esquinas en L")
@export var wall_corner_top_left := Vector2i(7,7)            ## Remate superior izquierdo
@export var wall_corner_top_right := Vector2i(7,7)           ## Remate superior derecho
@export var wall_corner_down_left := Vector2i(3, 4)           ## Esquina inferior izquierda
@export var wall_corner_bottom_left := Vector2i(0, 4)          ## Alias
@export var wall_corner_down_right := Vector2i(4, 4)          ## Esquina inferior derecha
@export var wall_corner_bottom_right := Vector2i(7, 1)        ## Alias

@export_group("Obstáculos y Pasillos")
@export var pillar_tile := Vector2i(12, 1)
@export var hallway_tile := Vector2i(0, 0)

var current_player: CharacterBody2D

func _ready() -> void:
	if not tilemap_layer:
		tilemap_layer = get_node_or_null("TileMapLayer") as TileMapLayer

	if not bsp_generator:
		bsp_generator = get_node_or_null("BSPGenerator") as BSPGenerator
		if not bsp_generator:
			bsp_generator = BSPGenerator.new()
			add_child(bsp_generator)

	if not tilemap_layer:
		push_error("DungeonBuilder: Debes asignar un nodo 'TileMapLayer' en el Inspector.")
		return

	var dungeon_info: BSPDungeonInfo = bsp_generator.generate_dungeon()
	render_dungeon(dungeon_info)
	spawn_player_in_last_room(dungeon_info)

func render_dungeon(info: BSPDungeonInfo) -> void:
	if not tilemap_layer:
		tilemap_layer = get_node_or_null("TileMapLayer") as TileMapLayer
		if not tilemap_layer:
			return

	tilemap_layer.clear()

	var room_floors: Dictionary = {}
	var hallway_floors: Dictionary = {}
	var all_floors: Dictionary = {}

	# 1. Registrar suelos transitables
	for room in info.rooms:
		for pos in room.floor_positions:
			room_floors[pos] = true
			all_floors[pos] = true

	for hall in info.hallways:
		for x in range(hall.position.x, hall.end.x):
			for y in range(hall.position.y, hall.end.y):
				var pos = Vector2i(x, y)
				hallway_floors[pos] = true
				all_floors[pos] = true

	# --- PINTAR SUELOS ---
	var active_chance = floor_variation_chance if floor_variation_chance != 0.55 else variation_chance
	for pos in room_floors.keys():
		var tile_to_place = base_floor_tile
		if not variation_floor_tiles.is_empty() and randf() < active_chance:
			tile_to_place = variation_floor_tiles.pick_random()
		tilemap_layer.set_cell(pos, source_id, tile_to_place)

	for pos in hallway_floors.keys():
		tilemap_layer.set_cell(pos, source_id, hallway_tile)

	# 2. CONSTRUIR Y EVALUAR LA TOPOLOGÍA DEL PERÍMETRO
	_build_and_render_perimeters(all_floors)

	# --- PINTAR PILARES ---
	for room in info.rooms:
		for pos in room.obstacle_positions:
			tilemap_layer.set_cell(pos, source_id, pillar_tile)

## Evalúa la intersección entre salas, pasillos y bordes perimetrales para asignar assets sin crear azulejos flotantes
func _build_and_render_perimeters(all_floors: Dictionary) -> void:
	# A) Detectar Fachadas Norte (Celdas no transitables con suelo directamente abajo)
	var facades: Dictionary = {}
	for f in all_floors.keys():
		var north_cell = f + Vector2i(0, -1)
		if not all_floors.has(north_cell):
			facades[north_cell] = true

	# B) Detectar Lozas de Techo Plana (1 celda directamente arriba de cada Fachada Norte)
	var roof_flats: Dictionary = {}
	for f_pos in facades.keys():
		var roof_cell = f_pos + Vector2i(0, -1)
		if not all_floors.has(roof_cell):
			roof_flats[roof_cell] = true

	# C) Evaluar remates de esquina en L para el techo en intersecciones o extremos de pared
	var roof_corners_tl: Dictionary = {}
	var roof_corners_tr: Dictionary = {}

	for f_pos in facades.keys():
		# Remate Izquierdo: Si no hay fachada ni suelo a la izquierda del tramo
		var left_facade = facades.has(f_pos + Vector2i(-1, 0))
		var left_floor = all_floors.has(f_pos + Vector2i(-1, 0))
		if not left_facade and not left_floor:
			var tl_corner = f_pos + Vector2i(-1, -1)
			if not all_floors.has(tl_corner) and not facades.has(tl_corner):
				roof_corners_tl[tl_corner] = true

		# Remate Derecho: Si no hay fachada ni suelo a la derecha del tramo
		var right_facade = facades.has(f_pos + Vector2i(1, 0))
		var right_floor = all_floors.has(f_pos + Vector2i(1, 0))
		if not right_facade and not right_floor:
			var tr_corner = f_pos + Vector2i(1, -1)
			if not all_floors.has(tr_corner) and not facades.has(tr_corner):
				roof_corners_tr[tr_corner] = true

	# D) Detectar Muros Sur (Celdas con suelo arriba)
	var south_walls: Dictionary = {}
	for f in all_floors.keys():
		var south_cell = f + Vector2i(0, 1)
		if not all_floors.has(south_cell) and not facades.has(south_cell) and not roof_flats.has(south_cell):
			south_walls[south_cell] = true

	# E) Detectar Muros Laterales Izquierdos y Derechos
	var left_walls: Dictionary = {}
	var right_walls: Dictionary = {}

	for f in all_floors.keys():
		var w_cell = f + Vector2i(-1, 0)
		if not all_floors.has(w_cell) and not facades.has(w_cell) and not roof_flats.has(w_cell) and not roof_corners_tl.has(w_cell) and not roof_corners_tr.has(w_cell):
			left_walls[w_cell] = true

		var e_cell = f + Vector2i(1, 0)
		if not all_floors.has(e_cell) and not facades.has(e_cell) and not roof_flats.has(e_cell) and not roof_corners_tl.has(e_cell) and not roof_corners_tr.has(e_cell):
			right_walls[e_cell] = true

	# Empalmar los bordes verticales para que suban hasta tocar el techo
	for f_pos in facades.keys():
		var left_edge = f_pos + Vector2i(-1, 0)
		if not all_floors.has(left_edge) and not facades.has(left_edge):
			left_walls[left_edge] = true

		var right_edge = f_pos + Vector2i(1, 0)
		if not all_floors.has(right_edge) and not facades.has(right_edge):
			right_walls[right_edge] = true

	# --- PINTAR CADA ELEMENTO EN EL TILEMAP ---

	# 1. Fachadas Norte de ladrillo
	for pos in facades.keys():
		var front_tile = base_wall_front_tile
		if not variation_wall_front_tiles.is_empty() and randf() < wall_variation_chance:
			front_tile = variation_wall_front_tiles.pick_random()
		tilemap_layer.set_cell(pos, source_id, front_tile)

	# 2. Lozas de techo horizontales planas
	for pos in roof_flats.keys():
		tilemap_layer.set_cell(pos, source_id, wall_roof_top_outline)

	# 3. Esquinas Top-Left en L (Remate de techo con pared izquierda)
	for pos in roof_corners_tl.keys():
		tilemap_layer.set_cell(pos, source_id, wall_corner_top_left)

	# 4. Esquinas Top-Right en L (Remate de techo con pared derecha)
	for pos in roof_corners_tr.keys():
		tilemap_layer.set_cell(pos, source_id, wall_corner_top_right)

	# 5. Muros Sur y Esquinas Inferiores en L
	for pos in south_walls.keys():
		var has_left_sw = south_walls.has(pos + Vector2i(-1, 0))
		var has_right_sw = south_walls.has(pos + Vector2i(1, 0))

		if not has_left_sw and has_right_sw:
			tilemap_layer.set_cell(pos, source_id, wall_corner_down_left)
		elif has_left_sw and not has_right_sw:
			tilemap_layer.set_cell(pos, source_id, wall_corner_down_right)
		else:
			tilemap_layer.set_cell(pos, source_id, wall_bottom_tile)

	# 6. Muros Laterales Izquierdos y Derechos
	for pos in left_walls.keys():
		if not facades.has(pos) and not roof_flats.has(pos) and not roof_corners_tl.has(pos) and not south_walls.has(pos):
			tilemap_layer.set_cell(pos, source_id, wall_left_tile)

	for pos in right_walls.keys():
		if not facades.has(pos) and not roof_flats.has(pos) and not roof_corners_tr.has(pos) and not south_walls.has(pos):
			tilemap_layer.set_cell(pos, source_id, wall_right_tile)

func spawn_player_in_last_room(info: BSPDungeonInfo) -> void:
	if not player_scene or info.rooms.is_empty():
		return

	var old_players = get_tree().get_nodes_in_group("player")
	for p in old_players:
		p.free()

	var last_room: BSPRoom = info.rooms.back()
	var center_tile: Vector2i = last_room.get_center()

	if not last_room.floor_positions.has(center_tile) and not last_room.floor_positions.is_empty():
		center_tile = last_room.floor_positions[last_room.floor_positions.size() / 2]

	current_player = player_scene.instantiate() as CharacterBody2D
	current_player.add_to_group("player")
	tilemap_layer.add_child(current_player)
	current_player.position = tilemap_layer.map_to_local(center_tile)
	current_player.z_index = 10
