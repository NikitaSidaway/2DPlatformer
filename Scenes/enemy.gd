extends CharacterBody2D

const GRAVITY: float = 512.0
const CHASE_SPEED: float = 120.0
const ATTACK_DAMAGE: int = 20
const ATTACK_COOLDOWN: float = 1.2
const ATTACK_RANGE: float = 28.0

@export var max_health: int = 75
var current_health: int = 75
var is_dead: bool = false

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var detection_area: Area2D = $DetectionArea
@onready var attack_area: Area2D = $AttackArea
@onready var attack_timer: Timer = $AttackTimer

var target_player: CharacterBody2D = null
var is_attacking: bool = false
var can_attack: bool = true

func _ready() -> void:
	add_to_group("enemy")
	current_health = max_health
	
	if detection_area:
		detection_area.body_entered.connect(_on_detection_body_entered)
		detection_area.body_exited.connect(_on_detection_body_exited)
	
	if attack_area:
		attack_area.body_entered.connect(_on_attack_body_entered)
		attack_area.body_exited.connect(_on_attack_body_exited)
	
	if attack_timer:
		attack_timer.wait_time = ATTACK_COOLDOWN
		attack_timer.one_shot = true
		attack_timer.timeout.connect(_on_attack_cooldown_finished)
	
	if sprite:
		sprite.animation_finished.connect(_on_sprite_animation_finished)
		sprite.play("idle")

func take_damage(amount: int, knockback: float = 0.0) -> void:
	if is_dead or current_health <= 0:
		return
	
	current_health = maxi(0, current_health - amount)
	
	# Knockback
	velocity.x = knockback
	velocity.y = -80.0
	
	# Hit flash
	if sprite:
		var tween := create_tween()
		if tween:
			sprite.modulate = Color(1.0, 0.2, 0.2, 0.7)
			tween.tween_property(sprite, "modulate", Color.WHITE, 0.15)
			tween.tween_callback(func():
				if is_instance_valid(sprite) and not is_dead:
					sprite.modulate = Color.WHITE
			)
		else:
			sprite.modulate = Color(1.0, 0.2, 0.2, 0.7)
			var tree := get_tree()
			if tree:
				tree.create_timer(0.15).timeout.connect(func():
					if is_instance_valid(sprite) and not is_dead:
						sprite.modulate = Color.WHITE
				)
	
	if current_health <= 0:
		die()

func die() -> void:
	is_dead = true
	set_physics_process(false)
	collision_layer = 0
	collision_mask = 0
	if detection_area:
		detection_area.set_deferred("monitoring", false)
	if attack_area:
		attack_area.set_deferred("monitoring", false)
		
	# Death fade effect then queue_free
	if sprite:
		var tween := create_tween()
		if tween:
			tween.tween_property(sprite, "modulate", Color(1.0, 0.2, 0.2, 0.0), 0.22)
			tween.tween_callback(queue_free)
			return
	queue_free()

func _physics_process(delta: float) -> void:
	if is_dead:
		return

	# 1. Apply gravity
	if not is_on_floor():
		velocity.y += GRAVITY * delta
		
	# 2. Player search/validation
	_update_target_player()
	
	# 3. Check for attack opportunity
	if can_attack and not is_attacking and _is_player_in_attack_range():
		_perform_attack()
		
	# 4. Movement / Chase logic
	if is_attacking:
		velocity.x = move_toward(velocity.x, 0, CHASE_SPEED)
	elif target_player and target_player.visible and target_player.get("current_health") != null and target_player.current_health > 0:
		var diff_x := target_player.global_position.x - global_position.x
		if absf(diff_x) > 10.0:
			var dir := signf(diff_x)
			velocity.x = move_toward(velocity.x, dir * CHASE_SPEED, CHASE_SPEED * 4.0 * delta)
			# Default sprite faces left: dir > 0 -> flip_h = true (face right)
			if sprite:
				sprite.flip_h = (dir > 0)
		else:
			velocity.x = move_toward(velocity.x, 0, CHASE_SPEED)
			
		if sprite and sprite.animation != "idle":
			sprite.play("idle")
	else:
		velocity.x = move_toward(velocity.x, 0, CHASE_SPEED)
		if sprite and sprite.animation != "idle":
			sprite.play("idle")
			
	move_and_slide()

func _update_target_player() -> void:
	if target_player:
		if not is_instance_valid(target_player) or not target_player.visible or (target_player.get("current_health") != null and target_player.current_health <= 0):
			target_player = null
			
	if target_player == null and detection_area:
		for body in detection_area.get_overlapping_bodies():
			if body.is_in_group("player") and body.visible and (body.get("current_health") == null or body.current_health > 0):
				target_player = body as CharacterBody2D
				break

func _is_player_in_attack_range() -> bool:
	if target_player == null or not is_instance_valid(target_player):
		return false
	if not target_player.visible or (target_player.get("current_health") != null and target_player.current_health <= 0):
		return false
		
	if attack_area:
		for body in attack_area.get_overlapping_bodies():
			if body == target_player:
				return true
			
	var diff_x := absf(target_player.global_position.x - global_position.x)
	var diff_y := absf(target_player.global_position.y - global_position.y)
	return diff_x <= ATTACK_RANGE and diff_y <= 32.0

func _perform_attack() -> void:
	if not can_attack or target_player == null:
		return
		
	can_attack = false
	is_attacking = true
	if attack_timer:
		attack_timer.start(ATTACK_COOLDOWN)
	
	# Face the player when attacking
	var diff_x := target_player.global_position.x - global_position.x
	if diff_x != 0 and sprite:
		sprite.flip_h = (diff_x > 0)
		
	if sprite:
		sprite.play("attack")
	
	if target_player.has_method("take_damage"):
		target_player.take_damage(ATTACK_DAMAGE)

func _on_sprite_animation_finished() -> void:
	if sprite and sprite.animation == "attack":
		is_attacking = false
		sprite.play("idle")
		if can_attack and _is_player_in_attack_range():
			_perform_attack()

func _on_attack_cooldown_finished() -> void:
	can_attack = true
	if not is_attacking and _is_player_in_attack_range():
		_perform_attack()

func _on_detection_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		target_player = body as CharacterBody2D

func _on_detection_body_exited(body: Node2D) -> void:
	if body == target_player:
		target_player = null

func _on_attack_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		target_player = body as CharacterBody2D
		if can_attack and not is_attacking:
			_perform_attack()

func _on_attack_body_exited(_body: Node2D) -> void:
	pass
