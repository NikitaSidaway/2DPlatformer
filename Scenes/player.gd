extends CharacterBody2D

signal health_changed(current_health: int, max_health: int)
signal player_died
signal super_kick_used(cooldown: float)
signal super_kick_cooldown_updated(time_left: float, total_cooldown: float)

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var kick_hitbox: Area2D = $KickHitbox

const SPEED = 192
const JUMP_VELOCITY = -256
const DASH_SPEED = 400
const DASH_DURATION = 0.2 
const DASH_COOLDOWN = 0.5 

# Attack stats
const KICK_COOLDOWN: float = 0.35
const KICK_DURATION: float = 0.2
const KICK_DAMAGE: int = 25
const KICK_KNOCKBACK: float = 140.0

const SUPER_KICK_COOLDOWN: float = 4.0
const SUPER_KICK_DURATION: float = 0.28
const SUPER_KICK_DAMAGE: int = 60
const SUPER_KICK_KNOCKBACK: float = 320.0

var held_fireball: Area2D = null

@export var max_health: int = 100
var current_health: int = 100
var is_invulnerable: bool = false
@export var invulnerability_duration: float = 1.0

var is_dashing: bool = false
var can_dash: bool = true
var dash_direction: float = 0.0

var is_attacking: bool = false
var can_kick: bool = true
var super_kick_timer: float = 0.0
var _current_attack_damage: int = 0
var _current_attack_knockback: float = 0.0
var _hit_targets_this_attack: Array[Node] = []
var _pending_spike_death: bool = false

const CROUCH_TIME_REQUIRED: float = 2.0 # Seconds needed to hold crouch
const FIREBALL_SCENE = preload("res://Scenes/fireball.tscn")

var is_crouching: bool = false
var crouch_hold_timer: float = 0.0
var is_super_form: bool = false

func _ready() -> void:
	_ensure_references()
	add_to_group("player")
	current_health = max_health
	_setup_fallback_inputs()

func _ensure_references() -> void:
	if sprite == null and has_node("AnimatedSprite2D"):
		sprite = $AnimatedSprite2D
	if kick_hitbox == null and has_node("KickHitbox"):
		kick_hitbox = $KickHitbox
	if kick_hitbox and not kick_hitbox.body_entered.is_connected(_on_kick_hitbox_body_entered):
		kick_hitbox.body_entered.connect(_on_kick_hitbox_body_entered)

func _setup_fallback_inputs() -> void:
	# Fallback registration in case project settings aren't loaded yet
	if not InputMap.has_action("kick"):
		InputMap.add_action("kick")
		var ev := InputEventKey.new()
		ev.physical_keycode = KEY_J
		InputMap.action_add_event("kick", ev)
	if not InputMap.has_action("super_kick"):
		InputMap.add_action("super_kick")
		var ev2 := InputEventKey.new()
		ev2.physical_keycode = KEY_K
		InputMap.action_add_event("super_kick", ev2)
	
	if not InputMap.has_action("crouch"):
		InputMap.add_action("crouch")
		var ev3 := InputEventKey.new()
		ev3.physical_keycode = KEY_S # Press S to crouch
		InputMap.action_add_event("crouch", ev3)
	if not InputMap.has_action("super_action"):
		InputMap.add_action("super_action")
		var ev4 := InputEventKey.new()
		ev4.physical_keycode = KEY_E # Press E for Super Action
		InputMap.action_add_event("super_action", ev4)
		

func _update_hitbox_facing() -> void:
	if kick_hitbox and sprite:
		# Player body center is around x=8.5. Offset forward in facing direction
		kick_hitbox.position.x = -7.5 if sprite.flip_h else 24.5

func perform_normal_kick() -> void:
	if is_attacking or not can_kick or is_dashing:
		return
	
	can_kick = false
	is_attacking = true
	_current_attack_damage = KICK_DAMAGE
	_current_attack_knockback = KICK_KNOCKBACK
	_hit_targets_this_attack.clear()
	
	_update_hitbox_facing()
	if sprite:
		sprite.play("kick")
	
	if kick_hitbox:
		kick_hitbox.monitoring = true
		_check_existing_hitbox_overlaps()
	
	# Attack duration timer
	var tree := get_tree()
	if tree:
		tree.create_timer(KICK_DURATION).timeout.connect(_on_attack_duration_finished)
		tree.create_timer(KICK_COOLDOWN).timeout.connect(func():
			can_kick = true
		)
	else:
		_on_attack_duration_finished()
		can_kick = true

func perform_super_kick() -> void:
	if is_attacking or super_kick_timer > 0.0 or is_dashing:
		return
	
	super_kick_timer = SUPER_KICK_COOLDOWN
	super_kick_used.emit(SUPER_KICK_COOLDOWN)
	super_kick_cooldown_updated.emit(SUPER_KICK_COOLDOWN, SUPER_KICK_COOLDOWN)
	
	is_attacking = true
	_current_attack_damage = SUPER_KICK_DAMAGE
	_current_attack_knockback = SUPER_KICK_KNOCKBACK
	_hit_targets_this_attack.clear()
	
	_update_hitbox_facing()
	if sprite:
		sprite.play("kick strong")
	
	if kick_hitbox:
		kick_hitbox.monitoring = true
		_check_existing_hitbox_overlaps()
	
	var tree := get_tree()
	if tree:
		tree.create_timer(SUPER_KICK_DURATION).timeout.connect(_on_attack_duration_finished)
	else:
		_on_attack_duration_finished()

func perform_super_form_action() -> void:
	if is_attacking or is_dashing or not is_super_form:
		return

	is_attacking = true
	if sprite:
		sprite.play("kick strong")

	# Launch the fireball that was following the player
	var facing_dir := -1.0 if (sprite and sprite.flip_h) else 1.0
	if is_instance_valid(held_fireball):
		held_fireball.launch(facing_dir)
		held_fireball = null

	# Wait for the kick animation to finish
	await get_tree().create_timer(SUPER_KICK_DURATION).timeout

	# Return to normal form
	is_super_form = false
	is_attacking = false
	_update_movement_animation()

func _check_existing_hitbox_overlaps() -> void:
	if not kick_hitbox:
		return
	for body in kick_hitbox.get_overlapping_bodies():
		_hit_enemy(body)
	for area in kick_hitbox.get_overlapping_areas():
		var parent = area.get_parent()
		if parent:
			_hit_enemy(parent)

func _on_kick_hitbox_body_entered(body: Node2D) -> void:
	if is_attacking:
		_hit_enemy(body)

func _hit_enemy(target: Node) -> void:
	if target == null or _hit_targets_this_attack.has(target):
		return
	if target.is_in_group("enemy") and target.has_method("take_damage"):
		_hit_targets_this_attack.append(target)
		var facing_dir := -1.0 if (sprite and sprite.flip_h) else 1.0
		target.take_damage(_current_attack_damage, facing_dir * _current_attack_knockback)

func _on_attack_duration_finished() -> void:
	is_attacking = false
	if kick_hitbox:
		kick_hitbox.monitoring = false
	_hit_targets_this_attack.clear()
	_update_movement_animation()

func _update_movement_animation() -> void:
	if is_attacking or sprite == null:
		return
	if is_crouching:
		if sprite.animation != "crouch":
			sprite.play("crouch")
	elif is_dashing:
		if sprite.animation != "rolling":
			sprite.play("rolling")
	elif not is_on_floor():
		if velocity.y < 0:
			var jumpup := "super_jumpup" if is_super_form else "jumpup"
			if sprite.animation != jumpup:
				sprite.play(jumpup)
		else:
			var jumpdown := "super_jumpdown" if is_super_form else "jumpdown"
			if sprite.animation != jumpdown:
				sprite.play(jumpdown)
	elif absf(velocity.x) > 10.0:
		var super_walk := "super_walk" if is_super_form else "walk"
		if sprite.animation != super_walk:
			sprite.play(super_walk)
	else:
		var idle_anim := "super_idle" if is_super_form else "idle"
		if sprite.animation != idle_anim:
			sprite.play(idle_anim)

func take_damage(amount: int) -> void:
	if is_invulnerable or current_health <= 0:
		return
	
	current_health = clampi(current_health - amount, 0, max_health)
	health_changed.emit(current_health, max_health)
	
	if current_health <= 0:
		die()
	else:
		start_invulnerability()

func start_invulnerability() -> void:
	_ensure_references()
	is_invulnerable = true
	var tree := get_tree()
	
	if sprite:
		var tween := create_tween()
		if tween:
			sprite.modulate = Color(1.0, 0.2, 0.2, 0.6)
			tween.tween_property(sprite, "modulate", Color.WHITE, 0.18)
			tween.tween_callback(func():
				if is_instance_valid(sprite):
					sprite.modulate = Color.WHITE
			)
		else:
			sprite.modulate = Color(1.0, 0.2, 0.2, 0.6)
			if tree:
				tree.create_timer(0.18).timeout.connect(func():
					if is_instance_valid(sprite):
						sprite.modulate = Color.WHITE
				)
	
	if tree:
		tree.create_timer(invulnerability_duration).timeout.connect(func():
			is_invulnerable = false
		)

func die() -> void:
	velocity = Vector2.ZERO
	player_died.emit()

func reset_health() -> void:
	_ensure_references()
	current_health = max_health
	is_invulnerable = false
	_pending_spike_death = false
	is_attacking = false
	can_kick = true
	super_kick_timer = 0.0
	if kick_hitbox:
		kick_hitbox.set_deferred("monitoring", false)
	super_kick_cooldown_updated.emit(0.0, SUPER_KICK_COOLDOWN)
	if is_instance_valid(sprite):
		sprite.modulate = Color.WHITE
	health_changed.emit(current_health, max_health)

func start_dash() -> void:
	is_dashing = true
	can_dash = false
	
	var input_dir := Input.get_axis("Left", "Right")
	if input_dir != 0:
		dash_direction = input_dir
	else:
		dash_direction = -1.0 if sprite.flip_h else 1.0

	var tree := get_tree()
	if tree:
		tree.create_timer(DASH_DURATION).timeout.connect(func():
			is_dashing = false
		)
		tree.create_timer(DASH_COOLDOWN).timeout.connect(func():
			can_dash = true
		)
	else:
		is_dashing = false
		can_dash = true

func _physics_process(delta: float) -> void:
	# 1. Update cooldown timers
	if super_kick_timer > 0.0:
		super_kick_timer = maxf(0.0, super_kick_timer - delta)
		super_kick_cooldown_updated.emit(super_kick_timer, SUPER_KICK_COOLDOWN)
	
	# 2. Gravity
	if not is_on_floor() and not is_dashing:
		velocity += get_gravity() * delta

# 3. Input Handling
	if not is_dashing and not is_attacking:
		# Check for Super Form Action FIRST
		if is_super_form and Input.is_action_just_pressed("super_action"):
			is_crouching = false
			perform_super_form_action()
		# Check for Crouching (only on floor, and not already super)
		elif Input.is_action_pressed("crouch") and is_on_floor() and not is_super_form:
			is_crouching = true
			crouch_hold_timer += delta
			if crouch_hold_timer >= CROUCH_TIME_REQUIRED:
				is_crouching = false
				is_super_form = true
				crouch_hold_timer = 0.0
				
				# Spawn the fireball and make it follow the player
				held_fireball = FIREBALL_SCENE.instantiate()
				held_fireball.holder = self
				held_fireball.direction = -1.0 if sprite.flip_h else 1.0
				get_tree().current_scene.add_child(held_fireball)
		else:
			# Reset crouch if button is released early or player leaves floor
			is_crouching = false
			crouch_hold_timer = 0.0
			
			# Normal actions (only allowed when NOT crouching)
			if Input.is_action_just_pressed("super_kick") and super_kick_timer <= 0.0:
				perform_super_kick()
			elif Input.is_action_just_pressed("kick") and can_kick:
				perform_normal_kick()
			elif Input.is_action_just_pressed("Dash") and can_dash:
				start_dash()
			elif Input.is_action_just_pressed("Jump") and is_on_floor():
				velocity.y = JUMP_VELOCITY

	# 4. Movement Logic
	if is_dashing:
		velocity.x = dash_direction * DASH_SPEED
		velocity.y = 0
	elif is_attacking or is_crouching:
		# Stop horizontal movement while attacking or charging crouch
		velocity.x = move_toward(velocity.x, 0, SPEED * 2.0 * delta)
	else:
		var direction := Input.get_axis("Left", "Right")
		if direction != 0:
			velocity.x = direction * SPEED
			sprite.flip_h = (direction < 0)
			_update_hitbox_facing()
			if is_instance_valid(held_fireball):
				held_fireball.direction = -1.0 if sprite.flip_h else 1.0
		else:
			velocity.x = move_toward(velocity.x, 0, SPEED)

	_update_movement_animation()
	move_and_slide()
	_check_spike_collisions()

func _check_spike_collisions() -> void:
	if _pending_spike_death or current_health <= 0:
		return
	for i in get_slide_collision_count():
		var collision := get_slide_collision(i)
		var collider := collision.get_collider()
		if collider is TileMapLayer:
			var tile_map := collider as TileMapLayer
			var hit_spike := false
			if tile_map.has_method("get_coords_for_body_rid"):
				var rid_cell := tile_map.get_coords_for_body_rid(collision.get_collider_rid())
				if _is_spike_cell(tile_map, rid_cell):
					hit_spike = true
			if not hit_spike:
				var sample_pos := collision.get_position() - collision.get_normal() * 2.0
				var sample_cell := tile_map.local_to_map(tile_map.to_local(sample_pos))
				hit_spike = _is_spike_cell(tile_map, sample_cell)
			if hit_spike:
				_pending_spike_death = true
				is_invulnerable = false
				take_damage.call_deferred(max_health)
				return

func _is_spike_cell(tile_map: TileMapLayer, cell: Vector2i) -> bool:
	var source_id := tile_map.get_cell_source_id(cell)
	if source_id == -1:
		return false
	var tile_data := tile_map.get_cell_tile_data(cell)
	if tile_data and tile_map.tile_set and tile_map.tile_set.get_custom_data_layer_by_name("is_spike") != -1:
		if bool(tile_data.get_custom_data("is_spike")):
			return true
	if tile_map.tile_set:
		var source := tile_map.tile_set.get_source(source_id)
		if source is TileSetAtlasSource and source.texture:
			return source.texture.resource_path.ends_with("Spike.png")
	return false
