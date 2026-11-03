extends CharacterBody2D

@export var speed: float = 100.0

var player = null

@onready var sprite = $Sprite2D
@onready var animation_player = $AnimationPlayer


func _ready():
	player = get_tree().get_first_node_in_group("player")


func _physics_process(delta):
	if player == null:
		return

	var direction = global_position.direction_to(player.global_position)
	velocity = direction * speed

	# Orientar el sprite horizontalmente según hacia dónde se mueva el jugador
	if direction.x < 0:
		sprite.flip_h = true
	elif direction.x > 0:
		sprite.flip_h = false

	# Reproducir la animación de movimiento si existe
	if animation_player.has_animation("walk") and animation_player.current_animation != "walk":
		animation_player.play("walk")

	move_and_slide()
