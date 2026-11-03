extends CharacterBody2D

@export var speed: float = 100.0
@export var health: int = 2  # Sistema de salud (2 impactos)

var player = null
var is_dead = false

@onready var sprite = $Sprite2D
@onready var animation_player = $AnimationPlayer


func _ready():
	player = get_tree().get_first_node_in_group("player")


func _physics_process(_delta):
	if is_dead or player == null:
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


# Función para recibir impactos desde la Hurtbox (Issue #13)
func take_damage(damage: int):
	if is_dead:
		return

	health -= damage
	print("Enemigo dañado. Vida restante: ", health)

	if health <= 0:
		die()
	else:
		if animation_player.has_animation("hurt"):
			animation_player.play("hurt")


func die():
	is_dead = true
	velocity = Vector2.ZERO
	
	# Desactivar colisiones al morir para que no sigan interactuando
	if has_node("CollisionShape2D"):
		$CollisionShape2D.set_deferred("disabled", true)
	if has_node("Hurtbox/CollisionShape2D"):
		$Hurtbox/CollisionShape2D.set_deferred("disabled", true)

	# Reproducir animación de muerte si existe y liberar memoria
	if animation_player.has_animation("die"):
		animation_player.play("die")
		await animation_player.animation_finished
	
	queue_free()
