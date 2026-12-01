class_name PlacementUI
extends Control

@export var grid_manager: GridPlacementManager
@export var buildable_items: Array[BuildableData] = []
@export var show_text_with_icon: bool = false

@export_group("Progression Flow")
@export var hq_data: BuildableData
@export var unlocked_after_hq: Array[BuildableData] = []

var item_buttons: Dictionary = {}
var destroy_btn: Button = null
var hq_placed: bool = false

func _enter_tree() -> void:
	add_to_group("MainHUD")

func _ready() -> void:
	var container = $HBoxContainer
	
	for item in buildable_items:
		var btn = Button.new()
		btn.custom_minimum_size = Vector2(64, 64)
		btn.tooltip_text = item.name
		
		if item.description != "":
			btn.tooltip_text = "%s\n%s" % [item.name, item.description]
		else:
			btn.tooltip_text = item.name
		

		if item.icon != null:
			btn.icon = item.icon
			btn.expand_icon = true
			btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			btn.text = item.name if show_text_with_icon else ""
		else:
			btn.text = item.name

		btn.pressed.connect(func(): grid_manager.select_buildable(item))
		btn.visible = (item == hq_data)
			
		container.add_child(btn)
		item_buttons[item] = btn

	destroy_btn = Button.new()
	destroy_btn.text = "Destroy"
	destroy_btn.custom_minimum_size = Vector2(80, 64)
	destroy_btn.tooltip_text = "Destroy Mode\nClick or drag across placed objects to demolish them"
	destroy_btn.pressed.connect(func(): grid_manager.enable_destroy_mode())
	destroy_btn.visible = false
	container.add_child(destroy_btn)

	if grid_manager:
		grid_manager.buildable_placed.connect(_on_buildable_placed)

	call_deferred("connect_to_skill_tree")

func _on_buildable_placed(data: BuildableData, _top_left: Vector2i, _instance: Node2D) -> void:
	if data == hq_data and not hq_placed:
		hq_placed = true
		
		if item_buttons.has(hq_data):
			item_buttons[hq_data].visible = false
		if grid_manager:
			grid_manager.cancel_current_mode()

		for item in unlocked_after_hq:
			if item_buttons.has(item):
				item_buttons[item].visible = true
		if destroy_btn:
			destroy_btn.visible = true

func connect_to_skill_tree() -> void:
	var tree = get_tree().get_first_node_in_group("SkillTree") as SkillTreeUI
	if tree:
		tree.skill_unlocked.connect(_on_skill_unlocked)

func _on_skill_unlocked(skill: SkillNodeData) -> void:
	if skill.unlocked_buildable != null and item_buttons.has(skill.unlocked_buildable):
		var btn: Button = item_buttons[skill.unlocked_buildable]
		btn.visible = true
		btn.disabled = false
