class_name MaterialItem
extends Area2D

signal transformed(new_id: int)

@export var material_id: MaterialDB.Id = MaterialDB.Id.WOOD
@export var amount: int = 1
@export var show_debug_popup: bool = false

@export_group("Transformation Times (Seconds)")
@export var wood_lightning_time: float = 0.4
@export var wood_fire_time: float = 1.5
@export var mana_rain_time: float = 2.0
@export var mana_fire_time: float = 2.0
@export var mana_lightning_time: float = 0.4

@export_group("Mana Block Shatter")
@export var mana_stone_scene: PackedScene
@export var min_drop_grid_height: float = 7.0
@export var blast_radius: float = 140.0
@export var blast_force: float = 600.0

@export_group("Transformed Art Textures")
@export var wood_texture: Texture2D
@export var enhanced_wood_texture: Texture2D
@export var charcoal_texture: Texture2D
@export var mana_block_texture: Texture2D
@export var mana_stone_texture: Texture2D
@export var goddess_tears_texture: Texture2D
@export var divine_metal_texture: Texture2D
@export var cake_texture: Texture2D

var velocity: Vector2 = Vector2.ZERO
var fall_gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")
var is_grounded: bool = false
var is_held: bool = false
var highest_peak_y: float = 999999.0

var rain_timer: float = 0.0
var fire_timer: float = 0.0
var lightning_timer: float = 0.0

@onready var sprite: Sprite2D = get_node_or_null("Sprite2D")

func _ready() -> void:
	add_to_group("Resource")
	add_to_group("Pickable")
	z_index = 25
	z_as_relative = false

	update_visual_appearance()

	if not is_grounded:
		highest_peak_y = global_position.y
		set_physics_process(true)
	else:
		set_physics_process(false)

func get_id() -> int:
	return int(material_id)

func set_material_id(new_id: MaterialDB.Id) -> void:
	material_id = new_id
	update_visual_appearance()

func is_mana_block() -> bool:
	return material_id == MaterialDB.Id.MANA_BLOCK

func launch(impulse: Vector2) -> void:
	velocity = impulse
	is_grounded = false
	is_held = false
	highest_peak_y = global_position.y
	set_physics_process(true)

func get_shape_offset_y() -> float:
	var col_node = get_node_or_null("CollisionShape2D") as CollisionShape2D
	if col_node and col_node.shape:
		if col_node.shape is CircleShape2D:
			return col_node.shape.radius
		elif col_node.shape is RectangleShape2D:
			return col_node.shape.size.y / 2.0
	return 8.0

func get_visual_half_height() -> float:
	if sprite and sprite.texture and sprite.centered:
		return (float(sprite.texture.get_height()) / float(sprite.vframes)) * abs(sprite.scale.y) * 0.5
	return get_shape_offset_y()

func _physics_process(delta: float) -> void:
	if is_grounded or is_held:
		set_physics_process(false)
		return

	if is_mana_block():
		highest_peak_y = min(highest_peak_y, global_position.y)

	velocity.y += fall_gravity * delta
	var movement = velocity * delta
	var offset_y = get_shape_offset_y()

	if velocity.y >= 0.0:
		var space = get_world_2d().direct_space_state
		var ray_start = global_position - Vector2(0, 4.0)
		var ray_end = global_position + movement + Vector2(0, offset_y)
		var query = PhysicsRayQueryParameters2D.create(ray_start, ray_end)
		query.collision_mask = 1
		var hit = space.intersect_ray(query)

		if hit:
			global_position = Vector2(hit.position.x, hit.position.y - offset_y)
			velocity = Vector2.ZERO
			is_grounded = true

			if is_mana_block():
				var drop_distance_px = max(0.0, hit.position.y - highest_peak_y)
				var tiles_dropped = drop_distance_px / 32.0
				var req_drop = max(1.0, min_drop_grid_height - SkillStats.mana_block_height_reduction)
				var is_success = tiles_dropped >= req_drop

				if show_debug_popup:
					spawn_debug_popup(tiles_dropped, is_success, req_drop)

				if is_success:
					shatter_mana_block()

				highest_peak_y = 999999.0

			set_physics_process(false)
			return

	global_position += movement


func apply_rain_exposure(delta: float) -> void:
	if material_id == MaterialDB.Id.MANA_STONE:
		rain_timer += delta
		var req_time = max(0.1, mana_rain_time - SkillStats.mana_rain_reduction)
		if rain_timer >= req_time:
			transform_to(MaterialDB.Id.GODDESS_TEARS)

func apply_fire_exposure(delta: float) -> void:
	if material_id == MaterialDB.Id.WOOD:
		fire_timer += delta
		var req_time = max(0.1, wood_fire_time - SkillStats.wood_fire_reduction)
		if fire_timer >= req_time:
			transform_to(MaterialDB.Id.CHARCOAL)
	elif material_id == MaterialDB.Id.MANA_STONE:
		fire_timer += delta
		var req_time = max(0.1, mana_fire_time - SkillStats.mana_fire_reduction)
		if fire_timer >= req_time:
			transform_to(MaterialDB.Id.DIVINE_METAL)

func apply_lightning_exposure(delta: float) -> void:
	if material_id == MaterialDB.Id.WOOD:
		lightning_timer += delta
		var req_time = max(0.1, wood_lightning_time - SkillStats.wood_lightning_reduction)
		if lightning_timer >= req_time:
			transform_to(MaterialDB.Id.ENHANCED_WOOD)
	elif material_id == MaterialDB.Id.MANA_STONE:
		lightning_timer += delta
		var req_time = max(0.1, mana_lightning_time - SkillStats.mana_lightning_reduction)
		if lightning_timer >= req_time:
			transform_to(MaterialDB.Id.CAKE)

func transform_to(new_id: MaterialDB.Id) -> void:
	print("Material transformed: %s -> %s" % [MaterialDB.get_display_name(material_id), MaterialDB.get_display_name(new_id)])
	material_id = new_id
	rain_timer = 0.0
	fire_timer = 0.0
	lightning_timer = 0.0
	transformed.emit(int(material_id))
	update_visual_appearance()

func update_visual_appearance() -> void:
	if sprite == null:
		return

	var custom_tex: Texture2D = null
	match material_id:
		MaterialDB.Id.WOOD: custom_tex = wood_texture
		MaterialDB.Id.ENHANCED_WOOD: custom_tex = enhanced_wood_texture
		MaterialDB.Id.CHARCOAL: custom_tex = charcoal_texture
		MaterialDB.Id.MANA_BLOCK: custom_tex = mana_block_texture
		MaterialDB.Id.MANA_STONE: custom_tex = mana_stone_texture
		MaterialDB.Id.GODDESS_TEARS: custom_tex = goddess_tears_texture
		MaterialDB.Id.DIVINE_METAL: custom_tex = divine_metal_texture
		MaterialDB.Id.CAKE: custom_tex = cake_texture

	if custom_tex != null:
		sprite.texture = custom_tex
		sprite.modulate = Color.WHITE
	else:
		sprite.modulate = MaterialDB.get_fallback_color(material_id)


func spawn_debug_popup(tiles: float, success: bool, required_tiles: float = min_drop_grid_height) -> void:
	var label = Label.new()
	label.z_index = 100
	label.global_position = global_position + Vector2(-50.0, -35.0)

	if success:
		label.text = "%.1f Tiles (SHATTERED!)" % tiles
		label.modulate = Color(0.2, 1.0, 0.4)
	else:
		label.text = "%.1f / %.1f Tiles (Too Low!)" % [tiles, required_tiles]
		label.modulate = Color(1.0, 0.3, 0.3)

	label.add_theme_font_size_override("font_size", 16)
	get_parent().add_child(label)

	var tw = label.create_tween()
	tw.tween_property(label, "position:y", label.position.y - 40.0, 1.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(label, "modulate:a", 0.0, 1.4)
	tw.tween_callback(label.queue_free)

func shatter_mana_block() -> void:
	if is_held or (get_parent() and get_parent().name == "CarryPoint"):
		return

	print("[MANA BLOCK] SHATTERING INTO MANA STONES!")

	if mana_stone_scene:
		var stone = mana_stone_scene.instantiate() as Node2D
		stone.global_position = global_position + Vector2(0.0, -10.0)
		get_parent().add_child(stone)

		if stone is MaterialItem:
			stone.set_material_id(MaterialDB.Id.MANA_STONE)
			stone.is_held = false
			stone.launch(Vector2(0.0, -120.0))
	else:
		transform_to(MaterialDB.Id.MANA_STONE)

	for w in get_tree().get_nodes_in_group("Worker"):
		if w is Worker:
			var dist = global_position.distance_to(w.global_position)
			if dist <= blast_radius:
				w.apply_blast_impulse(global_position, blast_force)

	if mana_stone_scene:
		queue_free()
