extends CanvasLayer

signal main_menu_pressed
signal quit_pressed

@onready var main_menu_button: Button = $Control/CenterContainer/VBoxContainer/MainMenuButton
@onready var quit_button: Button = $Control/CenterContainer/VBoxContainer/QuitButton

func _ready() -> void:
	hide()
	_ensure_references()

func _ensure_references() -> void:
	if main_menu_button == null and has_node("Control/CenterContainer/VBoxContainer/MainMenuButton"):
		main_menu_button = $Control/CenterContainer/VBoxContainer/MainMenuButton
	if quit_button == null and has_node("Control/CenterContainer/VBoxContainer/QuitButton"):
		quit_button = $Control/CenterContainer/VBoxContainer/QuitButton

	if main_menu_button and not main_menu_button.pressed.is_connected(_on_main_menu_pressed):
		main_menu_button.pressed.connect(_on_main_menu_pressed)
	if quit_button and not quit_button.pressed.is_connected(_on_quit_pressed):
		quit_button.pressed.connect(_on_quit_pressed)

func open_menu() -> void:
	_ensure_references()
	show()
	var tree := get_tree()
	if tree:
		tree.paused = true
	if main_menu_button:
		main_menu_button.grab_focus()

func _on_main_menu_pressed() -> void:
	hide()
	var tree := get_tree()
	if tree:
		tree.paused = false
	main_menu_pressed.emit()

func _on_quit_pressed() -> void:
	# Disabled for Tech Fair build (button remains visible)
	pass
