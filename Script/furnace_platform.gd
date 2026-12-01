class_name FurnacePlatform
extends StaticBody2D

@export_group("Fire Settings")
@export var fire_duration: float = 3.0

@export_group("Visuals")
@export var furnace_sprite: AnimatedSprite2D

@onready var fire_left: Area2D = get_node_or_null("Fires/FireLeft")
@onready var fire_right: Area2D = get_node_or_null("Fires/FireRight")
@onready var fire_bottom: Area2D = get_node_or_null("Fires/FireBottom")
@onready var fire_top: Area2D = get_node_or_null("Fires/FireTop")

func _ready() -> void:
	if furnace_sprite == null:
		furnace_sprite = get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	if furnace_sprite and furnace_sprite.sprite_frames and furnace_sprite.sprite_frames.has_animation("idle"):
		furnace_sprite.play("idle")


func impact_from_dash(worker: Node2D = null, wall_normal: Vector2 = Vector2.ZERO) -> void:
	if worker != null:
		if worker.global_position.x < global_position.x:
			spawn_fire(fire_right)
		else:
			spawn_fire(fire_left)
		return

	if wall_normal.x < -0.5:
		spawn_fire(fire_right)
	elif wall_normal.x > 0.5:
		spawn_fire(fire_left)

func impact_from_ground_pound() -> void:
	spawn_fire(fire_bottom)

func impact_from_bottom() -> void:
	spawn_fire(fire_top)


func spawn_fire(fire_node: Area2D) -> void:
	if fire_node == null:
		print("[FURNACE WARNING] Fire node not found under 'Fires/'!")
		return

	if fire_node.has_method("ignite"):
		fire_node.ignite(fire_duration + SkillStats.fire_duration_bonus)
