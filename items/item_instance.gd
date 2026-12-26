extends RefCounted
class_name ItemInstance

const Variety = preload("res://items/variety.gd")

var uid := ""
var def_id := ""
var quantity := 1
var rotated := false
## Quality, bonuses and upgrades of this one item. See game/combat/quality.gd. Empty for ordinary items.
var traits := {}


func footprint(catalog: Object) -> Vector2i:
	var def: ItemDef = catalog.get_def(def_id)
	if def == null:
		return Vector2i(1, 1)
	return def.footprint(rotated)


func stack_room(catalog: Object) -> int:
	var def: ItemDef = catalog.get_def(def_id)
	if def == null:
		return 0
	return maxi(0, def.max_stack - quantity)


func unit_weight(catalog: Object) -> float:
	var def: ItemDef = catalog.get_def(def_id)
	if def == null:
		return 0.0
	return def.weight


func total_weight(catalog: Object) -> float:
	return unit_weight(catalog) * float(quantity)


func to_dict() -> Dictionary:
	var out := {
		"uid": uid,
		"def_id": def_id,
		"quantity": quantity,
		"rotated": rotated,
	}
	if not traits.is_empty():
		out["traits"] = traits.duplicate(true)
	return out


static func from_dict(data: Dictionary) -> ItemInstance:
	var item := ItemInstance.new()
	item.uid = str(data.get("uid", ""))
	item.def_id = Variety.safe(str(data.get("def_id", "")))
	item.quantity = maxi(1, int(data.get("quantity", 1)))
	item.rotated = bool(data.get("rotated", false))
	if data.get("traits") is Dictionary:
		item.traits = (data.traits as Dictionary).duplicate(true)
	return item


static func make(uid: String, def_id: String, quantity: int = 1, rotated: bool = false) -> ItemInstance:
	var item := ItemInstance.new()
	item.uid = uid
	item.def_id = def_id
	item.quantity = maxi(1, quantity)
	item.rotated = rotated
	return item
