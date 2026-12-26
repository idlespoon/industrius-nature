extends "res://tests/first_hour.gd"

## Plays the opening missions of one class the way a new player would, from the class picker to Mara.
## SCRIPT=home_play CLASS=Vanguard HEADLESS_PLAY=1 tests/newcomer.sh <port> <name> home,word

const Data = preload("res://game/quests/origins.gd")
const Homes = preload("res://game/class_homes.gd")
## Where to stand in the yard for a drill, as x and metres ahead, and which hologram to look at.
const STAND := {
	"van_shoot": [0.0, 1.0, 0], "sur_shoot": [0.0, -2.0, 1], "sur_frag": [0.0, -3.0, 1], "sur_haste": [0.0, -2.0, 1], "gho_rail": [0.0, -4.4, 2], "gho_cloak": [0.0, -4.4, 2],
	"gho_eye": [0.0, -4.4, 2], "sco_shoot": [0.0, -1.0, 5], "sco_fast": [0.0, 0.0, 0], "lum_cut": [0.0, 4.6, 1], "lum_push": [0.0, 1.8, 1], "lum_throw": [-4.6, 3.5, 1],
	"umb_storm": [0.0, 1.0, 1], "umb_grip": [0.0, 1.0, 1], "umb_pull": [0.0, 1.0, 1], "med_shoot": [0.0, -1.0, 1], "med_stim": [0.0, -1.0, 1], "med_toxin": [0.0, 4.9, 1],
	"bld_shoot": [0.0, -1.0, 1], "bld_sentry": [0.0, -1.0, 1], "bld_shock": [0.0, 5.9, 1],
}
const MELEE := ["luminar", "umbral"]


func _closest_foe(reach: float) -> Node3D:
	var best: Node3D = null
	for each: Node3D in get_nodes_in_group("enemy"):
		if each.get("foe") != null or each.get("health") == null or each.health.current <= 0.0:
			continue
		var far := each.global_position.distance_to(me.global_position)
		if far < reach and (best == null or far < best.global_position.distance_to(me.global_position)):
			best = each
	return best


func holograms() -> Array:
	return journal().origins.yards[me.class_id].targets


func goals(qid: String) -> Array:
	var now: Dictionary = journal().mine.get("active", {}).get(qid, {})
	if now.is_empty():
		return []
	var stages: Array = journal().Story.QUESTS[qid].stages
	if int(now.stage) >= stages.size():
		return []
	var out := []
	for i in (stages[int(now.stage)].do as Array).size():
		var goal: Dictionary = stages[int(now.stage)].do[i]
		if int(now.have[i]) < int(goal.need):
			out.append(goal)
	return out


func mission(which: int) -> String:
	for qid: String in journal().Story.QUESTS:
		var quest: Dictionary = journal().Story.QUESTS[qid]
		if str(quest.get("class", "")) == str(me.class_id) and bool(quest.get("first", false)) == (which == 0):
			return qid
	return ""


func part_home() -> void:
	var home: Dictionary = Homes.home(me.class_id)
	var arrived := await until(func() -> bool: return me.global_position.y < 1500.0, 30.0)
	note(arrived and load("res://game/galaxy.gd").site_at(me.global_position) == str(home.site), "arrives on %s, at %s" % [home.world, me.global_position])
	if not arrived:
		return
	await wait(1.0)
	await shot("arrival")
	await wait(3.0)
	for angle in 4:
		look(angle * PI * 0.5, -0.05)
		await wait(0.6)
		await shot("around_%d" % angle)
	speed("arrival")
	await play(mission(0), "home")
	var who := str(journal().Story.QUESTS[mission(0)].finish)
	await talk_to(who)
	await choose("Finish: ")
	note(quest_state(mission(0)) == "done", "finished %s, level %d, %d credits" % [mission(0), me.level, me.credits])
	await shot("finished")
	await choose("Back")
	await choose("Job: ")
	await shot("next_job")
	await choose("I will do it")
	note(quest_state(mission(1)) == "active", "took %s" % mission(1))
	await leave_talk()


func play(qid: String, label: String) -> void:
	note(quest_state(qid) == "active", "%s has started" % qid)
	var began := Time.get_ticks_msec()
	for step in 40:
		var left := goals(qid)
		if left.is_empty():
			break
		if not me.is_alive():
			note(false, "died in %s, stage %d" % [qid, stage_of(qid)])
			await press("interact")
			await wait(6.0)
		var goal: Dictionary = left[0]
		var at := Time.get_ticks_msec()
		var before := str(journal().mine.active[qid])
		await step_of(goal, qid)
		await until(func() -> bool: return str(journal().mine.get("active", {}).get(qid, "")) != before, 3.0)
		var moved: bool = str(journal().mine.get("active", {}).get(qid, "")) != before
		note(moved, "%s: %s %s in %.0f s, health %d, at %s" % [label, goal.type, goal.target, (Time.get_ticks_msec() - at) / 1000.0, me._health.current, me.global_position - load("res://game/galaxy.gd").SITES[load("res://game/galaxy.gd").site_at(me.global_position)].at if not load("res://game/galaxy.gd").site_at(me.global_position).is_empty() else me.global_position])
		if not moved:
			await shot("stuck_" + str(goal.target))
			if step > 0 and _again == str(goal.target):
				return
			_again = str(goal.target)
	note(goals(qid).is_empty(), "went through %s in %.0f s" % [qid, (Time.get_ticks_msec() - began) / 1000.0])


var _again := ""


func step_of(goal: Dictionary, qid: String) -> void:
	match str(goal.type):
		"talk":
			await talk_to(str(goal.target))
			await wait(0.4)
			await shot("talk_" + str(goal.target))
			await leave_talk()
		"train":
			await drill(str(goal.target), qid)
		"use":
			await at_spot(str(goal.target))
			await wait(0.3)
			if goals(qid).has(goal) and me._dialogue.visible and str(Data.SPOTS.get(goal.target, {}).get("buff", "")) == "cloak":
				await shot("refused")
				await leave_talk()
				await press("power_1")
				await wait(0.5)
				await press("interact")
				await wait(0.8)
			await shot("use_" + str(goal.target))
			await leave_talk()
		"visit":
			for spot: Node3D in [journal().spots[goal.target]]:
				if true:
					await go(spot.global_position, 2.0, 80.0)
		"guard":
			for spot: Node3D in [journal().spots[journal().Guards.GUARDS[goal.target].spot]]:
				if spot.global_position.distance_to(me.global_position) > 14.0:
					await go(spot.global_position, 6.0, 60.0)
			await shot("guard")
			note(await stand_guard(qid, 150.0), "won the fight at %s" % goal.target)
		"course":
			for i in (Data.COURSES[goal.target].gates as Array).size():
				var gate: Vector3 = journal().origins.gate_at(str(goal.target), i)
				if gate.distance_to(me.global_position) > 14.0 and i > 0:
					await press("power_3")
				await go(gate + Vector3(0, -1.0, 0), 2.0, 40.0)
				if int(journal().origins.course_view.get("next", 0)) <= i:
					await press("power_1")
					await wait(0.5)
				say("ring %d: next is %s, %s" % [i, journal().origins.course_view.get("next", 0), me.global_position - gate])
				if i in [1, 4]:
					await shot("ring_%d" % i)
		_:
			say("no idea how to %s" % goal.type)


func drill(id: String, qid: String) -> void:
	var spec: Dictionary = Data.DRILLS[id]
	var yard: Dictionary = Data.YARDS[me.class_id]
	var middle: Vector3 = (journal().origins.yards[me.class_id].at as Node3D).global_position
	if spec.has("at"):
		var goal: Vector3 = journal().origins._drill_at(spec)
		await go(goal, 3.4, 80.0)
		await powered(int(spec.power))
		await press("power_%d" % (int(spec.power) + 1))
		await wait(0.6)
		await shot("drill_" + id)
		return
	var stand: Array = STAND.get(id, [0.0, 0.0, 1])
	var seen := Data.spot_in(yard, Vector2(stand[0], stand[1])) - (yard.at as Vector2)
	if middle.distance_to(me.global_position) > 12.0:
		var gate: Vector2 = (yard.gate as Vector2) - (yard.at as Vector2)
		await go(middle + Vector3(gate.x, 0, gate.y).normalized() * (float(yard.radius) + 4.0), 1.5, 60.0)
	await go(middle + Vector3(seen.x, 0, seen.y), 0.7, 25.0)
	await press("hotbar_1")
	await wait(0.4)
	var targets := holograms()
	var target: Node3D = targets[int(stand[2])]
	await aim_at(target)
	await wait(0.2)
	await shot("drill_" + id)
	var stop := Time.get_ticks_msec() + 30000
	match str(spec.do):
		"hits", "down":
			while not goals(qid).is_empty() and str(goals(qid)[0].target) == id and Time.get_ticks_msec() < stop:
				if spec.has("power") and not me._kit.has_buff(str(spec.buff)):
					await powered(int(spec.power))
					await press("power_%d" % (int(spec.power) + 1))
					await wait(0.3)
				await strike(targets, int(stand[2]))
		"use":
			if spec.has("drone"):
				await until(func() -> bool: return me._health.current < me._health.max_health * 0.8, 15.0)
			while not goals(qid).is_empty() and str(goals(qid)[0].target) == id and Time.get_ticks_msec() < stop:
				await powered(int(spec.power))
				await press("power_%d" % (int(spec.power) + 1))
				await wait(1.2)
		"endure":
			var drone: Node3D = journal().origins.yards[me.class_id].drone
			while not goals(qid).is_empty() and str(goals(qid)[0].target) == id and Time.get_ticks_msec() < stop:
				if spec.has("power"):
					await powered(int(spec.power))
					await press("power_%d" % (int(spec.power) + 1))
					await wait(2.0)
				else:
					await aim_at(drone)
					Input.action_press("aim")
					await wait(0.5)
			Input.action_release("aim")
		"catch":
			while not goals(qid).is_empty() and str(goals(qid)[0].target) == id and Time.get_ticks_msec() < stop:
				await aim_at(target)
				await powered(int(spec.power))
				await wait(0.2)
				await press("power_%d" % (int(spec.power) + 1))
				var ends := Time.get_ticks_msec() + int(float(spec.window) * 1000.0)
				await wait(0.3)
				await shot("power_" + id)
				if id in ["gho_cloak", "gho_eye", "sco_fast"]:
					var k := int(stand[2])
					while Time.get_ticks_msec() < ends and not goals(qid).is_empty() and str(goals(qid)[0].target) == id:
						await strike(targets, k)
						k += 1
						if id == "gho_cloak":
							break
				await wait(1.0)
				say("  %s: %s, rounds %d, flux %d, cooldown %.1f" % [id, me._hud._toast.text if me._hud != null else "no hud", me.magazine, me._kit.flux, me._kit.cooldowns[int(spec.power)]])


## Waits for a power to come back.
func powered(power: int) -> void:
	await until(func() -> bool: return float(me._kit.cooldowns[power]) <= 0.05, 25.0)


func strike(targets: Array, first: int) -> void:
	for i in targets.size():
		var target: Node3D = targets[(first + i) % targets.size()]
		if not target.health.alive:
			continue
		if str(me.class_id) == "luminar" and target.global_position.distance_to(me.global_position) > 2.2:
			await go(target.global_position, 1.8, 5.0)
		await aim_at(target)
		if me.magazine <= 0 and str(me.class_id) != "luminar":
			await press("reload")
			await until(func() -> bool: return me.magazine > 0, 5.0)
		await press("attack", 0.7 if str(me.class_id) == "scout" else 0.2)
		if OS.has_environment("STRIKES"):
			say("    with %s at %d, %.1f m off, health %.0f, rounds %d" % [me._equipped_def().id if me._equipped_def() != null else "nothing", targets.find(target), target.global_position.distance_to(me.global_position), target.health.current, me.magazine])
		await wait(0.15)
		return
	await wait(0.3)


func aim_at(target: Node3D) -> void:
	# Turning moves the camera, so aim, let it settle, and aim again.
	for i in 3:
		var body: Dictionary = target.combat_body()
		var way: Vector3 = ((body.low as Vector3) + (body.high as Vector3)) * 0.5 - root.get_camera_3d().global_position
		look(atan2(-way.x, -way.z), atan2(way.y, Vector2(way.x, way.z).length()))
		await physics_frame
		await process_frame


## From the home world to Mara: aboard, up, over to the valley and down.
func part_word() -> void:
	var qid := mission(1)
	if str(mine().site) != "industria":
		note(await travel("halcyon", "industria"), "flew to Industria Valley")
	await talk_to("quartermaster")
	await wait(0.4)
	await shot("mara")
	await choose("Finish: ")
	note(quest_state(qid) == "done", "finished %s, level %d, %d credits" % [qid, me.level, me.credits])
	note(quest_state("wake_up") != "active", "the first quest of the valley is settled: %s" % quest_state("wake_up"))
	await leave_talk()
	await talk_to("surveyor")
	await wait(0.4)
	var labels: Array = me._dialogue._visible_choices().map(func(c: Dictionary) -> String: return "%s %s" % [c.label, c.get("tag", "")])
	note(labels.any(func(l: String) -> bool: return l.contains("The Dead Station")), "Bram offers The Dead Station: %s" % [labels])
	await leave_talk()
