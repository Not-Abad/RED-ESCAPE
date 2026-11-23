# ammo_pickup.gd
# Cargador recolectable. Al tocarlo el jugador (grupo "player") recupera munición,
# marca la recogida para la condición de victoria, emite ammo_collected y se elimina.
class_name AmmoPickup
extends Area2D

## Se emite una sola vez, justo antes de eliminarse. Trae la munición entregada.
signal ammo_collected(amount: int)

## Balas que recupera el jugador al recogerlo.
@export var ammo_amount: int = 10
## Si es false, el cargador se queda en el suelo mientras el jugador tenga la munición llena.
@export var collect_when_full: bool = false

var _collected: bool = false

func _ready() -> void:
	add_to_group("ammo_pickup")
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)

func _physics_process(_delta: float) -> void:
	# Si el jugador ya estaba encima con la munición llena y luego dispara,
	# se recoge sin tener que salir y volver a entrar.
	if _collected or collect_when_full:
		return
	for body in get_overlapping_bodies():
		if body.is_in_group("player") and _try_collect(body):
			return

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		_try_collect(body)

func _try_collect(player: Node2D) -> bool:
	if _collected:
		return false
	if not collect_when_full and "current_ammo" in player and "max_ammo" in player \
			and player.current_ammo >= player.max_ammo:
		return false
	if not player.has_method("add_ammo"):
		return false

	_collected = true
	player.add_ammo(ammo_amount)

	# Registrar recogida en el jugador para habilitar la victoria al volver al spawn
	if player.has_method("recoger_ammo"):
		player.recoger_ammo()
	elif "has_ammo_pickup" in player:
		player.has_ammo_pickup = true

	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	ammo_collected.emit(ammo_amount)
	queue_free()
	return true
