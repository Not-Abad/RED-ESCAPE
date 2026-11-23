# ship_piece.gd
# Pieza recolectable de la nave. Al tocarla el jugador (grupo "player"):
#   1. activa has_ship_piece = true en el jugador,
#   2. emite la señal piece_collected,
#   3. se elimina de la escena (queue_free).
class_name ShipPiece
extends Area2D

## Se emite una sola vez, justo antes de que la pieza se elimine.
signal piece_collected

## Sprites posibles (hay 6 piezas distintas). Cada instancia usa uno.
@export var piece_textures: Array[Texture2D] = []
## Índice del sprite a usar. -1 = elegir uno al azar.
@export var variant_index: int = -1

@onready var sprite: Sprite2D = $Sprite2D

var _collected: bool = false

func _ready() -> void:
	add_to_group("ship_piece")
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	_apply_variant()

## Cambia el sprite de la pieza (índice dentro de piece_textures).
func set_variant(index: int) -> void:
	variant_index = index
	_apply_variant()

func _apply_variant() -> void:
	if sprite == null or piece_textures.is_empty():
		return
	var idx: int = variant_index
	if idx < 0 or idx >= piece_textures.size():
		idx = randi() % piece_textures.size()
		variant_index = idx
	sprite.texture = piece_textures[idx]

func _on_body_entered(body: Node2D) -> void:
	if _collected or not body.is_in_group("player"):
		return
	_collected = true

	# Estado en el jugador (si character.gd ya declara has_ship_piece se usa la variable;
	# si no, se guarda como metadato para no romper nada).
	if "has_ship_piece" in body:
		body.has_ship_piece = true
	else:
		body.set_meta("has_ship_piece", true)

	# Se apaga el detector para que no se dispare dos veces antes de liberarse.
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)

	piece_collected.emit()
	queue_free()
