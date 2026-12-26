extends RefCounted

## The time everybody in a game agrees on: the server's. Computers often differ by seconds or minutes, and then
## two players would see another hour of the day, other contracts and wrong countdowns. The server sends its
## time to everyone who joins.

static var _ahead := 0.0 # seconds the server is ahead of this computer


static func now() -> float:
	return Time.get_unix_time_from_system() + _ahead


static func follow(server_time: float) -> void:
	_ahead = server_time - Time.get_unix_time_from_system()


## The server tells its time again and again. A message that waited, for example while this computer was still
## loading, says too little, so the one that says the most is right.
static func hear(server_time: float) -> void:
	_ahead = maxf(_ahead, server_time - Time.get_unix_time_from_system())


## Back to this computer's own time, for hosting and for tests.
static func reset() -> void:
	_ahead = 0.0
