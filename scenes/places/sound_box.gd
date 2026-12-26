extends RefCounted

## Sounds worked out from numbers, so that the worlds have air without any sound files. Each one is made once, on a
## worker thread that only does arithmetic, and is ready a moment after it is first asked for.

const RATE := 22050
static var _made := {} # name -> AudioStreamWAV
static var _jobs := {} # name -> [task, box]


## The sound, or null while it is still being made.
static func fetch(label: String) -> AudioStreamWAV:
	if _made.has(label):
		return _made[label]
	if not _jobs.has(label):
		var box := [PackedByteArray()]
		_jobs[label] = [WorkerThreadPool.add_task(func() -> void: box[0] = work(label)), box]
		return null
	if not WorkerThreadPool.is_task_completed(_jobs[label][0]):
		return null
	WorkerThreadPool.wait_for_task_completion(_jobs[label][0])
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = RATE
	wave.data = _jobs[label][1][0]
	if loops(label):
		wave.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wave.loop_end = wave.data.size() / 2
	_made[label] = wave
	_jobs.erase(label)
	return wave


static func loops(label: String) -> bool:
	return label in ["rain", "wind", "gale", "night", "station", "suit"]


static func work(label: String) -> PackedByteArray:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(label)
	var seconds: float = {"rain": 7.0, "wind": 9.0, "gale": 7.0, "night": 8.0, "station": 6.0, "suit": 8.0, "engine": 14.0, "hiss": 8.0, "launch": 3.0, "rumble": 13.0}.get(label, 1.1)
	var count := int(seconds * RATE)
	var fade := RATE if loops(label) else 0 # the end runs into the beginning
	var out := PackedFloat32Array()
	out.resize(count + fade)
	var low := 0.0
	var band := 0.0
	var slow := 0.0
	for i in count + fade:
		var t := float(i) / RATE
		var hiss := rng.randf_range(-1.0, 1.0)
		var v := 0.0
		match label:
			"wind", "gale": # noise through a filter that opens and shuts with the gusts
				var gust := 0.5 + 0.28 * sin(t * 0.9) + 0.22 * sin(t * 2.3 + 1.0)
				var pitch := (260.0 + 420.0 * gust) if label == "wind" else (420.0 + 900.0 * gust)
				var f := 2.0 * sin(PI * pitch / RATE)
				low += f * band
				band += f * (hiss - low - 0.35 * band)
				slow += 0.02 * (hiss - slow)
				v = band * (0.10 + 0.22 * gust) + slow * (0.9 if label == "gale" else 0.4)
			"night": # a low chord, and insects that answer each other
				slow += 0.03 * (hiss - slow)
				v = 0.09 * sin(TAU * 55.0 * t) + 0.05 * sin(TAU * 82.5 * t + sin(t * 1.3)) + slow * 0.25
				for k in 3:
					var beat := fmod(t * [1.25, 0.75, 1.0][k] + k * 0.31, 1.0)
					if beat < 0.3:
						v += 0.045 * sin(TAU * [2900.0, 3700.0, 2300.0][k] * t) * sin(PI * beat / 0.3) * (0.5 + 0.5 * sin(TAU * 34.0 * t))
			"rain": # a steady hiss, drops close by, and the city behind it
				slow += 0.35 * (hiss - slow)
				low += 0.01 * (hiss - low)
				if rng.randf() < 0.0016:
					band = rng.randf_range(0.1, 0.4)
				band *= 0.985
				v = slow * 0.13 + low * 0.9 + band * sin(TAU * (900.0 + 700.0 * band) * t) * 0.5 + 0.03 * sin(TAU * 55.0 * t)
			"station":
				slow += 0.05 * (hiss - slow)
				v = 0.16 * sin(TAU * 50.0 * t) + 0.07 * sin(TAU * 100.0 * t + 0.6 * sin(t * 2.0)) + 0.03 * sin(TAU * 200.0 * t) + slow * 0.4
			"suit": # there is no air out there, only your own
				var f := 2.0 * sin(PI * 700.0 / RATE)
				low += f * band
				band += f * (hiss - low - 0.8 * band)
				var breath := fmod(t, 4.0)
				var push := sin(PI * breath / 1.4) if breath < 1.4 else (0.7 * sin(PI * (breath - 1.8) / 1.7) if breath > 1.8 and breath < 3.5 else 0.0)
				v = band * push * 0.16 + 0.05 * sin(TAU * 60.0 * t)
			"engine": # something heavy going over
				var u := t / seconds
				slow += (0.02 + 0.05 * sin(PI * u)) * (hiss - slow)
				v = (slow * 2.2 + 0.22 * sin(TAU * (74.0 * t - 1.1 * t * t)) + 0.1 * sin(TAU * (148.0 * t - 2.2 * t * t))) * pow(sin(PI * u), 1.6)
			"rumble": # something very big, moving under your feet
				var u := t / seconds
				slow += 0.012 * (hiss - slow)
				low += 0.05 * (hiss - low)
				v = (slow * 6.0 + low * 0.7 + 0.22 * sin(TAU * 34.0 * t + 2.0 * sin(t * 3.0)) + 0.16 * sin(TAU * (90.0 + 25.0 * sin(t * 1.3)) * t * 0.5) * maxf(0.0, sin(PI * u * 2.0 - 0.6))) * pow(sin(PI * u), 0.6)
			"hiss":
				var u := t / seconds
				slow += 0.3 * (hiss - slow)
				v = slow * 0.6 * minf(u * 12.0, 1.0) * pow(1.0 - u, 0.8)
			"launch": # coils, one after the other, and then the pod is gone
				var rise := minf(t / 1.7, 1.0)
				slow += 0.08 * (hiss - slow)
				v = 0.3 * sin(TAU * (60.0 * t + 130.0 * minf(t, 1.7) * minf(t, 1.7))) * rise * (1.0 if t < 1.7 else exp(-(t - 1.7) * 9.0)) + (slow * 3.0 * exp(-(t - 1.7) * 3.0) if t > 1.7 else 0.0)
			"kite": # a long falling cry
				var u := t / seconds
				v = 0.4 * sin(TAU * (1500.0 * t - 330.0 * t * t) + 3.0 * sin(TAU * 11.0 * t)) * sin(PI * minf(u * 1.4, 1.0))
			"gull":
				var part := fmod(t, 0.28)
				v = 0.35 * sin(TAU * (900.0 * part + 1700.0 * part * part) + 1.5 * sin(TAU * 1800.0 * part)) * sin(PI * part / 0.28) if t < 0.84 else 0.0
			"ray": # something large, a long way off, singing
				v = 0.4 * sin(TAU * (210.0 * t + 60.0 * t * t)) * sin(PI * t / seconds) + 0.2 * sin(TAU * (420.0 * t + 118.0 * t * t)) * sin(PI * t / seconds)
		out[i] = v
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	for i in count:
		var v := out[i]
		if i < fade:
			var part := float(i) / fade
			v = out[i] * sqrt(part) + out[count + i] * sqrt(1.0 - part)
		bytes.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 30000.0))
	return bytes
