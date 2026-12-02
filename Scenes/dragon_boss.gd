extends CharacterBody2D
class_name DragonBoss

signal health_changed(current_health: int, max_health: int)
signal boss_engaged(current_health: int, max_health: int)
signal boss_defeated
signal boss_died

enum State {
	IDLE,
	CHASE,
	ATTACK,
	COOLDOWN,
	DEAD,
}

const GRAVITY: float = 512.0
const CHASE_SPEED: float = 95.0
const MELEE_RANGE: float = 84.0
const ATTACK_DAMAGE: int = 30
const ATTACK_COOLDOWN: float = 0.9

@export var max_health: int = 200
var current_health: int = 200
var state: State = State.IDLE

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var detection_area: Area2D = $DetectionArea
@onready var attack_hitbox: Area2D = $AttackHitbox

var target_player: CharacterBody2D = null
var start_position: Vector2 = Vector2.ZERO
var _cooldown_timer: float = 0.0
var _engaged: bool = false
var _hit_player_this_attack: bool = false

func _ready() -> void:
	add_to_group("enemy")
	add_to_group("boss")
	start_position = global_position
	current_health = max_health

	if detection_area and not detection_area.body_entered.is_connected(_on_detection_body_entered):
		detection_area.body_entered.connect(_on_detection_body_entered)
	if attack_hitbox:
		attack_hitbox.set_deferred("monitoring", false)
		if not attack_hitbox.body_entered.is_connected(_on_attack_hitbox_body_entered):
			attack_hitbox.body_entered.connect(_on_attack_hitbox_body_entered)
	if sprite:
		if not sprite.animation_finished.is_connected(_on_sprite_animation_finished):
			sprite.animation_finished.connect(_on_sprite_animation_finished)
		sprite.play("Idle")

func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		return

	if not is_on_floor():
		velocity.y += GRAVITY * delta

	if target_player and (not is_instance_valid(target_player) or not target_player.visible or (target_player.get("current_health") != null and target_player.current_health <= 0)):
		target_player = null
		if state == State.CHASE or state == State.COOLDOWN:
			state = State.IDLE

	match state:
		State.IDLE:
			velocity.x = move_toward(velocity.x, 0.0, CHASE_SPEED)
			if sprite and sprite.animation != "Idle":
				sprite.play("Idle")
			if target_player:
				state = State.CHASE

		State.CHASE:
			if target_player == null:
				state = State.IDLE
			else:
				var diff_x := target_player.global_position.x - global_position.x
				var diff_y := absf(target_player.global_position.y - global_position.y)
				if absf(diff_x) < MELEE_RANGE and diff_y < 64.0:
					_start_attack(diff_x)
				else:
					var dir := signf(diff_x)
					velocity.x = dir * CHASE_SPEED
					_set_facing(dir)
					if sprite and sprite.animation != "Walk":
						sprite.play("Walk")

		State.ATTACK:
			velocity.x = 0.0

		State.COOLDOWN:
			velocity.x = move_toward(velocity.x, 0.0, CHASE_SPEED)
			if sprite and sprite.animation != "Idle":
				sprite.play("Idle")
			_cooldown_timer -= delta
			if _cooldown_timer <= 0.0:
				state = State.CHASE if target_player else State.IDLE

	move_and_slide()

func _set_facing(dir: float) -> void:
	if dir == 0.0:
		return
	var facing_right := dir > 0.0
	if sprite:
		# Default sprite faces left, so flip_h = true when facing right
		sprite.flip_h = facing_right
	if attack_hitbox:
		attack_hitbox.position.x = 64.0 if facing_right else -64.0

func _start_attack(diff_x: float) -> void:
	state = State.ATTACK
	velocity.x = 0.0
	_hit_player_this_attack = false
	if diff_x != 0.0:
		_set_facing(signf(diff_x))
	if sprite:
		sprite.play("Attack")
	if attack_hitbox:
		attack_hitbox.monitoring = true
		for body in attack_hitbox.get_overlapping_bodies():
			_damage_player(body)

func _on_sprite_animation_finished() -> void:
	if state == State.ATTACK and sprite and sprite.animation == "Attack":
		if attack_hitbox:
			attack_hitbox.set_deferred("monitoring", false)
		_cooldown_timer = ATTACK_COOLDOWN
		state = State.COOLDOWN
		sprite.play("Idle")

func _on_detection_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		target_player = body as CharacterBody2D
		if not _engaged:
			_engaged = true
			boss_engaged.emit(current_health, max_health)

func _on_attack_hitbox_body_entered(body: Node2D) -> void:
	if state == State.ATTACK:
		_damage_player(body)

func _damage_player(body: Node2D) -> void:
	if _hit_player_this_attack or body == null:
		return
	if body.is_in_group("player") and body.has_method("take_damage"):
		_hit_player_this_attack = true
		body.take_damage(ATTACK_DAMAGE)

func take_damage(amount: int, knockback: float = 0.0) -> void:
	if state == State.DEAD or current_health <= 0:
		return

	current_health = maxi(0, current_health - amount)
	health_changed.emit(current_health, max_health)

	velocity.x = knockback * 0.4
	if sprite:
		var tween := create_tween()
		if tween:
			sprite.modulate = Color(1.0, 0.25, 0.25, 0.8)
			tween.tween_property(sprite, "modulate", Color.WHITE, 0.15)

	if current_health <= 0:
		_die()

func reset_boss() -> void:
	current_health = max_health
	state = State.IDLE
	target_player = null
	_cooldown_timer = 0.0
	_engaged = false
	_hit_player_this_attack = false
	global_position = start_position
	velocity = Vector2.ZERO
	if attack_hitbox:
		attack_hitbox.set_deferred("monitoring", false)
	if sprite:
		sprite.modulate = Color.WHITE
		sprite.play("Idle")
	health_changed.emit(current_health, max_health)

func _die() -> void:
	state = State.DEAD
	set_physics_process(false)
	collision_layer = 0
	collision_mask = 0
	if detection_area:
		detection_area.set_deferred("monitoring", false)
	if attack_hitbox:
		attack_hitbox.set_deferred("monitoring", false)
	boss_defeated.emit()

	if sprite:
		var tween := create_tween()
		if tween:
			tween.tween_property(sprite, "modulate", Color(1.0, 0.2, 0.2, 0.0), 0.35)
			tween.tween_callback(func():
				boss_died.emit()
				queue_free()
			)
			return
	boss_died.emit()
	queue_free()
