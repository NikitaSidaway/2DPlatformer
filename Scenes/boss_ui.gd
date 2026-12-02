extends CanvasLayer

@onready var health_bar: ProgressBar = $TopCenterContainer/HealthBar

func _ready() -> void:
	hide()

func show_boss_bar(current: int, max_hp: int) -> void:
	update_health(current, max_hp)
	show()

func update_health(current: int, max_hp: int) -> void:
	if health_bar == null and has_node("TopCenterContainer/HealthBar"):
		health_bar = $TopCenterContainer/HealthBar
	if health_bar:
		health_bar.max_value = max(1, max_hp)
		health_bar.value = clampi(current, 0, max_hp)

func hide_boss_bar() -> void:
	hide()
