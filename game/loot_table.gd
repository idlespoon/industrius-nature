extends RefCounted
class_name LootTable

var id := ""
var entries: Array[Dictionary] = []


func roll(rng: RandomNumberGenerator = null) -> Array[Dictionary]:
	var gen := rng if rng != null else RandomNumberGenerator.new()
	if rng == null:
		gen.randomize()
	var drops: Array[Dictionary] = []
	for entry in entries:
		var chance := float(entry.get("chance", 1.0))
		if gen.randf() > chance:
			continue
		var vmin := int(entry.get("min", 1))
		var vmax := maxi(vmin, int(entry.get("max", vmin)))
		drops.append({
			"def_id": str(entry.get("def_id", "")),
			"quantity": gen.randi_range(vmin, vmax),
		})
	return drops


func to_dict() -> Dictionary:
	return {"id": id, "entries": entries.duplicate(true)}


static func from_dict(data: Dictionary) -> LootTable:
	var table := LootTable.new()
	table.id = str(data.get("id", ""))
	var raw: Array = data.get("entries", [])
	for entry in raw:
		if typeof(entry) == TYPE_DICTIONARY:
			table.entries.append(entry)
	return table
