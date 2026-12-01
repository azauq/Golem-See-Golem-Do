class_name FurnaceFire
extends Area2D

enum State { OFF, START, LOOP, END }

@export var anim_sprite: AnimatedSprite2D

var state: State = State.OFF
var burn_timer: float = 0.0

func _ready() -> void:
	if anim_sprite == null:
		anim_sprite = get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D

	if anim_sprite:
		anim_sprite.animation_finished.connect(_on_animation_finished)

	visible = false
	monitoring = false
	set_collision_mask_value(1, true)

func _physics_process(delta: float) -> void:
	if state == State.START or state == State.LOOP:
		if monitoring:
			for area in get_overlapping_areas():
				var item = area.owner if area.owner else area
				if item is MaterialItem:
					item.apply_fire_exposure(delta)

		burn_timer -= delta
		if burn_timer <= 0.0:
			extinguish()

func ignite(duration: float) -> void:
	burn_timer = duration

	if state == State.START or state == State.LOOP:
		return

	visible = true
	set_deferred("monitoring", true)

	if anim_sprite and anim_sprite.sprite_frames and anim_sprite.sprite_frames.has_animation("start"):
		state = State.START
		anim_sprite.play("start")
	else:
		enter_loop_phase()

func enter_loop_phase() -> void:
	state = State.LOOP
	if anim_sprite and anim_sprite.sprite_frames and anim_sprite.sprite_frames.has_animation("loop"):
		anim_sprite.play("loop")

func extinguish() -> void:
	set_deferred("monitoring", false)

	if anim_sprite and anim_sprite.sprite_frames and anim_sprite.sprite_frames.has_animation("end"):
		state = State.END
		anim_sprite.play("end")
	else:
		finish_extinguish()

func finish_extinguish() -> void:
	state = State.OFF
	visible = false
	set_deferred("monitoring", false)

func _on_animation_finished() -> void:
	if anim_sprite == null:
		return

	if anim_sprite.animation == "start" and state == State.START:
		enter_loop_phase()
	elif anim_sprite.animation == "end" and state == State.END:
		finish_extinguish()
