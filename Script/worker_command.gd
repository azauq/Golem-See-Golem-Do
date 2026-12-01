class_name WorkerCommand
extends Resource

enum Type {
	MOVE,       
	JUMP,       
	JUMP_CUT,   
	DASH,       
	GROUND_POUND, 
	ATTACK,     
	PICK_UP,    
	THROW       
}

@export var timestamp: float = 0.0
@export var type: Type
@export var payload: Variant = null

func _init(p_time: float = 0.0, p_type: Type = Type.MOVE, p_payload: Variant = null) -> void:
	timestamp = p_time
	type = p_type
	payload = p_payload
