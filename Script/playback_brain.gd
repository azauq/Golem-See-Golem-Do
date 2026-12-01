class_name PlaybackBrain
extends Node

@export var worker: Worker
var recording: WorkerRecording

var elapsed_time: float = 0.0
var command_index: int = 0

func setup(rec: WorkerRecording) -> void:
	recording = rec

func _physics_process(delta: float) -> void:
	if recording == null:
		return

	elapsed_time += delta

	while command_index < recording.commands.size() and recording.commands[command_index].timestamp <= elapsed_time:
		execute_command(recording.commands[command_index])
		command_index += 1

	if elapsed_time >= recording.duration:
		worker.die()

func execute_command(cmd: WorkerCommand) -> void:
	match cmd.type:
		WorkerCommand.Type.MOVE:
			worker.set_input_dir(cmd.payload as Vector2)
		WorkerCommand.Type.JUMP:
			worker.jump()
		WorkerCommand.Type.JUMP_CUT:
			worker.jump_cut()
		WorkerCommand.Type.DASH:
			worker.dash(cmd.payload as Vector2)
		WorkerCommand.Type.GROUND_POUND:
			worker.ground_pound()
		WorkerCommand.Type.ATTACK:
			worker.attack()
		WorkerCommand.Type.PICK_UP:
			worker.pick_up()
		WorkerCommand.Type.THROW:
			var aim_dir = cmd.payload as Vector2 if cmd.payload is Vector2 else Vector2.ZERO
			worker.throw_item(aim_dir)
