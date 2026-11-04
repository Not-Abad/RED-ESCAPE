extends CharacterBody2D

@export var speed = 100.0

var player = null
var is_attacking = false

@onready var sprite = $Sprite2D
@onready var animation_player = $AnimationPlayer
@onready var attack_timer = $Timer # Este timer controla tanto el cooldown como la duración del golpe


func _ready():
	player = get_tree().get_first_node_in_group("player")
	if player == null:
		player = $/root/main/Character


func _physics_process(delta):
	if player == null:
		velocity = Vector2.ZERO
		move_and_slide()
		return

	# Si está atacando, congelamos movimiento y revisamos si el timer de ataque terminó
	if is_attacking:
		velocity = Vector2.ZERO
		if attack_timer.is_stopped():
			is_attacking = false # Terminó el ataque, vuelve a la normalidad
		move_and_slide()
		return

	var distance = global_position.distance_to(player.global_position)

	# Si alcanza al jugador, atacamos
	if distance < 38.0:
		velocity = Vector2.ZERO
		
		if attack_timer.is_stopped():
			trigger_attack()
		else:
			if animation_player.current_animation != "idle_front":
				animation_player.play("idle_front")
				
		move_and_slide()
		return

	# Persecución normal
	var direction = global_position.direction_to(player.global_position)
	velocity = direction * speed

	var anim = "walk_front"
	
	if abs(direction.y) > abs(direction.x):
		if direction.y < 0:
			anim = "walk_back"
		else:
			anim = "walk_front"
	else:
		if direction.x < 0:
			sprite.flip_h = true
			anim = "walk_front_side"
		else:
			sprite.flip_h = false
			anim = "walk_front_side"

	if animation_player.current_animation != anim:
		animation_player.play(anim)

	move_and_slide()


func _on_attack_range_body_entered(body: Node2D) -> void:
	pass


func _on_attack_range_body_exited(_body: Node2D) -> void:
	pass


func trigger_attack():
	is_attacking = true
	velocity = Vector2.ZERO
	
	# Seleccionar la animación de ataque direccional
	var attack_anim = "attack_front"
	if player != null:
		var attack_dir = global_position.direction_to(player.global_position)
		if abs(attack_dir.y) > abs(attack_dir.x):
			if attack_dir.y < 0:
				attack_anim = "attack_back"
			else:
				attack_anim = "_attack_front"
		else:
			if attack_dir.x < 0:
				sprite.flip_h = true
				attack_anim = "_attack_front_side"
			else:
				sprite.flip_h = false
				attack_anim = "_attack_front_side"

	if animation_player.has_animation(attack_anim):
		animation_player.play(attack_anim)
	else:
		animation_player.play("attack_front") # Respaldo por si falta alguna
	
	# Iniciamos el timer con la duración exacta que debe durar el golpe (ej. 0.6 segundos)
	attack_timer.start(0.6)
