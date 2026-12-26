extends RefCounted

## Quaternius Universal Base Characters used by normal gameplay.
## Kenney bodies remain on disk only as development backups.

const MODELS := {
	"regular_male": "res://assets/quaternius_runtime/bodies/Regular_Male_FullBody.gltf",
	"regular_female": "res://assets/quaternius_runtime/bodies/Regular_Female_FullBody.gltf",
	"superhero_male": "res://assets/quaternius_runtime/bodies/Superhero_Male_FullBody.gltf",
	"superhero_female": "res://assets/quaternius_runtime/bodies/Superhero_Female_FullBody.gltf",
	"teen_male": "res://assets/quaternius_runtime/bodies/Teen_Male_FullBody.gltf",
	"teen_female": "res://assets/quaternius_runtime/bodies/Teen_Female_FullBody.gltf",
}

const MODEL_LABELS := {
	"regular_male": "Regular Male",
	"regular_female": "Regular Female",
	"superhero_male": "Superhero Male",
	"superhero_female": "Superhero Female",
	"teen_male": "Teen Male",
	"teen_female": "Teen Female",
}

const LEGACY_MODELS := {
	"medium": "regular_male",
	"small": "teen_male",
	"large": "superhero_male",
	"feminine": "regular_female",
}

## "dark" and "light" are the names of the two body textures. They show the same tan skin and differ only in the
## color of the underwear, so the tone itself comes from TINTS. Old characters keep the skin they had: "dark".
const TONES := {
	"porcelain": "Porcelain",
	"light": "Light",
	"dark": "Tan",
	"olive": "Olive",
	"brown": "Brown",
	"umber": "Umber",
	"ebony": "Ebony",
	"ashen": "Ashen",
	"cobalt": "Cobalt",
}

## Multiplied with the tan body texture. Above 1 makes the skin lighter than the texture is.
const TINTS := {
	"porcelain": Color(1.24, 1.42, 1.62),
	"light": Color(1.13, 1.22, 1.30),
	"dark": Color(1.0, 1.0, 1.0),
	"olive": Color(0.86, 0.92, 0.88),
	"brown": Color(0.72, 0.68, 0.66),
	"umber": Color(0.54, 0.49, 0.48),
	"ebony": Color(0.37, 0.34, 0.36),
	"ashen": Color(0.82, 1.12, 1.45),
	"cobalt": Color(0.42, 0.86, 1.65),
}

const TONE_TEXTURES := {
	"regular_male": {"dark": "T_Regular_Male_Dark_BaseColor.png", "light": "T_Regular_Male_Light_BaseColor.png"},
	"regular_female": {"dark": "T_Regular_Female_Dark_BaseColor.png", "light": "T_Regular_Female_Light_BaseColor.png"},
	"superhero_male": {"dark": "T_Superhero_Male_Dark.png", "light": "T_Superhero_Male_Ligh.png"},
	"superhero_female": {"dark": "T_Superhero_Female_Dark_BaseColor.png", "light": "T_Superhero_Female_Light_BaseColor.png"},
	"teen_male": {"dark": "T_Teen_Male_Dark_BaseColor.png", "light": "T_Teen_Male_Light_BaseColor.png"},
	"teen_female": {"dark": "T_Teen_Female_Dark_BaseColor.png", "light": "T_Teen_Female_Light_BaseColor.png"},
}

const HAIR := {
	"none": "",
	"male_simple_parted": "res://assets/quaternius_runtime/hair/Male/Hair_SimpleParted.gltf",
	"male_buzzed": "res://assets/quaternius_runtime/hair/Male/Hair_Buzzed.gltf",
	"male_slick_back": "res://assets/quaternius_runtime/hair/Male/Hair_SlickBack.gltf",
	"male_mohawk": "res://assets/quaternius_runtime/hair/Male/Hair_Mohawk.gltf",
	"male_dreads": "res://assets/quaternius_runtime/hair/Male/Hair_Dreads.gltf",
	"male_ponytail": "res://assets/quaternius_runtime/hair/Male/Hair_Ponytail.gltf",
	"male_balding": "res://assets/quaternius_runtime/hair/Male/Hair_Balding.gltf",
	"female_bob": "res://assets/quaternius_runtime/hair/Female/Hair_Bob.gltf",
	"female_buns": "res://assets/quaternius_runtime/hair/Female/Hair_Buns.gltf",
	"female_long": "res://assets/quaternius_runtime/hair/Female/Hair_Long.gltf",
	"female_ponytail": "res://assets/quaternius_runtime/hair/Female/Hair_Ponytail_2.gltf",
	"female_buzzed": "res://assets/quaternius_runtime/hair/Female/Hair_BuzzedFemale.gltf",
	"female_dreads": "res://assets/quaternius_runtime/hair/Female/Hair_LongDreads.gltf",
	"teen_male_simple_parted": "res://assets/quaternius_runtime/hair/Male/Hair_SimpleParted_Teen.gltf",
	"teen_male_buzzed": "res://assets/quaternius_runtime/hair/Male/Hair_Buzzed_Teen.gltf",
	"teen_female_bob": "res://assets/quaternius_runtime/hair/Female/Hair_Bob_Teen.gltf",
	"teen_female_long": "res://assets/quaternius_runtime/hair/Female/Hair_Long_Teen.gltf",
}

## The textures are grey. These colors are laid over them.
const HAIR_COLORS := {
	"black": Color(0.085, 0.08, 0.085), "dark_brown": Color(0.2, 0.125, 0.08), "brown": Color(0.36, 0.22, 0.13), "auburn": Color(0.42, 0.15, 0.08),
	"ginger": Color(0.72, 0.3, 0.1), "blond": Color(0.86, 0.64, 0.34), "platinum": Color(0.97, 0.9, 0.74), "silver": Color(1.0, 1.0, 1.0),
	"teal": Color(0.06, 0.46, 0.5), "violet": Color(0.36, 0.15, 0.58),
}
const DEFAULT_HAIR_COLOR := "dark_brown"

const HAIR_LABELS := {
	"none": "None",
	"male_simple_parted": "Simple Parted",
	"male_buzzed": "Buzzed",
	"male_slick_back": "Slick Back",
	"male_mohawk": "Mohawk",
	"male_dreads": "Dreads",
	"male_ponytail": "Ponytail",
	"male_balding": "Balding",
	"female_bob": "Bob",
	"female_buns": "Buns",
	"female_long": "Long",
	"female_ponytail": "Ponytail",
	"female_buzzed": "Buzzed",
	"female_dreads": "Long Dreads",
	"teen_male_simple_parted": "Simple Parted",
	"teen_male_buzzed": "Buzzed",
	"teen_female_bob": "Bob",
	"teen_female_long": "Long",
}

const UAL1_PATH := "res://assets/quaternius_runtime/ual1/UAL1.glb"
const UAL2_PATH := "res://assets/quaternius_runtime/ual2/UAL2.glb"
const BODY_TEXTURE_DIR := "res://assets/quaternius_runtime/bodies/"


static func model_ids() -> Array[String]:
	return ["regular_male", "regular_female", "superhero_male", "superhero_female", "teen_male", "teen_female"]


static func sanitize_model(model_id: String) -> String:
	if MODELS.has(model_id):
		return model_id
	if LEGACY_MODELS.has(model_id):
		return str(LEGACY_MODELS[model_id])
	return "regular_male"


static func sanitize_tone(tone_id: String) -> String:
	return tone_id if TONES.has(tone_id) else "dark"


static func sanitize_skin(skin_id: String) -> String:
	return sanitize_tone(skin_id)


static func hair_ids_for(model_id: String) -> Array[String]:
	var id := sanitize_model(model_id)
	var ids: Array[String] = ["none"]
	if id.begins_with("teen_male"):
		ids.append_array(["teen_male_simple_parted", "teen_male_buzzed"])
	elif id.begins_with("teen_female"):
		ids.append_array(["teen_female_bob", "teen_female_long"])
	elif id.ends_with("female"):
		ids.append_array(["female_bob", "female_buns", "female_long", "female_ponytail", "female_buzzed", "female_dreads"])
	else:
		ids.append_array(["male_simple_parted", "male_buzzed", "male_slick_back", "male_mohawk", "male_dreads", "male_ponytail", "male_balding"])
	return ids


static func sanitize_hair(model_id: String, hair_id: String) -> String:
	var style := hair_style(hair_id)
	if not style in hair_ids_for(model_id):
		style = "none"
	var color := hair_color_id(hair_id)
	return style + ":" + color if HAIR_COLORS.has(color) else style


## A hair id is a style, and after a colon its color: female_bob:auburn.
static func hair_style(hair_id: String) -> String:
	return hair_id.get_slice(":", 0)


static func hair_color_id(hair_id: String) -> String:
	return hair_id.get_slice(":", 1) if ":" in hair_id else ""


static func hair_color(hair_id: String) -> Color:
	return HAIR_COLORS.get(hair_color_id(hair_id), HAIR_COLORS[DEFAULT_HAIR_COLOR])


static func model_path(model_id: String) -> String:
	return str(MODELS[sanitize_model(model_id)])


static func tone_texture_path(model_id: String, tone_id: String) -> String:
	var model := sanitize_model(model_id)
	var texture := "light" if sanitize_tone(tone_id) in ["porcelain", "light"] else "dark"
	return BODY_TEXTURE_DIR + str(TONE_TEXTURES[model][texture])


static func tone_tint(tone_id: String) -> Color:
	return TINTS[sanitize_tone(tone_id)]


static func skin_path(skin_id: String) -> String:
	return tone_texture_path("regular_male", skin_id)


static func hair_path(hair_id: String) -> String:
	return str(HAIR.get(hair_style(hair_id), ""))


static func default_skin_for_peer(peer_id: int) -> String:
	return "light" if absi(peer_id) % 2 == 0 else "dark"


static func default_hair_for_model(model_id: String) -> String:
	var ids := hair_ids_for(model_id)
	return ids[1] if ids.size() > 1 else "none"
