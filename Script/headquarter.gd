class_name HeadQuarter
extends Area2D

signal resource_deposited(material_id: int, amount: int, total_stored: int)
signal inventory_updated(resources: Dictionary)

@export var stored_resources: Dictionary = {}

@export_group("Deposit Bounce Effect")
@export var bounce_enabled: bool = true
@export var visual_node: Node2D
@export var squash_scale: Vector2 = Vector2(1.22, 0.72)
@export var stretch_scale: Vector2 = Vector2(0.92, 1.10)
@export var squash_duration: float = 0.08
@export var stretch_duration: float = 0.10
@export var settle_duration: float = 0.14

var _processed_items: Dictionary = {}
var base_visual_scale: Vector2 = Vector2.ONE
var base_visual_pos: Vector2 = Vector2.ZERO
var visual_height: float = 64.0
var bounce_tween: Tween = null

func _ready() -> void:
	add_to_group("HeadQuarter")
	monitoring = true
	monitorable = true
	
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)

	if visual_node == null:
		var sprites = find_children("*", "Sprite2D", true, false) + find_children("*", "AnimatedSprite2D", true, false)
		if not sprites.is_empty():
			visual_node = sprites[0] as Node2D

	if visual_node:
		base_visual_scale = visual_node.scale
		base_visual_pos = visual_node.position
		visual_height = get_visual_height(visual_node)
		print("[HQ READY] Visual linked: '", visual_node.name, "' | Height: ", visual_height)
	else:
		print("[HQ WARNING] No Sprite2D or AnimatedSprite2D found inside HeadQuarter!")

func get_visual_height(node: Node2D) -> float:
	if node is Sprite2D and node.texture:
		if node.region_enabled:
			return node.region_rect.size.y
		return float(node.texture.get_height()) / float(node.vframes)
	elif node is AnimatedSprite2D and node.sprite_frames:
		var anim = node.animation
		if anim == "" or not node.sprite_frames.has_animation(anim):
			var names = node.sprite_frames.get_animation_names()
			if not names.is_empty():
				anim = names[0]
		if anim != "" and node.sprite_frames.get_frame_count(anim) > 0:
			return float(node.sprite_frames.get_frame_texture(anim, 0).get_height())
	return 64.0

func _on_body_entered(body: Node2D) -> void:
	if body is Worker and body.held_item != null:
		deposit_resource(body.held_item, body)
		return
	if is_resource(body):
		deposit_resource(body)

func _on_area_entered(area: Area2D) -> void:
	if area is MaterialItem:
		deposit_resource(area)
		return
	if is_resource(area):
		deposit_resource(area)
	elif area.get_parent() and is_resource(area.get_parent()):
		deposit_resource(area.get_parent())

func is_resource(node: Node) -> bool:
	if node == null:
		return false
	return node.is_in_group("Pickable") or node.is_in_group("Resource") or node is MaterialItem

func deposit_resource(item: Node2D, carrier: Worker = null) -> void:
	if item == null or item == get_tree().current_scene or item == get_parent():
		return
	if item in _processed_items or not is_instance_valid(item):
		return
	_processed_items[item] = true

	if carrier and carrier.held_item == item:
		carrier.held_item = null
	elif item.get_parent() and item.get_parent().name == "CarryPoint":
		var possible_worker = item.get_parent().get_parent() as Worker
		if possible_worker:
			possible_worker.held_item = null

	var mat_id: int = MaterialDB.Id.WOOD
	if item is MaterialItem:
		mat_id = item.get_id()

	var amount: int = 1 + SkillStats.material_store_bonus
	stored_resources[mat_id] = stored_resources.get(mat_id, 0) + amount
	var total = stored_resources[mat_id]

	print("HQ: Deposited %dx %s | Total: %d" % [amount, MaterialDB.get_display_name(mat_id), total])
	resource_deposited.emit(mat_id, amount, total)
	inventory_updated.emit(stored_resources)

	for ui in get_tree().get_nodes_in_group("InventoryUI"):
		if ui.has_method("update_display"):
			ui.update_display(stored_resources)

	play_bounce_effect()

	item.queue_free()

func play_bounce_effect() -> void:
	if not bounce_enabled or visual_node == null:
		return

	if bounce_tween and bounce_tween.is_valid():
		bounce_tween.kill()

	var is_centered = true
	if "centered" in visual_node:
		is_centered = visual_node.centered

	var scale_1 = base_visual_scale * squash_scale
	var scale_2 = base_visual_scale * stretch_scale

	bounce_tween = create_tween()

	if not is_centered:
		bounce_tween.tween_property(visual_node, "scale", scale_1, squash_duration)
		bounce_tween.tween_property(visual_node, "scale", scale_2, stretch_duration)
		bounce_tween.tween_property(visual_node, "scale", base_visual_scale, settle_duration)\
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		var half_h = visual_height * 0.5
		var bottom_y = base_visual_pos.y + (half_h * base_visual_scale.y)
		var pos_y_1 = bottom_y - (half_h * scale_1.y)
		var pos_y_2 = bottom_y - (half_h * scale_2.y)

		bounce_tween.tween_property(visual_node, "scale", scale_1, squash_duration)
		bounce_tween.parallel().tween_property(visual_node, "position:y", pos_y_1, squash_duration)

		bounce_tween.tween_property(visual_node, "scale", scale_2, stretch_duration)
		bounce_tween.parallel().tween_property(visual_node, "position:y", pos_y_2, stretch_duration)

		bounce_tween.tween_property(visual_node, "scale", base_visual_scale, settle_duration)\
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		bounce_tween.parallel().tween_property(visual_node, "position:y", base_visual_pos.y, settle_duration)\
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
