class_name CreatureBrain
extends RefCounted
## Pure deterministic utility AI for Rain World-style ecological creatures.
## Evaluates metabolic drives, sensory stimuli, asymmetric species relations,
## and Rain World-inspired bistable social memory without scripted patrol rails.

const GenomeType := preload("res://framework/ecology/CreatureGenome.gd")

const STATE_ROAM: StringName = &"ROAM"
const STATE_FORAGE: StringName = &"FORAGE"
const STATE_PERCH_REST: StringName = &"PERCH_REST"
const STATE_INVESTIGATE_SOUND: StringName = &"INVESTIGATE_SOUND"
const STATE_STALK_PREY: StringName = &"STALK_PREY"
const STATE_PURSUE: StringName = &"PURSUE"
const STATE_FLEE_THREAT: StringName = &"FLEE_THREAT"
const STATE_SHELTER: StringName = &"SHELTER"
const STATE_CURLED_DEFENSE: StringName = &"CURLED_DEFENSE"

const ALL_STATES: Array[StringName] = [
	STATE_ROAM,
	STATE_FORAGE,
	STATE_PERCH_REST,
	STATE_INVESTIGATE_SOUND,
	STATE_STALK_PREY,
	STATE_PURSUE,
	STATE_FLEE_THREAT,
	STATE_SHELTER,
	STATE_CURLED_DEFENSE,
]

const MAX_MEMORY_SLOTS: int = 8
const HYSTERESIS_BONUS: float = 0.06
const MIN_DWELL_SEC: float = 0.45


static func create_memory(home_pos: Vector3 = Vector3.ZERO, seed_val: int = 1337) -> Dictionary:
	var safe_home := home_pos if home_pos.is_finite() else Vector3.ZERO
	return {
		"hunger": 0.25,
		"energy": 0.85,
		"fear": 0.0,
		"curl_timer": 0.0,
		"state": STATE_ROAM,
		"state_dwell": 0.0,
		"home_pos": safe_home,
		"roam_target": safe_home,
		"roam_timer": 0.0,
		"rng_state": maxi(absi(seed_val), 1),
		"relations": {},
	}


static func update_social_memory(
	memory: Dictionary,
	target_id: String,
	genome: GenomeType,
	delta_fear: float,
	delta_affinity: float,
	delta_curiosity: float,
	target_pos: Vector3
) -> Dictionary:
	if target_id == "":
		return {}
	var relations: Dictionary = memory.get("relations", {})
	if not relations.has(target_id):
		if relations.size() >= MAX_MEMORY_SLOTS:
			_evict_weakest_relation(relations)
		relations[target_id] = {
			"fear": 0.0,
			"affinity": 0.0,
			"curiosity": clampf(genome.base_curiosity, 0.0, 1.0),
			"know": 0.0,
			"last_pos": target_pos,
			"age": 0.0,
		}
	var rec: Dictionary = relations[target_id]
	var know := clampf(float(rec.get("know", 0.0)), 0.0, 1.0)
	# Rain World familiarity inertia: higher `know` dampens opinion swings.
	var inertia := 1.0 - 0.9 * know
	rec["fear"] = clampf(float(rec.get("fear", 0.0)) + delta_fear * inertia, -1.0, 1.0)
	rec["affinity"] = clampf(float(rec.get("affinity", 0.0)) + delta_affinity * inertia, -1.0, 1.0)
	rec["curiosity"] = clampf(float(rec.get("curiosity", 0.0)) + delta_curiosity * inertia, 0.0, 1.0)
	rec["know"] = clampf(know + 0.05 * (absf(delta_fear) + absf(delta_affinity) + 0.2), 0.0, 1.0)
	rec["last_pos"] = target_pos if target_pos.is_finite() else Vector3.ZERO
	rec["age"] = 0.0
	relations[target_id] = rec
	memory["relations"] = relations
	return rec


static func decay_social_memory(memory: Dictionary, genome: GenomeType, delta: float) -> void:
	var relations: Dictionary = memory.get("relations", {})
	if relations.is_empty():
		return
	var lock_t := clampf(genome.memory_lock_threshold, 0.3, 0.95)
	var forget_t := clampf(genome.memory_forget_threshold, 0.05, lock_t)
	var to_erase: Array[String] = []
	for tid in relations.keys():
		var rec: Dictionary = relations[tid]
		var f := float(rec.get("fear", 0.0))
		var a := float(rec.get("affinity", 0.0))
		var c := float(rec.get("curiosity", 0.0))
		var age := float(rec.get("age", 0.0)) + delta
		# Bistable Rain World decay: strong opinions (|x| > lock_t) do not decay.
		if absf(f) <= lock_t:
			f = move_toward(f, 0.0, genome.fear_decay * delta)
		if absf(a) <= lock_t:
			a = move_toward(a, 0.0, genome.affinity_decay * delta)
		c = move_toward(c, 0.0, genome.curiosity_decay * delta)
		rec["fear"] = f
		rec["affinity"] = a
		rec["curiosity"] = c
		rec["age"] = age
		relations[tid] = rec
		if age > 20.0 and absf(f) < forget_t and absf(a) < forget_t and c < forget_t:
			to_erase.append(String(tid))
	for tid in to_erase:
		relations.erase(tid)
	memory["relations"] = relations


func evaluate(delta: float, genome: GenomeType, perception: Dictionary, memory: Dictionary) -> Dictionary:
	return step_brain(delta, genome, perception, memory)


static func step_brain(
	delta: float,
	genome: GenomeType,
	perception: Dictionary,
	memory: Dictionary
) -> Dictionary:
	var dt := clampf(delta, 0.0, 1.0) if is_finite(delta) else 0.0
	var self_pos: Vector3 = perception.get("self_pos", Vector3.ZERO)
	if not self_pos.is_finite():
		self_pos = Vector3.ZERO
	var self_forward: Vector3 = perception.get("self_forward", Vector3.FORWARD)
	if not self_forward.is_finite() or self_forward.length_squared() < 1e-6:
		self_forward = Vector3.FORWARD

	# Ensure required memory fields exist.
	if not memory.has("hunger"):
		memory["hunger"] = 0.25
	if not memory.has("energy"):
		memory["energy"] = 0.85
	if not memory.has("fear"):
		memory["fear"] = 0.0
	if not memory.has("curl_timer"):
		memory["curl_timer"] = 0.0
	if not memory.has("state"):
		memory["state"] = STATE_ROAM
	if not memory.has("state_dwell"):
		memory["state_dwell"] = 0.0
	if not memory.has("home_pos"):
		memory["home_pos"] = self_pos
	if not memory.has("roam_target"):
		memory["roam_target"] = self_pos
	if not memory.has("roam_timer"):
		memory["roam_timer"] = 0.0
	if not memory.has("rng_state"):
		memory["rng_state"] = 1337
	if not memory.has("relations"):
		memory["relations"] = {}

	var prev_state: StringName = memory["state"]
	var hunger := clampf(float(memory["hunger"]) + genome.hunger_rate * dt, 0.0, 1.0)
	var energy := float(memory["energy"])
	if prev_state == STATE_PERCH_REST or prev_state == STATE_SHELTER:
		energy = clampf(energy + 0.12 * dt, 0.0, 1.0)
	elif prev_state == STATE_PURSUE or prev_state == STATE_FLEE_THREAT:
		energy = clampf(energy - 0.05 * dt, 0.0, 1.0)
	else:
		energy = clampf(energy - 0.01 * dt, 0.0, 1.0)

	var global_fear := move_toward(float(memory["fear"]), 0.0, genome.fear_decay * dt)
	var curl_timer := maxf(float(memory["curl_timer"]) - dt, 0.0)
	decay_social_memory(memory, genome, dt)

	# Process physical impact stimulus.
	var impact := float(perception.get("impact_intensity", 0.0))
	if impact > 0.0:
		if genome.can_curl_defense and impact >= genome.curl_impact_threshold:
			curl_timer = maxf(curl_timer, genome.curl_duration_sec)
		else:
			global_fear = clampf(global_fear + impact * 0.7, 0.0, 1.0)

	# Extract nearest shelter.
	var shelters: Array = perception.get("shelters", [])
	var nearest_shelter_pos := Vector3.ZERO
	var nearest_shelter_id := ""
	var has_shelter := false
	if not shelters.is_empty():
		var sh: Dictionary = shelters[0]
		nearest_shelter_pos = sh.get("pos", Vector3.ZERO)
		nearest_shelter_id = String(sh.get("id", "shelter"))
		has_shelter = nearest_shelter_pos.is_finite()

	# Evaluate perceived creatures -> strongest threat & best prey.
	var creatures: Array = perception.get("creatures", [])
	var threat_score := 0.0
	var threat_pos := self_pos
	var threat_id := ""
	var prey_score := 0.0
	var prey_pos := self_pos
	var prey_id := ""
	var prey_dist := INF

	for cr in creatures:
		var cid := String(cr.get("id", ""))
		var cpos: Vector3 = cr.get("pos", Vector3.ZERO)
		if not cpos.is_finite():
			continue
		var cvel: Vector3 = cr.get("velocity", Vector3.ZERO)
		var cspeed := cvel.length() if cvel.is_finite() else 0.0
		if not genome.is_within_sight_cone(self_pos, self_forward, cpos, cspeed):
			continue
		var sp := StringName(str(cr.get("species_id", "")))
		var tags: PackedStringArray = cr.get("tags", PackedStringArray())
		var rel := genome.get_relation(sp, tags)
		var rel_int := genome.get_relation_intensity(sp, tags)
		var dist := maxf(self_pos.distance_to(cpos), 0.1)
		var prox := clampf(1.0 - (dist / maxf(genome.sight_range, 1.0)), 0.0, 1.0)

		var mem_fear := 0.0
		var mem_aff := 0.0
		var relations: Dictionary = memory["relations"]
		if relations.has(cid):
			mem_fear = float(relations[cid].get("fear", 0.0))
			mem_aff = float(relations[cid].get("affinity", 0.0))

		if rel == GenomeType.Relation.FLEE or mem_fear > 0.35:
			var sc := clampf(maxf(rel_int, mem_fear) * (0.55 + 0.45 * prox) * (1.2 - genome.base_bravery * 0.4), 0.0, 1.0)
			update_social_memory(memory, cid, genome, 0.08 * dt, 0.0, 0.0, cpos)
			if sc > threat_score:
				threat_score = sc
				threat_pos = cpos
				threat_id = cid
		elif rel == GenomeType.Relation.HUNT and mem_aff < 0.45:
			var sc := clampf(rel_int * (0.35 + 0.65 * hunger) * (0.45 + 0.55 * prox), 0.0, 1.0)
			if sc > prey_score:
				prey_score = sc
				prey_pos = cpos
				prey_id = cid
				prey_dist = dist

	# Evaluate light aversion / phototaxis.
	var lights: Array = perception.get("lights", [])
	var ambient_light := float(perception.get("ambient_light", 0.0))
	var brightest_light_pos := self_pos
	var brightest_light_id := ""
	var brightest_light_energy := 0.0
	if not lights.is_empty():
		var lt: Dictionary = lights[0]
		brightest_light_pos = lt.get("pos", self_pos)
		brightest_light_id = String(lt.get("id", "light"))
		brightest_light_energy = float(lt.get("effective_energy", lt.get("energy", 0.0)))

	var light_stress := 0.0
	if genome.light_aversion > 0.05:
		var exposure := maxf(ambient_light, brightest_light_energy)
		if exposure > 0.1:
			light_stress = clampf((exposure / maxf(genome.light_glare_threshold, 0.2)) * genome.light_aversion, 0.0, 1.0)

	# Evaluate loudest heard sound.
	var sounds: Array = perception.get("sounds", [])
	var sound_score := 0.0
	var sound_pos := self_pos
	var sound_id := ""
	if not sounds.is_empty():
		var snd: Dictionary = sounds[0]
		var eff := float(snd.get("effective_intensity", snd.get("intensity", 0.0)))
		if eff >= genome.hearing_threshold:
			sound_score = clampf(0.40 + (eff - genome.hearing_threshold) * 0.75 + genome.base_curiosity * 0.15, 0.0, 0.92)
			sound_pos = snd.get("pos", self_pos)
			sound_id = String(snd.get("id", "sound"))

	# Evaluate food / bait & phototactic forage.
	var foods: Array = perception.get("foods", [])
	var forage_score := 0.0
	var forage_pos := self_pos
	var forage_id := ""
	if not foods.is_empty():
		var fd: Dictionary = foods[0]
		var nut := clampf(float(fd.get("nutrition", 0.5)), 0.1, 2.0)
		forage_score = clampf((0.25 + hunger * 0.70) * clampf(nut, 0.3, 1.2), 0.0, 0.90)
		forage_pos = fd.get("pos", self_pos)
		forage_id = String(fd.get("id", "food"))

	if genome.light_attraction > 0.15 and brightest_light_energy > 0.05:
		var photo_score := clampf(genome.light_attraction * clampf(brightest_light_energy, 0.2, 1.0) * 0.85, 0.0, 0.88)
		if photo_score > forage_score:
			forage_score = photo_score
			forage_pos = brightest_light_pos
			forage_id = brightest_light_id

	# Compute utility scores for all 9 states.
	var scores: Dictionary = {}
	var targets: Dictionary = {}
	var target_ids: Dictionary = {}

	# 1. CURLED_DEFENSE
	scores[STATE_CURLED_DEFENSE] = 0.98 if (genome.can_curl_defense and curl_timer > 0.0) else 0.0
	targets[STATE_CURLED_DEFENSE] = self_pos
	target_ids[STATE_CURLED_DEFENSE] = ""

	# 2. FLEE_THREAT
	var flee_raw := maxf(threat_score, global_fear)
	if light_stress >= 0.85 and not has_shelter:
		flee_raw = maxf(flee_raw, light_stress * 0.92)
	var flee_dir := (self_pos - (threat_pos if threat_score >= light_stress else brightest_light_pos))
	if flee_dir.length_squared() < 1e-4:
		flee_dir = -self_forward
	var flee_target := self_pos + flee_dir.normalized() * 8.0
	scores[STATE_FLEE_THREAT] = clampf(flee_raw * 0.95, 0.0, 0.96) if flee_raw >= 0.30 else 0.0
	targets[STATE_FLEE_THREAT] = flee_target
	target_ids[STATE_FLEE_THREAT] = threat_id if threat_id != "" else brightest_light_id

	# 3. SHELTER
	var shelter_score := 0.0
	if has_shelter:
		var shelter_drive := maxf(light_stress, global_fear * 0.9)
		if shelter_drive >= 0.35:
			shelter_score = clampf(0.45 + shelter_drive * 0.50, 0.0, 0.94)
	scores[STATE_SHELTER] = shelter_score
	targets[STATE_SHELTER] = nearest_shelter_pos if has_shelter else self_pos
	target_ids[STATE_SHELTER] = nearest_shelter_id

	# 4. PURSUE & 5. STALK_PREY
	var pursue_range := maxf(genome.sight_range * 0.45, 3.0)
	if prey_score > 0.15 and prey_dist <= pursue_range:
		scores[STATE_PURSUE] = clampf(0.50 + prey_score * 0.42, 0.0, 0.92)
		scores[STATE_STALK_PREY] = clampf(prey_score * 0.65, 0.0, 0.80)
	elif prey_score > 0.15:
		scores[STATE_PURSUE] = 0.0
		scores[STATE_STALK_PREY] = clampf(0.38 + prey_score * 0.45, 0.0, 0.85)
	else:
		scores[STATE_PURSUE] = 0.0
		scores[STATE_STALK_PREY] = 0.0
	targets[STATE_PURSUE] = prey_pos
	target_ids[STATE_PURSUE] = prey_id
	targets[STATE_STALK_PREY] = prey_pos
	target_ids[STATE_STALK_PREY] = prey_id

	# 6. INVESTIGATE_SOUND
	scores[STATE_INVESTIGATE_SOUND] = sound_score
	targets[STATE_INVESTIGATE_SOUND] = sound_pos
	target_ids[STATE_INVESTIGATE_SOUND] = sound_id

	# 7. FORAGE
	scores[STATE_FORAGE] = forage_score
	targets[STATE_FORAGE] = forage_pos
	target_ids[STATE_FORAGE] = forage_id

	# 8. PERCH_REST
	var rest_score := 0.0
	if energy < genome.rest_threshold:
		rest_score = clampf(0.42 + (genome.rest_threshold - energy) * 1.4, 0.0, 0.82)
	scores[STATE_PERCH_REST] = rest_score
	targets[STATE_PERCH_REST] = memory["home_pos"] if has_shelter == false else nearest_shelter_pos
	target_ids[STATE_PERCH_REST] = ""

	# 9. ROAM (deterministic LCG wander around home_pos)
	var roam_timer := float(memory["roam_timer"]) - dt
	var roam_target: Vector3 = memory["roam_target"]
	if roam_timer <= 0.0 or self_pos.distance_to(roam_target) < 1.0:
		var r1 := _next_rand_signed(memory)
		var r2 := _next_rand_signed(memory)
		var home: Vector3 = memory["home_pos"]
		roam_target = home + Vector3(r1 * 6.0, 0.0, r2 * 6.0)
		roam_timer = 4.0
	memory["roam_target"] = roam_target
	memory["roam_timer"] = roam_timer
	scores[STATE_ROAM] = 0.22
	targets[STATE_ROAM] = roam_target
	target_ids[STATE_ROAM] = ""

	# Select highest-utility state with gentle hysteresis (bypassed for emergency states).
	var dwell := float(memory["state_dwell"])
	var best_state := STATE_ROAM
	var best_score := -1.0
	for st in ALL_STATES:
		var sc: float = float(scores.get(st, 0.0))
		if st == prev_state and dwell < MIN_DWELL_SEC and sc > 0.0:
			sc += HYSTERESIS_BONUS
		if sc > best_score:
			best_score = sc
			best_state = st

	# Persist updated memory.
	memory["hunger"] = hunger
	memory["energy"] = energy
	memory["fear"] = global_fear
	memory["curl_timer"] = curl_timer
	if best_state == prev_state:
		memory["state_dwell"] = dwell + dt
	else:
		memory["state"] = best_state
		memory["state_dwell"] = 0.0

	var out_pos: Vector3 = targets.get(best_state, self_pos)
	if not out_pos.is_finite():
		out_pos = self_pos

	return {
		"state": best_state,
		"target_pos": out_pos,
		"urgency": clampf(float(scores.get(best_state, 0.0)), 0.0, 1.0),
		"target_id": String(target_ids.get(best_state, "")),
		"scores": scores,
	}


static func _next_rand_signed(memory: Dictionary) -> float:
	# Pure deterministic LCG (Numerical Recipes constants, 31-bit safe).
	var s := int(memory.get("rng_state", 1337))
	s = (s * 1103515245 + 12345) & 0x7fffffff
	memory["rng_state"] = s
	return (float(s) / 2147483647.0) * 2.0 - 1.0


static func _evict_weakest_relation(relations: Dictionary) -> void:
	var weakest_key := ""
	var weakest_mag := INF
	for k in relations.keys():
		var rec: Dictionary = relations[k]
		var mag := absf(float(rec.get("fear", 0.0))) + absf(float(rec.get("affinity", 0.0))) + float(rec.get("curiosity", 0.0)) * 0.5
		if mag < weakest_mag:
			weakest_mag = mag
			weakest_key = String(k)
	if weakest_key != "":
		relations.erase(weakest_key)
