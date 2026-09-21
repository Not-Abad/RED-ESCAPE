extends Node2D

var jugador_cerca: bool = false
var jugador: CharacterBody2D = null

func _on_area_2d_body_entered(body: Node2D) -> void:
	if body.name == "Character":
		jugador_cerca = true
		jugador = body

func _process(_delta: float) -> void:
	if jugador_cerca and Input.is_key_pressed(KEY_E):
		recoger_arma()

func recoger_arma() -> void:
	if jugador == null:
		return
	
	get_parent().remove_child(self)
	jugador.add_child(self)
	
	position = Vector2(-2, -6)
	rotation = 0
	scale = Vector2(1.0 / 3.0, 1.0 / 3.0)
