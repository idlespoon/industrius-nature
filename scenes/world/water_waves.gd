extends RefCounted

## The waves of the open sea, the same as in water_waves.gdshaderinc, for things that float on it. They are only
## something to look at: swimming and sailing use the flat surface.

static var clock := 0.0


static func height(at: Vector3) -> float:
	return 0.075 * sin(at.x * 0.31 + at.z * 0.17 + clock * 1.1) + 0.05 * sin(at.z * 0.42 - at.x * 0.21 + clock * 1.4) + 0.025 * sin(at.x * 0.9 - at.z * 0.7 + clock * 2.1)
