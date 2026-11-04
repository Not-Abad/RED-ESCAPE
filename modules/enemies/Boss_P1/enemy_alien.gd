extends CharacterBody2D

@export var speed = 100.0

var player = null
var is_attacking = false

@onready var sprite = $Sprite2D
@onready var animation_player = $AnimationPlayer
@onready var attack_cooldown = $Timer


func _ready():
	player = get_tree().get_first_node_in_group("player")


func _physics_process(_delta):
	# Si está atacando o no hay jugador, detenemos el movimiento
	if is_attacking or player == null:
		velocity = Vector2.ZERO
		move_and_slide()
		return

	var direction = global_position.direction_to(player.global_position)

	velocity = direction * speed

	if direction.x < 0:
		sprite.flip_h = true
	else:
		sprite.flip_h = false

	if animation_player.current_animation != "walk":
		animation_player.play("walk")

	move_and_slide()


# Señal cuando el jugador entra al rango de ataque
func _on_attack_range_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		# Si el temporizador de cooldown ha terminado, iniciamos el ataque
		if attack_cooldown.is_stopped():
			start_attack()


# Señal cuando el jugador sale del rango de ataque
func _on_attack_range_body_exited(_body: Node2D) -> void:
	pass


# Lógica principal del ataque y pausa de movimiento
func start_attack():
	is_attacking = true
	velocity = Vector2.ZERO # Congelamos al enemigo para que no se mueva mientras ataca
	
	# Reproducir la animación de ataque si existe en el AnimationPlayer
	if animation_player.has_animation("attack"):
		animation_player.play("attack")
		await animation_player.animation_finished
	else:
		# Si aún no está creada la animación, simulamos una pequeña pausa de medio segundo
		await get_tree().create_timer(0.5).timeout
		
	is_attacking = false
	attack_cooldown.start() # Activamos el cooldown para regular el siguiente ataque
