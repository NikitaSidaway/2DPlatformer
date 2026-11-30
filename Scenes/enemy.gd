extends CharacterBody2D

const GRAVITY: float = 512.0
const CHASE_SPEED: float = 120.0
const ATTACK_DAMAGE: int = 20
const ATTACK_COOLDOWN: float = 1.2
const ATTACK_RANGE: float = 28.0

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var detection_area: Area2D = $DetectionArea
@onready var attack_area: Area2D = $AttackArea
@onready var attack_timer: Timer = $AttackTimer

var target_player: CharacterBody2D = null
var is_attacking: bool = false
var can_attack: bool = true

func _ready() -> void:
	detection_area.body_entered.connect(_on_detection_body_entered)
	detection_area.body_exited.connect(_on_detection_body_exited)
	
	attack_area.body_entered.connect(_on_attack_body_entered)
	attack_area.body_exited.connect(_on_attack_body_exited)
	
	attack_timer.wait_time = ATTACK_COOLDOWN
	attack_timer.one_shot = true
	attack_timer.timeout.connect(_on_attack_cooldown_finished)
	
	sprite.animation_finished.connect(_on_sprite_animation_finished)
	sprite.play("idle")

func _physics_process(delta: float) -> void:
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
	elif target_player and target_player.visible and target_player.current_health > 0:
		var diff_x := target_player.global_position.x - global_position.x
		if absf(diff_x) > 10.0:
			var dir := signf(diff_x)
			velocity.x = dir * CHASE_SPEED
			# Default sprite faces left: dir > 0 -> flip_h = true (face right)
			sprite.flip_h = (dir > 0)
		else:
			velocity.x = move_toward(velocity.x, 0, CHASE_SPEED)
			
		if sprite.animation != "idle":
			sprite.play("idle")
	else:
		velocity.x = move_toward(velocity.x, 0, CHASE_SPEED)
		if sprite.animation != "idle":
			sprite.play("idle")
			
	move_and_slide()

func _update_target_player() -> void:
	if target_player:
		if not is_instance_valid(target_player) or not target_player.visible or target_player.current_health <= 0:
			target_player = null
			
	if target_player == null:
		for body in detection_area.get_overlapping_bodies():
			if body.is_in_group("player") and body.visible and body.get("current_health") > 0:
				target_player = body as CharacterBody2D
				break

func _is_player_in_attack_range() -> bool:
	if target_player == null or not is_instance_valid(target_player):
		return false
	if not target_player.visible or target_player.current_health <= 0:
		return false
		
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
	attack_timer.start(ATTACK_COOLDOWN)
	
	# Face the player when attacking
	var diff_x := target_player.global_position.x - global_position.x
	if diff_x != 0:
		sprite.flip_h = (diff_x > 0)
		
	sprite.play("attack")
	
	if target_player.has_method("take_damage"):
		target_player.take_damage(ATTACK_DAMAGE)

func _on_sprite_animation_finished() -> void:
	if sprite.animation == "attack":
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
