class_name EnemySteering
extends RefCounted
## Comportamientos de dirección (Steering Behaviors): Seek/Arrive, Separation y WallAvoid.

const SEPARATION_RADIUS: float = 80.0   ## Distancia mínima entre aliados en sala abierta (px)
const CORRIDOR_SEP_RADIUS: float = 54.0 ## Distancia mínima en fila india dentro de pasillos (px)
const SLOW_RADIUS: float = 60.0         ## Radio de frenado suave al llegar al destino (px)
const WALL_AVOID_RADIUS: float = 34.0   ## Alcance de sensores frontales contra paredes (px)

const SEEK_WEIGHT: float = 1.0
const SEPARATION_WEIGHT: float = 1.5
const WALL_AVOID_WEIGHT: float = 1.6


## Atracción hacia el objetivo con desaceleración suave solo en el destino final.
static func seek_arrive(origin: Vector2, target: Vector2, slow_down: bool) -> Vector2:
	var to_target: Vector2 = target - origin
	var dist: float = to_target.length()
	if dist <= 1.0:
		return Vector2.ZERO

	var desired: Vector2 = to_target / dist
	if slow_down and dist < SLOW_RADIUS:
		desired *= dist / SLOW_RADIUS
	return desired


## Fuerza de repulsión entre aliados. En pasillos reduce el empuje lateral para no tocar muros.
static func separation(
	self_brain: EnemyBrain,
	brains: Array[EnemyBrain],
	in_corridor: bool = false,
	forward: Vector2 = Vector2.ZERO
) -> Vector2:
	var origin: Vector2 = self_brain.enemy.global_position
	var radius: float = CORRIDOR_SEP_RADIUS if in_corridor else SEPARATION_RADIUS
	var push: Vector2 = Vector2.ZERO

	for other in brains:
		if other == self_brain or not is_instance_valid(other.enemy):
			continue
		var offset: Vector2 = origin - other.enemy.global_position
		var d: float = offset.length()
		if d < 0.001:
			push += Vector2.from_angle(randf() * TAU)
		elif d < radius:
			var force: Vector2 = (offset / d) * (1.0 - d / radius)
			# En pasillos mantiene distancia frontal/trasera pero anula empuje lateral a paredes
			if in_corridor and not forward.is_zero_approx():
				var fwd: Vector2 = forward.normalized()
				var along: Vector2 = fwd * force.dot(fwd)
				var lateral: Vector2 = force - along
				force = along + lateral * 0.15
			push += force

	return push


## Lanza 3 rayos cortos (0° y ±35°) para deslizarse junto a muros sin quedar trabado.
static func wall_avoidance(enemy: CharacterBody2D, forward: Vector2) -> Vector2:
	if forward.is_zero_approx():
		return Vector2.ZERO

	var space: PhysicsDirectSpaceState2D = enemy.get_world_2d().direct_space_state
	var origin: Vector2 = enemy.global_position
	var avoid: Vector2 = Vector2.ZERO
	var excluded: Array[RID] = [enemy.get_rid()]

	for angle: float in [0.0, deg_to_rad(35.0), deg_to_rad(-35.0)]:
		var dir: Vector2 = forward.normalized().rotated(angle)
		var query := PhysicsRayQueryParameters2D.create(origin, origin + dir * WALL_AVOID_RADIUS, 1)
		query.exclude = excluded
		var hit: Dictionary = space.intersect_ray(query)
		if not hit.is_empty():
			var dist: float = origin.distance_to(hit["position"])
			var strength: float = 1.0 - (dist / WALL_AVOID_RADIUS)
			avoid += (hit["normal"] as Vector2) * strength

	return avoid
