class_name BuildableData
extends Resource

enum Type {
	GROUND,
	PLATFORM,
	BUILDING
}

@export var name: String = "Building"
@export_multiline var description: String = ""
@export var type: Type = Type.GROUND
@export var footprint: Vector2i = Vector2i(1, 1)
@export var scene: PackedScene
@export var icon: Texture2D
