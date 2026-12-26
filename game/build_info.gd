extends Node

## Shipped build identity. Protocol changes when client and server must match.

const VERSION := "0.2.0a"
const PROTOCOL := 37
## The name players see. The name in project.godot stays the old one: the folder with saves and settings is called after it.
const PRODUCT := "Voidstead"


func _ready() -> void:
	if DisplayServer.get_name() != "headless":
		get_window().title = PRODUCT
