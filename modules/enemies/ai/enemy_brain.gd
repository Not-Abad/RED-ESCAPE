class_name EnemyBrain
extends RefCounted
## Máquina de Estados Finitos (FSM) del agente enemigo.
## Delega cálculo vectorial a EnemySteering y coordinación (flanqueo, A*, turnos) a HordeManager.

enum State { IDLE, CHASE, ATTACK }

const DETECTION_RADIUS: float = 500.0   ## Alcance de detección directa (px)
const LOSE_RADIUS: float = 950.0        ## Distancia para perder de vista al jugador (px)
const LOSE_TIME: float = 3.0            ## Tiempo fuera de rango para volver a IDLE (s)
const THINK_INTERVAL: float = 0.2       ## Intervalo de chequeo en reposo (s)
const ATTACK_TIMEOUT: float = 4.0       ## Seguridad para liberar turno si se atasca (s)

signal state_changed(old_state: State, new_state: State)

var enemy: CharacterBody2D
var horde: HordeManager
var state: State = State.IDLE

var _think_timer: float = 0.0
var _lost_timer: float = 0.0
var _attack_timer: float = 0.0
var _last_heading: Vector2 = Vector2.RIGHT


func _init(owner_enemy: CharacterBody2D) -> void:
	enemy = owner_enemy
	horde = HordeManager.get_instance(owner_enemy)
	horde.register(self)


## Actualiza la FSM en cada frame de física y devuelve la velocidad resultante.
func update(delta: float) -> Vector2:
	var player: Node2D = enemy.get("player") as Node2D
	if not is_instance_valid(player):
		return Vector2.ZERO

	match state:
		State.IDLE:
			_update_idle(delta, player)
			return Vector2.ZERO
		State.CHASE:
			return _update_chase(delta, player)
		State.ATTACK:
			_attack_timer += delta
			if _attack_timer > ATTACK_TIMEOUT:
				finish_attack()
	return Vector2.ZERO


func wake_up() -> void:
	if state == State.IDLE:
		_change_state(State.CHASE)


func request_attack() -> bool:
	if state == State.ATTACK:
		return true
	if state == State.IDLE:
		return false
	if horde.request_attack(self):
		_change_state(State.ATTACK)
		return true
	return false


func finish_attack() -> void:
	horde.release_attack(self)
	if state == State.ATTACK:
		_change_state(State.CHASE)


func notify_dead() -> void:
	horde.unregister(self)


func state_name() -> String:
	if state == State.CHASE and horde.is_yielding(self):
		return "CHASE (ESPERA)"
	return State.keys()[state]


func state_color() -> Color:
	match state:
		State.IDLE:
			return Color(0.6, 0.6, 0.6)
		State.CHASE:
			return Color(1.0, 0.55, 0.15) if horde.is_yielding(self) else Color(1.0, 0.8, 0.2)
	return Color(1.0, 0.25, 0.25)


func _update_idle(delta: float, player: Node2D) -> void:
	_think_timer -= delta
	if _think_timer > 0.0:
		return
	_think_timer = THINK_INTERVAL

	if has_line_of_sight_to(player):
		_change_state(State.CHASE)
		horde.alert(self)


func _update_chase(delta: float, player: Node2D) -> Vector2:
	if enemy.global_position.distance_to(player.global_position) > LOSE_RADIUS:
		_lost_timer += delta
		if _lost_timer >= LOSE_TIME:
			_lost_timer = 0.0
			horde.clear_navigation_state(self)
			_change_state(State.IDLE)
			return Vector2.ZERO
	else:
		_lost_timer = 0.0

	var slot_target: Vector2 = horde.get_slot_position(self, player.global_position)
	var move_target: Vector2 = slot_target
	var following_astar: bool = false

	# Si no hay línea de visión directa al jugador o al hueco, navega por pasillos con A*
	var can_see_player: bool = _raycast_clear(enemy.global_position, player.global_position, player)
	var can_see_slot: bool = _raycast_clear(enemy.global_position, slot_target, player)

	if horde.has_navigation() and (not can_see_player or not can_see_slot):
		move_target = horde.get_next_waypoint(self, enemy.global_position, slot_target)
		following_astar = true
	else:
		horde.clear_navigation_state(self)

	var seek: Vector2 = EnemySteering.seek_arrive(enemy.global_position, move_target, not following_astar)
	var heading: Vector2 = seek if not seek.is_zero_approx() else _last_heading
	var in_corridor: bool = horde.is_in_corridor(self)
	var speed_scale: float = 1.0

	# Negociación de cupo y paso 1 en 1 en pasillos
	var turn: Dictionary = horde.evaluate_corridor_turn(self, heading, player.global_position)
	var leader: EnemyBrain = turn["leader"]
	var hold_in_room: bool = bool(turn["hold_in_room"])
	var entry_pos: Vector2 = turn["entry"]

	if hold_in_room and entry_pos != Vector2.INF:
		var dist_to_entry: float = enemy.global_position.distance_to(entry_pos)
		if dist_to_entry <= HordeTrafficControl.STAGING_DISTANCE:
			# Mantiene distancia de contención en la sala sin obstruir la puerta
			var push_back: Vector2 = EnemySteering.separation(self, horde.brains, false, heading)
			if push_back.length() < 0.25:
				return Vector2.ZERO
			seek = Vector2.ZERO
			speed_scale = 0.45
		else:
			var stage_point: Vector2 = horde.clamp_to_walkable(
				entry_pos - heading.normalized() * HordeTrafficControl.STAGING_DISTANCE
			)
			seek = EnemySteering.seek_arrive(enemy.global_position, stage_point, true)
	elif leader != null and is_instance_valid(leader.enemy):
		var dist_to_leader: float = enemy.global_position.distance_to(leader.enemy.global_position)
		if dist_to_leader <= HordeTrafficControl.STOP_SPACING:
			return Vector2.ZERO
		if dist_to_leader < HordeTrafficControl.FOLLOW_SPACING:
			speed_scale = clampf(
				(dist_to_leader - HordeTrafficControl.STOP_SPACING)
				/ (HordeTrafficControl.FOLLOW_SPACING - HordeTrafficControl.STOP_SPACING),
				0.2,
				1.0
			)
		var follow_point: Vector2 = horde.clamp_to_walkable(
			leader.enemy.global_position - heading.normalized() * HordeTrafficControl.STOP_SPACING
		)
		seek = EnemySteering.seek_arrive(enemy.global_position, follow_point, true)

	var steer: Vector2 = (
		seek * EnemySteering.SEEK_WEIGHT
		+ EnemySteering.separation(self, horde.brains, in_corridor and not hold_in_room, heading) * EnemySteering.SEPARATION_WEIGHT
		+ EnemySteering.wall_avoidance(enemy, heading) * EnemySteering.WALL_AVOID_WEIGHT
	)

	if not steer.is_zero_approx():
		_last_heading = steer.normalized()

	var speed: float = float(enemy.get("speed")) * speed_scale
	return steer.limit_length(1.0) * speed


func has_line_of_sight_to(player: Node2D) -> bool:
	if not is_instance_valid(player):
		return false
	if enemy.global_position.distance_to(player.global_position) > DETECTION_RADIUS:
		return false
	return _raycast_clear(enemy.global_position, player.global_position, player)


func _raycast_clear(from_pos: Vector2, to_pos: Vector2, player: Node2D = null) -> bool:
	var space: PhysicsDirectSpaceState2D = enemy.get_world_2d().direct_space_state
	var query := PhysicsRayQueryParameters2D.create(from_pos, to_pos, 1)
	var excluded: Array[RID] = [enemy.get_rid()]
	if is_instance_valid(player) and player is CollisionObject2D:
		excluded.append((player as CollisionObject2D).get_rid())
	query.exclude = excluded
	return space.intersect_ray(query).is_empty()


func _change_state(new_state: State) -> void:
	if new_state == state:
		return
	var old_state: State = state
	state = new_state
	_attack_timer = 0.0
	state_changed.emit(old_state, new_state)
