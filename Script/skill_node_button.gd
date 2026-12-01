class_name SkillNodeButton
extends Button

signal node_clicked(skill_button: SkillNodeButton)
signal node_hovered(skill_button: SkillNodeButton)
signal node_unhovered(skill_button: SkillNodeButton)

@export var skill_data: SkillNodeData
@export var show_text_on_button: bool = true

var locked_size: Vector2 = Vector2.ZERO
var inner_icon: TextureRect = null
var inner_label: Label = null

func _ready() -> void:
	locked_size = size
	if locked_size == Vector2.ZERO:
		locked_size = custom_minimum_size
	custom_minimum_size = locked_size

	text = ""
	icon = null

	create_inner_display()

	pressed.connect(func(): node_clicked.emit(self))
	mouse_entered.connect(func(): node_hovered.emit(self))
	mouse_exited.connect(func(): node_unhovered.emit(self))

func create_inner_display() -> void:
	inner_icon = TextureRect.new()
	inner_icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	inner_icon.offset_left = 4
	inner_icon.offset_top = 4
	inner_icon.offset_right = -4
	inner_icon.offset_bottom = -4
	inner_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	inner_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	inner_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(inner_icon)


	inner_label = Label.new()
	inner_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	inner_label.offset_left = 4
	inner_label.offset_top = 4
	inner_label.offset_right = -4
	inner_label.offset_bottom = -4
	inner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	inner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	inner_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inner_label.clip_text = true
	inner_label.add_theme_font_size_override("font_size", 11)
	inner_label.add_theme_color_override("font_outline_color", Color.BLACK)
	inner_label.add_theme_constant_override("outline_size", 3)
	inner_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(inner_label)

func update_visual(current_lvl: int, prereqs_met: bool, _can_afford: bool, is_revealed: bool = true) -> void:
	if skill_data == null:
		return

	text = ""
	icon = null
	if locked_size != Vector2.ZERO:
		size = locked_size

	var is_maxed = current_lvl >= skill_data.max_level
	var is_purchased = current_lvl > 0

	if inner_icon:
		inner_icon.texture = skill_data.icon
		inner_icon.visible = is_revealed and (skill_data.icon != null)

	if inner_label:
		inner_label.visible = show_text_on_button
		if not is_revealed:
			inner_label.text = "???" 
		elif show_text_on_button:
			if skill_data.max_level > 1:
				inner_label.text = "%s\n(%d/%d)" % [skill_data.title, current_lvl, skill_data.max_level]
			else:
				inner_label.text = "%s%s" % [skill_data.title, "\n[MAX]" if is_maxed else ""]


	if not is_revealed:
		modulate = Color(1.0, 1.0, 1.0, 0.15)
	elif is_maxed:
		modulate = Color(1.0, 1.0, 1.0, 1.0) 
		disabled = false
	elif not prereqs_met:
		modulate = Color(1.0, 1.0, 1.0, 0.3) 
		disabled = true
	elif is_purchased:
		modulate = Color(1.0, 1.0, 1.0, 0.85)
		disabled = false
	else:
		modulate = Color(1.0, 1.0, 1.0, 0.55) # Available to buy!
		disabled = false
