extends Node2D

@onready var ui: Control = $UI
@onready var level_holder: Node2D = $LevelHolder
@onready var player: CharacterBody2D = $Player
@onready var camera: Camera2D = $Camera2D
@onready var hud: CanvasLayer = $HUD
@onready var pause_menu: CanvasLayer = $PauseMenu

@onready var music_player: AudioStreamPlayer = $AudioManager/MusicPlayer
@onready var sfx_player: AudioStreamPlayer2D = $AudioManager/SFXPlayer
@onready var ui_sfx_player: AudioStreamPlayer2D = $AudioManager/UISFXPlayer

@export var menu_music: AudioStreamOggVorbis = preload("res://Music/MainMenuMusic.ogg")
@export var unsettling_music: AudioStreamOggVorbis = preload("res://Music/MidEvil.ogg")

var cutscene_scene: PackedScene = preload("res://Scenes/cutscene.tscn")
var level_0_scene: PackedScene = preload("res://Levels/level_0.tscn")
var main_menu_scene: PackedScene = preload("res://main_menu.tscn")
var hud_scene: PackedScene = preload("res://Scenes/hud.tscn")
var pause_menu_scene: PackedScene = preload("res://Scenes/pause_menu.tscn")

func _ready() -> void:
	# 1. Disable player movement and hide sprite during initial menu phase
	if is_instance_valid(player):
		player.hide()
		player.set_physics_process(false)
		if not player.health_changed.is_connected(_on_player_health_changed):
			player.health_changed.connect(_on_player_health_changed)
		if not player.player_died.is_connected(_on_player_died):
			player.player_died.connect(_on_player_died)
		if not player.super_kick_cooldown_updated.is_connected(_on_super_kick_cooldown_updated):
			player.super_kick_cooldown_updated.connect(_on_super_kick_cooldown_updated)
	
	# Setup HUD and PauseMenu references
	_ensure_ui_nodes()
	if hud:
		hud.hide()
	if pause_menu:
		pause_menu.hide()
		
		if not pause_menu.main_menu_pressed.is_connected(_on_pause_main_menu_pressed):
			pause_menu.main_menu_pressed.connect(_on_pause_main_menu_pressed)
	
	if menu_music:
		play_music(menu_music)
		
	# 2. Connect MainMenu signal if present inside UI
	_connect_main_menu_if_present()

func _ensure_ui_nodes() -> void:
	if hud == null:
		if has_node("HUD"):
			hud = $HUD
		elif ui.has_node("HUD"):
			hud = ui.get_node("HUD")
	if pause_menu == null:
		if has_node("PauseMenu"):
			pause_menu = $PauseMenu
		elif ui.has_node("PauseMenu"):
			pause_menu = ui.get_node("PauseMenu")

func _connect_main_menu_if_present() -> void:
	if ui.has_node("MainMenu"):
		var main_menu = ui.get_node("MainMenu")
		if main_menu.has_signal("play_pressed") and not main_menu.play_pressed.is_connected(_on_play_pressed):
			main_menu.play_pressed.connect(_on_play_pressed)

func _physics_process(_delta: float) -> void:
	# Smoothly track player with camera during gameplay (only when unpaused and visible)
	if is_instance_valid(player) and player.visible and not get_tree().paused:
		camera.position = camera.position.lerp(player.position, 0.1)

func _unhandled_input(event: InputEvent) -> void:
	# Pause toggle during active gameplay (only when player is active/visible, not in MainMenu or Cutscene)
	if event.is_action_pressed("Escape") or event.is_action_pressed("ui_cancel"):
		if is_instance_valid(player) and player.visible and not get_tree().paused:
			_ensure_ui_nodes()
			if is_instance_valid(pause_menu):
				get_viewport().set_input_as_handled()
				pause_menu.pause()

# --- SCENE TRANSITIONS ---

func _on_play_pressed() -> void:
	_ensure_ui_nodes()
	if hud:
		hud.hide()
	if pause_menu:
		pause_menu.hide()
		
	# Clear Main Menu UI
	_clear_container(ui)
	
	# Instantiate and show Cutscene inside UI layer
	var cutscene = cutscene_scene.instantiate()
	ui.add_child(cutscene)
	
	if cutscene.has_signal("cutscene_finished"):
		cutscene.cutscene_finished.connect(_on_cutscene_finished.bind(cutscene))

func _on_cutscene_finished(cutscene_node: Node) -> void:
	# Unload Cutscene from UI
	if is_instance_valid(cutscene_node):
		cutscene_node.queue_free()
	_clear_container(ui)
	
	# Instantiate Level 0 inside LevelHolder
	var level_0 = level_0_scene.instantiate()
	level_holder.add_child(level_0)
	
	# Activate Player and sync Camera position
	player.show()
	player.set_physics_process(true)
	camera.position = player.position
	camera.offset = Vector2(0, -80)
	
	# Ensure HUD is active and visible
	_ensure_ui_nodes()
	if hud:
		hud.show()
		hud.update_health(player.current_health, player.max_health)
	if pause_menu:
		pause_menu.hide()
	
	if unsettling_music:
		play_music(unsettling_music)

func _on_player_health_changed(current: int, max_hp: int) -> void:
	_ensure_ui_nodes()
	if is_instance_valid(hud):
		hud.update_health(current, max_hp)

func _on_super_kick_cooldown_updated(time_left: float, total_cooldown: float) -> void:
	_ensure_ui_nodes()
	if is_instance_valid(hud) and hud.has_method("update_super_kick_cooldown"):
		hud.update_super_kick_cooldown(time_left, total_cooldown)

func _on_player_died() -> void:
	# Cleanly reset level and player state
	_restart_gameplay()

func _restart_gameplay() -> void:
	# Clear and recreate level in LevelHolder
	_clear_container(level_holder)
	var level_0 = level_0_scene.instantiate()
	level_holder.add_child(level_0)
	
	# Reset player position, health, and camera
	player.position = Vector2(234, 122)
	player.reset_health()
	camera.position = player.position
	
	_ensure_ui_nodes()
	if is_instance_valid(hud):
		hud.update_health(player.current_health, player.max_health)
		if hud.has_method("reset_cooldowns"):
			hud.reset_cooldowns()

func _on_pause_main_menu_pressed() -> void:
	# Unpause tree
	var tree := get_tree()
	if tree:
		tree.paused = false
	
	# Hide in-game UI
	_ensure_ui_nodes()
	if is_instance_valid(pause_menu):
		pause_menu.hide()
	if is_instance_valid(hud):
		hud.hide()
		if hud.has_method("reset_cooldowns"):
			hud.reset_cooldowns()
		
	# Unload active level from LevelHolder
	_clear_container(level_holder)
	
	# Hide and disable player, reset state & camera
	player.hide()
	player.set_physics_process(false)
	player.reset_health()
	player.position = Vector2(234, 122)
	camera.position = Vector2(240, 135)
	camera.offset = Vector2(0, 0)
	
	# Restore MainMenu inside UI
	_clear_container(ui)
	var main_menu = main_menu_scene.instantiate()
	ui.add_child(main_menu)
	if main_menu.has_signal("play_pressed"):
		main_menu.play_pressed.connect(_on_play_pressed)
		
	# Reset music to menu_music
	if menu_music:
		play_music(menu_music)

func _clear_container(container: Node) -> void:
	for child in container.get_children():
		child.queue_free()

# --- GLOBAL AUDIO MANAGEMENT ---

func play_music(stream: AudioStream) -> void:
	if music_player.stream != stream:
		music_player.stream = stream
		music_player.play()

func stop_music() -> void:
	music_player.stop()

func play_sfx(stream: AudioStream) -> void:
	sfx_player.stream = stream
	sfx_player.play()

func play_ui_sfx(stream: AudioStream) -> void:
	ui_sfx_player.stream = stream
	ui_sfx_player.play()
