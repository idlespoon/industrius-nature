extends SceneTree

## How long the server stands still while players join. Run by tests/join_halts.sh.
## Nothing is printed on the way: a line in a log on a slow disk is a halt of its own.

const LIMIT := 80

var _last := 0
var _began := 0
var _halts: Array[Dictionary] = []
var _seen := 0
var _joined := 0
var _heart := Thread.new() # beats beside the game, to tell a busy game from a computer that holds up the whole program
var _beat_gap := 0
var _stop := false
var _came := 0
var _names := PackedStringArray()
var _busy := 0.0


func _initialize() -> void:
	_heart.start(_beat)
	node_added.connect(func(node: Node) -> void:
		_came += 1
		if _names.size() < 6:
			_names.append(str(node.name)))
	change_scene_to_file("res://scenes/boot/boot.tscn")


func _beat() -> void:
	var last := Time.get_ticks_msec()
	while not _stop:
		OS.delay_msec(5)
		var now := Time.get_ticks_msec()
		_beat_gap = maxi(_beat_gap, now - last)
		last = now


func _process(_delta: float) -> bool:
	var now := Time.get_ticks_msec()
	if current_scene == null or not current_scene.has_node("Spawner"):
		_last = now
		_began = now
		return false
	var players := get_nodes_in_group("player").size()
	if _last > 0 and now - _last > LIMIT:
		_halts.append({"at": now - _began, "long": now - _last, "players": players, "joins": players > _seen, "came": _came, "beat": _beat_gap, "names": _names, "gone": Performance.get_monitor(Performance.OBJECT_NODE_COUNT), "memory": OS.get_static_memory_usage() / 1048576})
	if players != _seen:
		_joined = now
	_seen = players
	_beat_gap = 0
	_came = 0
	_names = PackedStringArray()
	_last = now
	if players >= 3 and now - _joined > 12000:
		for halt in _halts:
			print("JOIN halt of %5d ms at %6.1f s, %d players, %d new nodes %s, %d in all, %d MB, whole program held up for %d ms%s" % [halt.long, halt.at * 0.001, halt.players, halt.came, ", ".join(halt.names), halt.gone, halt.memory, halt.beat, "  <- somebody joins" if halt.joins else ""])
		_stop = true
		_heart.wait_to_finish()
		quit()
	return false
