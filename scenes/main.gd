extends Node

@onready var jugador: Node = $Character
@onready var hud: Node = $Character/Camera2D/HUD

func _ready() -> void:
	if hud and jugador and hud.has_method("conectar_jugador"):
		hud.conectar_jugador(jugador)
