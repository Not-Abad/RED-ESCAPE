extends Area2D

## Velocidad de la bala en píxeles por segundo.
@export var velocidad: float = 600.0
## Segundos antes de que la bala desaparezca sola si no choca con nada.
@export var vida_segundos: float = 2.0
## Color de la bala (negro por defecto). Se puede cambiar en el Inspector.
@export var color: Color = Color.BLACK
## Efecto que aparece al chocar. Si lo dejas vacío se carga res://scenes/impact.tscn
@export var escena_impacto: PackedScene

## Hacia dónde viaja. Quien la dispara la asigna antes de añadirla a la escena.
var direccion: Vector2 = Vector2.RIGHT

func _ready() -> void:
	rotation = direccion.angle()
	body_entered.connect(_on_body_entered)
	get_tree().create_timer(vida_segundos).timeout.connect(queue_free)
	if escena_impacto == null and ResourceLoader.exists("res://scenes/impact.tscn"):
		escena_impacto = load("res://scenes/impact.tscn")

# Movimiento lineal: avanza siempre en línea recta en la misma dirección
func _physics_process(delta: float) -> void:
	global_position += direccion * velocidad * delta

# Dibujo temporal (un círculo). Cuando tengas el sprite de la bala, puedes borrar
# esta función y añadir un Sprite2D a la escena Bullet.
func _draw() -> void:
	draw_circle(Vector2.ZERO, 4.0, color)

func _on_body_entered(body: Node2D) -> void:
	# Ignora al propio jugador: su cuerpo está en la misma capa que los arbustos
	# y, cuando el arma apunta sobre el cuerpo, la bala nace dentro de él.
	if body.name == "Character":
		return
	# Aquí luego se puede aplicar daño si el cuerpo es un enemigo
	_crear_impacto()
	queue_free()

# Crea el efecto de impacto en el punto donde chocó la bala
func _crear_impacto() -> void:
	if escena_impacto == null:
		return
	var efecto = escena_impacto.instantiate()
	efecto.direccion = direccion
	efecto.position = global_position
	get_tree().current_scene.add_child.call_deferred(efecto)
