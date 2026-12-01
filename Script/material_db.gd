class_name MaterialDB
extends RefCounted

enum Id {
	WOOD = 0,
	ENHANCED_WOOD = 1,
	CHARCOAL = 2,
	MANA_BLOCK = 3,
	MANA_STONE = 4,
	GODDESS_TEARS = 5,
	DIVINE_METAL = 6,
	CAKE = 7
}

static func get_display_name(id: int) -> String:
	match id:
		Id.WOOD: return "Wood"
		Id.ENHANCED_WOOD: return "Enhanced Wood"
		Id.CHARCOAL: return "Charcoal"
		Id.MANA_BLOCK: return "Mana Block"
		Id.MANA_STONE: return "Mana Stone"
		Id.GODDESS_TEARS: return "Sacred Slime"
		Id.DIVINE_METAL: return "Mythical Metal"
		Id.CAKE: return "Philosopher Stone"
	return "Material #%d" % id

static func get_fallback_color(id: int) -> Color:
	match id:
		Id.WOOD: return Color(0.7, 0.45, 0.2)
		Id.ENHANCED_WOOD: return Color(0.2, 0.9, 1.0)
		Id.CHARCOAL: return Color(0.15, 0.15, 0.15)
		Id.MANA_BLOCK: return Color(0.4, 0.2, 0.9)
		Id.MANA_STONE: return Color(0.6, 0.4, 1.0)
		Id.GODDESS_TEARS: return Color(0.2, 0.6, 1.0)
		Id.DIVINE_METAL: return Color(1.0, 0.85, 0.2)
		Id.CAKE: return Color(1.0, 0.5, 0.7)
	return Color.WHITE
