# dungeon_builder.gd
extends Node2D

@export var ammo_spawner: AmmoSpawner
@export var ship_piece_spawner: ShipPieceSpawner
@export var tilemap_layer: TileMapLayer
@export var bsp_generator: Node

@export_group("Entidades")
@export var spawn_room_scene: PackedScene = preload("res://modules/map/spawn_room.tscn")
@export var player_scene: PackedScene = preload("res://scenes/character.tscn")
@export var weapon_scene: PackedScene

@export_group("Interfaz Fin de Partida")
@export var victory_screen_scene: PackedScene
@export var death_screen_scene: PackedScene

@export_group("Enemigos")
## Escenas de enemigos que podrán aparecer (se elegirá una al azar por cada spawn)
@export var enemy_scenes: Array[PackedScene] = [
	preload("res://modules/enemies/enemies_plantong/enemies_plantong.tscn")
	##,preload("res://modules/enemies/Boss_P1/enemy_alien.tscn")
]
@export var min_enemies_per_room: int = 3
@export var max_enemies_per_room: int = 5
## Si está activo, la sala de Spawn del jugador no generará enemigos
@export var ignore_spawn_room: bool = true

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
@export var wall_corner_top_left := Vector2i(7, 7)             ## Remate superior izquierdo
@export var wall_corner_top_right := Vector2i(7, 7)            ## Remate superior derecho
@export var wall_corner_down_left := Vector2i(3, 4)           ## Esquina inferior izquierda
@export var wall_corner_bottom_left := Vector2i(0, 4)          ## Alias
@export var wall_corner_down_right := Vector2i(4, 4)          ## Esquina inferior derecha
@export var wall_corner_bottom_right := Vector2i(7, 1)        ## Alias

@export_group("Obstáculos, Pasillos y Puertas")
@export var pillar_tile := Vector2i(12, 1)
@export var hallway_tile := Vector2i(0, 0)
## Tile sólido (con colisión en el TileSet) que bloqueará las salidas durante el combate
@export var locked_door_tile := Vector2i(0, 2)

var current_player: CharacterBody2D
var active_room_triggers: Array[Area2D] = []
var _all_floor_cells: Dictionary = {}
var _room_encounters: Dictionary = {} ## Vector2i (bounds.position) -> { "alive": int, "doors": Array[Dictionary] }
var spawn_victory_trigger: Area2D
var victory_screen_instance: VictoryScreen
var death_screen_instance: DeathScreen
var partida_terminada: bool = false

func _ready() -> void:
	if not tilemap_layer:
		tilemap_layer = get_node_or_null("TileMapLayer") as TileMapLayer

	if not bsp_generator:
		bsp_generator = get_node_or_null("BSPGenerator")
		if not bsp_generator and ResourceLoader.exists("res://modules/map/bsp/bsp_generator.gd"):
			var bsp_script = load("res://modules/map/bsp/bsp_generator.gd")
			bsp_generator = Node.new()
			bsp_generator.set_script(bsp_script)
			add_child(bsp_generator)

	if not tilemap_layer:
		push_error("DungeonBuilder: Debes asignar un nodo 'TileMapLayer' en el Inspector.")
		return

	_setup_end_screens()

	# 1. Pre-instanciar SpawnRoom para leer sus dimensiones y comprobar si tiene tiles propios
	var preloaded_spawn: Node2D = null
	var has_custom_spawn_tiles: bool = false
	if spawn_room_scene:
		preloaded_spawn = spawn_room_scene.instantiate() as Node2D
		if preloaded_spawn:
			var spawn_tm := preloaded_spawn.get_node_or_null("TileMapLayer") as TileMapLayer
			if spawn_tm and not spawn_tm.get_used_cells().is_empty():
				has_custom_spawn_tiles = true
				if preloaded_spawn.has_method("get_used_tile_rect") and bsp_generator and "spawn_room_size" in bsp_generator:
					bsp_generator.spawn_room_size = preloaded_spawn.get_used_tile_rect().size

	# 2. Generar mazmorra con el tamaño de SpawnRoom reservado en el perímetro
	if bsp_generator and bsp_generator.has_method("generate_dungeon"):
		var dungeon_info = bsp_generator.generate_dungeon()
		if dungeon_info:
			render_dungeon(dungeon_info, has_custom_spawn_tiles)
			setup_spawn_room(dungeon_info, preloaded_spawn, has_custom_spawn_tiles)
			_spawn_ship_piece(dungeon_info)
			_spawn_ammo(dungeon_info)
			_setup_room_triggers(dungeon_info)
			_setup_spawn_victory_trigger(dungeon_info)
	elif is_instance_valid(preloaded_spawn):
		preloaded_spawn.queue_free()

func render_dungeon(info: RefCounted, has_custom_spawn_tiles: bool = false) -> void:
	if not tilemap_layer:
		tilemap_layer = get_node_or_null("TileMapLayer") as TileMapLayer
		if not tilemap_layer:
			return

	tilemap_layer.clear()
	_clear_room_triggers()
	_room_encounters.clear()

	var room_floors: Dictionary = {}
	var hallway_floors: Dictionary = {}
	var all_floors: Dictionary = {}
	var spawn_bounds := Rect2i()

	# 1. Registrar suelos transitables
	for room in info.rooms:
		var is_spawn: bool = ("room_type" in room and room.room_type == BSPRoom.RoomType.SPAWN)
		if is_spawn:
			spawn_bounds = room.bounds

		for pos in room.floor_positions:
			all_floors[pos] = true
			# Solo omitir suelos estándar si SpawnRoom.tscn tiene su propio TileMapLayer pintado
			if not (is_spawn and has_custom_spawn_tiles):
				room_floors[pos] = true

	for hall in info.hallways:
		for x in range(hall.position.x, hall.end.x):
			for y in range(hall.position.y, hall.end.y):
				var pos = Vector2i(x, y)
				hallway_floors[pos] = true
				all_floors[pos] = true

	_all_floor_cells = all_floors.duplicate()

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

	# Limpiar muros procedurales solo si SpawnRoom.tscn usa su propio TileMapLayer
	if has_custom_spawn_tiles and spawn_bounds.size != Vector2i.ZERO:
		var expanded_spawn := spawn_bounds.grow(2)
		for x in range(expanded_spawn.position.x, expanded_spawn.end.x):
			for y in range(expanded_spawn.position.y, expanded_spawn.end.y):
				var cell := Vector2i(x, y)
				if not hallway_floors.has(cell):
					tilemap_layer.erase_cell(cell)

	# --- PINTAR PILARES ---
	for room in info.rooms:
		if "obstacle_positions" in room:
			for pos in room.obstacle_positions:
				tilemap_layer.set_cell(pos, source_id, pillar_tile)

## Instancia SpawnRoom.tscn en la sala SPAWN, posiciona al jugador y conecta señales de partida
func setup_spawn_room(info: RefCounted, preloaded_spawn: Node2D = null, has_custom_spawn_tiles: bool = false) -> void:
	if info.rooms.is_empty():
		if is_instance_valid(preloaded_spawn):
			preloaded_spawn.queue_free()
		return

	var target_room: BSPRoom = _find_spawn_room(info)
	if target_room == null:
		if is_instance_valid(preloaded_spawn):
			preloaded_spawn.queue_free()
		return

	for old_spawn in get_tree().get_nodes_in_group("spawn_room_instance"):
		old_spawn.queue_free()
	for old_player in get_tree().get_nodes_in_group("player"):
		old_player.queue_free()

	var tile_size := Vector2(tilemap_layer.tile_set.tile_size) if tilemap_layer.tile_set else Vector2(16, 16)
	var center_tile: Vector2i = target_room.get_center() if target_room.has_method("get_center") else (target_room.bounds.position + target_room.bounds.size / 2)
	var spawn_global_pos: Vector2 = tilemap_layer.to_global(tilemap_layer.map_to_local(center_tile))

	var spawn_instance: Node2D = preloaded_spawn
	if spawn_instance == null and spawn_room_scene:
		spawn_instance = spawn_room_scene.instantiate() as Node2D

	if spawn_instance:
		var used_rect: Rect2i = Rect2i(Vector2i.ZERO, target_room.bounds.size)
		if has_custom_spawn_tiles and spawn_instance.has_method("get_used_tile_rect"):
			used_rect = spawn_instance.get_used_tile_rect()

		var target_top_left_px: Vector2 = tilemap_layer.map_to_local(target_room.bounds.position) - (tile_size * 0.5)
		var origin_offset_px: Vector2 = Vector2(used_rect.position) * tile_size

		spawn_instance.add_to_group("spawn_room_instance")
		tilemap_layer.add_child(spawn_instance)
		spawn_instance.position = target_top_left_px - origin_offset_px
		spawn_instance.z_index = 0

		if has_custom_spawn_tiles and spawn_instance.has_method("carve_hallway_openings"):
			spawn_instance.carve_hallway_openings(info.hallways, tilemap_layer)

		if has_custom_spawn_tiles and spawn_instance.has_method("get_spawn_global_position"):
			spawn_global_pos = spawn_instance.get_spawn_global_position()

	# Instanciar al jugador y conectar señales de muerte y recolección
	if player_scene:
		current_player = player_scene.instantiate() as CharacterBody2D
		if current_player:
			current_player.add_to_group("player")
			tilemap_layer.add_child(current_player)
			current_player.global_position = spawn_global_pos
			current_player.z_index = 10

			if current_player.has_signal("died"):
				current_player.died.connect(_on_player_died)
			if current_player.has_signal("piece_collected"):
				current_player.piece_collected.connect(_on_player_piece_collected)

	# Instanciar el arma inicial 2 baldosas a la derecha del punto de aparición
	if weapon_scene:
		var weapon_instance := weapon_scene.instantiate() as Node2D
		if weapon_instance:
			tilemap_layer.add_child(weapon_instance)
			weapon_instance.global_position = spawn_global_pos + Vector2(tile_size.x * 2.0 * tilemap_layer.scale.x, 0.0)
			weapon_instance.z_index = 10

## Localiza la sala de Spawn del jugador
func _find_spawn_room(info: RefCounted) -> BSPRoom:
	if info.rooms.is_empty():
		return null
	for room in info.rooms:
		if "room_type" in room and room.room_type == BSPRoom.RoomType.SPAWN:
			return room
	return info.rooms.back()

## Configura las áreas activadoras de detección por cada sala del mapa
func _setup_room_triggers(info: RefCounted) -> void:
	if enemy_scenes.is_empty():
		push_warning("DungeonBuilder: No hay 'enemy_scenes' asignadas para instanciar enemigos.")
		return

	var spawn_room := _find_spawn_room(info)

	for room in info.rooms:
		if ignore_spawn_room and (room == spawn_room or ("room_type" in room and room.room_type == BSPRoom.RoomType.SPAWN)):
			continue
		if room.floor_positions.is_empty():
			continue

		_create_trigger_for_room(room)

## Crea un Area2D estrictamente dentro del suelo interior (sin multiplicar escala dos veces)
func _create_trigger_for_room(room: BSPRoom) -> void:
	var area_trigger := Area2D.new()
	area_trigger.name = "RoomTrigger_" + str(room.bounds.position)

	var shape := CollisionShape2D.new()
	var rect_shape := RectangleShape2D.new()

	var tile_size := Vector2(tilemap_layer.tile_set.tile_size) if tilemap_layer.tile_set else Vector2(16, 16)
	# Restar 4 tiles (2 de muros perimetrales + 2 de margen interior) en espacio local sin re-escalar
	var inner_tiles := Vector2(
		maxi(2, room.bounds.size.x - 4),
		maxi(2, room.bounds.size.y - 4)
	)
	rect_shape.size = inner_tiles * tile_size
	shape.shape = rect_shape

	# Centro geométrico exacto de room.bounds en coordenadas locales del TileMapLayer
	area_trigger.position = (Vector2(room.bounds.position) + Vector2(room.bounds.size) * 0.5) * tile_size

	area_trigger.add_child(shape)
	tilemap_layer.add_child(area_trigger)
	active_room_triggers.append(area_trigger)

	area_trigger.body_entered.connect(_on_room_entered.bind(room, area_trigger))

func _on_room_entered(body: Node2D, room: BSPRoom, trigger_area: Area2D) -> void:
	if not body.is_in_group("player"):
		return

	# Verificar que el jugador ya cruzó la puerta hacia el suelo interior (no en el pasillo)
	var player_tile: Vector2i = tilemap_layer.local_to_map(tilemap_layer.to_local(body.global_position))
	var interior_rect: Rect2i = room.bounds.grow(-1)
	if not interior_rect.has_point(player_tile):
		return

	trigger_area.set_deferred("monitoring", false)
	call_deferred("_start_room_encounter", room)
	active_room_triggers.erase(trigger_area)
	trigger_area.queue_free()

## Cierra las puertas de la sala y genera los enemigos de la oleada
func _start_room_encounter(room: BSPRoom) -> void:
	var room_key: Vector2i = room.bounds.position
	if _room_encounters.has(room_key):
		return

	var available_tiles: Array[Vector2i] = room.floor_positions.duplicate()
	if available_tiles.is_empty():
		return

	if is_instance_valid(current_player):
		var player_tile: Vector2i = tilemap_layer.local_to_map(tilemap_layer.to_local(current_player.global_position))
		available_tiles.erase(player_tile)

	available_tiles.shuffle()
	var spawn_count := randi_range(min_enemies_per_room, max_enemies_per_room)
	spawn_count = mini(spawn_count, available_tiles.size())

	var spawned_count := 0
	for i in range(spawn_count):
		var selected_scene: PackedScene = enemy_scenes.pick_random()
		if selected_scene == null:
			continue

		var enemy_instance = selected_scene.instantiate() as Node2D
		if enemy_instance == null:
			continue

		var tile_pos: Vector2i = available_tiles[i]
		var spawn_pos: Vector2 = tilemap_layer.map_to_local(tile_pos)

		enemy_instance.global_position = tilemap_layer.to_global(spawn_pos)
		enemy_instance.z_index = 10

		get_tree().current_scene.add_child(enemy_instance)
		enemy_instance.tree_exited.connect(_on_room_enemy_defeated.bind(room_key))
		spawned_count += 1

	if spawned_count > 0:
		var locked_doors: Array[Dictionary] = _lock_room_doors(room)
		_room_encounters[room_key] = {
			"alive": spawned_count,
			"doors": locked_doors
		}

## Detecta las celdas de pasillo en el perímetro de la sala y las reemplaza por un muro sólido
func _lock_room_doors(room: BSPRoom) -> Array[Dictionary]:
	var saved_doors: Array[Dictionary] = []
	var b: Rect2i = room.bounds
	var perimeter_cells: Array[Vector2i] = []

	for x in range(b.position.x, b.end.x):
		perimeter_cells.append(Vector2i(x, b.position.y))
		perimeter_cells.append(Vector2i(x, b.end.y - 1))
	for y in range(b.position.y + 1, b.end.y - 1):
		perimeter_cells.append(Vector2i(b.position.x, y))
		perimeter_cells.append(Vector2i(b.end.x - 1, y))

	for cell in perimeter_cells:
		if _all_floor_cells.has(cell):
			saved_doors.append({
				"cell": cell,
				"source_id": tilemap_layer.get_cell_source_id(cell),
				"atlas_coords": tilemap_layer.get_cell_atlas_coords(cell),
				"alt": tilemap_layer.get_cell_alternative_tile(cell)
			})
			tilemap_layer.set_cell(cell, source_id, locked_door_tile)

	return saved_doors

## Se ejecuta cada vez que muere un enemigo de esa sala; al llegar a 0 reabre las puertas
func _on_room_enemy_defeated(room_key: Vector2i) -> void:
	if not is_inside_tree() or not _room_encounters.has(room_key):
		return

	var encounter: Dictionary = _room_encounters[room_key]
	encounter["alive"] -= 1

	if encounter["alive"] <= 0:
		for door_data in encounter["doors"]:
			if is_instance_valid(tilemap_layer):
				tilemap_layer.set_cell(
					door_data["cell"],
					door_data["source_id"],
					door_data["atlas_coords"],
					door_data["alt"]
				)
		_room_encounters.erase(room_key)

func _clear_room_triggers() -> void:
	for area in active_room_triggers:
		if is_instance_valid(area):
			area.queue_free()
	active_room_triggers.clear()

	if is_instance_valid(spawn_victory_trigger):
		spawn_victory_trigger.queue_free()
	spawn_victory_trigger = null

## Evalúa la intersección entre salas, pasillos y bordes perimetrales para asignar assets sin crear azulejos flotantes
func _build_and_render_perimeters(all_floors: Dictionary) -> void:
	var facades: Dictionary = {}
	for f in all_floors.keys():
		var north_cell = f + Vector2i(0, -1)
		if not all_floors.has(north_cell):
			facades[north_cell] = true

	var roof_flats: Dictionary = {}
	for f_pos in facades.keys():
		var roof_cell = f_pos + Vector2i(0, -1)
		if not all_floors.has(roof_cell):
			roof_flats[roof_cell] = true

	var roof_corners_tl: Dictionary = {}
	var roof_corners_tr: Dictionary = {}

	for f_pos in facades.keys():
		var left_facade = facades.has(f_pos + Vector2i(-1, 0))
		var left_floor = all_floors.has(f_pos + Vector2i(-1, 0))
		if not left_facade and not left_floor:
			var tl_corner = f_pos + Vector2i(-1, -1)
			if not all_floors.has(tl_corner) and not facades.has(tl_corner):
				roof_corners_tl[tl_corner] = true

		var right_facade = facades.has(f_pos + Vector2i(1, 0))
		var right_floor = all_floors.has(f_pos + Vector2i(1, 0))
		if not right_facade and not right_floor:
			var tr_corner = f_pos + Vector2i(1, -1)
			if not all_floors.has(tr_corner) and not facades.has(tr_corner):
				roof_corners_tr[tr_corner] = true

	var south_walls: Dictionary = {}
	for f in all_floors.keys():
		var south_cell = f + Vector2i(0, 1)
		if not all_floors.has(south_cell) and not facades.has(south_cell) and not roof_flats.has(south_cell):
			south_walls[south_cell] = true

	var left_walls: Dictionary = {}
	var right_walls: Dictionary = {}

	for f in all_floors.keys():
		var w_cell = f + Vector2i(-1, 0)
		if not all_floors.has(w_cell) and not facades.has(w_cell) and not roof_flats.has(w_cell) and not roof_corners_tl.has(w_cell) and not roof_corners_tr.has(w_cell):
			left_walls[w_cell] = true

		var e_cell = f + Vector2i(1, 0)
		if not all_floors.has(e_cell) and not facades.has(e_cell) and not roof_flats.has(e_cell) and not roof_corners_tl.has(e_cell) and not roof_corners_tr.has(e_cell):
			right_walls[e_cell] = true

	for f_pos in facades.keys():
		var left_edge = f_pos + Vector2i(-1, 0)
		if not all_floors.has(left_edge) and not facades.has(left_edge):
			left_walls[left_edge] = true

		var right_edge = f_pos + Vector2i(1, 0)
		if not all_floors.has(right_edge) and not facades.has(right_edge):
			right_walls[right_edge] = true

	for pos in facades.keys():
		var front_tile = base_wall_front_tile
		if not variation_wall_front_tiles.is_empty() and randf() < wall_variation_chance:
			front_tile = variation_wall_front_tiles.pick_random()
		tilemap_layer.set_cell(pos, source_id, front_tile)

	for pos in roof_flats.keys():
		tilemap_layer.set_cell(pos, source_id, wall_roof_top_outline)

	for pos in roof_corners_tl.keys():
		tilemap_layer.set_cell(pos, source_id, wall_corner_top_left)

	for pos in roof_corners_tr.keys():
		tilemap_layer.set_cell(pos, source_id, wall_corner_top_right)

	for pos in south_walls.keys():
		var has_left_sw = south_walls.has(pos + Vector2i(-1, 0))
		var has_right_sw = south_walls.has(pos + Vector2i(1, 0))

		if not has_left_sw and has_right_sw:
			tilemap_layer.set_cell(pos, source_id, wall_corner_down_left)
		elif has_left_sw and not has_right_sw:
			tilemap_layer.set_cell(pos, source_id, wall_corner_down_right)
		else:
			tilemap_layer.set_cell(pos, source_id, wall_bottom_tile)

	for pos in left_walls.keys():
		if not facades.has(pos) and not roof_flats.has(pos) and not roof_corners_tl.has(pos) and not south_walls.has(pos):
			tilemap_layer.set_cell(pos, source_id, wall_left_tile)

	for pos in right_walls.keys():
		if not facades.has(pos) and not roof_flats.has(pos) and not roof_corners_tr.has(pos) and not south_walls.has(pos):
			tilemap_layer.set_cell(pos, source_id, wall_right_tile)

func _spawn_ship_piece(info: RefCounted) -> void:
	if ship_piece_spawner == null or info.rooms.size() < 2:
		return
	var spawn_room := _find_spawn_room(info)
	var candidates: Array = []
	for room in info.rooms:
		if room != spawn_room:
			candidates.append(room)
	if not candidates.is_empty():
		ship_piece_spawner.spawn_piece_in_room(candidates.pick_random(), tilemap_layer)

func _spawn_ammo(info: RefCounted) -> void:
	if ammo_spawner == null:
		return
	var spawn_room := _find_spawn_room(info)
	var skip: Array = [spawn_room] if spawn_room != null else []
	ammo_spawner.spawn_in_rooms(info.rooms, tilemap_layer, skip)

## Instancia las pantallas de Victoria y Muerte (CanvasLayer)
func _setup_end_screens() -> void:
	if victory_screen_scene == null and ResourceLoader.exists("res://modules/ui/victory_screen.tscn"):
		victory_screen_scene = load("res://modules/ui/victory_screen.tscn")
	if death_screen_scene == null and ResourceLoader.exists("res://modules/ui/death_screen.tscn"):
		death_screen_scene = load("res://modules/ui/death_screen.tscn")

	if victory_screen_scene:
		victory_screen_instance = victory_screen_scene.instantiate() as VictoryScreen
		if victory_screen_instance:
			add_child(victory_screen_instance)
		else:
			push_warning("DungeonBuilder: 'victory_screen_scene' no tiene script VictoryScreen en un nodo CanvasLayer.")

	if death_screen_scene:
		death_screen_instance = death_screen_scene.instantiate() as DeathScreen
		if death_screen_instance:
			add_child(death_screen_instance)
		else:
			push_warning("DungeonBuilder: 'death_screen_scene' no tiene script DeathScreen en un nodo CanvasLayer.")

## Crea el detector de extracción en la sala donde spawneó el jugador
func _setup_spawn_victory_trigger(info: RefCounted) -> void:
	var spawn_room := _find_spawn_room(info)
	if spawn_room == null:
		return

	spawn_victory_trigger = Area2D.new()
	spawn_victory_trigger.name = "SpawnVictoryTrigger"

	var shape := CollisionShape2D.new()
	var rect_shape := RectangleShape2D.new()
	var tile_size := Vector2(tilemap_layer.tile_set.tile_size) if tilemap_layer.tile_set else Vector2(16, 16)
	var inner_size := Vector2(spawn_room.bounds.size - Vector2i(2, 2))

	rect_shape.size = inner_size * tile_size
	shape.shape = rect_shape

	var center_tile := spawn_room.get_center() if spawn_room.has_method("get_center") else (spawn_room.bounds.position + spawn_room.bounds.size / 2)
	spawn_victory_trigger.position = tilemap_layer.map_to_local(center_tile)

	spawn_victory_trigger.add_child(shape)
	tilemap_layer.add_child(spawn_victory_trigger)
	spawn_victory_trigger.body_entered.connect(_on_spawn_room_entered)

func _on_player_piece_collected() -> void:
	print("Señal recibida en DungeonBuilder: el jugador ya tiene la pieza.")

func _on_spawn_room_entered(body: Node2D) -> void:
	if partida_terminada or not body.is_in_group("player"):
		return

	if body.get("has_ship_piece") == true:
		partida_terminada = true
		if victory_screen_instance:
			victory_screen_instance.mostrar()
	else:
		print("Regresaste a la sala de Spawn, pero aún no recoges la pieza de la nave.")

func _on_player_died() -> void:
	if partida_terminada:
		return
	partida_terminada = true
	if death_screen_instance:
		death_screen_instance.mostrar()
