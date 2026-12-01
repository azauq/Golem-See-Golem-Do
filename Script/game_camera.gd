class_name GameCamera
extends Camera2D

@export_group("Smooth Follow")
@export var follow_smoothness: float = 6.0

@export_group("Design Mode Resolution")
@export var design_pixel_resolution: Vector2 = Vector2(640, 360)
@export var maintain_aspect_ratio: bool = true
@export var zoom_smoothness: float = 5.0

@export_group("Manual Pan (Normal Mode)")
@export var drag_sensitivity: float = 1.0

@export_group("Scroll Wheel Zoom (Normal Mode)")
@export var min_zoom: float = 0.5
@export var max_zoom: float = 2.5
@export var zoom_step: float = 0.15

var target: Node2D = null
var is_dragging: bool = false

var target_zoom: Vector2 = Vector2.ONE
var normal_mode_zoom: Vector2 = Vector2.ONE

var has_bounds: bool = false
var bounds_rect: Rect2 = Rect2()

func _enter_tree() -> void:
	add_to_group("GameCamera")

func _ready() -> void:
	make_current()
	target_zoom = zoom
	normal_mode_zoom = zoom

func _process(delta: float) -> void:
	if target and is_instance_valid(target):
		global_position = global_position.lerp(target.global_position, 1.0 - exp(-follow_smoothness * delta))

	zoom = zoom.lerp(target_zoom, 1.0 - exp(-zoom_smoothness * delta))

	if has_bounds:
		clamp_position_to_map_bounds()

func _unhandled_input(event: InputEvent) -> void:
	var skill_tree = get_tree().get_first_node_in_group("SkillTree") as Control
	if target != null or (skill_tree != null and skill_tree.visible):
		is_dragging = false
		return

	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			set_manual_zoom(target_zoom.x + zoom_step)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			set_manual_zoom(target_zoom.x - zoom_step)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			is_dragging = event.pressed

	elif event is InputEventMouseMotion and is_dragging:
		global_position -= event.relative * (1.0 / zoom.x) * drag_sensitivity
		if has_bounds:
			clamp_position_to_map_bounds()

func set_manual_zoom(value: float) -> void:
	var clamped_value = clamp(value, min_zoom, max_zoom)
	target_zoom = Vector2(clamped_value, clamped_value)
	normal_mode_zoom = target_zoom


func set_map_bounds(bounds: Rect2, snap_to_bottom: bool = true) -> void:
	has_bounds = true
	bounds_rect = bounds

	limit_left = int(bounds.position.x)
	limit_top = int(bounds.position.y)
	limit_right = int(bounds.position.x + bounds.size.x)
	limit_bottom = int(bounds.position.y + bounds.size.y)
	limit_smoothed = true

	var vp_size = get_viewport_rect().size
	var min_zoom_x = vp_size.x / bounds.size.x
	var min_zoom_y = vp_size.y / bounds.size.y
	min_zoom = max(min_zoom, max(min_zoom_x, min_zoom_y))

	if snap_to_bottom:
		var half_view = (vp_size / zoom) * 0.5
		
		global_position.y = bounds_rect.position.y + bounds_rect.size.y - half_view.y
		
		if global_position.x <= 0.0:
			global_position.x = bounds_rect.position.x + (bounds_rect.size.x * 0.5)

	clamp_position_to_map_bounds()

func clamp_position_to_map_bounds() -> void:
	var half_view = (get_viewport_rect().size / zoom) * 0.5
	
	if bounds_rect.size.x > half_view.x * 2.0:
		global_position.x = clamp(global_position.x, bounds_rect.position.x + half_view.x, bounds_rect.position.x + bounds_rect.size.x - half_view.x)
	else:
		global_position.x = bounds_rect.position.x + (bounds_rect.size.x * 0.5)

	if bounds_rect.size.y > half_view.y * 2.0:
		global_position.y = clamp(global_position.y, bounds_rect.position.y + half_view.y, bounds_rect.position.y + bounds_rect.size.y - half_view.y)
	else:
		global_position.y = bounds_rect.position.y + (bounds_rect.size.y * 0.5)


func calculate_zoom_from_pixel_resolution() -> Vector2:
	var viewport_size = get_viewport_rect().size
	var target_res = Vector2(max(16.0, design_pixel_resolution.x), max(16.0, design_pixel_resolution.y))

	if maintain_aspect_ratio:
		var uniform_zoom = min(viewport_size.x / target_res.x, viewport_size.y / target_res.y)
		return Vector2(uniform_zoom, uniform_zoom)
	else:
		return Vector2(viewport_size.x / target_res.x, viewport_size.y / target_res.y)


func follow(new_target: Node2D, snap_immediately: bool = true) -> void:
	target = new_target
	is_dragging = false
	target_zoom = calculate_zoom_from_pixel_resolution()
	
	if snap_immediately and target != null:
		global_position = target.global_position
		if has_bounds:
			clamp_position_to_map_bounds()

func stop_following() -> void:
	target = null
	is_dragging = false
	target_zoom = normal_mode_zoom
