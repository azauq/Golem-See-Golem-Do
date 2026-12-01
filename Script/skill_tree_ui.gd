class_name SkillTreeUI
extends Control

signal skill_unlocked(skill: SkillNodeData)

@export var nodes_container: Control
@export var open_button: Button
@export var close_button: Button

@export_group("Skill Tree Zoom & Pan")
@export var default_tree_zoom: float = 1.3
@export var min_tree_zoom: float = 0.6
@export var max_tree_zoom: float = 2.5
@export var tree_zoom_step: float = 0.15
@export var tree_zoom_smoothness: float = 12.0

@export_group("Line Colors")
@export var locked_line_color: Color = Color(0.4, 0.4, 0.4, 0.4)
@export var unlocked_line_color: Color = Color(0.3, 1.0, 0.4, 0.9)

var skill_levels: Dictionary = {}
var node_buttons: Dictionary = {}

var target_tree_zoom: float = 1.0
var is_panning_tree: bool = false

var tooltip_panel: PanelContainer = null
var tt_title: Label = null
var tt_level: Label = null
var tt_desc: Label = null
var tt_status_label: Label = null
var tt_costs_container: VBoxContainer = null

func _enter_tree() -> void:
	add_to_group("SkillTree")

func _ready() -> void:
	SkillStats.reset_all()
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true

	if open_button:
		open_button.add_to_group("MainHUD")
		open_button.pressed.connect(open_tree)
	if close_button:
		close_button.pressed.connect(close_tree)

	if nodes_container == null:
		nodes_container = self

	for child in nodes_container.get_children():
		if child is SkillNodeButton and child.skill_data != null:
			node_buttons[child.skill_data] = child
			child.node_clicked.connect(_on_skill_button_clicked)
			child.node_hovered.connect(_on_skill_hovered)
			child.node_unhovered.connect(_on_skill_unhovered)

	create_flying_tooltip()
	visible = false

func _process(delta: float) -> void:
	if not visible or nodes_container == null:
		return

	nodes_container.pivot_offset = nodes_container.size * 0.5
	var current_scale = nodes_container.scale.x
	if not is_equal_approx(current_scale, target_tree_zoom):
		var new_scale = lerp(current_scale, target_tree_zoom, 1.0 - exp(-tree_zoom_smoothness * delta))
		nodes_container.scale = Vector2(new_scale, new_scale)
		queue_redraw()

func _input(event: InputEvent) -> void:
	if not visible:
		return

	if not get_global_rect().has_point(get_global_mouse_position()):
		is_panning_tree = false
		return

	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			target_tree_zoom = clamp(target_tree_zoom + tree_zoom_step, min_tree_zoom, max_tree_zoom)
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			target_tree_zoom = clamp(target_tree_zoom - tree_zoom_step, min_tree_zoom, max_tree_zoom)
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			is_panning_tree = event.pressed
			get_viewport().set_input_as_handled()

	elif event is InputEventMouseMotion and is_panning_tree:
		if nodes_container and nodes_container != self:
			nodes_container.position += event.relative
			queue_redraw()
			get_viewport().set_input_as_handled()

func open_tree() -> void:
	visible = true
	is_panning_tree = false
	target_tree_zoom = default_tree_zoom
	if nodes_container and nodes_container != self:
		nodes_container.position = Vector2.ZERO
		nodes_container.pivot_offset = nodes_container.size * 0.5
		nodes_container.scale = Vector2(default_tree_zoom, default_tree_zoom)

	refresh_all_nodes()
	queue_redraw()

func close_tree() -> void:
	visible = false
	is_panning_tree = false
	if tooltip_panel:
		tooltip_panel.visible = false

func _draw() -> void:
	if not visible or nodes_container == null:
		return

	var container_scale = nodes_container.scale

	for skill in node_buttons.keys():
		var child_btn: SkillNodeButton = node_buttons[skill]
		var child_center = child_btn.global_position + (child_btn.size * container_scale * 0.5) - global_position

		for prereq in skill.prerequisites:
			if prereq != null and node_buttons.has(prereq):
				if not is_node_revealed(skill) and not is_node_revealed(prereq):
					continue

				var parent_btn: SkillNodeButton = node_buttons[prereq]
				var parent_center = parent_btn.global_position + (parent_btn.size * container_scale * 0.5) - global_position
				var color = unlocked_line_color if get_level(prereq) > 0 else locked_line_color
				draw_line(parent_center, child_center, color, 4.0 * container_scale.x, true)


func is_node_revealed(skill: SkillNodeData) -> bool:
	if skill == null:
		return false
	if skill.prerequisites.is_empty():
		return true
	if get_level(skill) > 0:
		return true
	for prereq in skill.prerequisites:
		if prereq != null and get_level(prereq) > 0:
			return true
	return false

func create_flying_tooltip() -> void:
	tooltip_panel = PanelContainer.new()
	tooltip_panel.z_index = 200
	tooltip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tooltip_panel.custom_minimum_size = Vector2(230, 0)
	tooltip_panel.visible = false

	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.1, 0.1, 0.14, 0.95)
	style.border_color = Color(0.8, 0.8, 0.9, 0.8)
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(10)
	tooltip_panel.add_theme_stylebox_override("panel", style)

	var vbox = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 5)
	tooltip_panel.add_child(vbox)

	tt_title = Label.new()
	tt_title.add_theme_font_size_override("font_size", 16)
	tt_title.modulate = Color(1.0, 0.9, 0.4)
	vbox.add_child(tt_title)

	tt_level = Label.new()
	tt_level.add_theme_font_size_override("font_size", 12)
	tt_level.modulate = Color(0.6, 0.9, 1.0)
	vbox.add_child(tt_level)

	tt_desc = Label.new()
	tt_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tt_desc.add_theme_font_size_override("font_size", 13)
	vbox.add_child(tt_desc)

	tt_status_label = Label.new()
	tt_status_label.add_theme_font_size_override("font_size", 12)
	vbox.add_child(tt_status_label)

	tt_costs_container = VBoxContainer.new()
	tt_costs_container.add_theme_constant_override("separation", 3)
	vbox.add_child(tt_costs_container)

	add_child(tooltip_panel)

func _on_skill_hovered(btn: SkillNodeButton) -> void:
	var skill = btn.skill_data
	if skill == null or tooltip_panel == null:
		return

	if not is_node_revealed(skill):
		tooltip_panel.visible = false
		return

	var lvl = get_level(skill)
	var is_maxed = lvl >= skill.max_level
	var stored = get_total_stored_resources()

	tt_title.text = skill.title
	tt_level.text = "Level: %d / %d" % [lvl, skill.max_level]
	tt_desc.text = skill.description

	for child in tt_costs_container.get_children():
		child.queue_free()

	if is_maxed:
		tt_status_label.visible = true
		tt_status_label.text = " "
		tt_status_label.modulate = Color(0.4, 1.0, 0.5)
	else:
		tt_status_label.visible = true
		tt_status_label.text = "Cost:"
		tt_status_label.modulate = Color(0.8, 0.8, 0.9)

		for c in skill.costs:
			if c == null:
				continue
			var mat_id: int = int(c.material_id)
			var req = skill.get_cost_amount(c.amount, lvl)
			var have = stored.get(mat_id, 0)

			var row = HBoxContainer.new()
			row.add_theme_constant_override("separation", 6)

			var tex = get_material_icon(mat_id)
			if tex != null:
				var icon_rect = TextureRect.new()
				icon_rect.custom_minimum_size = Vector2(20, 20)
				icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				icon_rect.texture = tex
				row.add_child(icon_rect)
			else:
				var color_box = ColorRect.new()
				color_box.custom_minimum_size = Vector2(16, 16)
				color_box.color = get_fallback_material_color(mat_id)
				row.add_child(color_box)

			var cost_label = Label.new()
			cost_label.text = "%d / %d" % [have, req]
			cost_label.add_theme_font_size_override("font_size", 13)
			cost_label.modulate = Color(0.4, 1.0, 0.5) if have >= req else Color(1.0, 0.45, 0.45)
			row.add_child(cost_label)

			tt_costs_container.add_child(row)

	tooltip_panel.visible = true
	tooltip_panel.reset_size()
	
	var scaled_btn_size = btn.size * (nodes_container.scale if nodes_container else Vector2.ONE)
	var target_pos = btn.global_position + Vector2((scaled_btn_size.x - tooltip_panel.size.x) * 0.5, -tooltip_panel.size.y - 8.0)
	if target_pos.y < 10.0:
		target_pos.y = btn.global_position.y + scaled_btn_size.y + 8.0
	tooltip_panel.global_position = target_pos

func _on_skill_unhovered(_btn: SkillNodeButton) -> void:
	if tooltip_panel:
		tooltip_panel.visible = false

func get_material_icon(mat_id: int) -> Texture2D:
	var inv_ui = get_tree().get_first_node_in_group("InventoryUI")
	if inv_ui and inv_ui.has_method("get_texture_for_material"):
		return inv_ui.get_texture_for_material(mat_id)
	return null

func get_fallback_material_color(mat_id: int) -> Color:
	return MaterialDB.get_fallback_color(mat_id)


func get_level(skill: SkillNodeData) -> int:
	if skill == null: return 0
	return skill_levels.get(skill.id, 0)

func are_prerequisites_met(skill: SkillNodeData) -> bool:
	for prereq in skill.prerequisites:
		if prereq != null and get_level(prereq) <= 0:
			return false
	return true

func get_total_stored_resources() -> Dictionary:
	var totals: Dictionary = {}
	for hq in get_tree().get_nodes_in_group("HeadQuarter"):
		for res_name in hq.stored_resources.keys():
			totals[res_name] = totals.get(res_name, 0) + hq.stored_resources[res_name]
	return totals

func can_afford(skill: SkillNodeData) -> bool:
	var lvl = get_level(skill)
	var stored = get_total_stored_resources()
	for cost in skill.costs:
		if cost == null: continue
		var mat_id: int = int(cost.material_id)
		var req = skill.get_cost_amount(cost.amount, lvl)
		if stored.get(mat_id, 0) < req:
			return false
	return true

func spend_resources(skill: SkillNodeData) -> void:
	var lvl = get_level(skill)
	var hqs = get_tree().get_nodes_in_group("HeadQuarter")
	for cost in skill.costs:
		if cost == null: continue
		var mat_id: int = int(cost.material_id)
		var remaining = skill.get_cost_amount(cost.amount, lvl)
		for hq in hqs:
			if hq.stored_resources.has(mat_id):
				var available = hq.stored_resources[mat_id]
				var take = min(available, remaining)
				hq.stored_resources[mat_id] -= take
				remaining -= take
				if remaining <= 0: break

	for ui in get_tree().get_nodes_in_group("InventoryUI"):
		if ui.has_method("refresh_from_hqs"):
			ui.refresh_from_hqs()

func _on_skill_button_clicked(btn: SkillNodeButton) -> void:
	var skill = btn.skill_data
	if skill == null: return

	var lvl = get_level(skill)
	if lvl >= skill.max_level or not are_prerequisites_met(skill) or not can_afford(skill):
		return

	spend_resources(skill)
	skill_levels[skill.id] = lvl + 1
	apply_skill_effect(skill)
	
	skill_unlocked.emit(skill)
	refresh_all_nodes()
	_on_skill_hovered(btn)
	queue_redraw()

func apply_skill_effect(skill: SkillNodeData) -> void:
	var amt = skill.effect_amount
	match skill.effect_type:
		SkillNodeData.EffectType.UNLOCK_JUMP: SkillStats.can_jump = true
		SkillNodeData.EffectType.UNLOCK_DASH: SkillStats.can_dash = true
		SkillNodeData.EffectType.UNLOCK_WALL_JUMP: SkillStats.can_wall_jump = true
		SkillNodeData.EffectType.UNLOCK_GROUND_POUND: SkillStats.can_ground_pound = true
		SkillNodeData.EffectType.DESIGN_TIME_INCREASE: SkillStats.design_time_bonus += amt
		SkillNodeData.EffectType.MATERIAL_STORE_INCREASE: SkillStats.material_store_bonus += int(amt)
		SkillNodeData.EffectType.TREE_DURATION_DECREASE: SkillStats.tree_rain_reduction += amt
		SkillNodeData.EffectType.QUARRY_DURATION_DECREASE: SkillStats.quarry_duration_reduction += int(amt)
		SkillNodeData.EffectType.MANA_BLOCK_HEIGHT_DECREASE: SkillStats.mana_block_height_reduction += amt
		SkillNodeData.EffectType.TREE_HP_DECREASE: SkillStats.tree_hp_reduction += int(amt)
		SkillNodeData.EffectType.WOOD_FIRE_TIME_DECREASE: SkillStats.wood_fire_reduction += amt
		SkillNodeData.EffectType.WOOD_LIGHTNING_TIME_DECREASE: SkillStats.wood_lightning_reduction += amt
		SkillNodeData.EffectType.MANA_RAIN_TIME_DECREASE: SkillStats.mana_rain_reduction += amt
		SkillNodeData.EffectType.MANA_LIGHTNING_TIME_DECREASE: SkillStats.mana_lightning_reduction += amt
		SkillNodeData.EffectType.MANA_FIRE_TIME_DECREASE: SkillStats.mana_fire_reduction += amt
		SkillNodeData.EffectType.RAIN_DURATION_INCREASE: SkillStats.rain_duration_bonus += amt
		SkillNodeData.EffectType.LIGHTNING_DURATION_INCREASE: SkillStats.lightning_duration_bonus += amt
		SkillNodeData.EffectType.FIRE_DURATION_INCREASE: SkillStats.fire_duration_bonus += amt

func refresh_all_nodes() -> void:
	for skill in node_buttons.keys():
		var btn: SkillNodeButton = node_buttons[skill]
		var revealed = is_node_revealed(skill)
		btn.update_visual(get_level(skill), are_prerequisites_met(skill), can_afford(skill), revealed)
