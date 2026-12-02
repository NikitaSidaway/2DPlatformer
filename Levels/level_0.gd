extends Node2D

@onready var nature_zone_trigger: Area2D = $NatureZoneTrigger
@onready var boss_zone_trigger: Area2D = $BossZoneTrigger

var _current_zone: String = "unsettling"

func _ready() -> void:
	if nature_zone_trigger and not nature_zone_trigger.body_entered.is_connected(_on_nature_zone_entered):
		nature_zone_trigger.body_entered.connect(_on_nature_zone_entered)
	if boss_zone_trigger and not boss_zone_trigger.body_entered.is_connected(_on_boss_zone_entered):
		boss_zone_trigger.body_entered.connect(_on_boss_zone_entered)

func _on_nature_zone_entered(body: Node2D) -> void:
	if not body.is_in_group("player") or _current_zone == "nature":
		return
	_current_zone = "nature"

	var main := get_tree().current_scene
	if main and main.has_method("play_music"):
		main.play_music("calm.ogg")

func _on_boss_zone_entered(body: Node2D) -> void:
	if not body.is_in_group("player") or _current_zone == "boss":
		return
	_current_zone = "boss"

	var main := get_tree().current_scene
	if main:
		if main.has_method("set_respawn_position"):
			main.set_respawn_position(body.global_position)
		if main.has_method("play_music"):
			main.play_music("CoolBossTheme")
