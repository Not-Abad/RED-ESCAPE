class_name HordeFlanking
extends RefCounted
## Calcula posiciones tácticas de flanqueo alrededor del jugador sobre suelo transitable.

var _slots: Dictionary = {} # EnemyBrain -> Vector2


func clear() -> void:
	_slots.clear()


func erase(brain: EnemyBrain) -> void:
	_slots.erase(brain)


func get_slot(brain: EnemyBrain, fallback: Vector2) -> Vector2:
	return _slots.get(brain, fallback)


func get_all_slots() -> Dictionary:
	return _slots


## Reparte a los enemigos activos en un arco alrededor del jugador sin cruzar trayectorias.
func recalculate(brains: Array[EnemyBrain], player_pos: Vector2, orbit_radius: float, nav: HordeNavigation) -> void:
	_slots.clear()

	var active: Array[EnemyBrain] = []
	for brain in brains:
		if brain.state != EnemyBrain.State.IDLE and is_instance_valid(brain.enemy):
			active.append(brain)

	var count: int = active.size()
	if count == 0:
		return

	# Si el jugador está dentro de un pasillo de 1 tile, no intenta rodearlo por detrás
	if nav != null and nav.is_ready() and nav.is_world_in_bottleneck(player_pos):
		var safe_player: Vector2 = nav.clamp_to_walkable(player_pos)
		for brain in active:
			_slots[brain] = safe_player
		return

	# Ángulo promedio desde el cual se aproxima la horda
	var sum_x: float = 0.0
	var sum_y: float = 0.0
	for brain in active:
		var a: float = (brain.enemy.global_position - player_pos).angle()
		sum_x += cos(a)
		sum_y += sin(a)
	var base_angle: float = atan2(sum_y, sum_x)

	# Ordenar agentes por ángulo relativo para evitar que sus rutas se crucen
	var ordered: Array[Dictionary] = []
	for brain in active:
		var rel: float = wrapf((brain.enemy.global_position - player_pos).angle() - base_angle, -PI, PI)
		ordered.append({"brain": brain, "rel": rel})
	ordered.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["rel"] < b["rel"])

	# Asignar huecos equiespaciados y garantizar que caigan dentro de suelo transitable
	for k in range(count):
		var angle: float = base_angle - PI + (k + 0.5) * TAU / float(count)
		var dir: Vector2 = Vector2.from_angle(angle)
		var chosen: Vector2 = player_pos + dir * orbit_radius

		if nav != null and nav.is_ready():
			var found_inside: bool = false
			for factor: float in [1.0, 0.7, 0.45]:
				var candidate: Vector2 = player_pos + dir * (orbit_radius * factor)
				if nav.is_walkable_world(candidate):
					chosen = candidate
					found_inside = true
					break
			if not found_inside:
				chosen = nav.clamp_to_walkable(chosen)

		_slots[ordered[k]["brain"]] = chosen
