class_name DeathScreen
extends CanvasLayer

const MAIN_MENU_SCENE: String = "res://modules/ui/MainMenu.tscn"

var _btn_reiniciar: Button

func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_construir_ui()

func _construir_ui() -> void:
	var fondo := ColorRect.new()
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fondo.color = Color(0.08, 0.0, 0.0, 0.78)
	add_child(fondo)

	var centro := CenterContainer.new()
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(centro)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(460, 270)
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color("#3A090F")
	estilo.border_color = Color("#FA742D")
	estilo.set_border_width_all(6)
	estilo.shadow_color = Color(0, 0, 0, 0.7)
	estilo.shadow_size = 12
	estilo.set_content_margin_all(24)
	panel.add_theme_stylebox_override("panel", estilo)
	centro.add_child(panel)

	var caja := VBoxContainer.new()
	caja.alignment = BoxContainer.ALIGNMENT_CENTER
	caja.add_theme_constant_override("separation", 16)
	panel.add_child(caja)

	var lbl_titulo := Label.new()
	lbl_titulo.text = "HAS MUERTO"
	lbl_titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_titulo.add_theme_font_size_override("font_size", 34)
	lbl_titulo.add_theme_color_override("font_color", Color("#FF5A4E"))
	caja.add_child(lbl_titulo)

	var lbl_sub := Label.new()
	lbl_sub.text = "Tu salud llegó a 0. La expedición ha fracasado."
	lbl_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caja.add_child(lbl_sub)

	_btn_reiniciar = Button.new()
	_btn_reiniciar.text = "Reintentar Misión"
	_btn_reiniciar.custom_minimum_size = Vector2(0, 44)
	_btn_reiniciar.pressed.connect(_on_reiniciar_pressed)
	caja.add_child(_btn_reiniciar)

	var btn_menu := Button.new()
	btn_menu.text = "Menú Principal"
	btn_menu.custom_minimum_size = Vector2(0, 44)
	btn_menu.pressed.connect(_on_menu_pressed)
	caja.add_child(btn_menu)

func mostrar() -> void:
	visible = true
	get_tree().paused = true
	if _btn_reiniciar:
		_btn_reiniciar.grab_focus()

func _on_reiniciar_pressed() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()

func _on_menu_pressed() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)
