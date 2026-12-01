extends Area2D

const SPEED: float = 350.0
const DAMAGE: int = 80
const KNOCKBACK: float = 300.0

var direction: float = 1.0
var is_launched: bool = false
var holder: Node2D = null
var hold_offset: Vector2 = Vector2(0.0, -17.0) # Distance from player center

func _ready() -> void:
	$AnimatedSprite2D.play("default")
	
	# Connect collision signals (they won't trigger damage until launched)
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)

func _physics_process(delta: float) -> void:
	if not is_launched:
		if is_instance_valid(holder):
			$AnimatedSprite2D.flip_h = (direction < 0)
			
			# Adjust 9.5 to 7.5 if it shifts 2 pixels the other way
			var center_x := holder.global_position.x + 8.5
			global_position.x = center_x + (hold_offset.x * direction)
			global_position.y = holder.global_position.y + hold_offset.y
	else:
		position.x += direction * SPEED * delta

func launch(launch_direction: float) -> void:
	direction = launch_direction
	is_launched = true
	$AnimatedSprite2D.flip_h = (direction < 0)
	
	# Start the 3-second self-destruct timer only AFTER it is released
	get_tree().create_timer(3.0).timeout.connect(queue_free)

func _on_body_entered(body: Node2D) -> void:
	if not is_launched or body.is_in_group("player"):
		return
	if body.is_in_group("enemy") and body.has_method("take_damage"):
		body.take_damage(DAMAGE, direction * KNOCKBACK)
		queue_free()
	elif body is TileMapLayer:
		queue_free()

func _on_area_entered(area: Area2D) -> void:
	if not is_launched:
		return
	var parent := area.get_parent()
	if parent and parent.is_in_group("enemy") and parent.has_method("take_damage"):
		parent.take_damage(DAMAGE, direction * KNOCKBACK)
		queue_free()
