extends CanvasLayer

signal resume_pressed
signal main_menu_pressed
signal quit_pressed

@onready var resume_button: Button = $Control/CenterContainer/VBoxContainer/ResumeButton
@onready var main_menu_button: Button = $Control/CenterContainer/VBoxContainer/MainMenuButton
@onready var quit_button: Button = $Control/CenterContainer/VBoxContainer/QuitButton

func _ready() -> void:
	hide()
	_ensure_references()

func _ensure_references() -> void:
	if resume_button == null and has_node("Control/CenterContainer/VBoxContainer/ResumeButton"):
		resume_button = $Control/CenterContainer/VBoxContainer/ResumeButton
	if main_menu_button == null and has_node("Control/CenterContainer/VBoxContainer/MainMenuButton"):
		main_menu_button = $Control/CenterContainer/VBoxContainer/MainMenuButton
	if quit_button == null and has_node("Control/CenterContainer/VBoxContainer/QuitButton"):
		quit_button = $Control/CenterContainer/VBoxContainer/QuitButton

	if resume_button and not resume_button.pressed.is_connected(_on_resume_pressed):
		resume_button.pressed.connect(_on_resume_pressed)
	if main_menu_button and not main_menu_button.pressed.is_connected(_on_main_menu_pressed):
		main_menu_button.pressed.connect(_on_main_menu_pressed)
	if quit_button and not quit_button.pressed.is_connected(_on_quit_pressed):
		quit_button.pressed.connect(_on_quit_pressed)

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("Escape") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		resume()

func pause() -> void:
	_ensure_references()
	show()
	var tree := get_tree()
	if tree:
		tree.paused = true
	if resume_button:
		resume_button.grab_focus()

func resume() -> void:
	hide()
	var tree := get_tree()
	if tree:
		tree.paused = false
	resume_pressed.emit()

func _on_resume_pressed() -> void:
	resume()

func _on_main_menu_pressed() -> void:
	hide()
	var tree := get_tree()
	if tree:
		tree.paused = false
	main_menu_pressed.emit()

func _on_quit_pressed() -> void:
	quit_pressed.emit()
	var tree := get_tree()
	if tree:
		tree.quit()
