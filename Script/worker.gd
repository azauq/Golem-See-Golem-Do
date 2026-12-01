class_name Worker
extends CharacterBody2D

signal died

@export_group("Horizontal Movement")
@export var max_speed: float = 210.0
@export var ground_acceleration: float = 2600.0
@export var ground_deceleration: float = 3400.0
@export var air_acceleration: float = 1800.0
@export var air_deceleration: float = 1200.0

@export_group("Jump Height & Feel")
@export var jump_velocity: float = -430.0
@export_range(0.0, 1.0) var jump_cut_multiplier: float = 0.35
@export var coyote_time: float = 0.12

@export_group("Apex Hang Time")
@export var hang_threshold: float = 55.0
@export var hang_gravity_multiplier: float = 0.35

@export_group("Falling & Fast Fall")
@export var fall_gravity_multiplier: float = 1.6
@export var fast_fall_multiplier: float = 2.5
@export var max_fall_speed: float = 500.0
@export var max_fast_fall_speed: float = 850.0

@export_group("Dash")
@export var dash_speed: float = 560.0
@export var dash_duration: float = 0.15
@export var dash_cooldown: float = 0.2
@export var max_dashes: int = 1
@export_range(0.0, 1.0) var dash_end_speed_multiplier: float = 0.55

@export_group("Dash Leap")
@export var dash_leap_horizontal_speed: float = 620.0
@export var dash_leap_vertical_speed: float = -380.0
@export var dash_leap_air_friction: float = 250.0
@export var high_speed_ground_friction: float = 400.0
@export var dash_jump_grace_time: float = 0.12

@export_group("Dash Wall Jump")
@export var max_wall_refreshes: int = 3
@export var wall_jump_horizontal_speed: float = 280.0
@export var wall_jump_vertical_speed: float = -420.0
@export var wall_jump_lockout_time: float = 0.12

@export_group("Ground Pound")
@export var ground_pound_stall_time: float = 0.15
@export var ground_pound_speed: float = 800.0
@export var ground_pound_landing_lag: float = 0.15
@export var ground_pound_boost_jump_velocity: float = -560.0
@export var boost_jump_window: float = 0.2
@export var min_mana_block_slam_tiles: float = 4.5

@export_group("Throw Trajectories")
@export var standard_throw_impulse: Vector2 = Vector2(300.0, -200.0)
@export var downward_throw_force: float = 850.0
@export var upward_throw_force: float = 450.0

var pickup_tween: Tween = null

var base_gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")
var input_dir: Vector2 = Vector2.ZERO
var coyote_timer: float = 0.0
var held_item: Node2D = null
var was_on_floor: bool = false
var is_dying: bool = false
var dash_momentum_timer: float = 0.0
var pre_landing_velocity_y: float = 0.0
var gp_start_y: float = 0.0
var facing_direction: float = 1.0


var is_dashing: bool = false
var dash_timer: float = 0.0
var dash_cooldown_timer: float = 0.0
var dashes_left: int = 1
var dash_direction: Vector2 = Vector2.ZERO

var wall_refreshes_remaining: int = 3
var lockout_timer: float = 0.0

enum GPState { NONE, STALL, SLAM, LANDING }
var gp_state: GPState = GPState.NONE
var gp_timer: float = 0.0
var boost_window_timer: float = 0.0

@onready var interaction_detector: Area2D = $InteractionArea2D
@onready var carry_point: Marker2D = $CarryPoint
@onready var animator: WorkerAnimator = get_node_or_null("WorkerAnimator")

func _ready() -> void:
	add_to_group("Worker")
	z_index = 5
	
func _physics_process(delta: float) -> void:
	if is_dying:
		return

	# 1. Reset counters when on floor
	if is_on_floor() and not is_dashing and gp_state == GPState.NONE:
		dashes_left = max_dashes
		wall_refreshes_remaining = max_wall_refreshes

	# 2. Timers
	if dash_cooldown_timer > 0.0:
		dash_cooldown_timer -= delta
	if lockout_timer > 0.0:
		lockout_timer -= delta
	if boost_window_timer > 0.0:
		boost_window_timer -= delta
	
	if dash_momentum_timer > 0.0:
		dash_momentum_timer -= delta

	# 3. Ground Pound
	if gp_state != GPState.NONE:
		process_ground_pound(delta)
		return

	# 4. Dashing Physics
	if is_dashing:
		dash_timer -= delta
		velocity = dash_direction * dash_speed
		move_and_slide()

		if is_on_wall():
			var wall_normal = get_wall_normal()
			if dash_direction.dot(wall_normal) < -0.2:
				for i in get_slide_collision_count():
					var col = get_slide_collision(i)
					var collider = col.get_collider()
					if collider is FurnacePlatform or (collider and collider.has_method("impact_from_dash")):
						collider.impact_from_dash(self, col.get_normal())

				# <--- REPLACED trigger_wall_dash_jump(wall_normal) HERE! --->
				if SkillStats.can_wall_jump:
					trigger_wall_dash_jump(wall_normal)
				else:
					end_dash()
					velocity.x = 0.0
				return

		# --- CHECK FOR CEILING (BOTTOM OF FURNACE) WHILE DASHING UP ---
		if is_on_ceiling():
			for i in get_slide_collision_count():
				var col = get_slide_collision(i)
				var collider = col.get_collider()
				if collider is FurnacePlatform or (collider and collider.has_method("impact_from_bottom")):
					collider.impact_from_bottom()
			end_dash()
			velocity.y = max(0.0, velocity.y)
			return

		if dash_timer <= 0.0:
			end_dash()
		return

	# 5. Standard Movement & Gravity
	handle_coyote_time(delta)
	apply_gravity(delta)
	apply_horizontal_movement(delta)
	pre_landing_velocity_y = velocity.y
	move_and_slide()

	# Landing detection
	if is_on_ceiling() and pre_landing_velocity_y <= -450.0:
		for i in get_slide_collision_count():
			var col = get_slide_collision(i)
			var collider = col.get_collider()
			if collider is FurnacePlatform or (collider and collider.has_method("impact_from_bottom")):
				collider.impact_from_bottom()
	var just_landed = is_on_floor() and not was_on_floor
	if just_landed and not is_dashing and gp_state == GPState.NONE:
		if pre_landing_velocity_y >= 480.0:
			for area in interaction_detector.get_overlapping_areas():
				var q = area.owner if area.owner is MiningQuarry else area.get_parent()
				if q is MiningQuarry:
					q.record_fall_impact()
		for i in get_slide_collision_count():
			var col = get_slide_collision(i)
			if col.get_collider() is CloudPlatform and col.get_normal().y < -0.7:
				col.get_collider().impact_from_landing()

	was_on_floor = is_on_floor()


func trigger_dash_leap() -> void:
	var leap_dir_x = sign(dash_direction.x) if dash_direction.x != 0 else facing_direction
	is_dashing = false
	coyote_timer = 0.0
	velocity.x = leap_dir_x * dash_leap_horizontal_speed
	velocity.y = dash_leap_vertical_speed


func dash(direction: Vector2 = Vector2.ZERO) -> void:
	if not SkillStats.can_dash: return
	if dashes_left <= 0 or dash_cooldown_timer > 0.0 or is_dashing or gp_state != GPState.NONE or is_dying:
		return

	if direction == Vector2.ZERO:
		direction = Vector2(facing_direction, 0.0)
	else:
		direction = direction.normalized()

	dash_direction = direction
	is_dashing = true
	dash_timer = dash_duration
	dash_cooldown_timer = dash_cooldown
	dashes_left -= 1
	
	dash_momentum_timer = dash_duration + dash_jump_grace_time
	
	if dash_direction.x != 0:
		facing_direction = sign(dash_direction.x)

func end_dash() -> void:
	is_dashing = false
	velocity = dash_direction * (dash_speed * dash_end_speed_multiplier)

func trigger_wall_dash_jump(wall_normal: Vector2) -> void:
	is_dashing = false
	velocity.x = wall_normal.x * wall_jump_horizontal_speed
	velocity.y = wall_jump_vertical_speed
	facing_direction = sign(wall_normal.x)
	lockout_timer = wall_jump_lockout_time

	if wall_refreshes_remaining > 0:
		wall_refreshes_remaining -= 1
		dashes_left = max_dashes
		dash_cooldown_timer = 0.0


func ground_pound() -> void:
	if not SkillStats.can_ground_pound: return 
	if is_on_floor() or gp_state != GPState.NONE or is_dying:
		return

	is_dashing = false
	gp_state = GPState.STALL
	gp_timer = ground_pound_stall_time
	velocity = Vector2.ZERO
	gp_start_y = global_position.y

func process_ground_pound(delta: float) -> void:
	match gp_state:
		GPState.STALL:
			velocity = Vector2.ZERO
			gp_timer -= delta
			if gp_timer <= 0.0:
				gp_state = GPState.SLAM

		GPState.SLAM:
			velocity.x = 0.0
			velocity.y = ground_pound_speed
			move_and_slide()
			
			if is_on_floor():
				gp_state = GPState.LANDING
				gp_timer = ground_pound_landing_lag
				boost_window_timer = boost_jump_window
				on_ground_pound_impact()
				
				for area in interaction_detector.get_overlapping_areas():
					var q = area.owner if area.owner is MiningQuarry else area.get_parent()
					if q is MiningQuarry:
						q.trigger_slam_build()
						break
				
				for i in get_slide_collision_count():
					var col = get_slide_collision(i)
					var collider = col.get_collider()
					if collider is CloudPlatform or (collider and collider.has_method("impact_from_ground_pound")):
						collider.impact_from_ground_pound()
						break
					elif collider is FurnacePlatform or (collider and collider.has_method("impact_from_ground_pound")):
						collider.impact_from_ground_pound()
						break
				
				var slam_distance_px = max(0.0, global_position.y - gp_start_y)
				var slam_tiles = slam_distance_px / 32.0
				
				for area in interaction_detector.get_overlapping_areas():
					var target = area.owner if area.owner else area
					if target is MaterialItem and target.is_mana_block():
						
						if target.is_held or (target.get_parent() and target.get_parent().name == "CarryPoint"):
							continue

						if slam_tiles >= min_mana_block_slam_tiles:
							print("[WORKER] Powerful slam! Height: %.1f tiles -> SHATTERING!" % slam_tiles)
							target.shatter_mana_block()
						else:
							print("[WORKER] Slam too low: %.1f / %.1f tiles" % [slam_tiles, min_mana_block_slam_tiles])
							if target.has_method("spawn_debug_popup"):
								target.spawn_debug_popup(slam_tiles, false)
						break

		GPState.LANDING:
			velocity.x = move_toward(velocity.x, 0.0, high_speed_ground_friction * delta)
			velocity.y = 350.0 
			gp_timer -= delta
			move_and_slide()
			if gp_timer <= 0.0:
				gp_state = GPState.NONE

func on_ground_pound_impact() -> void:
	dashes_left = max_dashes
	wall_refreshes_remaining = max_wall_refreshes

func trigger_boost_jump() -> void:
	gp_state = GPState.NONE
	gp_timer = 0.0
	boost_window_timer = 0.0
	coyote_timer = 0.0
	velocity.y = ground_pound_boost_jump_velocity

	for i in get_slide_collision_count():
		var col = get_slide_collision(i)
		var collider = col.get_collider()
		if collider is CloudPlatform:
			velocity.y += collider.get_conserved_jump_momentum()


func handle_coyote_time(delta: float) -> void:
	if is_on_floor():
		coyote_timer = coyote_time
	else:
		coyote_timer -= delta

func apply_gravity(delta: float) -> void:
	var current_gravity = base_gravity

	if velocity.y > 0 and input_dir.y > 0.5:
		current_gravity *= fast_fall_multiplier
	elif abs(velocity.y) < hang_threshold and not is_on_floor():
		current_gravity *= hang_gravity_multiplier
	elif velocity.y > 0:
		current_gravity *= fall_gravity_multiplier

	velocity.y += current_gravity * delta

	var max_fall = max_fast_fall_speed if (input_dir.y > 0.5 and velocity.y > 0) else max_fall_speed
	velocity.y = min(velocity.y, max_fall)

func apply_horizontal_movement(delta: float) -> void:
	if lockout_timer > 0.0:
		return

	if abs(velocity.x) > max_speed and sign(velocity.x) == sign(input_dir.x):
		var friction = high_speed_ground_friction if is_on_floor() else dash_leap_air_friction
		velocity.x = move_toward(velocity.x, sign(velocity.x) * max_speed, friction * delta)
		return

	var accel = ground_acceleration if is_on_floor() else air_acceleration
	var decel = ground_deceleration if is_on_floor() else air_deceleration
	
	if input_dir.x != 0:
		velocity.x = move_toward(velocity.x, input_dir.x * max_speed, accel * delta)
		facing_direction = sign(input_dir.x)
	else:
		velocity.x = move_toward(velocity.x, 0.0, decel * delta)

func set_input_dir(dir: Vector2) -> void:
	input_dir = dir

func jump() -> void:
	if not SkillStats.can_jump: return
	if is_dying:
		return

	if is_dashing or dash_momentum_timer > 0.0:
		dash_momentum_timer = 0.0
		trigger_dash_leap()
		return

	if boost_window_timer > 0.0 or gp_state == GPState.LANDING:
		trigger_boost_jump()
		return
		
	if gp_state != GPState.NONE:
		return

	if coyote_timer > 0.0:
		velocity.y = jump_velocity

		for i in get_slide_collision_count():
			var col = get_slide_collision(i)
			var collider = col.get_collider()
			if collider is CloudPlatform:
				velocity.y += collider.get_conserved_jump_momentum()

		coyote_timer = 0.0

func jump_cut() -> void:
	if velocity.y < 0:
		velocity.y *= jump_cut_multiplier

func attack() -> void:
	if is_dying:
		return

	if animator and animator.sprite and animator.sprite.sprite_frames.has_animation("attack"):
		animator.play_attack()
	else:
		execute_attack_hit()

func execute_attack_hit() -> void:
	if is_dying:
		return

	print("[WORKER] Attack Hit Frame Triggered!")
	
	var targets = interaction_detector.get_overlapping_areas() + interaction_detector.get_overlapping_bodies()
	
	for t in targets:
		var candidate = null
		if t.has_method("take_damage"):
			candidate = t
		elif t.get_parent() and t.get_parent().has_method("take_damage"):
			candidate = t.get_parent()
		elif t.owner and t.owner.has_method("take_damage"):
			candidate = t.owner

		if candidate and (candidate.is_in_group("Damageable") or t.is_in_group("Damageable")):
			if candidate.has_method("can_take_damage") and not candidate.can_take_damage():
				continue

			print("[WORKER SUCCESS] Hit damageable target: ", candidate.name)
			candidate.take_damage(1)
			break

func pick_up() -> void:
	if held_item != null or is_dying:
		return

	var overlapping_areas = interaction_detector.get_overlapping_areas()
	for area in overlapping_areas:
		var target = area.owner if area.owner else area
		if area.is_in_group("Pickable") or target.is_in_group("Pickable"):
			
			if target is MaterialItem and target.is_held:
				continue
			if target.get_parent() and target.get_parent().name == "CarryPoint":
				continue

			held_item = target
			
			if animator:
				animator.play_pick_up()

			if held_item is MaterialItem:
				held_item.is_held = true
				held_item.is_grounded = true
				held_item.set_physics_process(false)

			var original_global_pos = held_item.global_position
			held_item.reparent(carry_point)
			held_item.global_position = original_global_pos

			var target_local_pos = Vector2.ZERO
			if held_item is MaterialItem:
				target_local_pos = Vector2(0.0, -held_item.get_visual_half_height())

			if pickup_tween and pickup_tween.is_valid():
				pickup_tween.kill()
			pickup_tween = create_tween()
			pickup_tween.tween_property(held_item, "position", target_local_pos, 0.14)\
				.set_trans(Tween.TRANS_QUAD)\
				.set_ease(Tween.EASE_OUT)
			break

func throw_item(aim_dir: Vector2 = Vector2.ZERO) -> void:
	if held_item == null:
		return
	if pickup_tween and pickup_tween.is_valid():
		pickup_tween.kill()
	if animator:
		animator.play_throw()
	
	var item = held_item
	held_item = null

	var world = get_parent()
	if world:
		item.reparent(world)
	else:
		item.reparent(get_tree().current_scene)

	var throw_vector = Vector2.ZERO

	if aim_dir.y > 0.5:
		if aim_dir.x != 0.0:
			throw_vector = Vector2(sign(aim_dir.x) * 260.0, downward_throw_force)
		else:
			throw_vector = Vector2(0.0, downward_throw_force)

	elif aim_dir.y < -0.5:
		if aim_dir.x != 0.0:
			throw_vector = Vector2(sign(aim_dir.x) * 200.0, -upward_throw_force)
		else:
			throw_vector = Vector2(0.0, -upward_throw_force)

	else:
		var dir_x = sign(aim_dir.x) if aim_dir.x != 0.0 else facing_direction
		throw_vector = Vector2(dir_x * standard_throw_impulse.x, standard_throw_impulse.y)

	print("[WORKER DEBUG] Thrown item name: '%s' | Class: '%s' | Is MaterialItem? %s" % [item.name, item.get_class(), item is MaterialItem])

	if item is MaterialItem:
		item.launch(throw_vector)
	elif item is RigidBody2D:
		item.freeze = false
		item.apply_central_impulse(throw_vector)

func die() -> void:
	if is_dying:
		return
	is_dying = true

	if held_item != null:
		drop_held_item_on_death()

	velocity = Vector2.ZERO
	set_physics_process(false)

	if animator:
		await animator.play_death()
	
	died.emit()
	queue_free()

func drop_held_item_on_death() -> void:
	if pickup_tween and pickup_tween.is_valid():
		pickup_tween.kill()
	var item = held_item
	held_item = null

	var world = get_parent()
	if world:
		item.reparent(world)
	else:
		item.reparent(get_tree().current_scene)


	var forward_toss = Vector2(facing_direction * 220.0, -180.0)
	print("[WORKER] Worker died! Tossing carried item forward: ", forward_toss)

	if item is MaterialItem:
		item.launch(forward_toss)
	elif item is RigidBody2D:
		item.freeze = false
		item.apply_central_impulse(forward_toss)

func apply_blast_impulse(blast_origin: Vector2, force: float) -> void:
	var push_dir = (global_position - blast_origin).normalized()
	if push_dir == Vector2.ZERO:
		push_dir = Vector2(facing_direction, -1.0).normalized()


	if gp_state == GPState.SLAM or gp_state == GPState.LANDING:
		var dir_x = sign(push_dir.x) if push_dir.x != 0.0 else facing_direction
		velocity.x = dir_x * force
		lockout_timer = 0.18 # Prevent input from cancelling the slide
		print(name, ": Blast absorbed in Ground Slam! Sliding horizontally: ", velocity.x)
		return

	is_dashing = false
	velocity.x = push_dir.x * force
	velocity.y = min(-260.0, push_dir.y * force)
	lockout_timer = 0.18
	print(name, ": Full blast launch applied! Velocity: ", velocity)
