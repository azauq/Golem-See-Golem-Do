class_name SkillStats
extends RefCounted

static var can_jump: bool = false
static var can_dash: bool = false
static var can_wall_jump: bool = false
static var can_ground_pound: bool = false

static var design_time_bonus: float = 0.0
static var material_store_bonus: int = 0        
static var tree_rain_reduction: float = 0.0     
static var quarry_duration_reduction: int = 0   
static var mana_block_height_reduction: float = 0.0 
static var tree_hp_reduction: int = 0           


static var wood_fire_reduction: float = 0.0
static var wood_lightning_reduction: float = 0.0
static var mana_rain_reduction: float = 0.0
static var mana_lightning_reduction: float = 0.0
static var mana_fire_reduction: float = 0.0


static var rain_duration_bonus: float = 0.0
static var lightning_duration_bonus: float = 0.0
static var fire_duration_bonus: float = 0.0

static func reset_all() -> void:
	can_jump = false
	can_dash = false
	can_wall_jump = false
	can_ground_pound = false
	design_time_bonus = 0.0
	material_store_bonus = 0
	tree_rain_reduction = 0.0
	quarry_duration_reduction = 0
	mana_block_height_reduction = 0.0
	tree_hp_reduction = 0
	wood_fire_reduction = 0.0
	wood_lightning_reduction = 0.0
	mana_rain_reduction = 0.0
	mana_lightning_reduction = 0.0
	mana_fire_reduction = 0.0
	rain_duration_bonus = 0.0
	lightning_duration_bonus = 0.0
	fire_duration_bonus = 0.0
