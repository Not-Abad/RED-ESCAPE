extends CanvasLayer

# Nodos con nombre único (marcados con % en hud.tscn): no dependen de dónde estén en el árbol.
@onready var barra_vida: ProgressBar = %BarraVida
@onready var texto_vida: Label = %TextoVida
@onready var barra_municion: ProgressBar = %BarraMunicion
@onready var texto_municion: Label = %TextoMunicion

func conectar_jugador(jugador: Node) -> void:
	if jugador == null:
		return

	# Leer los valores actuales para no perder el estado inicial
	_actualizar_vida(jugador.current_health, jugador.max_health)
	_actualizar_municion(jugador.current_ammo, jugador.max_ammo)

	# Escuchar cambios futuros de vida y munición
	if not jugador.health_changed.is_connected(_actualizar_vida):
		jugador.health_changed.connect(_actualizar_vida)
	if not jugador.ammo_changed.is_connected(_actualizar_municion):
		jugador.ammo_changed.connect(_actualizar_municion)

func _actualizar_vida(actual: int, maximo: int) -> void:
	barra_vida.max_value = maximo
	barra_vida.value = actual
	texto_vida.text = "%d / %d" % [actual, maximo]

func _actualizar_municion(actual: int, maximo: int) -> void:
	barra_municion.max_value = maximo
	barra_municion.value = actual
	texto_municion.text = "%d / %d" % [actual, maximo]
