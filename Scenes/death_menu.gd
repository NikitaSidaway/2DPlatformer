extends CanvasLayer

signal respawn_pressed
signal main_menu_pressed
signal quit_pressed

@onready var respawn_button: Button = $Control/CenterContainer/VBoxContainer/RespawnButton
@onready var main_menu_button: Button = $Control/CenterContainer/VBoxContainer/MainMenuButton
@onready var quit_button: Button = $Control/CenterContainer/VBoxContainer/QuitButton

func _ready() -> void:
	hide()
	_ensure_references()

func _ensure_references() -> void:
	if respawn_button == null and has_node("Control/CenterContainer/VBoxContainer/RespawnButton"):
		respawn_button = $Control/CenterContainer/VBoxContainer/RespawnButton
	if main_menu_button == null and has_node("Control/CenterContainer/VBoxContainer/MainMenuButton"):
		main_menu_button = $Control/CenterContainer/VBoxContainer/MainMenuButton
	if quit_button == null and has_node("Control/CenterContainer/VBoxContainer/QuitButton"):
		quit_button = $Control/CenterContainer/VBoxContainer/QuitButton

	if respawn_button and not respawn_button.pressed.is_connected(_on_respawn_pressed):
		respawn_button.pressed.connect(_on_respawn_pressed)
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
	if respawn_button:
		respawn_button.grab_focus()

func _on_respawn_pressed() -> void:
	hide()
	var tree := get_tree()
	if tree:
		tree.paused = false
	respawn_pressed.emit()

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
