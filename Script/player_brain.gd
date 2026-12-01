class_name PlayerBrain
extends Node

@export var worker: Worker
@export var max_duration: float = 12.0

var elapsed_time: float = 0.0
var recording: WorkerRecording
var last_recorded_dir: Vector2 = Vector2.ZERO
var is_finished: bool = false

signal recording_finished(recording: WorkerRecording)
signal time_updated(time_left: float)

func _ready() -> void:
	recording = WorkerRecording.new()
	recording.duration = max_duration

func _physics_process(delta: float) -> void:
	if is_finished:
		return

	elapsed_time += delta
	time_updated.emit(max(0.0, max_duration - elapsed_time))

	if Input.is_action_just_pressed("finish_design") or Input.is_key_label_pressed(KEY_R):
		force_finish()
		return

	if elapsed_time >= max_duration:
		recording.duration = max_duration
		finish()
		return

	var dir_x = Input.get_axis("ui_left", "ui_right")
	var dir_y = Input.get_axis("ui_up", "ui_down")
	var current_dir = Vector2(dir_x, 1.0 if Input.is_action_pressed("ui_down") else 0.0)

	if current_dir != last_recorded_dir:
		last_recorded_dir = current_dir
		record_action(WorkerCommand.Type.MOVE, current_dir)
		worker.set_input_dir(current_dir)

	if Input.is_action_just_pressed("ui_up"):
		record_action(WorkerCommand.Type.JUMP)
		worker.jump()

	if Input.is_action_just_released("ui_up"):
		record_action(WorkerCommand.Type.JUMP_CUT)
		worker.jump_cut()

	if Input.is_action_just_pressed("dash"):
		var dash_dir = Vector2(dir_x, dir_y)
		record_action(WorkerCommand.Type.DASH, dash_dir)
		worker.dash(dash_dir)

	if Input.is_action_just_pressed("ground_pound"):
		record_action(WorkerCommand.Type.GROUND_POUND)
		worker.ground_pound()

	if Input.is_action_just_pressed("attack"):
		record_action(WorkerCommand.Type.ATTACK)
		worker.attack()

	if Input.is_action_just_pressed("interact"):
		if worker.held_item == null:
			record_action(WorkerCommand.Type.PICK_UP)
			worker.pick_up()
		else:
			var aim_x = Input.get_axis("ui_left", "ui_right")
			var aim_y = Input.get_axis("ui_up", "ui_down")
			var aim_dir = Vector2(aim_x, aim_y)

			record_action(WorkerCommand.Type.THROW, aim_dir)
			worker.throw_item(aim_dir)

func record_action(type: WorkerCommand.Type, payload: Variant = null) -> void:
	if is_finished:
		return
	var cmd = WorkerCommand.new(elapsed_time, type, payload)
	recording.commands.append(cmd)

func force_finish() -> void:
	recording.duration = elapsed_time
	finish()

func finish() -> void:
	if is_finished:
		return
	is_finished = true
	set_physics_process(false)

	recording_finished.emit(recording)
	if worker:
		worker.die()
