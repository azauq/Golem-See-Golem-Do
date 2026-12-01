class_name RandomSprite2D
extends Sprite2D

@export_group("Randomization Pool")
@export var texture_pool: Array[Texture2D] = []


@export var randomize_sheet_frame: bool = false

@export_group("Auto-Sizing (Optional)")
@export var auto_fit_size: Vector2 = Vector2.ZERO

func _ready() -> void:
	if not texture_pool.is_empty():
		texture = texture_pool.pick_random()

	if randomize_sheet_frame and (hframes > 1 or vframes > 1):
		frame = randi() % (hframes * vframes)

	if auto_fit_size != Vector2.ZERO and texture != null:
		var frame_size = texture.get_size() / Vector2(hframes, vframes)
		if frame_size.x > 0 and frame_size.y > 0:
			scale = auto_fit_size / frame_size
