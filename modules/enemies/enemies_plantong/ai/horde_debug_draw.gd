class_name HordeDebugDraw
extends RefCounted
## Renderiza la vista de depuración (tecla F3): estados, rutas A*, flanqueo y cesión de paso.

var enabled: bool = false
var _paths: Dictionary = {} # EnemyBrain -> PackedVector2Array


func toggle() -> bool:
	enabled = not enabled
	if not enabled:
		_paths.clear()
	return enabled


func set_path(brain: EnemyBrain, world_path: PackedVector2Array) -> void:
	if enabled and world_path.size() >= 2:
		_paths[brain] = world_path
	else:
		_paths.erase(brain)


func clear_path(brain: EnemyBrain) -> void:
	_paths.erase(brain)


func draw_overlay(canvas: Node2D, brains: Array[EnemyBrain], slots: Dictionary, yields: Dictionary = {}) -> void:
	if not enabled:
		return

	var font: Font = ThemeDB.fallback_font
	for brain in brains:
		if not is_instance_valid(brain.enemy):
			continue

		var pos: Vector2 = canvas.to_local(brain.enemy.global_position)
		var col: Color = brain.state_color()

		# Ruta A* en cian cuando el enemigo navega por pasillos/salas
		if _paths.has(brain):
			var raw: PackedVector2Array = _paths[brain]
			if raw.size() >= 2:
				var pts := PackedVector2Array()
				for wp: Vector2 in raw:
					pts.append(canvas.to_local(wp))
				canvas.draw_polyline(pts, Color(0.2, 0.95, 1.0, 0.85), 2.5)

		# Línea naranja hacia el compañero al que le está cediendo el turno de paso
		if yields.has(brain):
			var leader: EnemyBrain = yields[brain]
			if is_instance_valid(leader.enemy):
				var leader_pos: Vector2 = canvas.to_local(leader.enemy.global_position)
				canvas.draw_line(pos, leader_pos, Color(1.0, 0.45, 0.1, 0.95), 2.0)

		# Estado FSM y destino táctico de flanqueo
		canvas.draw_circle(pos, 8.0, col)
		canvas.draw_string(font, pos + Vector2(-24.0, -18.0), brain.state_name(), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, col)

		if slots.has(brain):
			var slot_pos: Vector2 = canvas.to_local(slots[brain])
			canvas.draw_line(pos, slot_pos, col, 1.0)
			canvas.draw_circle(slot_pos, 4.0, col)
