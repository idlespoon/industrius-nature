extends Object
class_name Items

## Runtime access to the ItemCatalog autoload so RefCounted item code
## compiles under --script tests as well as normal game boots.


static func catalog() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return null
	return tree.root.get_node_or_null("ItemCatalog")
