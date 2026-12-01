class_name HarvestTree
extends Area2D

@export var max_hp: int = 3
@export var wood_scene: PackedScene

var current_hp: int = 3

func _ready() -> void:
	add_to_group("Damageable")
	current_hp = max(1, max_hp - SkillStats.tree_hp_reduction)

func take_damage(amount: int = 1) -> void:
	current_hp -= amount
	print("Tree punched! HP left: ", current_hp)
	
	$Sprite2D.modulate = Color(1.5, 1.5, 1.5)
	await get_tree().create_timer(0.08).timeout
	$Sprite2D.modulate = Color.WHITE

	if current_hp <= 0:
		harvest()

func harvest() -> void:
	print("Tree chopped down! Wood produced.")
	if wood_scene:
		var wood = wood_scene.instantiate() as Node2D
		wood.global_position = Vector2(global_position.x, global_position.y)
		get_parent().add_child(wood)
		
		if wood is MaterialItem:
			wood.set_material_id(MaterialDB.Id.WOOD)
			wood.is_grounded = false
			wood.velocity = Vector2.ZERO 
			wood.set_physics_process(true)
			
	queue_free()
