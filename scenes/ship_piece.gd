# ship_piece.gd
class_name ShipPiece
extends Area2D

signal piece_collected

@export var piece_textures: Array[Texture2D] = []
@export var variant_index: int = -1

@onready var sprite: Sprite2D = get_node_or_null("Sprite2D") as Sprite2D

var _collected: bool = false

func _ready() -> void:
	add_to_group("ship_piece")
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	_apply_variant()

func _physics_process(_delta: float) -> void:
	if _collected:
		return
	for body in get_overlapping_bodies():
		if body.is_in_group("player"):
			_collect(body)
			return

func set_variant(index: int) -> void:
	variant_index = index
	_apply_variant()

func _apply_variant() -> void:
	if sprite == null:
		sprite = get_node_or_null("Sprite2D") as Sprite2D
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
	_collect(body)

func _collect(player: Node2D) -> void:
	if _collected:
		return
	_collected = true

	# Notificar a Character para que guarde has_ship_piece y emita su señal
	if player.has_method("recoger_pieza"):
		player.recoger_pieza()
	elif "has_ship_piece" in player:
		player.has_ship_piece = true
	else:
		player.set_meta("has_ship_piece", true)

	remove_from_group("ship_piece")
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)

	piece_collected.emit()
	queue_free()
