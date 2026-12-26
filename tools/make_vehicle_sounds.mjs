// Makes the vehicle sounds in art/vehicles/sounds from nothing but arithmetic, so they are free of any license.
// Run: node tools/make_vehicle_sounds.mjs
// Loops are seamless: every tone completes whole turns within the loop, and noise is built from such tones too.
import { writeFileSync, mkdirSync } from 'node:fs'
const RATE = 32000, OUT = 'art/vehicles/sounds/'
mkdirSync(OUT, { recursive: true })
let seed = 7
const rnd = () => ((seed = (seed * 1664525 + 1013904223) >>> 0) / 4294967296)
const TAU = Math.PI * 2

// --- building blocks: each gives an array of samples
const make = (seconds, f) => Float64Array.from({ length: Math.round(seconds * RATE) }, (_, i) => f(i / RATE, i))
const mix = (...parts) => { // [sound, gain]
	const n = Math.max(...parts.map(p => p[0].length))
	return Float64Array.from({ length: n }, (_, i) => parts.reduce((s, [a, g]) => s + (i < a.length ? a[i] * g : 0), 0))
}
// A tone that fits a loop of this length.
const fit = (hz, seconds) => Math.max(1, Math.round(hz * seconds)) / seconds
const harmonics = (seconds, hz, list, wobble = 0, wobbleHz = 1) => {
	const base = fit(hz, seconds), slow = fit(wobbleHz, seconds)
	const phases = list.map(() => rnd() * TAU)
	return make(seconds, t => list.reduce((s, a, k) => s + a * Math.sin(TAU * base * (k + 1) * t + phases[k] + wobble * Math.sin(TAU * slow * t)), 0))
}
// Noise between two frequencies whose end meets its start. tilt: how fast it gets quieter upwards.
const hiss = (seconds, low, high, tilt = 0.5, count = 260) => {
	const tones = Array.from({ length: count }, () => {
		const hz = fit(low * (high / low) ** rnd(), seconds)
		return [TAU * hz, rnd() * TAU, (low / hz) ** tilt]
	})
	return make(seconds, t => { let s = 0; for (const [w, p, a] of tones) s += a * Math.sin(w * t + p); return s / Math.sqrt(count) })
}
const times = (a, f) => a.map((v, i) => v * f(i / RATE))
const pulse = (seconds, hz, depth, sharp = 1) => { const w = TAU * fit(hz, seconds); return t => 1 - depth + depth * (0.5 + 0.5 * Math.sin(w * t)) ** sharp }
const crush = (a, drive) => a.map(v => Math.tanh(v * drive))
// Tones that slide, for sounds that play once.
const slide = (seconds, from, to, list, bend = 1) => {
	let turn = 0
	return make(seconds, t => { turn += (from * (to / from) ** ((t / seconds) ** bend)) / RATE; return list.reduce((s, a, k) => s + a * Math.sin(TAU * turn * (k + 1)), 0) })
}
const noise = seconds => make(seconds, () => rnd() * 2 - 1)
const lowpass = (a, hz) => { // hz may change over time
	let y = 0, z = 0
	return a.map((v, i) => { const c = 1 - Math.exp(-TAU * (typeof hz === 'function' ? hz(i / RATE) : hz) / RATE); y += c * (v - y); z += c * (y - z); return z })
}
const highpass = (a, hz) => { const low = lowpass(a, hz); return a.map((v, i) => v - low[i]) }
const shape = (rise, fall, seconds) => t => Math.min(1, t / rise) * Math.min(1, Math.max(0, (seconds - t) / fall))
const ring = (seconds, list) => make(seconds, t => list.reduce((s, [hz, a, d]) => s + a * Math.sin(TAU * hz * t) * Math.exp(-t / d), 0))

function save(name, a, rms) {
	let sum = 0, top = 0
	for (const v of a) sum += v * v
	let g = rms / Math.sqrt(sum / a.length)
	for (const v of a) top = Math.max(top, Math.abs(v))
	g = Math.min(g, 0.92 / top)
	const data = Buffer.alloc(44 + a.length * 2)
	data.write('RIFF', 0); data.writeUInt32LE(36 + a.length * 2, 4); data.write('WAVEfmt ', 8); data.writeUInt32LE(16, 16)
	data.writeUInt16LE(1, 20); data.writeUInt16LE(1, 22); data.writeUInt32LE(RATE, 24); data.writeUInt32LE(RATE * 2, 28)
	data.writeUInt16LE(2, 32); data.writeUInt16LE(16, 34); data.write('data', 36); data.writeUInt32LE(a.length * 2, 40)
	a.forEach((v, i) => data.writeInt16LE(Math.round(v * g * 32767), 44 + i * 2))
	writeFileSync(OUT + name + '.wav', data)
}

// --- engines, at walking pace. The game raises the pitch with speed.
const L = 3
save('engine_wheels', crush(mix([times(harmonics(L, 52, [1, 0.7, 0.45, 0.5, 0.2, 0.25, 0.1, 0.12], 0.25, 3), pulse(L, 26, 0.35)), 0.6], [harmonics(L, 312, [0.5, 0.2, 0.1], 0.5, 2), 0.16], [hiss(L, 60, 700, 0.7), 0.35]), 1.3), 0.2)
save('engine_hover', mix([harmonics(L, 78, [1, 0.5, 0.35, 0.2, 0.12], 0.6, 1), 0.5], [harmonics(L, 80, [1, 0.5, 0.35, 0.2, 0.12], 0.5, 1.7), 0.5], [harmonics(L, 470, [0.5, 0.3], 1.6, 5), 0.13], [times(hiss(L, 200, 2400, 0.6), pulse(L, 6, 0.3)), 0.3]), 0.17)
save('engine_flyer', mix([hiss(L, 70, 900, 0.4), 0.9], [hiss(L, 900, 5200, 0.5), 0.3], [harmonics(L, 690, [0.6, 0.25, 0.3], 0.3, 4), 0.14], [harmonics(L, 61, [1, 0.4, 0.3], 0.2, 2), 0.5]), 0.2)
save('engine_boat', crush(mix([times(harmonics(L, 38, [1, 0.8, 0.6, 0.35, 0.3, 0.2, 0.1], 0.3, 4), pulse(L, 19, 0.6, 1.5)), 0.7], [times(hiss(L, 120, 1300, 0.6), pulse(L, 9, 0.5, 2)), 0.45]), 1.4), 0.2)
save('engine_sub', mix([harmonics(L, 44, [1, 0.5, 0.15], 0.5, 0.67), 0.9], [times(hiss(L, 50, 320, 0.8), pulse(L, 3.33, 0.7, 2)), 0.6], [harmonics(L, 176, [0.4, 0.1], 0.8, 0.33), 0.2]), 0.2)
save('engine_legs', mix([harmonics(L, 58, [1, 0.6, 0.2, 0.3], 0.3, 1.3), 0.5], [harmonics(L, 232, [0.6, 0.4, 0.2, 0.1], 1.2, 7), 0.2], [times(hiss(L, 90, 1100, 0.7), pulse(L, 11, 0.4)), 0.3]), 0.17)
// --- what speed and the ground add
save('wind', times(hiss(4, 160, 2600, 0.75, 420), pulse(4, 0.5, 0.35)), 0.16)
save('tires', times(hiss(L, 70, 1500, 0.8, 340), pulse(L, 13, 0.25)), 0.17)
save('wash', times(hiss(4, 220, 6000, 0.45, 460), t => pulse(4, 2.25, 0.35)(t) * pulse(4, 0.75, 0.3)(t)), 0.15)
save('skid', mix([times(hiss(2, 700, 4200, 0.3, 300), pulse(2, 23, 0.4)), 0.6], [harmonics(2, 910, [0.5, 0.2, 0.15], 2.5, 11), 0.25]), 0.15)
save('jump_jet', mix([hiss(2, 90, 1600, 0.35, 320), 0.9], [hiss(2, 1600, 7000, 0.4), 0.35], [harmonics(2, 45, [1, 0.5]), 0.3]), 0.22)
save('warning', make(1, t => (t % 0.5 < 0.16 ? 1 : 0) * Math.min(1, (t % 0.5) / 0.008, Math.max(0, 0.16 - t % 0.5) / 0.02) * (Math.sin(TAU * 740 * t) + 0.35 * Math.sin(TAU * 1480 * t))), 0.12)
// --- once
for (const [name, hz, to, air] of [['wheels', 24, 92, 0.3], ['hover', 40, 170, 0.35], ['flyer', 90, 760, 0.9], ['boat', 18, 62, 0.5], ['sub', 22, 58, 0.25], ['legs', 60, 250, 0.3]]) {
	const s = name === 'flyer' ? 1.7 : 1.1
	const tone = [1, 0.6, 0.35, 0.25, 0.1]
	save('start_' + name, times(mix([slide(s, hz, to, tone, 0.6), 0.6], [lowpass(noise(s), t => 200 + 2600 * t / s), air * 2]), shape(0.05, 0.45, s)), 0.2)
	save('stop_' + name, times(mix([slide(s * 1.15, to, hz, tone, 0.8), 0.6], [lowpass(noise(s * 1.15), t => 1800 * Math.exp(-3 * t)), air * 2]), shape(0.03, 0.8, s * 1.15)), 0.17)
}
save('boost', times(mix([lowpass(noise(1.1), t => 300 + 5200 * Math.exp(-((t - 0.22) ** 2) / 0.05)), 1.6], [slide(1.1, 50, 130, [1, 0.5, 0.3]), 0.35]), shape(0.06, 0.8, 1.1)), 0.24)
save('bump', times(mix([slide(0.32, 95, 38, [1, 0.3]), 1], [lowpass(noise(0.32), 900), 0.8]), t => Math.min(1, t / 0.004) * Math.exp(-t / 0.075)), 0.24)
const crash = (s, depth, tones) => mix([times(slide(s, depth, 30, [1, 0.4]), t => Math.exp(-t / (s * 0.16))), 1], [times(highpass(noise(s), 500), t => Math.exp(-t / 0.05) + 0.25 * Math.exp(-t / (s * 0.22)) * (rnd() < 0.35 ? 1 : 0.2)), 0.75], [ring(s, tones), 0.5])
save('crash_light', crash(0.7, 130, [[411, 0.6, 0.13], [683, 0.5, 0.1], [1130, 0.4, 0.08], [1871, 0.25, 0.05]]), 0.24)
save('crash_heavy', crush(crash(1.5, 105, [[173, 0.7, 0.35], [297, 0.7, 0.28], [523, 0.5, 0.22], [869, 0.4, 0.16], [1493, 0.3, 0.1]]), 1.8), 0.26)
save('step_heavy', times(mix([slide(0.4, 82, 34, [1, 0.35]), 1.1], [lowpass(noise(0.4), 700), 0.7], [ring(0.4, [[236, 0.3, 0.06], [391, 0.2, 0.05]]), 0.7]), t => Math.min(1, t / 0.005) * Math.exp(-t / 0.09)), 0.24)
save('boom', times(mix([slide(2.2, 74, 24, [1, 0.5, 0.2]), 1.1], [lowpass(noise(2.2), t => 200 + 4200 * Math.exp(-t / 0.16)), 1.7]), t => Math.min(1, t / 0.006) * Math.exp(-t / 0.42)), 0.24)
save('cannon', times(mix([slide(0.7, 150, 36, [1, 0.4]), 1], [lowpass(noise(0.7), t => 300 + 5000 * Math.exp(-t / 0.05)), 1.1]), t => Math.min(1, t / 0.003) * Math.exp(-t / 0.13)), 0.22)
save('gun', times(mix([slide(0.16, 260, 70, [1, 0.4]), 1], [highpass(noise(0.16), 900), 0.7]), t => Math.min(1, t / 0.002) * Math.exp(-t / 0.032)), 0.2)
const servo = (s, a, b) => times(mix([slide(s, a, b, [0.7, 0.4, 0.3, 0.2]), 0.5], [highpass(noise(s), 1500), 0.12]), shape(0.03, 0.08, s))
save('get_in', mix([servo(0.38, 170, 330), 0.8], [make(0.62, t => t < 0.38 ? 0 : (Math.sin(TAU * 88 * t) + 0.8 * (rnd() * 2 - 1)) * Math.exp(-(t - 0.38) / 0.045)), 0.9]), 0.18)
save('get_out', mix([make(0.6, t => (Math.sin(TAU * 140 * t) + 0.9 * (rnd() * 2 - 1)) * Math.exp(-t / 0.03)), 0.7], [make(0.6, t => t < 0.09 ? 0 : 0.7 * Math.sin(TAU * (320 * (t - 0.09) - 170 * (t - 0.09) ** 2)) * shape(0.03, 0.1, 0.42)(t - 0.09)), 0.7], [times(highpass(noise(0.6), 2200), t => Math.exp(-t / 0.12)), 0.35]), 0.17)
save('repair', make(1.5, t => {
	const k = Math.floor(t / 0.13), u = t % 0.13
	const click = k < 6 ? (rnd() * 2 - 1) * Math.exp(-u / 0.008) + 0.7 * Math.sin(TAU * (900 + 90 * k) * u) * Math.exp(-u / 0.02) : 0
	const v = t - 0.85
	return click + (v > 0 ? 0.8 * (Math.sin(TAU * 523 * v) + 0.7 * Math.sin(TAU * 784 * v)) * Math.exp(-v / 0.2) * Math.min(1, v / 0.01) : 0)
}), 0.16)
console.log('done')
