#Código del player
extends CharacterBody2D

#Velocidad de movimiento
const SPEED: float = 140.0

@onready var anim: AnimationPlayer = $AnimationPlayer
@onready var sprite: Sprite2D = $Sprite2D

# Guarda la última orientación: "front", "front_side", "back", "back_side"
var ultima_orientacion: String = "front"

func _physics_process(_delta: float) -> void:
	# Obtenemos la dirección con los ejes predeterminados del teclado/mando
	var input_vector: Vector2 = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	
	# Aplicamos movimiento físico
	velocity = input_vector * SPEED
	move_and_slide()
	
	# Actualizamos animaciones rikas
	gestionar_animaciones(input_vector)

func gestionar_animaciones(dir: Vector2) -> void:
	# Volteo horizontal al moverse hacia la izquierda
	if dir.x < 0:
		sprite.flip_h = true
	elif dir.x > 0:
		sprite.flip_h = false

	# Si el personaje se está desplazando
	if dir != Vector2.ZERO:
		# Determinar la perspectiva según los componentes del vector
		if abs(dir.x) > 0.3 and dir.y > 0.3:
			ultima_orientacion = "front_side"
		elif abs(dir.x) > 0.3 and dir.y < -0.3:
			ultima_orientacion = "back_side"
		elif abs(dir.x) > abs(dir.y):
			# Movimiento puramente horizontal (usa la vista 3/4 frontal)
			ultima_orientacion = "front_side"
		elif dir.y > 0:
			ultima_orientacion = "front"
		elif dir.y < 0:
			ultima_orientacion = "back"

		anim.play("walk_" + ultima_orientacion)
	else:
		# Si no hay pulsación de teclas, reproduce el reposo correspondiente
		anim.play("idle_" + ultima_orientacion)
