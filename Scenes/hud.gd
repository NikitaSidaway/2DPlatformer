extends CanvasLayer

@onready var health_bar: ProgressBar = $MarginContainer/HealthBar
@onready var hp_label: Label = $MarginContainer/HealthBar/HPLabel

@onready var super_kick_icon: TextureRect = $AbilityContainer/SuperKickSlot/Margin/HBox/IconContainer/SuperKickIcon
@onready var cooldown_overlay: ColorRect = $AbilityContainer/SuperKickSlot/Margin/HBox/IconContainer/CooldownOverlay
@onready var cooldown_label: Label = $AbilityContainer/SuperKickSlot/Margin/HBox/IconContainer/CooldownLabel

var _was_on_cooldown: bool = false

func _ready() -> void:
	_ensure_references()

func _ensure_references() -> void:
	if health_bar == null and has_node("MarginContainer/HealthBar"):
		health_bar = $MarginContainer/HealthBar
	if hp_label == null and has_node("MarginContainer/HealthBar/HPLabel"):
		hp_label = $MarginContainer/HealthBar/HPLabel
	if super_kick_icon == null and has_node("AbilityContainer/SuperKickSlot/Margin/HBox/IconContainer/SuperKickIcon"):
		super_kick_icon = $AbilityContainer/SuperKickSlot/Margin/HBox/IconContainer/SuperKickIcon
	if cooldown_overlay == null and has_node("AbilityContainer/SuperKickSlot/Margin/HBox/IconContainer/CooldownOverlay"):
		cooldown_overlay = $AbilityContainer/SuperKickSlot/Margin/HBox/IconContainer/CooldownOverlay
	if cooldown_label == null and has_node("AbilityContainer/SuperKickSlot/Margin/HBox/IconContainer/CooldownLabel"):
		cooldown_label = $AbilityContainer/SuperKickSlot/Margin/HBox/IconContainer/CooldownLabel

func update_health(current: int, max_health: int) -> void:
	_ensure_references()
	if health_bar:
		health_bar.max_value = max_health
		health_bar.value = current
		
		# Dynamic color feedback: green -> yellow -> red
		var ratio := float(current) / float(max(1, max_health))
		var fill_style = health_bar.get_theme_stylebox("fill")
		if fill_style is StyleBoxFlat:
			fill_style.anti_aliasing = false
			fill_style.corner_radius_top_left = 0
			fill_style.corner_radius_top_right = 0
			fill_style.corner_radius_bottom_right = 0
			fill_style.corner_radius_bottom_left = 0
			fill_style.border_width_left = 1
			fill_style.border_width_top = 1
			fill_style.border_width_right = 1
			fill_style.border_width_bottom = 1
			fill_style.border_color = Color(0.27451, 0.301961, 0.376471, 1)
			if ratio > 0.5:
				fill_style.bg_color = Color(0.2, 0.82, 0.35, 1.0)
			elif ratio > 0.25:
				fill_style.bg_color = Color(0.95, 0.75, 0.15, 1.0)
			else:
				fill_style.bg_color = Color(0.9, 0.2, 0.2, 1.0)
				
	if hp_label:
		hp_label.text = "%d / %d" % [current, max_health]

func update_super_kick_cooldown(time_left: float, _total_cooldown: float) -> void:
	_ensure_references()
	if time_left > 0.05:
		_was_on_cooldown = true
		if super_kick_icon:
			super_kick_icon.modulate = Color(0.35, 0.35, 0.35, 0.85)
		if cooldown_overlay:
			cooldown_overlay.visible = true
		if cooldown_label:
			cooldown_label.visible = true
			cooldown_label.text = "%.1f" % time_left if time_left < 1.0 else "%d" % ceilf(time_left)
	else:
		if cooldown_overlay:
			cooldown_overlay.visible = false
		if cooldown_label:
			cooldown_label.visible = false
		if super_kick_icon:
			if _was_on_cooldown:
				_was_on_cooldown = false
				super_kick_icon.modulate = Color(1.8, 1.8, 1.4, 1.0)
				var tween := create_tween()
				if tween:
					tween.tween_property(super_kick_icon, "modulate", Color.WHITE, 0.25)
			else:
				super_kick_icon.modulate = Color.WHITE

func reset_cooldowns() -> void:
	_ensure_references()
	_was_on_cooldown = false
	if super_kick_icon:
		super_kick_icon.modulate = Color.WHITE
	if cooldown_overlay:
		cooldown_overlay.visible = false
	if cooldown_label:
		cooldown_label.visible = false
