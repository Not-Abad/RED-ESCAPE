class_name HordeManager
extends Node2D
## Coordinador central de horda (Blackboard).
## Orquesta registro, alarma, turnos de ataque y delega:
##   - Navegación A* (HordeNavigation)
##   - Flanqueo orbital (HordeFlanking)
##   - Paso 1 en 1 en pasillos (HordeTrafficControl)
##   - Depuración visual F3 (HordeDebugDraw)

@export var max_attackers: int = 2      ## Máximo de atacantes simultáneos
@export var orbit_radius: float = 85.0    ## Radio orbital alrededor del jugador (px)
@export var alert_radius: float = 210.0   ## Radio de alarma entre aliados cercanos (px)

const TOKEN_TIMEOUT_MS: int = 3000

static var _instance: HordeManager

var brains: Array[EnemyBrain] = []
var _attack_tokens: Dictionary = {}
var _active_paths: Dictionary = {}       # EnemyBrain -> PackedVector2Array
var _traffic_info: Dictionary = {}       # EnemyBrain -> { inside, entry, rem_dist }
var _cache_frame: int = -1

var _nav: HordeNavigation = HordeNavigation.new()
var _flanking: HordeFlanking = HordeFlanking.new()
var _traffic: HordeTrafficControl = HordeTrafficControl.new()
var _debug: HordeDebugDraw = HordeDebugDraw.new()


static func get_instance(from: Node) -> HordeManager:
	if is_instance_valid(_instance):
		return _instance
	_instance = HordeManager.new()
	_instance.name = "HordeManager"
	_instance.z_index = 100
	from.get_tree().current_scene.add_child.call_deferred(_instance)
	return _instance


func register(brain: EnemyBrain) -> void:
	if not brains.has(brain):
		brains.append(brain)


func unregister(brain: EnemyBrain) -> void:
	brains.erase(brain)
	_attack_tokens.erase(brain)
	_active_paths.erase(brain)
	_traffic_info.erase(brain)
	_flanking.erase(brain)
	_traffic.erase(brain)
	_debug.clear_path(brain)


# --- Delegación de navegación A* ----------------------------------------------

func setup_navigation(layer: TileMapLayer, walkable_cells: Dictionary) -> void:
	_nav.setup(layer, walkable_cells)


func has_navigation() -> bool:
	return _nav.is_ready()


func clamp_to_walkable(world_pos: Vector2) -> Vector2:
	return _nav.clamp_to_walkable(world_pos)


func get_next_waypoint(brain: EnemyBrain, from_world: Vector2, target_world: Vector2) -> Vector2:
	var world_path: PackedVector2Array = _nav.compute_world_path(from_world, target_world)
	_active_paths[brain] = world_path

	if world_path.size() <= 1:
		_debug.clear_path(brain)
		return target_world

	_debug.set_path(brain, world_path)
	if world_path.size() > 2 and from_world.distance_to(world_path[1]) < 24.0:
		return world_path[2]
	return world_path[1]


func clear_navigation_state(brain: EnemyBrain) -> void:
	_active_paths.erase(brain)
	_traffic_info.erase(brain)
	_traffic.clear_yield(brain)
	_debug.clear_path(brain)


# --- Delegación de tráfico en pasillos (1 en 1) -------------------------------

func is_in_corridor(brain: EnemyBrain) -> bool:
	if not _nav.is_ready() or not is_instance_valid(brain.enemy):
		return false
	var path: PackedVector2Array = _active_paths.get(brain, PackedVector2Array())
	return _nav.is_in_or_approaching_bottleneck(brain.enemy.global_position, path)


func evaluate_corridor_turn(brain: EnemyBrain, move_dir: Vector2, player_pos: Vector2) -> Dictionary:
	if not is_in_corridor(brain):
		_traffic_info.erase(brain)
		_traffic.clear_yield(brain)
		return {"leader": null, "hold_in_room": false, "entry": Vector2.INF}

	_update_traffic_metrics(brain, player_pos)
	return _traffic.evaluate_corridor_turn(brain, brains, move_dir, _traffic_info)


func is_yielding(brain: EnemyBrain) -> bool:
	return _traffic.is_yielding(brain)


func _update_traffic_metrics(brain: EnemyBrain, player_pos: Vector2) -> void:
	var pos: Vector2 = brain.enemy.global_position
	var path_to_player: PackedVector2Array = _nav.compute_world_path(pos, player_pos)
	_traffic_info[brain] = {
		"inside": _nav.is_world_in_bottleneck(pos),
		"entry": _nav.find_corridor_entry(path_to_player),
		"rem_dist": _nav.measure_path_distance(pos, path_to_player, player_pos)
	}


# --- Alarma y turnos de ataque ------------------------------------------------

func alert(source: EnemyBrain) -> void:
	for brain in brains:
		if brain == source or brain.state != EnemyBrain.State.IDLE:
			continue
		if not is_instance_valid(brain.enemy):
			continue
		if brain.enemy.global_position.distance_to(source.enemy.global_position) <= alert_radius:
			brain.wake_up()
			alert(brain)


func request_attack(brain: EnemyBrain) -> bool:
	_purge_expired_tokens()
	if _attack_tokens.has(brain):
		return true
	if _attack_tokens.size() >= max_attackers:
		return false
	_attack_tokens[brain] = Time.get_ticks_msec()
	return true


func release_attack(brain: EnemyBrain) -> void:
	_attack_tokens.erase(brain)


func _purge_expired_tokens() -> void:
	var now: int = Time.get_ticks_msec()
	for brain in _attack_tokens.keys():
		if now - int(_attack_tokens[brain]) > TOKEN_TIMEOUT_MS:
			_attack_tokens.erase(brain)


# --- Delegación de flanqueo ---------------------------------------------------

func get_slot_position(brain: EnemyBrain, player_pos: Vector2) -> Vector2:
	var frame: int = Engine.get_physics_frames()
	if frame != _cache_frame:
		_cache_frame = frame
		_flanking.recalculate(brains, player_pos, orbit_radius, _nav)
	return _flanking.get_slot(brain, player_pos)


# --- Delegación de depuración F3 ----------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F3:
		_debug.toggle()
		queue_redraw()


func _process(_delta: float) -> void:
	if _debug.enabled:
		queue_redraw()


func _draw() -> void:
	_debug.draw_overlay(self, brains, _flanking.get_all_slots(), _traffic.get_yield_map())
