class_name HordeNavigation
extends RefCounted
## Navegación global sobre rejilla (AStarGrid2D) para rodear paredes entre salas y pasillos.

var _astar: AStarGrid2D = AStarGrid2D.new()
var _tilemap: TileMapLayer = null
var _ready: bool = false


## Construye la rejilla A* a partir de las celdas transitables de salas y pasillos.
func setup(layer: TileMapLayer, walkable_cells: Dictionary) -> void:
	if not is_instance_valid(layer) or walkable_cells.is_empty():
		_ready = false
		return

	_tilemap = layer
	var bounds: Rect2i = _compute_bounds(walkable_cells)

	_astar = AStarGrid2D.new()
	_astar.region = bounds
	_astar.cell_size = Vector2i(16, 16)
	# Solo permite diagonales si no rozan esquinas de muros
	_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_astar.update()

	# Todo inicia sólido (pared); se habilitan únicamente los suelos y pasillos
	_astar.fill_solid_region(bounds, true)
	for cell: Vector2i in walkable_cells.keys():
		if bounds.has_point(cell):
			_astar.set_point_solid(cell, false)

	_ready = true


func is_ready() -> bool:
	return _ready and is_instance_valid(_tilemap)


## Ajusta cualquier punto global (ej. flanqueo) a la celda transitable más cercana.
func clamp_to_walkable(world_pos: Vector2) -> Vector2:
	if not is_ready():
		return world_pos
	var cell: Vector2i = world_to_cell(world_pos)
	var valid_cell: Vector2i = _nearest_walkable_cell(cell)
	if valid_cell == cell:
		return world_pos
	return cell_to_world(valid_cell)


## Devuelve la ruta completa en coordenadas globales desde from_world hasta target_world.
func compute_world_path(from_world: Vector2, target_world: Vector2) -> PackedVector2Array:
	var path := PackedVector2Array()
	if not is_ready():
		return path

	var start_cell: Vector2i = _nearest_walkable_cell(world_to_cell(from_world))
	var end_cell: Vector2i = _nearest_walkable_cell(world_to_cell(target_world))

	if not _astar.region.has_point(start_cell) or not _astar.region.has_point(end_cell):
		return path

	var id_path: Array[Vector2i] = _astar.get_id_path(start_cell, end_cell)
	for cell: Vector2i in id_path:
		path.append(cell_to_world(cell))
	return path


## Devuelve true si la posición global ya está dentro de un pasillo estrecho o puerta.
func is_world_in_bottleneck(world_pos: Vector2) -> bool:
	if not is_ready():
		return false
	return is_bottleneck_cell(world_to_cell(world_pos))


## Indica si el enemigo está dentro de un pasillo estrecho o acercándose (<= 5 celdas / ~240 px).
func is_in_or_approaching_bottleneck(world_pos: Vector2, world_path: PackedVector2Array) -> bool:
	if not is_ready():
		return false
	if is_bottleneck_cell(world_to_cell(world_pos)):
		return true
	var limit: int = mini(world_path.size(), 5)
	for i in range(limit):
		if is_bottleneck_cell(world_to_cell(world_path[i])):
			return true
	return false


## Devuelve la posición global de la entrada al pasillo (primer tile estrecho en la ruta A*).
func find_corridor_entry(world_path: PackedVector2Array) -> Vector2:
	if not is_ready():
		return Vector2.INF
	for wp: Vector2 in world_path:
		if is_bottleneck_cell(world_to_cell(wp)):
			return wp
	return Vector2.INF


## Mide la longitud real recorriendo los waypoints A* (nunca en línea recta sobre muros).
func measure_path_distance(origin: Vector2, world_path: PackedVector2Array, fallback: Vector2) -> float:
	if world_path.size() <= 1:
		return origin.distance_to(fallback)
	var total: float = origin.distance_to(world_path[1])
	for i in range(1, world_path.size() - 1):
		total += world_path[i].distance_to(world_path[i + 1])
	return total


## Detecta pasillos estrechos (1 o 2 tiles de ancho) y marcos de puerta.
func is_bottleneck_cell(cell: Vector2i) -> bool:
	if _is_solid(cell):
		return false
	var h_pinch: bool = (_is_solid(cell + Vector2i(-1, 0)) or _is_solid(cell + Vector2i(1, 0))) \
		and (_is_solid(cell + Vector2i(-1, 0)) or _is_solid(cell + Vector2i(-2, 0))) \
		and (_is_solid(cell + Vector2i(1, 0)) or _is_solid(cell + Vector2i(2, 0)))
	var v_pinch: bool = (_is_solid(cell + Vector2i(0, -1)) or _is_solid(cell + Vector2i(0, 1))) \
		and (_is_solid(cell + Vector2i(0, -1)) or _is_solid(cell + Vector2i(0, -2))) \
		and (_is_solid(cell + Vector2i(0, 1)) or _is_solid(cell + Vector2i(0, 2)))
	return h_pinch or v_pinch


func is_walkable_world(world_pos: Vector2) -> bool:
	if not is_ready():
		return true
	var cell: Vector2i = world_to_cell(world_pos)
	return not _is_solid(cell)


func world_to_cell(world_pos: Vector2) -> Vector2i:
	return _tilemap.local_to_map(_tilemap.to_local(world_pos))


func cell_to_world(cell: Vector2i) -> Vector2:
	return _tilemap.to_global(_tilemap.map_to_local(cell))


func _is_solid(cell: Vector2i) -> bool:
	if not _astar.region.has_point(cell):
		return true
	return _astar.is_point_solid(cell)


func _compute_bounds(walkable_cells: Dictionary) -> Rect2i:
	var first: Vector2i = walkable_cells.keys()[0]
	var min_x: int = first.x
	var max_x: int = first.x
	var min_y: int = first.y
	var max_y: int = first.y

	for cell: Vector2i in walkable_cells.keys():
		min_x = mini(min_x, cell.x)
		max_x = maxi(max_x, cell.x)
		min_y = mini(min_y, cell.y)
		max_y = maxi(max_y, cell.y)

	return Rect2i(min_x - 1, min_y - 1, (max_x - min_x) + 3, (max_y - min_y) + 3)


func _nearest_walkable_cell(cell: Vector2i) -> Vector2i:
	if not _is_solid(cell):
		return cell
	for radius in range(1, 5):
		for dx in range(-radius, radius + 1):
			for dy in range(-radius, radius + 1):
				var candidate := cell + Vector2i(dx, dy)
				if not _is_solid(candidate):
					return candidate
	return cell
