extends Node

func _unhandled_input(event: InputEvent) -> void:
	# Joypad Button 0 es la 'X' (Cruz) en PS4/DualShock
	if event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_X:
		_intentar_recoger()

func _intentar_recoger() -> void:
	var escena = get_tree().current_scene
	if escena == null:
		return

	# Busca cualquier nodo en la escena actual que tenga el método recoger_arma()
	for nodo in escena.find_children("*", "Node2D", true, false):
		if nodo.has_method("recoger_arma") and nodo.get("jugador_cerca") == true and not nodo.get("equipada"):
			nodo.recoger_arma()
			get_viewport().set_input_as_handled()
			break
