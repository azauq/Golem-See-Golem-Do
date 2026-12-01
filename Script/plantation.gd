class_name Plantation
extends Node2D

@export var required_rain_seconds: float = 5.0
@export var tree_scene: PackedScene

@export_group("In-World Progress Bar")
@export var growth_bar: ProgressBar
@export var auto_hide_when_empty: bool = false

@export_group("Growth Stage Art")
@export var stage_25_texture: Texture2D
@export var stage_50_texture: Texture2D

var rain_timer: float = 0.0
var has_tree: bool = false
var current_stage: int = 0
var is_receiving_rain: bool = false
var stage_preview_node: Node2D = null

@onready var tree_marker: Marker2D = $TreePoint

func _enter_tree() -> void:
	add_to_group("Plantation")

func _ready() -> void:
	if growth_bar == null:
		growth_bar = get_node_or_null("GrowthBar") as ProgressBar

	if growth_bar:
		setup_bar_styling()
		growth_bar.max_value = required_rain_seconds
		growth_bar.step = 0.01
		growth_bar.value = 0.0
		growth_bar.visible = !auto_hide_when_empty

func setup_bar_styling() -> void:
	growth_bar.show_percentage = false
	growth_bar.z_index = 20

	var bg_style = StyleBoxFlat.new()
	bg_style.bg_color = Color(0.08, 0.08, 0.1, 0.85)
	bg_style.border_color = Color(0.25, 0.25, 0.3, 0.9)
	bg_style.set_border_width_all(1)
	bg_style.set_corner_radius_all(2)
	growth_bar.add_theme_stylebox_override("background", bg_style)

	var fill_style = StyleBoxFlat.new()
	fill_style.bg_color = Color(0.2, 0.82, 1.0)
	fill_style.set_corner_radius_all(2)
	growth_bar.add_theme_stylebox_override("fill", fill_style)


func add_rain_time(delta: float) -> void:
	if has_tree:
		return

	is_receiving_rain = true
	rain_timer = min(rain_timer + delta, required_rain_seconds)
	var ratio = rain_timer / required_rain_seconds

	if growth_bar:
		growth_bar.visible = true
		growth_bar.value = rain_timer

	if ratio >= 1.0 and current_stage < 3:
		current_stage = 3
		has_tree = true
		call_deferred("grow_full_tree")
	elif ratio >= 0.50 and current_stage < 2:
		current_stage = 2
		call_deferred("spawn_or_update_stage", 2)
	elif ratio >= 0.25 and current_stage < 1:
		current_stage = 1
		call_deferred("spawn_or_update_stage", 1)

func _physics_process(_delta: float) -> void:
	if has_tree:
		if growth_bar:
			growth_bar.visible = false
		return

	if growth_bar and auto_hide_when_empty and rain_timer <= 0.0:
		growth_bar.visible = false

	is_receiving_rain = false


func spawn_or_update_stage(stage: int) -> void:
	var custom_tex = stage_25_texture if stage == 1 else stage_50_texture

	if custom_tex != null:
		if stage_preview_node != null and is_instance_valid(stage_preview_node):
			stage_preview_node.queue_free()

		var sprite = Sprite2D.new()
		sprite.texture = custom_tex
		sprite.centered = false
		var tex_size = custom_tex.get_size()
		sprite.offset = Vector2(-tex_size.x * 0.5, -tex_size.y)
		sprite.position = tree_marker.position
		sprite.scale = Vector2(1.0, 0.05)

		add_child(sprite)
		stage_preview_node = sprite

		var tw = sprite.create_tween()
		tw.tween_property(sprite, "scale:y", 1.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		return

	var target_scale = 0.45 if stage == 1 else 0.75
	if stage_preview_node == null or not is_instance_valid(stage_preview_node):
		if tree_scene == null:
			return
		stage_preview_node = tree_scene.instantiate() as Node2D
		make_non_harvestable(stage_preview_node)
		anchor_tree_node_bottom_center(stage_preview_node)
		stage_preview_node.position = tree_marker.position
		stage_preview_node.scale = Vector2(target_scale, 0.05)
		add_child(stage_preview_node)

	var fb_tw = stage_preview_node.create_tween()
	fb_tw.tween_property(stage_preview_node, "scale", Vector2(target_scale, target_scale), 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func grow_full_tree() -> void:
	if growth_bar:
		growth_bar.visible = false

	if stage_preview_node != null and is_instance_valid(stage_preview_node):
		stage_preview_node.queue_free()
		stage_preview_node = null

	if tree_scene:
		var tree = tree_scene.instantiate() as Node2D
		anchor_tree_node_bottom_center(tree)
		tree.global_position = tree_marker.global_position
		tree.tree_exited.connect(_on_tree_chopped_down)
		get_parent().add_child(tree)

		tree.scale = Vector2(0.8, 0.7)
		var tw = tree.create_tween()
		tw.tween_property(tree, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func anchor_tree_node_bottom_center(tree_node: Node2D) -> void:
	var sp = tree_node.get_node_or_null("Sprite2D") as Sprite2D
	if sp and sp.texture and sp.centered:
		var h = float(sp.texture.get_height()) * abs(sp.scale.y) / float(sp.vframes)
		for child in tree_node.get_children():
			if child is Node2D:
				child.position.y -= h * 0.5

func make_non_harvestable(node: Node2D) -> void:
	node.remove_from_group("Damageable")
	if node is Area2D:
		node.monitoring = false
		node.monitorable = false
	for col in node.find_children("*", "CollisionShape2D", true, false):
		col.set_deferred("disabled", true)

func _on_tree_chopped_down() -> void:
	has_tree = false
	current_stage = 0
	rain_timer = 0.0
	is_receiving_rain = false
	if growth_bar:
		growth_bar.value = 0.0
		growth_bar.visible = !auto_hide_when_empty
