extends RefCounted
class_name ItemDef

var id := ""
var display_name := ""
var category := "misc"
var width := 1
var height := 1
var weight := 0.0
var max_stack := 1
var color := Color(0.7, 0.7, 0.7)
var icon_id := "" # IconRegistry id; empty → fallback / item.<id> convention
var equip_slot := "" # tool, melee, firearm, ""
var tool_type := "" # axe, pickaxe, ""
var damage := 0.0
var attack_cooldown := 0.4
var range_m := 1.6
var ammo_def := ""
var magazine_size := 0


func footprint(rotated: bool) -> Vector2i:
	if rotated:
		return Vector2i(height, width)
	return Vector2i(width, height)


func to_dict() -> Dictionary:
	return {
		"id": id,
		"display_name": display_name,
		"category": category,
		"width": width,
		"height": height,
		"weight": weight,
		"max_stack": max_stack,
		"color": [color.r, color.g, color.b, color.a],
		"icon_id": icon_id,
		"equip_slot": equip_slot,
		"tool_type": tool_type,
		"damage": damage,
		"attack_cooldown": attack_cooldown,
		"range_m": range_m,
		"ammo_def": ammo_def,
		"magazine_size": magazine_size,
	}


static func from_dict(data: Dictionary) -> ItemDef:
	var def := ItemDef.new()
	def.id = str(data.get("id", ""))
	def.display_name = str(data.get("display_name", def.id))
	def.category = str(data.get("category", "misc"))
	def.width = clampi(int(data.get("width", 1)), 1, 5)
	def.height = clampi(int(data.get("height", 1)), 1, 5)
	def.weight = maxf(0.0, float(data.get("weight", 0.0)))
	def.max_stack = maxi(1, int(data.get("max_stack", 1)))
	var rgba: Variant = data.get("color", [0.7, 0.7, 0.7, 1.0])
	if rgba is Array and rgba.size() >= 3:
		def.color = Color(float(rgba[0]), float(rgba[1]), float(rgba[2]), float(rgba[3]) if rgba.size() > 3 else 1.0)
	def.icon_id = str(data.get("icon_id", ""))
	def.equip_slot = str(data.get("equip_slot", ""))
	def.tool_type = str(data.get("tool_type", ""))
	def.damage = maxf(0.0, float(data.get("damage", 0.0)))
	def.attack_cooldown = maxf(0.05, float(data.get("attack_cooldown", 0.4)))
	def.range_m = maxf(0.5, float(data.get("range_m", 1.6)))
	def.ammo_def = str(data.get("ammo_def", ""))
	def.magazine_size = maxi(0, int(data.get("magazine_size", 0)))
	return def
