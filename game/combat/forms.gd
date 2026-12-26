extends RefCounted

## Every trained power can take one of two forms. "mul" and "add" change the numbers of the power, "set" replaces
## them, and "also" adds something that happens when it is used: heal, shield, flux, buff [id, seconds] or
## blast [radius, damage, stun, knock].

const RANK := 2 # how well a power must be trained before it can take a form

const FORMS := {
	"second_wind": [
		{"name": "Second Skin", "text": "Also restores 50 shield.", "also": {"shield": 50.0}},
		{"name": "Fighting Chance", "text": "Heals a third less, but you move and attack faster for 6 seconds.", "mul": {"amount": 0.67}, "also": {"buff": ["haste", 6.0]}}],
	"frag_toss": [
		{"name": "Double Toss", "text": "Two grenades, ready a little later.", "set": {"count": 2}, "mul": {"cool": 1.25}},
		{"name": "Cold Snap", "text": "Throws a cryo grenade instead.", "set": {"item": "cryo_grenade"}, "mul": {"cool": 0.8}}],
	"adrenaline": [
		{"name": "Long Burn", "text": "Lasts 60% longer.", "mul": {"time": 1.6}},
		{"name": "Painkiller", "text": "Also heals 35.", "also": {"heal": 35.0}}],
	"bulwark": [
		{"name": "Unbroken", "text": "Lasts 50% longer.", "mul": {"time": 1.5}},
		{"name": "Repulsor", "text": "Starts with a blast that stuns and throws back.", "also": {"blast": [6.0, 30.0, 1.2, 9.0]}}],
	"ground_slam": [
		{"name": "Aftershock", "text": "Reaches 50% farther.", "mul": {"radius": 1.5}},
		{"name": "Hammerfall", "text": "Hits twice as hard in a smaller circle.", "mul": {"damage": 2.0, "radius": 0.75}}],
	"charge": [
		{"name": "Battering Ram", "text": "Hits 80% harder.", "mul": {"damage": 1.8}},
		{"name": "Armored Charge", "text": "Restores 45 shield.", "also": {"shield": 45.0}}],
	"overcharge": [
		{"name": "Slow Release", "text": "Lasts 50% longer.", "mul": {"time": 1.5}},
		{"name": "Hot Swap", "text": "Every shot is also a critical hit for the first 2.5 seconds.", "also": {"buff": ["deadeye", 2.5]}}],
	"missile_swarm": [
		{"name": "Full Rack", "text": "Ten seekers instead of six, each a little weaker.", "set": {"count": 10}, "mul": {"damage": 0.75}},
		{"name": "Heavy Warheads", "text": "Three seekers that hit almost three times as hard.", "set": {"count": 3}, "mul": {"damage": 2.7}}],
	"cloak": [
		{"name": "Deep Cloak", "text": "Lasts 80% longer.", "mul": {"time": 1.8}},
		{"name": "Vanish", "text": "Heals 30 and restores 30 shield as you fade.", "also": {"heal": 30.0, "shield": 30.0}}],
	"phase_dash": [
		{"name": "Rift", "text": "Leaves a blast behind that stuns.", "also": {"blast": [5.0, 40.0, 1.4, 4.0]}},
		{"name": "Quick Step", "text": "Ready again in half the time.", "mul": {"cool": 0.5}}],
	"deadeye": [
		{"name": "Long Watch", "text": "Lasts 60% longer.", "mul": {"time": 1.6}},
		{"name": "Rapid Eye", "text": "You also move and attack faster while it lasts.", "also": {"buff": ["haste", 6.0]}}],
	"jet_leap": [
		{"name": "Afterburn", "text": "The thrusters burn everything below you.", "also": {"blast": [6.0, 45.0, 0.6, 7.0]}},
		{"name": "Glide", "text": "Goes 40% farther.", "mul": {"speed": 1.4}}],
	"pulse_scan": [
		{"name": "Deep Pulse", "text": "Marks last 80% longer.", "mul": {"time": 1.8}},
		{"name": "Target Lock", "text": "Every shot is a critical hit for 4 seconds.", "also": {"buff": ["deadeye", 4.0]}}],
	"overdrive": [
		{"name": "Marathon", "text": "Lasts 70% longer.", "mul": {"time": 1.7}},
		{"name": "Combat Drive", "text": "You also attack faster while it lasts.", "also": {"buff": ["haste", 8.0]}}],
	"nano_cloud": [
		{"name": "Wide Cloud", "text": "Reaches 80% farther.", "mul": {"radius": 1.8}},
		{"name": "Dense Cloud", "text": "Heals half as much again.", "mul": {"amount": 1.5}}],
	"stim_field": [
		{"name": "Slow Drip", "text": "Lasts 60% longer.", "mul": {"time": 1.6}},
		{"name": "Combat Stims", "text": "You also deal more damage for 6 seconds.", "also": {"buff": ["overcharge", 6.0]}}],
	"toxin_burst": [
		{"name": "Plague", "text": "The poison is twice as strong.", "mul": {"burn": 2.0}},
		{"name": "Leech Spores", "text": "Heals you twice as much.", "mul": {"drain": 2.0}}],
	"sentry": [
		{"name": "Long Shift", "text": "The turret stays 70% longer.", "mul": {"time": 1.7}},
		{"name": "Quick Assembly", "text": "Ready again 40% sooner.", "mul": {"cool": 0.6}}],
	"shield_dome": [
		{"name": "Bunker", "text": "The dome stands 60% longer.", "mul": {"time": 1.6}},
		{"name": "Field Repairs", "text": "Restores 80 shield as it rises.", "also": {"shield": 80.0}}],
	"shock_field": [
		{"name": "Wide Field", "text": "Reaches 60% farther.", "mul": {"radius": 1.6}},
		{"name": "High Voltage", "text": "Deals three times the damage.", "mul": {"damage": 3.0}}],
	"cluster_barrage": [
		{"name": "Carpet", "text": "Seven grenades instead of five.", "set": {"count": 7}},
		{"name": "Restock", "text": "Three grenades, ready in half the time.", "set": {"count": 3}, "mul": {"cool": 0.5, "cost": 0.7}}],
	"rocket_jump": [
		{"name": "Crater", "text": "The blast hits 80% harder.", "mul": {"damage": 1.8}},
		{"name": "Shock Boots", "text": "Restores 40 shield as you leave the ground.", "also": {"shield": 40.0}}],
	"blade_throw": [
		{"name": "Long Arc", "text": "Flies 60% farther.", "mul": {"reach": 1.6}},
		{"name": "Heavy Arc", "text": "Hits 50% harder.", "mul": {"damage": 1.5}}],
	"resonant_push": [
		{"name": "Tidal Push", "text": "Hits three times as hard.", "mul": {"damage": 3.0}},
		{"name": "Stillness", "text": "Restores twice the shield and heals 20.", "mul": {"mend": 2.0}, "also": {"heal": 20.0}}],
	"resonant_leap": [
		{"name": "Falling Star", "text": "Bursts where you stood and stuns.", "also": {"blast": [6.0, 45.0, 1.4, 6.0]}},
		{"name": "Serenity", "text": "Heals 20 and gives back 15 flux.", "also": {"heal": 20.0, "flux": 15.0}}],
	"storm": [
		{"name": "Chain Storm", "text": "Jumps between up to nine enemies.", "set": {"count": 9}},
		{"name": "Lance of Night", "text": "Strikes one enemy with 80% more force.", "set": {"count": 1}, "mul": {"damage": 1.8}}],
	"crushing_grip": [
		{"name": "Slow Agony", "text": "Holds longer and hits 40% harder.", "mul": {"damage": 1.4, "time": 1.4}},
		{"name": "Life Thief", "text": "Heals you twice as much.", "mul": {"drain": 2.0}}],
	"resonant_pull": [
		{"name": "Undertow", "text": "Stuns for twice as long.", "mul": {"stun": 2.0}},
		{"name": "Dark Feast", "text": "Restores 40 shield as they come to you.", "also": {"shield": 40.0}}],
}


static func of(power_id: String) -> Array:
	return FORMS.get(power_id, [])


## Changes a power into the chosen form. 0 is the plain power.
static func apply(power: Dictionary, choice: int) -> Dictionary:
	var forms := of(str(power.get("id", "")))
	if choice < 1 or choice > forms.size():
		return power
	var form: Dictionary = forms[choice - 1]
	power["form"] = form.name
	for key: String in form.get("set", {}):
		power[key] = form.set[key]
	for key: String in form.get("mul", {}):
		power[key] = float(power.get(key, 0.0)) * float(form.mul[key])
	for key: String in form.get("add", {}):
		power[key] = float(power.get(key, 0.0)) + float(form.add[key])
	if form.has("also"):
		power["also"] = form.also
	return power
