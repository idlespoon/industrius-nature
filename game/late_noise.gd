extends Object

## Godot works out the first version of a noise texture on the main thread, about 150 ms for 512x512, and
## every later one on a thread. So the first version stays empty, and the noise follows a frame later.


static func fill(texture: NoiseTexture2D, noise: FastNoiseLite) -> void:
	if DisplayServer.get_name() == "headless": # nobody sees it
		return
	var tree := Engine.get_main_loop() as SceneTree
	tree.process_frame.connect(func() -> void: texture.noise = noise, CONNECT_ONE_SHOT)
