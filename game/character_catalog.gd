extends RefCounted

## Playable Kenney bodies and skins copied into art/ for Godot import.

const MODELS := {
	"medium": "res://art/characters/character-medium.glb",
	"small": "res://art/characters/character-small.glb",
	"large": "res://art/characters/character-large.glb",
	"feminine": "res://art/characters/character-feminine.glb",
}

const MODEL_LABELS := {
	"medium": "Medium",
	"small": "Small",
	"large": "Large",
	"feminine": "Feminine",
}

const SKINS := {
	"adventurer": "res://art/skins/adventurer.png",
	"skater": "res://art/skins/skater-masculine.png",
	"skater_f": "res://art/skins/skater-feminine.png",
	"criminal": "res://art/skins/criminal-masculine.png",
	"cyborg": "res://art/skins/cyborg-feminine.png",
	"survivor": "res://art/skins/survivor-male.png",
	"survivor_f": "res://art/skins/survivor-female.png",
	"zombie": "res://art/skins/zombie-masculine.png",
	"zombie_f": "res://art/skins/zombie-feminine.png",
	"zombie_a": "res://art/skins/zombie-a.png",
	"zombie_c": "res://art/skins/zombie-c.png",
}

const SKIN_LABELS := {
	"adventurer": "Adventurer",
	"skater": "Skater",
	"skater_f": "Skater Feminine",
	"criminal": "Criminal",
	"cyborg": "Cyborg",
	"survivor": "Survivor",
	"survivor_f": "Survivor Feminine",
}

const PLAYER_SKINS: Array[String] = [
	"adventurer", "skater", "skater_f", "criminal", "cyborg", "survivor", "survivor_f"
]


static func model_ids() -> Array[String]:
	return ["medium", "small", "large", "feminine"]


static func sanitize_model(model_id: String) -> String:
	return model_id if MODELS.has(model_id) else "medium"


static func sanitize_skin(skin_id: String) -> String:
	return skin_id if SKINS.has(skin_id) else "adventurer"


static func model_path(model_id: String) -> String:
	return str(MODELS[sanitize_model(model_id)])


static func skin_path(skin_id: String) -> String:
	return str(SKINS[sanitize_skin(skin_id)])


static func default_skin_for_peer(peer_id: int) -> String:
	return PLAYER_SKINS[absi(peer_id) % PLAYER_SKINS.size()]
