class_name CloudPlatform
extends AnimatableBody2D

enum State { IDLE, SLIDING_DOWN, BOTTOM_PAUSE, REBOUNDING }
enum ImpactType { NORMAL, SLAM }
enum TraverseDir { NONE, FROM_LEFT, FROM_RIGHT }

@export_group("Spring Distances & Speeds")
@export var land_slide_distance: float = 14.0
@export var ground_pound_slide_distance: float = 44.0
@export var land_slide_speed: float = 140.0
@export var slam_slide_speed: float = 580.0

@export_group("Bottom Apex Delays")
@export var normal_bottom_delay: float = 0.06
@export var slam_bottom_delay: float = 0.16

@export_group("Recovery Speeds (2x Rule)")
@export var normal_rebound_speed: float = 280.0
@export var slam_rebound_speed: float = 950.0

@export_group("Momentum Jump Boosts")
@export var normal_rebound_jump_boost: float = -300.0
@export var slam_rebound_jump_boost: float = -650.0

@export_group("Weather Effects")
@export var max_downward_distance: float = 300.0
@export var rain_duration: float = 4.0
@export var lightning_duration: float = 0.5
@export var lightning_flicker_interval: float = 0.05
@export var show_debug_lightning_box: bool = false

@export_group("Rain Traversal Cue Sprites")
## Visual marker shown when player enters from the Left (StartEdge)
@export var start_cue_sprite: Sprite2D
## Visual marker shown when player enters from the Right (EndEdge)
@export var end_cue_sprite: Sprite2D

var rest_position: Vector2
var target_y: float = 0.0
var current_slide_speed: float = 140.0
var state: State = State.IDLE
var last_impact_type: ImpactType = ImpactType.NORMAL
var bottom_pause_timer: float = 0.0

var is_rebounding: bool:
	get: return state == State.REBOUNDING

var traverse_dir: TraverseDir = TraverseDir.NONE
var traverse_timer: float = 0.0

var active_rain_timer: float = 0.0
var current_rain_height: float = 0.0

var active_lightning_timer: float = 0.0
var current_lightning_height: float = 0.0
var flicker_timer: float = 0.0

@onready var start_edge: Area2D = get_node_or_null("StartEdge")
@onready var end_edge: Area2D = get_node_or_null("EndEdge")
@onready var rain_area: Area2D = get_node_or_null("RainArea")
@onready var lightning_area: Area2D = get_node_or_null("LightningArea")

func _ready() -> void:
	rest_position = global_position
	target_y = rest_position.y
	z_index = 10

	if start_edge:
		start_edge.body_entered.connect(_on_start_edge_entered)
	if end_edge:
		end_edge.body_entered.connect(_on_end_edge_entered)
	
	if start_cue_sprite == null and start_edge:
		start_cue_sprite = start_edge.get_node_or_null("Sprite2D") as Sprite2D
	if end_cue_sprite == null and end_edge:
		end_cue_sprite = end_edge.get_node_or_null("Sprite2D") as Sprite2D

	update_cue_visuals()
	
	if rain_area:
		rain_area.add_to_group("Rain")
		rain_area.visible = false
		rain_area.monitoring = false
		rain_area.monitorable = false
	if lightning_area:
		lightning_area.visible = false
		lightning_area.monitoring = false
		lightning_area.monitorable = false

func _draw() -> void:
	if show_debug_lightning_box and active_lightning_timer > 0.0:
		var beam_rect = Rect2(-30.0, 10.0, 60.0, current_lightning_height)
		draw_rect(beam_rect, Color(1, 1, 0, 0.4), true)

func _physics_process(delta: float) -> void:
	# 1. Bidirectional Crossing Window
	if traverse_timer > 0.0:
		traverse_timer -= delta
		if traverse_timer <= 0.0:
			traverse_dir = TraverseDir.NONE
			update_cue_visuals()

	# 2. Spring Movement State Machine
	match state:
		State.IDLE:
			global_position.y = rest_position.y

		State.SLIDING_DOWN:
			global_position.y = move_toward(global_position.y, target_y, current_slide_speed * delta)
			if global_position.y >= target_y - 0.5:
				global_position.y = target_y
				state = State.BOTTOM_PAUSE
				bottom_pause_timer = slam_bottom_delay if last_impact_type == ImpactType.SLAM else normal_bottom_delay

		State.BOTTOM_PAUSE:
			global_position.y = target_y
			bottom_pause_timer -= delta
			if bottom_pause_timer <= 0.0:
				state = State.REBOUNDING

		State.REBOUNDING:
			var recovery_speed = slam_rebound_speed if last_impact_type == ImpactType.SLAM else normal_rebound_speed
			global_position.y = move_toward(global_position.y, rest_position.y, recovery_speed * delta)
			if global_position.y <= rest_position.y + 0.5:
				global_position.y = rest_position.y
				state = State.IDLE

	# 3. ACTIVE RAIN LOOP (Continuous 100% accurate watering!)
	if active_rain_timer > 0.0:
		active_rain_timer -= delta
		apply_rain_to_objects_below(delta)
		if active_rain_timer <= 0.0:
			stop_rain()

	# 4. ACTIVE LIGHTNING LOOP
	if active_lightning_timer > 0.0:
		active_lightning_timer -= delta
		flicker_timer -= delta
		if flicker_timer <= 0.0:
			flicker_timer = lightning_flicker_interval
			randomize_lightning_sprites()
		apply_lightning_to_objects_below(delta)
		if active_lightning_timer <= 0.0:
			stop_lightning()

func apply_rain_to_objects_below(delta: float) -> void:
	var rain_rect = Rect2(global_position.x - 48.0, global_position.y + 10.0, 96.0, current_rain_height + 20.0)

	for p in get_tree().get_nodes_in_group("Plantation"):
		if p is Plantation:
			var plant_rect = Rect2(p.global_position - Vector2(32.0, 32.0), Vector2(64.0, 64.0))
			if rain_rect.intersects(plant_rect):
				p.add_rain_time(delta)

	for m in get_tree().get_nodes_in_group("Resource"):
		if m is MaterialItem:
			var item_rect = Rect2(m.global_position - Vector2(12.0, 12.0), Vector2(24.0, 24.0))
			if rain_rect.intersects(item_rect):
				m.apply_rain_exposure(delta)

func apply_lightning_to_objects_below(delta: float) -> void:
	var bolt_rect = Rect2(global_position.x - 48.0, global_position.y + 10.0, 96.0, current_lightning_height + 20.0)

	for m in get_tree().get_nodes_in_group("Resource"):
		if m is MaterialItem:
			var item_rect = Rect2(m.global_position - Vector2(12.0, 12.0), Vector2(24.0, 24.0))
			if bolt_rect.intersects(item_rect):
				m.apply_lightning_exposure(delta)

func impact_from_landing() -> void:
	if state != State.IDLE:
		return

	last_impact_type = ImpactType.NORMAL
	var clearance = get_available_clearance()
	var slide = min(land_slide_distance, clearance)
	
	if slide > 1.0:
		current_slide_speed = land_slide_speed
		target_y = rest_position.y + slide
		state = State.SLIDING_DOWN

func impact_from_ground_pound() -> void:
	last_impact_type = ImpactType.SLAM
	var clearance = get_available_clearance()
	var slide = min(ground_pound_slide_distance, clearance)
	
	trigger_lightning(clearance)
	
	if slide > 1.0:
		current_slide_speed = slam_slide_speed
		target_y = rest_position.y + slide
		state = State.SLIDING_DOWN

func get_conserved_jump_momentum() -> float:
	if state != State.REBOUNDING and state != State.BOTTOM_PAUSE:
		return 0.0
	if last_impact_type == ImpactType.SLAM:
		return slam_rebound_jump_boost
	return normal_rebound_jump_boost

func get_available_clearance() -> float:
	var space_state = get_world_2d().direct_space_state
	var cloud_bottom = rest_position.y + 10.0
	var start_pos = Vector2(global_position.x, cloud_bottom + 1.0)
	var end_pos = Vector2(global_position.x, cloud_bottom + max_downward_distance)
	
	var query = PhysicsRayQueryParameters2D.create(start_pos, end_pos)
	query.exclude = [get_rid()]
	query.collision_mask = 1
	
	var result = space_state.intersect_ray(query)
	if result:
		var distance = result.position.y - cloud_bottom
		return max(16.0, distance - 2.0)
	return max_downward_distance

func _on_start_edge_entered(body: Node2D) -> void:
	if not body is Worker:
		return
	if traverse_dir == TraverseDir.FROM_RIGHT:
		traverse_dir = TraverseDir.NONE
		traverse_timer = 0.0
		update_cue_visuals()
		trigger_rain()
	else:
		traverse_dir = TraverseDir.FROM_LEFT
		traverse_timer = 5.0
		update_cue_visuals() 

func _on_end_edge_entered(body: Node2D) -> void:
	if not body is Worker:
		return
	if traverse_dir == TraverseDir.FROM_LEFT:
		traverse_dir = TraverseDir.NONE
		traverse_timer = 0.0
		update_cue_visuals()
		trigger_rain()
	else:
		traverse_dir = TraverseDir.FROM_RIGHT
		traverse_timer = 5.0
		update_cue_visuals() 


func trigger_rain() -> void:
	current_rain_height = get_available_clearance()
	active_rain_timer = rain_duration + SkillStats.rain_duration_bonus
	stretch_weather_area(rain_area, current_rain_height)

func stop_rain() -> void:
	active_rain_timer = 0.0
	if rain_area:
		rain_area.visible = false

func trigger_lightning(clearance: float) -> void:
	current_lightning_height = max(32.0, clearance)
	active_lightning_timer = lightning_duration + SkillStats.lightning_duration_bonus
	flicker_timer = 0.0
	queue_redraw()

	if lightning_area:
		stretch_weather_area(lightning_area, current_lightning_height)
		randomize_lightning_sprites()

func stop_lightning() -> void:
	active_lightning_timer = 0.0
	queue_redraw()
	if lightning_area:
		lightning_area.visible = false

func randomize_lightning_sprites() -> void:
	if lightning_area == null:
		return
		
	var sprites: Array[Sprite2D] = []
	for child in lightning_area.get_children():
		if child is Sprite2D:
			sprites.append(child)

	if sprites.is_empty():
		return

	var any_visible = false
	for s in sprites:
		s.visible = randf() > 0.45
		if s.visible:
			any_visible = true

	if not any_visible:
		sprites.pick_random().visible = true

func stretch_weather_area(area: Area2D, height: float) -> void:
	if area == null:
		return

	for child in area.get_children():
		if child is Sprite2D:
			var sprite = child as Sprite2D
			sprite.visible = true
			sprite.z_index = 20
			
			if sprite.texture != null:
				var tex_height = float(sprite.texture.get_height())
				if tex_height > 0.0:
					sprite.scale.y = height / tex_height
					
					if sprite.material is ShaderMaterial:
						var mat = sprite.material as ShaderMaterial
						mat.set_shader_parameter("tiling", Vector2(1.0, height / tex_height))
				
				if sprite.centered:
					sprite.position = Vector2(0.0, 10.0 + (height / 2.0))
				else:
					sprite.position = Vector2(-sprite.texture.get_width() * sprite.scale.x / 2.0, 10.0)

	area.visible = true

func update_cue_visuals() -> void:
	if start_cue_sprite:
		start_cue_sprite.visible = (traverse_dir == TraverseDir.FROM_LEFT)
	if end_cue_sprite:
		end_cue_sprite.visible = (traverse_dir == TraverseDir.FROM_RIGHT)
