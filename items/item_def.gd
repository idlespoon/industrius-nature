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
	}


static func from_dict(data: Dictionary) -> ItemDef:
	var def := ItemDef.new()
	def.id = str(data.get("id", ""))
	def.display_name = str(data.get("display_name", def.id))
	def.category = str(data.get("category", "misc"))
	def.width = maxi(1, int(data.get("width", 1)))
	def.height = maxi(1, int(data.get("height", 1)))
	def.weight = maxf(0.0, float(data.get("weight", 0.0)))
	def.max_stack = maxi(1, int(data.get("max_stack", 1)))
	var rgba: Variant = data.get("color", [0.7, 0.7, 0.7, 1.0])
	if rgba is Array and rgba.size() >= 3:
		def.color = Color(float(rgba[0]), float(rgba[1]), float(rgba[2]), float(rgba[3]) if rgba.size() > 3 else 1.0)
	return def
