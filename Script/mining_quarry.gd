class_name MiningQuarry
extends Node2D

@export_group("Construction Requirements")
@export var required_slams_to_build: int = 3
@export var required_falls_to_build: int = 5
@export var max_hp: int = 4
@export var mana_block_scene: PackedScene

@export_group("Visuals")
@export var land_sign_visual: Node2D
@export var mine_visual: Node2D
@export var mine_visual_height: float = 64.0

@export_group("Collisions")
@export var build_area: Area2D
@export var mine_hitbox: Area2D

var is_built: bool = false
var slam_impact_count: int = 0
var fall_impact_count: int = 0
var current_hp: int = 4
var slam_cooldown: float = 0.0
var mine_rest_pos: Vector2 = Vector2.ZERO

func _ready() -> void:
	current_hp = max_hp
	is_built = false
	add_to_group("Damageable")

	if land_sign_visual:
		land_sign_visual.visible = true
	if mine_visual:
		mine_rest_pos = mine_visual.position
		mine_visual.visible = false
		mine_visual.scale = Vector2(1.0, 0.01)

	if build_area:
		build_area.monitoring = true
		build_area.set_collision_mask_value(1, true)
		build_area.set_collision_mask_value(2, true)
		build_area.body_entered.connect(_on_slam_detected)

	if mine_hitbox:
		mine_hitbox.add_to_group("Damageable")
		mine_hitbox.monitoring = true
		mine_hitbox.monitorable = true

func _physics_process(delta: float) -> void:
	if slam_cooldown > 0.0:
		slam_cooldown -= delta

func _on_slam_detected(body: Node2D) -> void:
	if is_built or not body is Worker:
		return
	if body.gp_state == Worker.GPState.SLAM or body.gp_state == Worker.GPState.LANDING:
		trigger_slam_build()


func trigger_slam_build() -> void:
	if is_built or slam_cooldown > 0.0:
		return
	slam_cooldown = 0.35

	slam_impact_count += 1
	print("[QUARRY] Ground Slam: %d / %d" % [slam_impact_count, get_required_slams()]) 
	update_progressive_growth()	

func record_fall_impact() -> void:
	if is_built:
		return
	fall_impact_count += 1
	print("[QUARRY] High Fall: %d / %d" % [fall_impact_count, get_required_falls()])
	update_progressive_growth()

func update_progressive_growth() -> void:
	var slam_ratio = float(slam_impact_count) / float(get_required_slams())
	var fall_ratio = float(fall_impact_count) / float(get_required_falls())
	var progress = clamp(max(slam_ratio, fall_ratio), 0.0, 1.0)

	if land_sign_visual and progress < 1.0:
		var tw = create_tween()
		tw.tween_property(land_sign_visual, "scale", Vector2(1.25, 0.75), 0.05)
		tw.tween_property(land_sign_visual, "scale", Vector2.ONE, 0.08)

	if mine_visual and progress > 0.0:
		if not mine_visual.visible:
			mine_visual.visible = true
			mine_visual.position = mine_rest_pos + Vector2(0, mine_visual_height * 0.5)
			mine_visual.scale = Vector2(1.0, 0.05)
			if mine_visual is AnimatedSprite2D and mine_visual.sprite_frames and mine_visual.sprite_frames.has_animation("idle"):
				mine_visual.play("idle")

		var bottom_y = mine_rest_pos.y + (mine_visual_height * 0.5)
		var target_y = bottom_y - (mine_visual_height * 0.5 * progress)

		var grow_tw = mine_visual.create_tween().set_parallel(true)
		grow_tw.tween_property(mine_visual, "scale:y", progress, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		grow_tw.tween_property(mine_visual, "position:y", target_y, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	if progress >= 1.0:
		complete_construction()

func complete_construction() -> void:
	is_built = true
	print("Mining Quarry: 100% BUILT! Active for mining!")

	if land_sign_visual:
		land_sign_visual.visible = false

	if build_area:
		build_area.set_deferred("monitoring", false)
	if mine_hitbox:
		mine_hitbox.set_deferred("monitoring", true)
		mine_hitbox.set_deferred("monitorable", true)


func take_damage(amount: int = 1) -> void:
	if not is_built:
		return

	current_hp -= amount
	print("Quarry mined! HP: ", current_hp)

	if mine_visual:
		var tween = create_tween()
		tween.tween_property(mine_visual, "scale", Vector2(1.08, 0.92), 0.05)
		tween.tween_property(mine_visual, "scale", Vector2.ONE, 0.08)

	if current_hp <= 0:
		spawn_mana_block()
		collapse_mine()

func spawn_mana_block() -> void:
	print("Quarry produced MANA BLOCK!")
	if mana_block_scene:
		var block = mana_block_scene.instantiate() as Node2D
		block.global_position = Vector2(global_position.x, global_position.y - 24.0)
		get_parent().add_child(block)

		if block is MaterialItem:
			block.set_material_id(MaterialDB.Id.MANA_BLOCK)
			block.is_grounded = false
			block.velocity = Vector2.ZERO
			block.set_physics_process(true)

func collapse_mine() -> void:
	print("Quarry depleted! Collapsing back into Land Sign...")
	is_built = false
	current_hp = max_hp
	slam_impact_count = 0
	fall_impact_count = 0

	if mine_visual:
		var bottom_y = mine_rest_pos.y + (mine_visual_height * 0.5)
		var tw = mine_visual.create_tween().set_parallel(true)
		tw.tween_property(mine_visual, "scale:y", 0.05, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(mine_visual, "position:y", bottom_y, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		await tw.finished
		mine_visual.visible = false
		mine_visual.scale = Vector2.ONE
		mine_visual.position = mine_rest_pos

	if land_sign_visual:
		land_sign_visual.visible = true
		land_sign_visual.scale = Vector2(0.1, 0.1)
		var pop_tw = create_tween()
		pop_tw.tween_property(land_sign_visual, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	if build_area:
		build_area.set_deferred("monitoring", true)
	if mine_hitbox:
		mine_hitbox.set_deferred("monitoring", false)
		mine_hitbox.set_deferred("monitorable", false)

func can_take_damage() -> bool:
	return is_built


func get_required_slams() -> int:
	return max(1, required_slams_to_build - SkillStats.quarry_duration_reduction)

func get_required_falls() -> int:
	return max(1, required_falls_to_build - SkillStats.quarry_duration_reduction)
