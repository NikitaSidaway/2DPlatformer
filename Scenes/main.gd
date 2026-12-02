extends Node2D

@onready var ui: Control = $UI
@onready var level_holder: Node2D = $LevelHolder
@onready var player: CharacterBody2D = $Player
@onready var camera: Camera2D = $Camera2D
@onready var hud: CanvasLayer = $HUD
@onready var pause_menu: CanvasLayer = $PauseMenu
@onready var death_menu: CanvasLayer = $DeathMenu
@onready var win_menu: CanvasLayer = $WinMenu
@onready var boss_ui: CanvasLayer = $BossUI

@onready var music_player: AudioStreamPlayer = $AudioManager/MusicPlayer
@onready var sfx_player: AudioStreamPlayer2D = $AudioManager/SFXPlayer
@onready var ui_sfx_player: AudioStreamPlayer2D = $AudioManager/UISFXPlayer

@export var menu_music: AudioStreamOggVorbis = preload("res://Music/MainMenuMusic.ogg")
@export var unsettling_music: AudioStreamOggVorbis = preload("res://Music/MidEvil.ogg")
@export var calm_music: AudioStreamOggVorbis = preload("res://Music/Calm.ogg")
@export var boss_music: AudioStreamOggVorbis = preload("res://Music/CoolBossTheme_Demo2.ogg")
@export var win_music: AudioStreamOggVorbis = preload("res://Music/ThemeDemoReprise_Demo1.ogg")

var _music_tween: Tween = null
var _boss_music_locked: bool = false
var _saved_boss_health: int = -1
var respawn_position: Vector2 = Vector2(234, 122)
@export var idle_timeout_seconds: float = 120.0
var _idle_timer: float = 0.0

@export var camera_follow_speed_x: float = 18.0
@export var camera_follow_speed_y_grounded: float = 4.0
@export var camera_follow_speed_y_airborne: float = 1.5
@export var camera_follow_speed_y_falling: float = 6.0
@export var camera_y_speed_blend_rate: float = 12.0

const CameraWallScript = preload("res://Scenes/camera_wall.gd")

var _current_y_speed: float = 4.0

var cutscene_scene: PackedScene = preload("res://Scenes/cutscene.tscn")
var level_0_scene: PackedScene = preload("res://Levels/level_0.tscn")
var main_menu_scene: PackedScene = preload("res://main_menu.tscn")
var hud_scene: PackedScene = preload("res://Scenes/hud.tscn")
var pause_menu_scene: PackedScene = preload("res://Scenes/pause_menu.tscn")
var death_menu_scene: PackedScene = preload("res://Scenes/death_menu.tscn")

func _ready() -> void:
	# Run physics camera update after Player.move_and_slide() (priority 0) to prevent 1-frame lag/jitter
	process_physics_priority = 1
	_current_y_speed = camera_follow_speed_y_grounded
	# Ensure Camera2D built-in smoothing does not conflict with custom split-axis smoothing
	if is_instance_valid(camera):
		camera.position_smoothing_enabled = false
	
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
	if death_menu:
		death_menu.hide()
		if not death_menu.respawn_pressed.is_connected(_on_death_respawn_pressed):
			death_menu.respawn_pressed.connect(_on_death_respawn_pressed)
		if not death_menu.main_menu_pressed.is_connected(_on_pause_main_menu_pressed):
			death_menu.main_menu_pressed.connect(_on_pause_main_menu_pressed)
	if boss_ui:
		boss_ui.hide()
	if win_menu:
		win_menu.hide()
		if not win_menu.main_menu_pressed.is_connected(_on_pause_main_menu_pressed):
			win_menu.main_menu_pressed.connect(_on_pause_main_menu_pressed)
	
	if menu_music:
		play_music(menu_music)
	if is_instance_valid(music_player) and not music_player.finished.is_connected(_on_music_finished):
		music_player.finished.connect(_on_music_finished)
		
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
	if death_menu == null:
		if has_node("DeathMenu"):
			death_menu = $DeathMenu
		elif ui.has_node("DeathMenu"):
			death_menu = ui.get_node("DeathMenu")
	if win_menu == null:
		if has_node("WinMenu"):
			win_menu = $WinMenu
		elif ui.has_node("WinMenu"):
			win_menu = ui.get_node("WinMenu")

func _connect_main_menu_if_present() -> void:
	if ui.has_node("MainMenu"):
		var main_menu = ui.get_node("MainMenu")
		if main_menu.has_signal("play_pressed") and not main_menu.play_pressed.is_connected(_on_play_pressed):
			main_menu.play_pressed.connect(_on_play_pressed)

func _input(event: InputEvent) -> void:
	if event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.2):
		_idle_timer = 0.0

func _process(delta: float) -> void:
	if ui and not ui.has_node("MainMenu"):
		_idle_timer += delta
		if _idle_timer >= idle_timeout_seconds:
			_idle_timer = 0.0
			_on_pause_main_menu_pressed()

func _physics_process(delta: float) -> void:
	# Smoothly track player with split-axis camera during gameplay (only when unpaused and visible)
	if is_instance_valid(player) and player.visible and not get_tree().paused:
		_update_camera(delta)

func _get_viewport_half_size() -> Vector2:
	var vp_size := get_viewport_rect().size
	if vp_size.x <= 0.0 or vp_size.y <= 0.0:
		vp_size = Vector2(
			float(ProjectSettings.get_setting("display/window/size/viewport_width", 480)),
			float(ProjectSettings.get_setting("display/window/size/viewport_height", 270))
		)
	var zoom := camera.zoom if is_instance_valid(camera) else Vector2.ONE
	if zoom.x <= 0.0:
		zoom.x = 1.0
	if zoom.y <= 0.0:
		zoom.y = 1.0
	return (vp_size / zoom) * 0.5

func _update_camera(delta: float) -> void:
	if not is_instance_valid(camera) or not is_instance_valid(player):
		return

	var weight_x := 1.0 - exp(-camera_follow_speed_x * delta)
	var target_y_speed := camera_follow_speed_y_grounded
	if not player.is_on_floor():
		target_y_speed = camera_follow_speed_y_falling if player.velocity.y > 20.0 else camera_follow_speed_y_airborne
	# Smoothly blend vertical tracking speed to avoid abrupt snaps when falling/landing
	_current_y_speed = move_toward(_current_y_speed, target_y_speed, camera_y_speed_blend_rate * delta)
	var weight_y := 1.0 - exp(-_current_y_speed * delta)

	var curr_pos := camera.position
	var next_x := lerpf(curr_pos.x, player.position.x, weight_x)
	var next_y := lerpf(curr_pos.y, player.position.y, weight_y)

	camera.position = _apply_camera_walls(curr_pos, Vector2(next_x, next_y))

func _snap_camera_to_player() -> void:
	if not is_instance_valid(camera) or not is_instance_valid(player):
		return
	_current_y_speed = camera_follow_speed_y_grounded
	camera.position = _apply_camera_walls(player.position, player.position)

func _constrain_axis_to_wall(curr_edge: float, next_edge: float, delta_axis: float, boundary: float, margin: float, is_min_bound: bool) -> float:
	if is_min_bound:
		var dist := curr_edge - boundary
		if dist <= 0.0:
			return maxf(next_edge, boundary)
		if margin > 0.0 and dist < margin and delta_axis < 0.0:
			return maxf(curr_edge + delta_axis * (dist / margin), boundary)
		return maxf(next_edge, boundary)
	else:
		var dist := boundary - curr_edge
		if dist <= 0.0:
			return minf(next_edge, boundary)
		if margin > 0.0 and dist < margin and delta_axis > 0.0:
			return minf(curr_edge + delta_axis * (dist / margin), boundary)
		return minf(next_edge, boundary)

func _apply_camera_walls(curr_pos: Vector2, next_pos: Vector2) -> Vector2:
	var tree := get_tree()
	if tree == null or not is_instance_valid(camera):
		return next_pos

	var walls := tree.get_nodes_in_group("camera_walls")
	if walls.is_empty():
		return next_pos

	var half_view := _get_viewport_half_size()
	var offset := camera.offset

	var curr_screen := curr_pos + offset
	var next_screen := next_pos + offset
	var dx := next_screen.x - curr_screen.x
	var dy := next_screen.y - curr_screen.y

	var span_top := minf(curr_screen.y, next_screen.y) - half_view.y
	var span_bottom := maxf(curr_screen.y, next_screen.y) + half_view.y
	var span_left := minf(curr_screen.x, next_screen.x) - half_view.x
	var span_right := maxf(curr_screen.x, next_screen.x) + half_view.x

	for node in walls:
		if not is_instance_valid(node) or node.is_queued_for_deletion():
			continue
		if not node.has_method("get_world_rect"):
			continue

		var wall_rect: Rect2 = node.get_world_rect()
		var side: int = int(node.get("block_side"))
		var margin: float = maxf(0.0, float(node.get("deceleration_margin")))

		match side:
			CameraWallScript.BlockSide.LEFT:
				if span_bottom <= wall_rect.position.y or span_top >= wall_rect.end.y:
					continue
				if curr_screen.x < wall_rect.position.x:
					continue
				next_screen.x = _constrain_axis_to_wall(
					curr_screen.x - half_view.x,
					next_screen.x - half_view.x,
					dx,
					wall_rect.end.x,
					margin,
					true
				) + half_view.x

			CameraWallScript.BlockSide.RIGHT:
				if span_bottom <= wall_rect.position.y or span_top >= wall_rect.end.y:
					continue
				if curr_screen.x > wall_rect.end.x:
					continue
				next_screen.x = _constrain_axis_to_wall(
					curr_screen.x + half_view.x,
					next_screen.x + half_view.x,
					dx,
					wall_rect.position.x,
					margin,
					false
				) - half_view.x

			CameraWallScript.BlockSide.TOP:
				if span_right <= wall_rect.position.x or span_left >= wall_rect.end.x:
					continue
				if curr_screen.y < wall_rect.position.y:
					continue
				next_screen.y = _constrain_axis_to_wall(
					curr_screen.y - half_view.y,
					next_screen.y - half_view.y,
					dy,
					wall_rect.end.y,
					margin,
					true
				) + half_view.y

			CameraWallScript.BlockSide.BOTTOM:
				if span_right <= wall_rect.position.x or span_left >= wall_rect.end.x:
					continue
				if curr_screen.y > wall_rect.end.y:
					continue
				next_screen.y = _constrain_axis_to_wall(
					curr_screen.y + half_view.y,
					next_screen.y + half_view.y,
					dy,
					wall_rect.position.y,
					margin,
					false
				) - half_view.y

	return next_screen - offset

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
	if death_menu:
		death_menu.hide()
		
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
	_connect_bosses_in_level(level_0)
	
	# Activate Player and sync Camera position
	player.show()
	player.set_physics_process(true)
	camera.offset = Vector2(0, -80)
	_snap_camera_to_player()
	
	# Ensure HUD is active and visible
	_ensure_ui_nodes()
	if hud:
		hud.show()
		hud.update_health(player.current_health, player.max_health)
	if pause_menu:
		pause_menu.hide()
	if death_menu:
		death_menu.hide()
	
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
	# Defer showing DeathMenu until after physics queries finish flushing
	_show_death_menu.call_deferred()

func _show_death_menu() -> void:
	_ensure_ui_nodes()
	if is_instance_valid(pause_menu):
		pause_menu.hide()
	if is_instance_valid(death_menu) and death_menu.has_method("open_menu"):
		death_menu.open_menu()
	else:
		_restart_gameplay()

func _on_death_respawn_pressed() -> void:
	var tree := get_tree()
	if tree:
		tree.paused = false
	_ensure_ui_nodes()
	if is_instance_valid(death_menu):
		death_menu.hide()
	if is_instance_valid(win_menu):
		win_menu.hide()
	if is_instance_valid(boss_ui):
		boss_ui.hide()
	_restart_gameplay()

func set_respawn_position(pos: Vector2) -> void:
	respawn_position = pos

func _restart_gameplay() -> void:
	# Preserve boss remaining health across player deaths
	for existing_level in level_holder.get_children():
		for child in existing_level.get_children():
			if child.is_in_group("boss") and child.get("current_health") != null:
				_saved_boss_health = child.current_health

	# Clear and recreate level in LevelHolder
	_clear_container(level_holder)
	var level_0 = level_0_scene.instantiate()
	level_holder.add_child(level_0)
	_connect_bosses_in_level(level_0)
	for child in level_0.get_children():
		if child.is_in_group("boss") and _saved_boss_health > 0:
			child.current_health = _saved_boss_health
			child.health_changed.emit(child.current_health, child.max_health)
	if is_instance_valid(boss_ui):
		boss_ui.hide()
	
	# Reset player position, health, and camera
	player.position = respawn_position
	player.velocity = Vector2.ZERO
	player.reset_health()
	_snap_camera_to_player()
	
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
	if is_instance_valid(death_menu):
		death_menu.hide()
	if is_instance_valid(win_menu):
		win_menu.hide()
	if is_instance_valid(boss_ui):
		boss_ui.hide()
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
	respawn_position = Vector2(234, 122)
	player.position = respawn_position
	camera.position = Vector2(240, 135)
	camera.offset = Vector2(0, 0)
	
	# Restore MainMenu inside UI
	_clear_container(ui)
	var main_menu = main_menu_scene.instantiate()
	ui.add_child(main_menu)
	if main_menu.has_signal("play_pressed"):
		main_menu.play_pressed.connect(_on_play_pressed)
		
	# Reset music to menu_music
	_boss_music_locked = false
	_saved_boss_health = -1
	if menu_music:
		play_music(menu_music)
	if is_instance_valid(music_player) and not music_player.finished.is_connected(_on_music_finished):
		music_player.finished.connect(_on_music_finished)

func _connect_bosses_in_level(level_node: Node) -> void:
	if not is_instance_valid(boss_ui) or level_node == null:
		return
	for child in level_node.get_children():
		if child.is_in_group("boss"):
			if child.has_signal("boss_engaged") and not child.boss_engaged.is_connected(boss_ui.show_boss_bar):
				child.boss_engaged.connect(boss_ui.show_boss_bar)
			if child.has_signal("health_changed") and not child.health_changed.is_connected(boss_ui.update_health):
				child.health_changed.connect(boss_ui.update_health)
			if child.has_signal("boss_defeated") and not child.boss_defeated.is_connected(boss_ui.hide_boss_bar):
				child.boss_defeated.connect(boss_ui.hide_boss_bar)
			if child.has_signal("boss_died") and not child.boss_died.is_connected(_on_boss_died):
				child.boss_died.connect(_on_boss_died)

func _on_boss_died() -> void:
	_boss_music_locked = false
	_saved_boss_health = -1
	play_music("ThemeDemoReprise")
	_show_win_menu.call_deferred()

func _show_win_menu() -> void:
	_ensure_ui_nodes()
	if is_instance_valid(pause_menu):
		pause_menu.hide()
	if is_instance_valid(win_menu) and win_menu.has_method("open_menu"):
		win_menu.open_menu()

func _clear_container(container: Node) -> void:
	for child in container.get_children():
		child.queue_free()

# --- GLOBAL AUDIO MANAGEMENT ---

func _resolve_music_stream(track: Variant) -> AudioStream:
	if track is AudioStream:
		return track
	if track is String:
		match track.to_lower():
			"menu", "main_menu":
				return menu_music
			"unsettling", "midevil", "midevil.ogg":
				return unsettling_music
			"calm", "calm.ogg":
				return calm_music
			"coolbosstheme", "coolbosstheme_demo2", "coolbosstheme_demo2.ogg", "boss":
				return boss_music
			"themedemoreprise", "themedemoreprise_demo1", "themedemoreprise_demo1.ogg", "win":
				return win_music
	return null

func _get_track_volume_db(stream: AudioStream) -> float:
	if stream == unsettling_music or stream == calm_music or stream == win_music:
		return 6.0
	return 0.0

func play_music(track: Variant) -> void:
	if not is_instance_valid(music_player):
		return
	var stream := _resolve_music_stream(track)
	if stream == null:
		return
	if stream == boss_music:
		_boss_music_locked = true
	elif _boss_music_locked and stream != win_music and stream != menu_music:
		return
	if music_player.stream == stream and music_player.playing:
		return

	if _music_tween and _music_tween.is_valid():
		_music_tween.kill()

	var target_db := _get_track_volume_db(stream)
	if music_player.playing:
		_music_tween = create_tween()
		_music_tween.tween_property(music_player, "volume_db", -24.0, 0.25)
		_music_tween.tween_callback(func():
			music_player.stream = stream
			music_player.play()
		)
		_music_tween.tween_property(music_player, "volume_db", target_db, 0.25)
	else:
		music_player.volume_db = target_db
		music_player.stream = stream
		music_player.play()

func _on_music_finished() -> void:
	if is_instance_valid(music_player) and music_player.stream:
		music_player.play()

func stop_music() -> void:
	music_player.stop()

func play_sfx(stream: AudioStream) -> void:
	sfx_player.stream = stream
	sfx_player.play()

func play_ui_sfx(stream: AudioStream) -> void:
	ui_sfx_player.stream = stream
	ui_sfx_player.play()
