extends CharacterBody2D

signal health_changed(current_health: int, max_health: int)
signal player_died

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D

const SPEED = 192
const JUMP_VELOCITY = -256
const DASH_SPEED = 400
const DASH_DURATION = 0.2 
const DASH_COOLDOWN = 0.5 

@export var max_health: int = 100
var current_health: int = 100
var is_invulnerable: bool = false
@export var invulnerability_duration: float = 1.0

var is_dashing: bool = false
var can_dash: bool = true
var dash_direction: float = 0.0

func _ready() -> void:
	_ensure_references()
	add_to_group("player")
	current_health = max_health

func _ensure_references() -> void:
	if sprite == null and has_node("AnimatedSprite2D"):
		sprite = $AnimatedSprite2D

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
	
	# Single quick modulate flash (~0.18s) to red and smoothly back to normal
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
			get_tree().create_timer(0.18).timeout.connect(func():
				if is_instance_valid(sprite):
					sprite.modulate = Color.WHITE
			)
	
	# Keep the full 1.0-second invulnerability cooldown active
	var tree := get_tree()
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
	if is_instance_valid(sprite):
		sprite.modulate = Color.WHITE
	health_changed.emit(current_health, max_health)

func start_dash() -> void:
	is_dashing = true
	can_dash = false
	
	# Dash in the direction faced, or movement input direction if held
	var input_dir := Input.get_axis("Left", "Right")
	if input_dir != 0:
		dash_direction = input_dir
	else:
		dash_direction = -1.0 if sprite.flip_h else 1.0

	# Timer for dash duration
	get_tree().create_timer(DASH_DURATION).timeout.connect(func():
		is_dashing = false
	)
	
	# Timer for dash cooldown
	get_tree().create_timer(DASH_COOLDOWN).timeout.connect(func():
		can_dash = true
	)

func _physics_process(delta: float) -> void:
	# Add gravity if not dashing and in air
	if not is_on_floor() and not is_dashing:
		velocity += get_gravity() * delta

	# Check for dash input
	if Input.is_action_just_pressed("Dash") and can_dash:
		start_dash()

	# Handle jump (disabled while dashing)
	if Input.is_action_just_pressed("Jump") and is_on_floor() and not is_dashing:
		velocity.y = JUMP_VELOCITY

	# Movement logic
	if is_dashing:
		# Lock horizontal velocity during dash
		velocity.x = dash_direction * DASH_SPEED
		velocity.y = 0 # Prevents falling mid-dash
	else:
		var direction := Input.get_axis("Left", "Right")
		if direction != 0:
			velocity.x = direction * SPEED
			sprite.flip_h = (direction < 0)
			if sprite.animation != "walk":
				sprite.play("walk")
		else:
			velocity.x = move_toward(velocity.x, 0, SPEED)
			if sprite.animation != "idle":
				sprite.play("idle")

	move_and_slide()
	
	
