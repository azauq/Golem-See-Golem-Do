class_name WorkerAnimator
extends Node

@export var worker: Worker
@export var sprite: AnimatedSprite2D

@export var attack_hit_frame: int = 3

@export var min_fall_speed_for_landing: float = 120.0

var is_locked: bool = false
var is_dead: bool = false
var was_airborne: bool = false
var last_fall_speed: float = 0.0
var attack_hit_triggered: bool = false

func _ready() -> void:
	if sprite:
		sprite.animation_finished.connect(_on_animation_finished)
		sprite.frame_changed.connect(_on_frame_changed)

func _process(_delta: float) -> void:
	if worker == null or sprite == null or is_dead:
		return

	if not is_locked:
		sprite.flip_h = worker.facing_direction < 0.0

	if worker.gp_state != Worker.GPState.NONE:
		is_locked = false
		match worker.gp_state:
			Worker.GPState.STALL:
				was_airborne = true
				if sprite.sprite_frames.has_animation("slam_anticipation"):
					play_anim("slam_anticipation")
				else:
					play_anim("ground_slam")

			Worker.GPState.SLAM:
				was_airborne = true
				play_anim("ground_slam")

			Worker.GPState.LANDING:
				was_airborne = false 
				play_anim("slam_landing")
		return


	if worker.is_dashing:
		is_locked = false
		sprite.flip_h = worker.facing_direction < 0.0
		play_anim("dash")
		return

	if not worker.is_on_floor():
		was_airborne = true
		last_fall_speed = worker.velocity.y

		if sprite.animation == "landing":
			is_locked = false

		if is_locked:
			return

		if worker.velocity.y < -50.0:
			play_anim("jump")
		elif worker.velocity.y > 50.0:
			play_anim("falling")
		return


	if was_airborne:
		was_airborne = false
		if last_fall_speed >= min_fall_speed_for_landing:
			play_landing()
			return


	if sprite.animation == "landing" and abs(worker.velocity.x) > 15.0:
		is_locked = false


	if is_locked:
		return


	if abs(worker.velocity.x) > 10.0:
		play_anim("run")
	else:
		play_anim("idle")


func play_attack() -> void:
	if is_dead:
		return
	if sprite.sprite_frames.has_animation("attack"):
		is_locked = true
		attack_hit_triggered = false
		sprite.speed_scale = 1.0
		sprite.play("attack")
		
		if attack_hit_frame == 0 and worker:
			attack_hit_triggered = true
			worker.execute_attack_hit()

func play_throw() -> void:
	if is_dead: return
	if sprite.sprite_frames.has_animation("throw"):
		is_locked = true
		sprite.play("throw")

func play_pick_up() -> void:
	if is_dead: return
	if sprite.sprite_frames.has_animation("pick_up"):
		is_locked = true
		sprite.play("pick_up")

func play_landing() -> void:
	if is_dead: return
	if sprite.sprite_frames.has_animation("landing"):
		is_locked = true
		sprite.play("landing")

func play_death() -> void:
	is_dead = true
	is_locked = true
	if sprite and sprite.sprite_frames.has_animation("dead"):
		sprite.play("dead")
		await sprite.animation_finished

func play_anim(anim_name: String) -> void:
	if sprite.animation != anim_name and sprite.sprite_frames.has_animation(anim_name):
		sprite.play(anim_name)

func _on_animation_finished() -> void:
	if sprite.animation in ["landing", "pick_up", "attack", "throw"]:
		is_locked = false

func _on_frame_changed() -> void:
	if sprite.animation == "attack" and not attack_hit_triggered:
		if sprite.frame >= attack_hit_frame:
			attack_hit_triggered = true
			if worker:
				worker.execute_attack_hit()
