@tool
extends Area2D
class_name CameraWall

enum BlockSide {
	LEFT = 0,
	RIGHT = 1,
	TOP = 2,
	BOTTOM = 3,
}

@export_enum("Left", "Right", "Top", "Bottom") var block_side: int = BlockSide.LEFT:
	set(value):
		block_side = value
		_sync_editor_visual()

@export_range(0.0, 256.0, 1.0) var deceleration_margin: float = 40.0

@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var editor_visual: ColorRect = $EditorVisual
@onready var edge_indicator: ColorRect = $EditorVisual/EdgeIndicator

const SIDE_COLORS: Array[Color] = [
	Color(0.2, 0.7, 1.0, 0.28),   # Left - Cyan/Blue
	Color(1.0, 0.55, 0.2, 0.28),  # Right - Orange
	Color(0.3, 0.9, 0.45, 0.28),  # Top - Green
	Color(0.95, 0.25, 0.35, 0.28),# Bottom - Red
]

const EDGE_COLORS: Array[Color] = [
	Color(0.2, 0.85, 1.0, 0.9),
	Color(1.0, 0.65, 0.2, 0.9),
	Color(0.35, 1.0, 0.5, 0.9),
	Color(1.0, 0.3, 0.4, 0.9),
]

func _ready() -> void:
	collision_layer = 0
	collision_mask = 0
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)

	if Engine.is_editor_hint():
		_sync_editor_visual()
		set_process(true)
	else:
		add_to_group("camera_walls")
		if is_instance_valid(editor_visual):
			editor_visual.visible = false
		set_process(false)

func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		_sync_editor_visual()

func _sync_editor_visual() -> void:
	if not is_inside_tree():
		return
	var shape_node := get_node_or_null("CollisionShape2D") as CollisionShape2D
	var visual := get_node_or_null("EditorVisual") as ColorRect
	var indicator := get_node_or_null("EditorVisual/EdgeIndicator") as ColorRect
	if shape_node == null or visual == null:
		return

	var rect_size := Vector2(32.0, 270.0)
	if shape_node.shape is RectangleShape2D:
		rect_size = (shape_node.shape as RectangleShape2D).size

	visual.visible = true
	visual.position = shape_node.position - rect_size * 0.5
	visual.size = rect_size

	var idx := clampi(block_side, 0, SIDE_COLORS.size() - 1)
	visual.color = SIDE_COLORS[idx]

	if indicator:
		indicator.color = EDGE_COLORS[idx]
		var thickness := 3.0
		match block_side:
			BlockSide.LEFT:
				# Camera stops against the right face of a Left wall
				indicator.position = Vector2(maxf(0.0, rect_size.x - thickness), 0.0)
				indicator.size = Vector2(minf(thickness, rect_size.x), rect_size.y)
			BlockSide.RIGHT:
				# Camera stops against the left face of a Right wall
				indicator.position = Vector2(0.0, 0.0)
				indicator.size = Vector2(minf(thickness, rect_size.x), rect_size.y)
			BlockSide.TOP:
				# Camera stops against the bottom face of a Top wall
				indicator.position = Vector2(0.0, maxf(0.0, rect_size.y - thickness))
				indicator.size = Vector2(rect_size.x, minf(thickness, rect_size.y))
			BlockSide.BOTTOM:
				# Camera stops against the top face of a Bottom wall
				indicator.position = Vector2(0.0, 0.0)
				indicator.size = Vector2(rect_size.x, minf(thickness, rect_size.y))

func get_world_rect() -> Rect2:
	var shape_node := collision_shape if is_instance_valid(collision_shape) else (get_node_or_null("CollisionShape2D") as CollisionShape2D)
	if shape_node == null or not (shape_node.shape is RectangleShape2D):
		return Rect2(global_position - Vector2(16.0, 16.0), Vector2(32.0, 32.0))
	var rect_shape := shape_node.shape as RectangleShape2D
	var world_size := rect_shape.size * shape_node.global_scale.abs()
	var top_left := shape_node.global_position - world_size * 0.5
	return Rect2(top_left, world_size)
