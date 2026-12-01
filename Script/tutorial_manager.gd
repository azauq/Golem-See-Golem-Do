class_name TutorialManager
extends CanvasLayer

enum Step {
	STEP_0_WELCOME_HQ,
	STEP_1_PLACE_FACTORY,
	STEP_2_CLICK_FACTORY,
	STEP_3_SELECT_SLOT_AND_DESIGN,
	STEP_4_GATHER_WOOD,
	COMPLETED
}

@export var enable_tutorial: bool = true

@export_group("Text Color Palette")
@export var base_text_color: Color = Color(0.92, 0.92, 0.92)
@export var title_color: Color = Color("#f5c542")
@export var tip_color: Color = Color("#88ccff")
@export var warning_color: Color = Color("#ffaa88")
@export var keyword_color: Color = Color("#ffffff")

@export_group("Custom Panel & Font")
@export var panel_style: StyleBox
@export var custom_font: Font
@export var font_size: int = 14
@export var popup_width: float = 380.0

@export_group("Frame Padding (Inner Margins)")
@export var padding_left: int = 24
@export var padding_top: int = 20
@export var padding_right: int = 24
@export var padding_bottom: int = 20

@export_group("Banner Positioning")
@export var banner_y_position: float = 90.0

@export_group("Custom Scene Nodes (Optional)")
@export var custom_dialogue_box: Control
@export var custom_message_label: RichTextLabel
@export var design_button_icon: Texture2D

var current_step: Step = Step.STEP_0_WELCOME_HQ
var follow_target: CanvasItem = null
var target_offset: Vector2 = Vector2(0, -20)

var box: Control
var margin_box: MarginContainer
var rich_label: RichTextLabel
var tween: Tween
var active_factory_ref: Factory = null

func _ready() -> void:
	if not enable_tutorial:
		visible = false
		set_process(false)
		return
	
	layer = 120
	setup_ui_elements()
	call_deferred("connect_game_signals")
	show_step(Step.STEP_0_WELCOME_HQ)

func setup_ui_elements() -> void:
	if custom_dialogue_box != null and custom_message_label != null:
		box = custom_dialogue_box
		rich_label = custom_message_label
		apply_styling_to_label()
		return

	var panel = PanelContainer.new()
	panel.custom_minimum_size = Vector2(popup_width, 0)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	if panel_style != null:
		panel.add_theme_stylebox_override("panel", panel_style)
	else:
		var def_style = StyleBoxFlat.new()
		def_style.bg_color = Color(0.08, 0.09, 0.12, 0.94)
		def_style.border_color = Color(1.0, 0.8, 0.2, 0.9)
		def_style.set_border_width_all(2)
		def_style.set_corner_radius_all(8)
		panel.add_theme_stylebox_override("panel", def_style)

	margin_box = MarginContainer.new()
	margin_box.add_theme_constant_override("margin_left", padding_left)
	margin_box.add_theme_constant_override("margin_top", padding_top)
	margin_box.add_theme_constant_override("margin_right", padding_right)
	margin_box.add_theme_constant_override("margin_bottom", padding_bottom)
	panel.add_child(margin_box)

	rich_label = RichTextLabel.new()
	rich_label.bbcode_enabled = true
	rich_label.fit_content = true
	rich_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	apply_styling_to_label()

	margin_box.add_child(rich_label)
	
	box = panel
	add_child(box)

func apply_styling_to_label() -> void:
	if rich_label == null:
		return

	rich_label.add_theme_color_override("default_color", base_text_color)
	rich_label.add_theme_font_size_override("normal_font_size", font_size)
	rich_label.add_theme_font_size_override("bold_font_size", font_size)

	if custom_font != null:
		rich_label.add_theme_font_override("normal_font", custom_font)
		rich_label.add_theme_font_override("bold_font", custom_font)

func _process(_delta: float) -> void:
	if box == null or not box.visible:
		return

	if current_step == Step.STEP_2_CLICK_FACTORY and active_factory_ref != null and is_instance_valid(active_factory_ref):
		if active_factory_ref.floating_panel and active_factory_ref.floating_panel.visible:
			_on_factory_panel_opened(active_factory_ref)

	if current_step == Step.STEP_3_SELECT_SLOT_AND_DESIGN and active_factory_ref != null and is_instance_valid(active_factory_ref):
		if active_factory_ref.active_design_slot != -1:
			_on_design_started()

	if follow_target != null and is_instance_valid(follow_target):
		var screen_pos = follow_target.get_global_transform_with_canvas().origin
		var center_offset_x = (follow_target.size.x * 0.5) if follow_target is Control else 0.0
		box.position = screen_pos + Vector2(center_offset_x - (box.size.x * 0.5), target_offset.y - box.size.y)
	else:
		var vp_width = get_viewport().get_visible_rect().size.x
		box.position = Vector2((vp_width - box.size.x) * 0.5, banner_y_position)

func hex(c: Color) -> String:
	return "#" + c.to_html(false)


func connect_game_signals() -> void:
	var grid: GridPlacementManager = null
	
	grid = get_tree().get_first_node_in_group("GridManager") as GridPlacementManager
	
	if grid == null:
		var found = get_tree().root.find_children("*", "GridPlacementManager", true, false)
		if not found.is_empty():
			grid = found[0] as GridPlacementManager

	if grid:
		if not grid.buildable_placed.is_connected(_on_buildable_placed):
			grid.buildable_placed.connect(_on_buildable_placed)
		print("[TUTORIAL] Successfully connected to GridPlacementManager!")
	else:
		print("[TUTORIAL ERROR] GridPlacementManager not found in scene!")

func is_hq_name(raw_name: String) -> bool:
	var clean = raw_name.to_lower().replace(" ", "").replace("_", "")
	return clean.contains("hq") or clean.contains("headquarter")

func is_factory_name(raw_name: String) -> bool:
	return raw_name.to_lower().contains("factory")

func _on_buildable_placed(data: BuildableData, _top_left: Vector2i, instance: Node2D) -> void:
	var raw_name = data.name.to_lower()
	print("[TUTORIAL] Building placed: '%s' | Class: '%s' | Step: %d" % [data.name, instance.get_class(), current_step])

	var is_headquarters = instance is HeadQuarter or raw_name.contains("castle") or is_hq_name(raw_name)

	var is_factory = instance is Factory or is_factory_name(raw_name)

	if current_step == Step.STEP_0_WELCOME_HQ and is_headquarters:
		show_step(Step.STEP_1_PLACE_FACTORY)

	elif current_step == Step.STEP_1_PLACE_FACTORY and is_factory:
		follow_target = instance
		target_offset = Vector2(0, -20)
		
		if instance is Factory:
			active_factory_ref = instance
			if instance.has_signal("panel_opened"):
				instance.panel_opened.connect(_on_factory_panel_opened.bind(instance))
			if instance.has_signal("design_started"):
				instance.design_started.connect(_on_design_started)
			if instance.has_signal("design_finished"):
				instance.design_finished.connect(_on_design_finished)
			
		show_step(Step.STEP_2_CLICK_FACTORY)

func _on_factory_panel_opened(factory_node: Factory) -> void:
	if current_step == Step.STEP_2_CLICK_FACTORY:
		if factory_node and factory_node.floating_panel:
			follow_target = factory_node.floating_panel
			target_offset = Vector2(0, -10)
		show_step(Step.STEP_3_SELECT_SLOT_AND_DESIGN)

func _on_design_started() -> void:
	if current_step == Step.STEP_3_SELECT_SLOT_AND_DESIGN:
		follow_target = null
		show_step(Step.STEP_4_GATHER_WOOD)

func _on_design_finished() -> void:
	if current_step == Step.STEP_4_GATHER_WOOD:
		complete_tutorial()


func show_step(step: Step) -> void:
	current_step = step
	var text = ""

	match step:
		Step.STEP_0_WELCOME_HQ:
			text = "[color=%s][b]WELCOME TO THE GOLEM FACTORY[/b][/color]\nLet's put the [color=%s][b]Castle[/b][/color] first to start the factory. The castle will be the place where you store the materials you gather and craft.\n[color=%s]• You can drag the camera using Right-Click.[/color]" % [hex(title_color), hex(keyword_color), hex(tip_color)]
			follow_target = null

		Step.STEP_1_PLACE_FACTORY:
			text = "Let's put the [color=%s][b]Factory[/b][/color] now. The factory is where the golems will be made and do exactly what you told them to do.\n[color=%s]• Buildings such as Factory and HQ must be built on top of Ground.[/color]" % [hex(keyword_color), hex(warning_color)]
			follow_target = null

		Step.STEP_2_CLICK_FACTORY:
			text = "[color=%s][b]Try pressing this factory.[/b][/color]" % hex(keyword_color)

		Step.STEP_3_SELECT_SLOT_AND_DESIGN:
			var icon_tag = ""
			if design_button_icon != null:
				icon_tag = " [img=20]%s[/img]" % design_button_icon.resource_path
			text = "Press one of the [color=%s][b]Golem Slots[/b][/color]. Then press the [color=%s][b]Design button[/b][/color]%s to start design mode." % [hex(keyword_color), hex(keyword_color), icon_tag]

		Step.STEP_4_GATHER_WOOD:
			text = "[color=%s][b]DESIGN PHASE[/b][/color]\nLet's start gathering wood by attacking the trees around you with [color=%s][b][Z][/b][/color] and storing it in the HQ! Press [color=%s][b][B][/b][/color] when finished." % [hex(title_color), hex(keyword_color), hex(keyword_color)]
			follow_target = null

		Step.COMPLETED:
			complete_tutorial()
			return

	print("[TUTORIAL] Advancing to Step: ", step)
	display_text_animated(text)

func display_text_animated(new_text: String) -> void:
	rich_label.text = new_text
	box.visible = true
	box.reset_size()

	if tween and tween.is_valid():
		tween.kill()

	box.scale = Vector2(0.88, 0.88)
	box.modulate.a = 0.0
	box.pivot_offset = box.size * 0.5

	tween = create_tween().set_parallel(true)
	tween.tween_property(box, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(box, "modulate:a", 1.0, 0.18)

func complete_tutorial() -> void:
	current_step = Step.COMPLETED
	print("[TUTORIAL] Completed!")

	if tween and tween.is_valid():
		tween.kill()

	tween = create_tween()
	tween.tween_property(box, "modulate:a", 0.0, 0.4)
	tween.tween_callback(func(): box.visible = false)
