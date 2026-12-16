class_name HordeTrafficControl
extends RefCounted
## Arbitra el paso en fila india (1 en 1) y limita cuántos enemigos entran a un pasillo:
##   1. Cupo de pasillo (MAX_CORRIDOR_RUNNERS): evita embudos de 8-10 enemigos en una puerta.
##   2. Misma ruta y línea de visión: nunca cede el paso a un aliado separado por muros.
##   3. Prioridad en dos fases: más cercano a la entrada afuera; menor recorrido A* adentro.

const MAX_CORRIDOR_RUNNERS: int = 2      ## Máximo de enemigos cruzando el mismo pasillo a la vez
const STAGING_DISTANCE: float = 135.0    ## Distancia de espera fuera de la boca del pasillo (px)
const QUEUE_CHECK_RADIUS: float = 95.0   ## Radio para detectar al compañero inmediato delante (px)
const STOP_SPACING: float = 42.0         ## Distancia mínima de parada detrás del compañero (px)
const FOLLOW_SPACING: float = 68.0       ## Distancia de seguimiento suave en fila india (px)
const FORWARD_CONE_DOT: float = 0.30     ## Cono frontal (~72°): nunca cede el paso a alguien atrás
const TIE_MARGIN_PX: float = 8.0         ## Margen de desempate si van hombro con hombro (px)
const SAME_ENTRY_RADIUS: float = 56.0    ## Tolerancia para considerar la misma entrada de pasillo (px)

var _yielding_to: Dictionary = {}        # EnemyBrain -> EnemyBrain (compañero inmediato delante)
var _holding_rooms: Dictionary = {}      # EnemyBrain -> bool (esperando turno en la sala)


func erase(brain: EnemyBrain) -> void:
	_yielding_to.erase(brain)
	_holding_rooms.erase(brain)
	for waiter in _yielding_to.keys():
		if _yielding_to[waiter] == brain:
			_yielding_to.erase(waiter)


func clear_yield(brain: EnemyBrain) -> void:
	_yielding_to.erase(brain)
	_holding_rooms.erase(brain)


func is_yielding(brain: EnemyBrain) -> bool:
	if _holding_rooms.get(brain, false):
		return true
	return _yielding_to.has(brain) and is_instance_valid(_yielding_to[brain].enemy)


func get_yield_map() -> Dictionary:
	return _yielding_to


## Evalúa si self_brain debe esperar en sala por cupo de pasillo o seguir a un líder en fila.
## Devuelve { "leader": EnemyBrain, "hold_in_room": bool, "entry": Vector2 }.
func evaluate_corridor_turn(
	self_brain: EnemyBrain,
	brains: Array[EnemyBrain],
	move_dir: Vector2,
	traffic_info: Dictionary
) -> Dictionary:
	var result := {"leader": null, "hold_in_room": false, "entry": Vector2.INF}
	if move_dir.is_zero_approx() or not traffic_info.has(self_brain):
		clear_yield(self_brain)
		return result

	var fwd: Vector2 = move_dir.normalized()
	var self_pos: Vector2 = self_brain.enemy.global_position
	var self_id: int = self_brain.enemy.get_instance_id()
	var self_data: Dictionary = traffic_info[self_brain]
	var self_inside: bool = bool(self_data["inside"])
	var self_entry: Vector2 = self_data["entry"]
	result["entry"] = self_entry

	var ahead_same_entry: int = 0
	var best_leader: EnemyBrain = null
	var best_dist: float = INF

	for other in brains:
		if other == self_brain or other.state == EnemyBrain.State.IDLE:
			continue
		if not is_instance_valid(other.enemy) or not traffic_info.has(other):
			continue

		var other_data: Dictionary = traffic_info[other]
		var other_inside: bool = bool(other_data["inside"])
		var other_entry: Vector2 = other_data["entry"]
		var other_pos: Vector2 = other.enemy.global_position

		# Verifica si ambos usan el mismo pasillo o entrada
		var same_corridor: bool = (self_inside and other_inside and self_pos.distance_to(other_pos) <= 180.0) \
			or (self_entry != Vector2.INF and other_entry != Vector2.INF and self_entry.distance_to(other_entry) <= SAME_ENTRY_RADIUS)

		if not same_corridor:
			continue

		var dist: float = self_pos.distance_to(other_pos)
		var ahead_dot: float = 1.0 if dist < 0.001 else fwd.dot((other_pos - self_pos) / dist)
		var has_prio: bool = _has_priority(
			self_pos, self_id, self_inside, self_data,
			other_pos, other.enemy.get_instance_id(), other_inside, other_data, ahead_dot
		)

		if has_prio:
			ahead_same_entry += 1

		# Para seguir en fila inmediata: debe estar dentro del radio, en cono frontal y SIN muro de por medio
		if dist <= QUEUE_CHECK_RADIUS and dist > 0.001 and ahead_dot >= FORWARD_CONE_DOT and has_prio:
			if _has_clear_sight(self_brain.enemy, other.enemy) and dist < best_dist:
				best_dist = dist
				best_leader = other

	# Si el enemigo sigue en la sala y ya hay MAX_CORRIDOR_RUNNERS delante para esa entrada, espera atrás
	if not self_inside and self_entry != Vector2.INF and ahead_same_entry >= MAX_CORRIDOR_RUNNERS:
		_holding_rooms[self_brain] = true
		_yielding_to.erase(self_brain)
		result["hold_in_room"] = true
		return result

	_holding_rooms.erase(self_brain)
	if best_leader != null:
		_yielding_to[self_brain] = best_leader
	else:
		_yielding_to.erase(self_brain)

	result["leader"] = best_leader
	return result


func _has_clear_sight(from_enemy: CharacterBody2D, to_enemy: CharacterBody2D) -> bool:
	var space: PhysicsDirectSpaceState2D = from_enemy.get_world_2d().direct_space_state
	var query := PhysicsRayQueryParameters2D.create(from_enemy.global_position, to_enemy.global_position, 1)
	query.exclude = [from_enemy.get_rid(), to_enemy.get_rid()]
	return space.intersect_ray(query).is_empty()


func _has_priority(
	self_pos: Vector2,
	self_id: int,
	self_inside: bool,
	self_data: Dictionary,
	other_pos: Vector2,
	other_id: int,
	other_inside: bool,
	other_data: Dictionary,
	ahead_dot: float
) -> bool:
	# 1. Quien ya está dentro del pasillo siempre pasa antes que quien sigue afuera en la sala
	if other_inside != self_inside:
		return other_inside

	# 2. Ambos fuera: gana quien esté más cerca de la entrada del pasillo (nunca línea recta a través de muros)
	if not self_inside:
		var self_entry: Vector2 = self_data["entry"]
		var other_entry: Vector2 = other_data["entry"]
		if self_entry != Vector2.INF and other_entry != Vector2.INF:
			var self_to_entry: float = self_pos.distance_to(self_entry)
			var other_to_entry: float = other_pos.distance_to(other_entry)
			if absf(other_to_entry - self_to_entry) > TIE_MARGIN_PX:
				return other_to_entry < self_to_entry
			return ahead_dot > 0.65 or other_id < self_id

	# 3. Ambos dentro del pasillo: gana quien tenga menor distancia A* restante hacia el jugador
	var self_rem: float = float(self_data["rem_dist"])
	var other_rem: float = float(other_data["rem_dist"])
	if absf(other_rem - self_rem) > TIE_MARGIN_PX:
		return other_rem < self_rem
	return ahead_dot > 0.65 or other_id < self_id
