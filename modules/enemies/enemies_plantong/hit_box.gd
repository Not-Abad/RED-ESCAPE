# hit_box.gd
extends Area2D

@export var contact_damage: int = 10
@export var damage_interval: float = 0.6 ## Segundos entre golpes si siguen pegados

var _cooldown: float = 0.0

func _ready() -> void:
	monitoring = true
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)

func _physics_process(delta: float) -> void:
	if _cooldown > 0.0:
		_cooldown -= delta
		return
	if not monitoring:
		return

	for body in get_overlapping_bodies():
		if _try_damage(body):
			_cooldown = damage_interval
			return

func _on_body_entered(body: Node2D) -> void:
	if _cooldown <= 0.0 and monitoring and _try_damage(body):
		_cooldown = damage_interval

func _try_damage(body: Node2D) -> bool:
	if not body.is_in_group("player") or not body.has_method("recibir_dano"):
		return false
	if body.get("is_invulnerable") == true or body.get("is_dead") == true:
		return false

	body.recibir_dano(contact_damage)
	return true
