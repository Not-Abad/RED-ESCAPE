extends CharacterBody2D

const SPEED: float = 300.0

@onready var anim: AnimationPlayer = $AnimationPlayer
@onready var sprite: Sprite2D = $Sprite2D

var ultima_orientacion: String = "front"
var ultima_direccion_mira: Vector2 = Vector2.DOWN
var usando_mando: bool = false

func _unhandled_input(event: InputEvent) -> void:
	# Si el jugador mueve o hace clic con el ratón, cambiamos a modo teclado/ratón
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		usando_mando = false

func _physics_process(_delta: float) -> void:
	# Movimiento físico
	var input_vector: Vector2 = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	velocity = input_vector * SPEED
	move_and_slide()
	
	# Dirección de apuntado desacoplada
	var aim_dir: Vector2 = obtener_direccion_mira()
	
	# Animaciones
	gestionar_animaciones(input_vector, aim_dir)

func obtener_direccion_mira() -> Vector2:
	var stick_aim: Vector2 = Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down", 0.2)
	
	if stick_aim != Vector2.ZERO:
		# Si inclinas el stick, activas el modo mando y guardas la dirección
		usando_mando = true
		ultima_direccion_mira = stick_aim.normalized()
	elif not usando_mando:
		# Solo se lee el ratón si no estás activamente jugando en mando
		var mouse_dir: Vector2 = (get_global_mouse_position() - global_position).normalized()
		if mouse_dir != Vector2.ZERO:
			ultima_direccion_mira = mouse_dir
			
	return ultima_direccion_mira

func gestionar_animaciones(mov_dir: Vector2, aim_dir: Vector2) -> void:
	if aim_dir.x < 0:
		sprite.flip_h = true
	elif aim_dir.x > 0:
		sprite.flip_h = false

	var y: float = aim_dir.y

	if y < -0.75:
		ultima_orientacion = "back"
	elif y > 0.75:
		ultima_orientacion = "front"
	elif y < -0.2:
		ultima_orientacion = "back_side"
	else:
		ultima_orientacion = "front_side"

	var estado: String = "walk_" if mov_dir != Vector2.ZERO else "idle_"
	anim.play(estado + ultima_orientacion)
