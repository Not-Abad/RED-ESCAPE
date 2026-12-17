extends Area2D

@export var speed: float = 250.0
@export var max_distance: float = 800.0
@export var dano: int = 10

const SCRIPT_IMPACTO = preload("res://modules/player/weapons/impact.gd")

var direction: Vector2 = Vector2.ZERO
var start_position: Vector2
var ya_impacto: bool = false

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	start_position = global_position

	animated_sprite.play("proyectil")

	area_entered.connect(_on_area_entered)
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	if ya_impacto:
		return

	global_position += direction * speed * delta

	if global_position.distance_to(start_position) >= max_distance:
		queue_free()


func _on_area_entered(area: Area2D) -> void:
	if ya_impacto:
		return

	if area.is_in_group("player") or area.is_in_group("player_hurtbox"):
		_aplicar_dano_a(area)
		crear_chispas()
		ya_impacto = true
		queue_free()


func _on_body_entered(body: Node2D) -> void:
	if ya_impacto:
		return

	if body.is_in_group("player") or body.has_method("recibir_dano"):
		_aplicar_dano_a(body)

	crear_chispas()
	ya_impacto = true
	queue_free()


func _aplicar_dano_a(objetivo: Node) -> void:
	if objetivo.has_method("recibir_dano"):
		objetivo.recibir_dano(dano)
	elif objetivo.get_parent() and objetivo.get_parent().has_method("recibir_dano"):
		objetivo.get_parent().recibir_dano(dano)


func crear_chispas() -> void:
	var efecto = Node2D.new()

	efecto.set_script(SCRIPT_IMPACTO)
	efecto.direccion = direction
	efecto.color = Color(1.0, 0.85, 0.0)
	efecto.global_position = global_position

	get_tree().current_scene.add_child(efecto)
