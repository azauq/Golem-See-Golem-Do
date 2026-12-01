class_name SkillNodeData
extends Resource

enum EffectType {
	NONE,
	UNLOCK_BUILDING,
	UNLOCK_JUMP,
	UNLOCK_DASH,
	UNLOCK_WALL_JUMP,
	UNLOCK_GROUND_POUND,
	DESIGN_TIME_INCREASE,
	MATERIAL_STORE_INCREASE,
	TREE_DURATION_DECREASE,
	QUARRY_DURATION_DECREASE,
	MANA_BLOCK_HEIGHT_DECREASE,
	TREE_HP_DECREASE,
	WOOD_FIRE_TIME_DECREASE,
	WOOD_LIGHTNING_TIME_DECREASE,
	MANA_RAIN_TIME_DECREASE,
	MANA_LIGHTNING_TIME_DECREASE,
	MANA_FIRE_TIME_DECREASE,
	RAIN_DURATION_INCREASE,
	LIGHTNING_DURATION_INCREASE,
	FIRE_DURATION_INCREASE
}

@export var id: String = "skill_id"
@export var title: String = "Skill Name"
@export_multiline var description: String = "Describe what this skill does."
@export var icon: Texture2D

@export_group("Upgrade Levels")
@export_range(1, 99) var max_level: int = 1
@export var cost_multiplier_per_level: float = 1.0

@export_group("Tree Connections")
@export var prerequisites: Array[SkillNodeData] = []

@export_group("Costs (Supports Multiple Resources)")
@export var costs: Array[ResourceCost] = []

@export_group("Effect & Reward")
@export var effect_type: EffectType = EffectType.NONE
@export var effect_amount: float = 1.0
@export var unlocked_buildable: BuildableData

func get_cost_amount(base_amount: int, current_level: int) -> int:
	return int(round(float(base_amount) * pow(cost_multiplier_per_level, current_level)))
