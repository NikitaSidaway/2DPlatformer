extends CanvasLayer

@onready var health_bar: ProgressBar = $MarginContainer/HealthBar
@onready var hp_label: Label = $MarginContainer/HealthBar/HPLabel

func _ready() -> void:
	_ensure_references()

func _ensure_references() -> void:
	if health_bar == null and has_node("MarginContainer/HealthBar"):
		health_bar = $MarginContainer/HealthBar
	if hp_label == null and has_node("MarginContainer/HealthBar/HPLabel"):
		hp_label = $MarginContainer/HealthBar/HPLabel

func update_health(current: int, max_health: int) -> void:
	_ensure_references()
	if health_bar:
		health_bar.max_value = max_health
		health_bar.value = current
		
		# Dynamic color feedback: green -> yellow -> red
		var ratio := float(current) / float(max(1, max_health))
		var fill_style = health_bar.get_theme_stylebox("fill")
		if fill_style is StyleBoxFlat:
			if ratio > 0.5:
				fill_style.bg_color = Color(0.2, 0.82, 0.35, 1.0)
			elif ratio > 0.25:
				fill_style.bg_color = Color(0.95, 0.75, 0.15, 1.0)
			else:
				fill_style.bg_color = Color(0.9, 0.2, 0.2, 1.0)
				
	if hp_label:
		hp_label.text = "%d / %d" % [current, max_health]
