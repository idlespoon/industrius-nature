extends SceneTree

## Renders the inventory windows to PNG. Usage: --script tests/capture_inventory.gd -- <output folder>


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else OS.get_user_data_dir()
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.30, 0.38, 0.30)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(backdrop)
	var panel: CanvasLayer = (load("res://scenes/ui/inventory_panel.gd") as GDScript).new()
	root.add_child(panel)
	await process_frame
	var bag := _filled(8, 10, 0)
	var uids := bag.items.keys()
	panel.set_hotbar(uids.slice(0, 4))
	panel.set_equipped(str(uids[0]))
	panel.open_player(bag)
	await _save(panel, out.path_join("bag.png"))
	panel.open_with_container(bag, _filled(8, 48, 6))
	panel.apply_player_snapshot(bag.to_dict())
	await _save(panel, out.path_join("container.png"))
	quit()


func _filled(width: int, height: int, skip: int) -> InventoryGrid:
	var grid := InventoryGrid.new()
	grid.setup(width, height, "capture_%d" % height)
	var catalog: Node = root.get_node("ItemCatalog")
	var ids := ["hunting_rifle", "primitive_axe", "iron_ore", "scrap_metal", "ration_pack", "wood", "wrench", "basic_melee"]
	for i in ids.size():
		var def: ItemDef = catalog.get_def(ids[(i + skip) % ids.size()])
		if def == null:
			continue
		var item := ItemInstance.new()
		item.uid = "capture_%d_%d" % [height, i]
		item.def_id = def.id
		item.quantity = mini(def.max_stack, 7 + i)
		var spot := grid.find_fit(item)
		if spot.x >= 0:
			grid.place(item, spot.x, spot.y)
	return grid


## Points at the first bag item so that the details pane is filled in.
func _save(panel: CanvasLayer, path: String) -> void:
	for i in 4:
		await process_frame
	var view: Control = panel._view_of(panel._player_view)
	view.set_process(false)
	view._set_hover(Vector2i.ZERO)
	for i in 6:
		await process_frame
	print(panel.get_node("Root/Window").get_rect(), " of ", root.get_visible_rect().size)
	root.get_texture().get_image().save_png(path)
	print("saved ", path)
