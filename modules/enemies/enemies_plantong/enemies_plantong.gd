extends CharacterBody2D
## Controlador del enemigo Plantong.
## Delega la toma de decisiones tácticas (estados, flanqueo, separación y A*)
## a EnemyBrain + HordeManager, manteniendo intactas sus animaciones y disparos.

# ==========================================
# CONFIGURACIÓN
# ==========================================
@export var speed: float = 100.0
@export var health: int = 3 # 3 puntos de vida (3 balas para morir)

const SPAWN_WEIGHT: int = 1
@export var spawn_weight: int = SPAWN_WEIGHT

static func get_spawn_weight() -> int:
	return SPAWN_WEIGHT

signal enemy_died(enemy_ref, weight)


# ==========================================
# VARIABLES
# ==========================================

var player: Node2D = null
var player_in_range: bool = false

var is_attacking: bool = false
var is_taking_damage: bool = false
var is_dead: bool = false

# Cerebro multiagente (FSM + Steering Behaviors + navegación A*)
var brain: EnemyBrain = null

# Alternancia de tentáculos al disparar
var disparar_izquierdo: bool = true
var disparo_realizado: bool = false


# ==========================================
# NODOS
# ==========================================

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var attack_range: Area2D = $AttackRange
@onready var attack_cooldown: Timer = $AttackCooldown
@onready var hurt_box: Area2D = $HurtBox

@onready var punto_izquierdo: Marker2D = $PuntoDisparoIzquierdo
@onready var punto_derecho: Marker2D = $PuntoDisparoDerecho
@onready var hit_box: Area2D = $HitBox


# ==========================================
# ESCENA DEL PROYECTIL
# ==========================================

const PROYECTIL_ESCENA = preload(
	"res://modules/enemies/enemies_plantong/proyectil_plantong.tscn"
)


# ==========================================
# INICIALIZACIÓN
# ==========================================

func _ready() -> void:
	player = get_tree().get_first_node_in_group("player") as Node2D

	# Crea el cerebro y registra este enemigo en HordeManager
	brain = EnemyBrain.new(self)

	attack_range.body_entered.connect(_on_attack_range_body_entered)
	attack_range.body_exited.connect(_on_attack_range_body_exited)

	attack_cooldown.timeout.connect(_on_attack_cooldown_timeout)

	animated_sprite.animation_finished.connect(_on_animation_finished)
	animated_sprite.frame_changed.connect(_on_attack_frame_changed)

	hurt_box.area_entered.connect(_on_hurt_box_area_entered)
	hurt_box.body_entered.connect(_on_hurt_box_body_entered)

	animated_sprite.play("idle")


# ==========================================
# MOVIMIENTO Y PERSECUCIÓN
# ==========================================

func _physics_process(delta: float) -> void:
	if is_dead or is_attacking or is_taking_damage:
		velocity = Vector2.ZERO
		move_and_slide()
		return

	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player") as Node2D

	if player == null:
		velocity = Vector2.ZERO
		animated_sprite.play("idle")
		move_and_slide()
		return

	# Ataca solo si está en rango, sin cooldown y HordeManager le concede turno
	if player_in_range and attack_cooldown.is_stopped() and brain.request_attack():
		velocity = Vector2.ZERO
		iniciar_ataque()
		move_and_slide()
		return

	# Calcula velocidad según estado (IDLE / CHASE), flanqueo, separación y A*
	velocity = brain.update(delta)

	if velocity.is_zero_approx():
		animated_sprite.play("idle")
	elif velocity.x < 0.0:
		animated_sprite.play("left_walk")
	else:
		animated_sprite.play("right_walk")

	move_and_slide()


# ==========================================
# DETECCIÓN DEL JUGADOR
# ==========================================

func _on_attack_range_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		player = body
		player_in_range = true
		iniciar_ataque()


func _on_attack_range_body_exited(body: Node2D) -> void:
	if body == player:
		player_in_range = false


# ==========================================
# ATAQUE
# ==========================================

func iniciar_ataque() -> void:
	if is_dead or is_attacking or is_taking_damage:
		return

	if not player_in_range:
		return

	if not attack_cooldown.is_stopped():
		return

	# Verifica disponibilidad de turno en la horda antes de iniciar animación
	if not brain.request_attack():
		return

	is_attacking = true
	velocity = Vector2.ZERO
	disparo_realizado = false

	animated_sprite.play("attack")


# ==========================================
# DISPARO AL LLEGAR AL CUADRO 1
# ==========================================

func _on_attack_frame_changed() -> void:
	if animated_sprite.animation != "attack":
		return

	if animated_sprite.frame == 1 and not disparo_realizado:
		var punto: Marker2D = punto_izquierdo if disparar_izquierdo else punto_derecho
		disparar_proyectil(punto)
		disparo_realizado = true
		disparar_izquierdo = not disparar_izquierdo


# ==========================================
# CREAR Y LANZAR PROYECTIL
# ==========================================

func disparar_proyectil(punto: Marker2D) -> void:
	if not is_instance_valid(player):
		return

	var proyectil = PROYECTIL_ESCENA.instantiate()
	get_tree().current_scene.add_child(proyectil)

	proyectil.global_position = punto.global_position
	proyectil.start_position = proyectil.global_position
	proyectil.direction = punto.global_position.direction_to(player.global_position)


# ==========================================
# TIEMPO DE ESPERA ENTRE ATAQUES
# ==========================================

func _on_attack_cooldown_timeout() -> void:
	if player_in_range:
		iniciar_ataque()


# ==========================================
# RECIBIR DAÑO
# ==========================================

func recibir_dano(dano_recibido: int) -> void:
	take_damage(dano_recibido)


func _on_hurt_box_area_entered(area: Area2D) -> void:
	if _es_ataque_del_jugador(area):
		take_damage(1)


func _on_hurt_box_body_entered(body: Node2D) -> void:
	if _es_ataque_del_jugador(body):
		take_damage(1)


func _es_ataque_del_jugador(objeto: Node) -> bool:
	return (
		objeto.is_in_group("player_attack")
		or objeto.is_in_group("player_projectile")
		or objeto.is_in_group("player_bullet")
	)


func take_damage(damage: int) -> void:
	if is_dead or is_taking_damage:
		return

	if damage <= 0:
		return

	health -= damage

	if health <= 0:
		morir()
	else:
		# Si lo interrumpen atacando, devuelve el turno para no bloquear a otros aliados
		if is_attacking:
			is_attacking = false
			brain.finish_attack()
			attack_cooldown.start()

		is_taking_damage = true
		velocity = Vector2.ZERO
		animated_sprite.play("damage")


# ==========================================
# MORIR
# ==========================================

func morir() -> void:
	if is_dead:
		return

	is_dead = true

	# Elimina al enemigo de la horda y libera su turno de ataque
	brain.notify_dead()

	is_attacking = false
	is_taking_damage = false
	player_in_range = false
	velocity = Vector2.ZERO

	attack_cooldown.stop()
	attack_range.set_deferred("monitoring", false)
	hurt_box.set_deferred("monitoring", false)

	$CollisionShape2D.set_deferred("disabled", true)

	if hurt_box.has_node("CollisionShape2D"):
		hurt_box.get_node("CollisionShape2D").set_deferred("disabled", true)

	hit_box.set_deferred("monitoring", false)
	if hit_box.has_node("CollisionShape2D"):
		hit_box.get_node("CollisionShape2D").set_deferred("disabled", true)
		
	animated_sprite.play("die")


# ==========================================
# FINALIZACIÓN DE ANIMACIONES
# ==========================================

func _on_animation_finished() -> void:
	if animated_sprite.animation == "attack":
		is_attacking = false
		# Devuelve el turno de ataque al coordinador de horda
		brain.finish_attack()
		attack_cooldown.start()

	elif animated_sprite.animation == "damage":
		is_taking_damage = false

	elif animated_sprite.animation == "die":
		enemy_died.emit(self, spawn_weight)
		queue_free()
