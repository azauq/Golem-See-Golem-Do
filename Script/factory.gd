class_name Factory
extends Node2D

signal panel_opened
signal design_started
signal design_finished

@export_group("Factory Settings")
@export var worker_scene: PackedScene
@export var max_design_duration: float = 12.0
@export var spawn_point: Marker2D
@export var click_area: Area2D
@export var game_camera: GameCamera
@export var factory_sprite: AnimatedSprite2D

@export_group("UI References")
@export var floating_panel: Control
@export var slot_1_btn: Button
@export var slot_2_btn: Button
@export var slot_3_btn: Button

@export var sub_panel: Control
@export var design_btn: Button
@export var delete_btn: Button
@export var cycle_label: Label

@export_subgroup("Design HUD")
@export var design_hud: CanvasLayer
@export var countdown_label: Label

var slot_recordings: Array[WorkerRecording] = [null, null, null]
var slot_timers: Array[Timer] = []

var selected_slot: int = -1
var active_design_slot: int = -1
var current_design_brain: PlayerBrain = null

func _ready() -> void:
	if factory_sprite and factory_sprite.sprite_frames and factory_sprite.sprite_frames.has_animation("idle"):
		factory_sprite.play("idle")
	if floating_panel:
		floating_panel.visible = false
	if sub_panel:
		sub_panel.visible = false

	for i in range(3):
		var t = Timer.new()
		t.one_shot = false
		t.timeout.connect(func(): _on_slot_timer_timeout(i))
		add_child(t)
		slot_timers.append(t)

	if slot_1_btn:
		slot_1_btn.pressed.connect(func(): select_slot(0))
	if slot_2_btn:
		slot_2_btn.pressed.connect(func(): select_slot(1))
	if slot_3_btn:
		slot_3_btn.pressed.connect(func(): select_slot(2))

	if design_btn:
		design_btn.pressed.connect(start_design_for_selected_slot)
	if delete_btn:
		delete_btn.pressed.connect(delete_selected_slot)

	if click_area:
		click_area.input_event.connect(_on_click_area_input)

	update_ui()


func _on_click_area_input(_viewport: Node, event: InputEvent, _shape_idx: int) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var grid = get_tree().get_first_node_in_group("GridManager") as GridPlacementManager
		if grid and (grid.active_buildable != null or grid.is_destroy_mode):
			return

		if active_design_slot == -1:
			toggle_panel()

func toggle_panel() -> void:
	if floating_panel == null:
		return
		
	floating_panel.visible = !floating_panel.visible
	
	
	selected_slot = -1
	if sub_panel:
		sub_panel.visible = false

	update_ui()
	if floating_panel.visible:
		panel_opened.emit()


func select_slot(slot_idx: int) -> void:
	selected_slot = slot_idx
	
	if sub_panel:
		sub_panel.visible = true
		
	update_ui()

func update_ui() -> void:
	var buttons = [slot_1_btn, slot_2_btn, slot_3_btn]
	for i in range(3):
		if buttons[i] == null:
			continue
		if slot_recordings[i] != null:
			buttons[i].text = "Golem (%.1fs)" % [slot_recordings[i].duration]
		else:
			buttons[i].text = "Golem %d [Empty]" % [i + 1]

	if cycle_label != null:
		if selected_slot == -1:
			cycle_label.text = " "
		elif slot_recordings[selected_slot] != null:
			cycle_label.text = "%.1fs" % slot_recordings[selected_slot].duration
			if delete_btn:
				delete_btn.disabled = false
		else:
			cycle_label.text = " "
			if delete_btn:
				delete_btn.disabled = true

func start_design_for_selected_slot() -> void:
	if selected_slot == -1 or worker_scene == null:
		return

	active_design_slot = selected_slot
	if floating_panel:
		floating_panel.visible = false
	if sub_panel:
		sub_panel.visible = false
	if design_hud:
		design_hud.visible = true

	set_main_hud_visible(false)
	
	design_started.emit()

	
	slot_timers[active_design_slot].stop()

	var worker = worker_scene.instantiate() as Worker
	worker.global_position = spawn_point.global_position if spawn_point else global_position
	get_parent().add_child(worker)

	var cam = _get_camera()
	if cam:
		cam.follow(worker, true)
	
	if design_hud:
		design_hud.visible = true

	current_design_brain = PlayerBrain.new()
	current_design_brain.worker = worker
	current_design_brain.max_duration = max_design_duration + SkillStats.design_time_bonus
	current_design_brain.recording_finished.connect(_on_design_completed)
	current_design_brain.time_updated.connect(_on_design_time_updated)
	worker.add_child(current_design_brain)

func _on_design_completed(rec: WorkerRecording) -> void:
	if active_design_slot == -1:
		return

	var saved_slot = active_design_slot
	active_design_slot = -1

	slot_recordings[saved_slot] = rec
	print("Factory: Slot %d design saved! Cycle duration: %.2fs" % [saved_slot + 1, rec.duration])

	if design_hud:
		design_hud.visible = false

	set_main_hud_visible(true)
	
	design_finished.emit()

	current_design_brain = null
	var cam = _get_camera()
	if cam:
		cam.stop_following()

	start_slot_production(saved_slot)
	update_ui()


func start_slot_production(slot_idx: int) -> void:
	var rec = slot_recordings[slot_idx]
	if rec == null:
		return

	spawn_playback_worker(rec)

	var timer = slot_timers[slot_idx]
	timer.wait_time = max(0.5, rec.duration)
	timer.start()

func _on_slot_timer_timeout(slot_idx: int) -> void:
	var rec = slot_recordings[slot_idx]
	if rec != null:
		spawn_playback_worker(rec)

func spawn_playback_worker(rec: WorkerRecording) -> void:
	if worker_scene == null:
		return

	if factory_sprite:
		var tw = create_tween()
		tw.tween_property(factory_sprite, "scale", Vector2(1.12, 0.88), 0.08)
		tw.tween_property(factory_sprite, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	var worker = worker_scene.instantiate() as Worker
	worker.global_position = spawn_point.global_position if spawn_point else global_position
	get_parent().add_child(worker)

	var brain = PlaybackBrain.new()
	brain.worker = worker
	brain.setup(rec)
	worker.add_child(brain)

func delete_selected_slot() -> void:
	if selected_slot != -1:
		slot_recordings[selected_slot] = null
		slot_timers[selected_slot].stop()
		print("Factory: Cleared design in Slot %d" % [selected_slot + 1])
		update_ui()

func _get_camera() -> GameCamera:
	if game_camera and is_instance_valid(game_camera):
		return game_camera
	return get_tree().get_first_node_in_group("GameCamera") as GameCamera

func _on_design_time_updated(time_left: float) -> void:
	if countdown_label:
		countdown_label.text = "%.1fs" % time_left

func set_main_hud_visible(is_vis: bool) -> void:
	for node in get_tree().get_nodes_in_group("MainHUD"):
		node.visible = is_vis
