extends RefCounted
class_name ResourceDef

var id := ""
var display_name := ""
var category := "material"
var max_durability := 100.0
var required_tool := "" # axe, pickaxe, or ""
var yield_def_id := ""
var yield_min := 1
var yield_max := 2
var hit_damage := 20.0
var respawn_sec := 45.0
var xp_reward := 5
var color := Color(0.4, 0.6, 0.3)
var loot_table_id := ""


func to_dict() -> Dictionary:
	return {
		"id": id,
		"display_name": display_name,
		"category": category,
		"max_durability": max_durability,
		"required_tool": required_tool,
		"yield_def_id": yield_def_id,
		"yield_min": yield_min,
		"yield_max": yield_max,
		"hit_damage": hit_damage,
		"respawn_sec": respawn_sec,
		"xp_reward": xp_reward,
		"color": [color.r, color.g, color.b, color.a],
		"loot_table_id": loot_table_id,
	}


static func from_dict(data: Dictionary) -> ResourceDef:
	var def := ResourceDef.new()
	def.id = str(data.get("id", ""))
	def.display_name = str(data.get("display_name", def.id))
	def.category = str(data.get("category", "material"))
	def.max_durability = maxf(1.0, float(data.get("max_durability", 100.0)))
	def.required_tool = str(data.get("required_tool", ""))
	def.yield_def_id = str(data.get("yield_def_id", ""))
	def.yield_min = maxi(1, int(data.get("yield_min", 1)))
	def.yield_max = maxi(def.yield_min, int(data.get("yield_max", def.yield_min)))
	def.hit_damage = maxf(1.0, float(data.get("hit_damage", 20.0)))
	def.respawn_sec = maxf(1.0, float(data.get("respawn_sec", 45.0)))
	def.xp_reward = maxi(0, int(data.get("xp_reward", 5)))
	var rgba: Variant = data.get("color", [0.4, 0.6, 0.3, 1.0])
	if rgba is Array and rgba.size() >= 3:
		def.color = Color(float(rgba[0]), float(rgba[1]), float(rgba[2]), float(rgba[3]) if rgba.size() > 3 else 1.0)
	def.loot_table_id = str(data.get("loot_table_id", ""))
	return def
