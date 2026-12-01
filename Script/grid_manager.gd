class_name GridPlacementManager
extends Node2D

signal buildable_placed(data: BuildableData, top_left: Vector2i, instance: Node2D)

@export_group("World Generation (After HQ Placed)")
@export var hq_data: BuildableData
@export var wild_tree_scene: PackedScene
@export var tree_footprint: Vector2i = Vector2i(2, 2)
@export var hq_clear_buffer_blocks: int = 2

@export_group("Map Boundaries")
@export var map_size_pixels: Vector2 = Vector2(1920, 1080)
@export var map_boundary_color: Color = Color(1.0, 0.8, 0.2, 0.8)
@export var generate_bedrock_floor: bool = true

@export_group("Grid Settings")
@export var cell_size: Vector2i = Vector2i(32, 32)
@export var grid_color: Color = Color(1, 1, 1, 0.12)
@export var valid_tint: Color = Color(0.4, 1.0, 0.4, 0.65)
@export var invalid_tint: Color = Color(1.0, 0.2, 0.2, 0.65)

@export var bedrock_textures: Array[Texture2D] = []

var map_cells: Vector2i = Vector2i.ZERO
var occupied_cells: Dictionary = {}
var active_buildable: BuildableData = null
var is_destroy_mode: bool = false
var preview_cell: Vector2i = Vector2i.ZERO

var ghost_instance: Node2D = null
var is_holding_lmb: bool = false

func _enter_tree() -> void:
	add_to_group("GridManager")
	

func _ready() -> void:
	map_cells = Vector2i(
		int(ceil(map_size_pixels.x / float(cell_size.x))),
		int(ceil(map_size_pixels.y / float(cell_size.y)))
	)
	
	if generate_bedrock_floor:
		create_unbreakable_bedrock()

	var total_world_size = Vector2(map_cells * cell_size)
	if generate_bedrock_floor:
		total_world_size.y += cell_size.y

	var cam = get_tree().get_first_node_in_group("GameCamera") as GameCamera
	if cam:
		cam.set_map_bounds(Rect2(Vector2.ZERO, total_world_size))


func create_unbreakable_bedrock() -> void:
	var bedrock_body = StaticBody2D.new()
	bedrock_body.name = "BedrockFloor"
	bedrock_body.collision_layer = 1
	bedrock_body.collision_mask = 0

	var total_width = map_cells.x * cell_size.x
	var shape = CollisionShape2D.new()
	var rect = RectangleShape2D.new()
	rect.size = Vector2(total_width, cell_size.y)
	shape.shape = rect
	shape.position = Vector2(total_width / 2.0, (map_cells.y * cell_size.y) + (cell_size.y / 2.0))
	bedrock_body.add_child(shape)

	if not bedrock_textures.is_empty():
		for x in range(map_cells.x):
			var tile_sprite = Sprite2D.new()
			tile_sprite.texture = bedrock_textures.pick_random()
			tile_sprite.position = Vector2(
				(x * cell_size.x) + (cell_size.x * 0.5),
				(map_cells.y * cell_size.y) + (cell_size.y * 0.5)
			)
			if tile_sprite.texture != null:
				var tex_size = tile_sprite.texture.get_size()
				if tex_size.x > 0 and tex_size.y > 0:
					tile_sprite.scale = Vector2(cell_size) / tex_size
			bedrock_body.add_child(tile_sprite)
	else:
		var color_rect = ColorRect.new()
		color_rect.color = Color(0.12, 0.12, 0.15)
		color_rect.size = Vector2(total_width, cell_size.y)
		color_rect.position = Vector2(0.0, map_cells.y * cell_size.y)
		bedrock_body.add_child(color_rect)

	get_parent().call_deferred("add_child", bedrock_body)

	var bedrock_data = BuildableData.new()
	bedrock_data.name = "Bedrock"
	bedrock_data.type = BuildableData.Type.GROUND

	for x in range(map_cells.x):
		var bedrock_cell = Vector2i(x, map_cells.y)
		occupied_cells[bedrock_cell] = {
			"node": bedrock_body,
			"data": bedrock_data,
			"top_left": bedrock_cell,
			"is_unbreakable": true
		}


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var mouse_pos = get_global_mouse_position()
		var new_cell = world_to_grid(mouse_pos)
		
		if new_cell != preview_cell:
			preview_cell = new_cell
			update_ghost_transform()
			queue_redraw()
			
			if is_holding_lmb:
				handle_grid_action(preview_cell)

	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			is_holding_lmb = event.pressed
			if is_holding_lmb:
				handle_grid_action(preview_cell)

		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			is_holding_lmb = false
			cancel_current_mode()

func handle_grid_action(cell: Vector2i) -> void:
	if is_destroy_mode:
		destroy_at(cell)
	elif active_buildable != null:
		var top_left = get_top_left_from_anchor(cell, active_buildable)
		try_place(active_buildable, top_left)


func _draw() -> void:
	if active_buildable == null and not is_destroy_mode:
		return
	var map_rect = Rect2(Vector2.ZERO, Vector2(map_cells * cell_size))
	draw_rect(map_rect, map_boundary_color, false, 2.5)

	var range_cells: int = 15
	var start_x = max(0, preview_cell.x - range_cells)
	var end_x = min(map_cells.x, preview_cell.x + range_cells)
	var start_y = max(0, preview_cell.y - range_cells)
	var end_y = min(map_cells.y, preview_cell.y + range_cells)

	for x in range(start_x, end_x):
		for y in range(start_y, end_y):
			var rect = Rect2(Vector2(x * cell_size.x, y * cell_size.y), Vector2(cell_size))
			draw_rect(rect, grid_color, false, 1.0)

	if is_destroy_mode:
		var rect = Rect2(Vector2(preview_cell * cell_size), Vector2(cell_size))
		draw_rect(rect, Color(1, 0, 0, 0.5), true)
		draw_rect(rect, Color(1, 0, 0, 0.9), false, 2.0)
		return

	if active_buildable != null:
		var top_left = get_top_left_from_anchor(preview_cell, active_buildable)
		var is_valid = can_place(active_buildable, top_left)
		var preview_rect = Rect2(Vector2(top_left * cell_size), Vector2(active_buildable.footprint * cell_size))
		var outline_color = Color(0, 1, 0, 0.9) if is_valid else Color(1, 0, 0, 0.9)
		draw_rect(preview_rect, outline_color, false, 2.0)

		var anchor_rect = Rect2(Vector2(preview_cell * cell_size), Vector2(cell_size))
		draw_rect(anchor_rect, Color(1, 1, 1, 0.45), false, 2.0)


func world_to_grid(world_pos: Vector2) -> Vector2i:
	return Vector2i(floor(world_pos.x / cell_size.x), floor(world_pos.y / cell_size.y))

func grid_to_world_center(cell: Vector2i, footprint: Vector2i) -> Vector2:
	var top_left = Vector2(cell.x * cell_size.x, cell.y * cell_size.y)
	var center_offset = Vector2(footprint * cell_size) * 0.5
	return top_left + center_offset


func create_ghost_preview(data: BuildableData) -> void:
	clear_ghost_preview()
	if data == null or data.scene == null:
		return

	ghost_instance = data.scene.instantiate() as Node2D
	
	ghost_instance.process_mode = Node.PROCESS_MODE_DISABLED

	for col in ghost_instance.find_children("*", "CollisionShape2D", true, false):
		col.set_deferred("disabled", true)
	for area in ghost_instance.find_children("*", "Area2D", true, false):
		area.monitoring = false
		area.monitorable = false

	add_child(ghost_instance)
	update_ghost_transform()

func update_ghost_transform() -> void:
	if ghost_instance == null or active_buildable == null:
		return

	var top_left = get_top_left_from_anchor(preview_cell, active_buildable)
	ghost_instance.global_position = grid_to_world_center(top_left, active_buildable.footprint)
	
	var is_valid = can_place(active_buildable, top_left)
	ghost_instance.modulate = valid_tint if is_valid else invalid_tint


func clear_ghost_preview() -> void:
	if ghost_instance != null and is_instance_valid(ghost_instance):
		ghost_instance.queue_free()
		ghost_instance = null


func can_place(data: BuildableData, top_left: Vector2i) -> bool:
	if top_left.x < 0 or top_left.y < 0:
		return false
	if top_left.x + data.footprint.x > map_cells.x:
		return false
	if top_left.y + data.footprint.y > map_cells.y:
		return false

	for x in range(data.footprint.x):
		for y in range(data.footprint.y):
			var cell = top_left + Vector2i(x, y)
			if occupied_cells.has(cell):
				return false

	if data.type == BuildableData.Type.BUILDING:
		var ground_row_y = top_left.y + data.footprint.y
		for x in range(data.footprint.x):
			var ground_cell = Vector2i(top_left.x + x, ground_row_y)
			if not occupied_cells.has(ground_cell):
				return false
			if occupied_cells[ground_cell]["data"].type != BuildableData.Type.GROUND:
				return false

	return true

func try_place(data: BuildableData, top_left: Vector2i) -> void:
	if not can_place(data, top_left):
		return

	var instance = data.scene.instantiate() as Node2D
	instance.global_position = grid_to_world_center(top_left, data.footprint)
	get_parent().add_child(instance)

	for x in range(data.footprint.x):
		for y in range(data.footprint.y):
			var cell = top_left + Vector2i(x, y)
			occupied_cells[cell] = { "node": instance, "data": data, "top_left": top_left }

	update_ghost_transform()
	queue_redraw()

	buildable_placed.emit(data, top_left, instance)

	if data == hq_data:
		call_deferred("spawn_wild_trees_on_bedrock", top_left, data.footprint)

func destroy_at(cell: Vector2i) -> void:
	if not occupied_cells.has(cell):
		return

	var entry = occupied_cells[cell]
	
	if entry.get("is_unbreakable", false):
		return

	var node = entry["node"]
	var data = entry["data"]
	var top_left = entry["top_left"]

	for x in range(data.footprint.x):
		for y in range(data.footprint.y):
			var c = top_left + Vector2i(x, y)
			occupied_cells.erase(c)

	if is_instance_valid(node):
		node.queue_free()

	queue_redraw()

func select_buildable(data: BuildableData) -> void:
	is_holding_lmb = false
	is_destroy_mode = false
	active_buildable = data
	create_ghost_preview(data)
	set_main_hud_visible(false) 
	queue_redraw()

func enable_destroy_mode() -> void:
	is_holding_lmb = false
	clear_ghost_preview()
	active_buildable = null
	is_destroy_mode = true
	set_main_hud_visible(false) 
	queue_redraw()

func cancel_current_mode() -> void:
	is_holding_lmb = false
	clear_ghost_preview()
	active_buildable = null
	is_destroy_mode = false
	set_main_hud_visible(true) 
	queue_redraw()

func set_main_hud_visible(is_vis: bool) -> void:
	for node in get_tree().get_nodes_in_group("MainHUD"):
		node.visible = is_vis

func get_top_left_from_anchor(anchor_cell: Vector2i, data: BuildableData) -> Vector2i:
	if data == null:
		return anchor_cell
	
	return Vector2i(anchor_cell.x, anchor_cell.y - (data.footprint.y - 1))

func spawn_wild_trees_on_bedrock(hq_top_left: Vector2i, hq_footprint: Vector2i) -> void:
	if wild_tree_scene == null:
		print("[GRID WARNING] Wild Tree Scene not assigned on GridPlacementManager!")
		return

	
	var safe_min_x = hq_top_left.x - hq_clear_buffer_blocks
	var safe_max_x = hq_top_left.x + hq_footprint.x + hq_clear_buffer_blocks - 1

	var dummy_tree_data = BuildableData.new()
	dummy_tree_data.name = "WildTree"
	dummy_tree_data.type = BuildableData.Type.PLATFORM
	dummy_tree_data.footprint = tree_footprint

	var x: int = 0
	while x <= map_cells.x - tree_footprint.x:
		var tree_end_x = x + tree_footprint.x - 1
		
		
		var overlaps_safe_zone = not (tree_end_x < safe_min_x or x > safe_max_x)
		if overlaps_safe_zone:
			x += 1
			continue

		var top_left = Vector2i(x, map_cells.y - tree_footprint.y)
		
		var cells_free = true
		for cx in range(tree_footprint.x):
			for cy in range(tree_footprint.y):
				if occupied_cells.has(top_left + Vector2i(cx, cy)):
					cells_free = false
					break

		if cells_free:
			var tree = wild_tree_scene.instantiate() as Node2D
			
			var center_x = (top_left.x + (tree_footprint.x * 0.5)) * cell_size.x
			var bedrock_top_y = map_cells.y * cell_size.y
			anchor_wild_tree_bottom(tree)
			tree.global_position = Vector2(center_x, bedrock_top_y)
			get_parent().add_child(tree)

			
			var tree_cells: Array[Vector2i] = []
			for cx in range(tree_footprint.x):
				for cy in range(tree_footprint.y):
					var c = top_left + Vector2i(cx, cy)
					tree_cells.append(c)
					occupied_cells[c] = {
						"node": tree,
						"data": dummy_tree_data,
						"top_left": top_left,
						"is_unbreakable": true 
					}

			
			tree.tree_exited.connect(func(): free_cells(tree_cells))
			
			
			x += tree_footprint.x + 1
		else:
			x += 1

	queue_redraw()
	

func anchor_wild_tree_bottom(tree_node: Node2D) -> void:
	var sp = tree_node.get_node_or_null("Sprite2D") as Sprite2D
	if sp and sp.texture and sp.centered:
		var h = float(sp.texture.get_height()) * abs(sp.scale.y) / float(sp.vframes)
		for child in tree_node.get_children():
			if child is Node2D:
				child.position.y -= h * 0.5

func free_cells(cells: Array[Vector2i]) -> void:
	for c in cells:
		occupied_cells.erase(c)
	queue_redraw()
