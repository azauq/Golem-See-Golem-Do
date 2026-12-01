class_name InventoryUI
extends Control

@export_group("Material Icons")
@export var wood_icon: Texture2D
@export var enhanced_wood_icon: Texture2D
@export var charcoal_icon: Texture2D
@export var mana_block_icon: Texture2D
@export var mana_stone_icon: Texture2D
@export var goddess_tears_icon: Texture2D
@export var divine_metal_icon: Texture2D
@export var cake_icon: Texture2D

@export_group("Layout")
@export var items_container: Container

var combined_inventory: Dictionary = {}

func _enter_tree() -> void:
	add_to_group("InventoryUI")
	add_to_group("MainHUD")

func _ready() -> void:
	if items_container == null:
		var found = find_children("*", "Container", true, false)
		if not found.is_empty():
			items_container = found[0] as Container

func update_display(resources: Dictionary) -> void:
	for item_name in resources.keys():
		combined_inventory[item_name] = resources[item_name]

	print("[INVENTORY UI] Displaying inventory: ", combined_inventory)

	if items_container == null:
		print("[INVENTORY UI ERROR] No items_container found!")
		return


	for child in items_container.get_children():
		child.queue_free()

	for item_name in combined_inventory.keys():
		var count = combined_inventory[item_name]
		if count > 0:
			create_material_badge(item_name, count)

func create_material_badge(mat_id: int, count: int) -> void:
	var badge = HBoxContainer.new()
	badge.custom_minimum_size = Vector2(100, 26)
	badge.add_theme_constant_override("separation", 8)

	var icon_tex = get_texture_for_material(mat_id)

	if icon_tex != null:
		var icon_rect = TextureRect.new()
		icon_rect.custom_minimum_size = Vector2(24, 24)
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_rect.texture = icon_tex
		badge.add_child(icon_rect)
	else:
		var color_box = ColorRect.new()
		color_box.custom_minimum_size = Vector2(20, 20)
		color_box.color = MaterialDB.get_fallback_color(mat_id)
		badge.add_child(color_box)

	var label = Label.new()
	label.text = "%s: %d" % [MaterialDB.get_display_name(mat_id), count]
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 16)
	badge.add_child(label)

	items_container.add_child(badge)

func get_texture_for_material(id: int) -> Texture2D:
	match id:
		MaterialDB.Id.WOOD: return wood_icon
		MaterialDB.Id.ENHANCED_WOOD: return enhanced_wood_icon
		MaterialDB.Id.CHARCOAL: return charcoal_icon
		MaterialDB.Id.MANA_BLOCK: return mana_block_icon
		MaterialDB.Id.MANA_STONE: return mana_stone_icon
		MaterialDB.Id.GODDESS_TEARS: return goddess_tears_icon
		MaterialDB.Id.DIVINE_METAL: return divine_metal_icon
		MaterialDB.Id.CAKE: return cake_icon
	return null

func get_fallback_color(item_name: String) -> Color:
	match item_name:
		"Wood": return Color(0.7, 0.45, 0.2)
		"EnhancedWood": return Color(0.2, 0.9, 1.0)
		"Charcoal": return Color(0.15, 0.15, 0.15)
		"ManaBlock": return Color(0.4, 0.2, 0.9)
		"ManaStone": return Color(0.6, 0.4, 1.0)
		"GoddessTears": return Color(0.2, 0.6, 1.0)
		"DivineMetal": return Color(1.0, 0.85, 0.2)
		"Cake": return Color(1.0, 0.5, 0.7)
	return Color.WHITE

func refresh_from_hqs() -> void:
	combined_inventory.clear()
	for hq in get_tree().get_nodes_in_group("HeadQuarter"):
		for res_name in hq.stored_resources.keys():
			combined_inventory[res_name] = combined_inventory.get(res_name, 0) + hq.stored_resources[res_name]

	if items_container == null:
		return
	for child in items_container.get_children():
		child.queue_free()
	for item_name in combined_inventory.keys():
		var count = combined_inventory[item_name]
		if count > 0:
			create_material_badge(item_name, count)
