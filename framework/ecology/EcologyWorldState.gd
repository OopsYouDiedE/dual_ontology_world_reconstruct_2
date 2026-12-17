class_name EcologyWorldState
extends Node
## Spatial stimulus blackboard and off-screen abstract migration coordinator.
## Tracks decaying sound impulses, active light sources, food/bait nodes,
## shelters, live creature poses, and zone-level abstract ecology migration.

signal sound_emitted(event: Dictionary)
signal abstract_migrated(entity_id: StringName, from_zone: StringName, to_zone: StringName)

@export_range(0.5, 15.0, 0.25, "suffix:s") var sound_ttl_sec: float = 4.0
@export_range(8, 256, 8) var max_sound_events: int = 64
@export_range(0.25, 10.0, 0.25, "suffix:s") var abstract_tick_interval_sec: float = 2.0
@export_range(0.05, 2.0, 0.05) var migration_utility_margin: float = 0.35

var _next_id: int = 1
var _sounds: Array[Dictionary] = []
var _lights: Dictionary = {}
var _foods: Dictionary = {}
var _shelters: Dictionary = {}
var _creatures: Dictionary = {}
var _zones: Dictionary = {}
var _abstract_entities: Dictionary = {}
var _abstract_accum: float = 0.0


func _physics_process(delta: float) -> void:
	step_world(delta)


func step_world(delta: float) -> void:
	var dt := clampf(delta, 0.0, 1.0)
	if dt <= 0.0:
		return

	# Decay and prune sound impulses.
	var i := _sounds.size() - 1
	while i >= 0:
		var ev: Dictionary = _sounds[i]
		var age: float = float(ev.get("age", 0.0)) + dt
		var ttl: float = maxf(float(ev.get("ttl", sound_ttl_sec)), 0.05)
		if age >= ttl:
			_sounds.remove_at(i)
		else:
			ev["age"] = age
			var decay := clampf(1.0 - (age / ttl), 0.0, 1.0)
			ev["intensity"] = float(ev.get("initial_intensity", 0.0)) * decay
			_sounds[i] = ev
		i -= 1

	# Prune freed food nodes and refresh live Node3D positions.
	var stale_foods: Array = []
	for key in _foods.keys():
		var food: Dictionary = _foods[key]
		var node: Variant = food.get("node", null)
		if node != null:
			if not is_instance_valid(node):
				stale_foods.append(key)
				continue
			if node is Node3D and node.is_inside_tree():
				food["pos"] = node.global_position
				_foods[key] = food
	for key in stale_foods:
		_foods.erase(key)

	# Refresh live light source positions when bound to Node3D.
	var stale_lights: Array = []
	for key in _lights.keys():
		var light: Dictionary = _lights[key]
		var src: Variant = light.get("source", null)
		if src is Object:
			if not is_instance_valid(src):
				stale_lights.append(key)
				continue
			if src is Node3D and src.is_inside_tree():
				light["pos"] = src.global_position
				_lights[key] = light
	for key in stale_lights:
		_lights.erase(key)

	# Advance off-screen abstract migration on fixed cadence.
	_abstract_accum += dt
	var interval := maxf(abstract_tick_interval_sec, 0.1)
	if _abstract_accum >= interval:
		var elapsed := _abstract_accum
		_abstract_accum = 0.0
		tick_abstract_migration(elapsed)


func emit_sound(pos: Vector3, radius: float, intensity: float, source_id: Variant = &"") -> Dictionary:
	var safe_pos := pos if pos.is_finite() else Vector3.ZERO
	var safe_radius := maxf(radius, 0.1) if is_finite(radius) else 1.0
	var safe_intensity := clampf(intensity, 0.0, 2.0) if is_finite(intensity) else 0.0
	var ev := {
		"id": _alloc_id("snd"),
		"pos": safe_pos,
		"radius": safe_radius,
		"intensity": safe_intensity,
		"initial_intensity": safe_intensity,
		"source_id": _to_id_string(source_id),
		"age": 0.0,
		"ttl": maxf(sound_ttl_sec, 0.1),
	}
	_sounds.append(ev)
	if _sounds.size() > max_sound_events:
		_sounds.pop_front()
	sound_emitted.emit(ev)
	return ev


func register_light(pos: Vector3, radius: float, energy: float, source: Variant = null) -> StringName:
	var key := _resolve_key(source, "light")
	var safe_pos := pos if pos.is_finite() else Vector3.ZERO
	var safe_radius := maxf(radius, 0.1) if is_finite(radius) else 1.0
	var safe_energy := maxf(energy, 0.0) if is_finite(energy) else 0.0
	_lights[key] = {
		"id": String(key),
		"pos": safe_pos,
		"radius": safe_radius,
		"energy": safe_energy,
		"source": source,
		"active": safe_energy > 0.0,
	}
	return key


func unregister_light(key_or_source: Variant) -> void:
	if _lights.has(key_or_source):
		_lights.erase(key_or_source)
		return
	var key := _resolve_key(key_or_source, "light", false)
	if key != &"" and _lights.has(key):
		_lights.erase(key)


func register_food(node: Node, nutrition: float, pos: Vector3 = Vector3.ZERO, food_id: Variant = &"") -> StringName:
	var key: StringName
	if String(food_id) != "":
		key = StringName(str(food_id))
	elif node != null:
		key = _resolve_key(node, "food")
	else:
		key = _alloc_id("food")

	var resolved_pos := pos
	if resolved_pos == Vector3.ZERO and node is Node3D and node.is_inside_tree():
		resolved_pos = node.global_position
	if not resolved_pos.is_finite():
		resolved_pos = Vector3.ZERO

	_foods[key] = {
		"id": String(key),
		"node": node,
		"nutrition": clampf(nutrition, 0.0, 2.0) if is_finite(nutrition) else 0.5,
		"pos": resolved_pos,
		"consumed": false,
	}
	return key


func unregister_food(key_or_node: Variant) -> void:
	if _foods.has(key_or_node):
		_foods.erase(key_or_node)
		return
	for key in _foods.keys():
		if _foods[key].get("node", null) == key_or_node:
			_foods.erase(key)
			return


func register_shelter(pos: Vector3, radius: float, id: Variant = &"") -> StringName:
	var key := StringName(str(id)) if String(id) != "" else _alloc_id("shelter")
	var safe_pos := pos if pos.is_finite() else Vector3.ZERO
	var safe_radius := maxf(radius, 0.25) if is_finite(radius) else 1.0
	_shelters[key] = {
		"id": String(key),
		"pos": safe_pos,
		"radius": safe_radius,
	}
	return key


func unregister_shelter(id: Variant) -> void:
	var key := StringName(str(id))
	_shelters.erase(key)


func register_creature(
	entity_id: StringName,
	species_id: StringName,
	pos: Vector3,
	mass_kg: float = 14.0,
	tags: PackedStringArray = PackedStringArray(),
	node: Node = null
) -> void:
	var safe_pos := pos if pos.is_finite() else Vector3.ZERO
	_creatures[entity_id] = {
		"id": String(entity_id),
		"species_id": species_id,
		"pos": safe_pos,
		"mass_kg": maxf(mass_kg, 0.1) if is_finite(mass_kg) else 14.0,
		"tags": tags,
		"node": node,
	}


func unregister_creature(entity_id: StringName) -> void:
	_creatures.erase(entity_id)


func query_stimuli(pos: Vector3, sense_radius: float, exclude_id: Variant = &"") -> Dictionary:
	var origin := pos if pos.is_finite() else Vector3.ZERO
	var radius := maxf(sense_radius, 0.1) if is_finite(sense_radius) else 10.0
	var skip_id := _to_id_string(exclude_id)

	var sounds: Array[Dictionary] = []
	for ev in _sounds:
		if skip_id != "" and String(ev.get("source_id", "")) == skip_id:
			continue
		var ev_pos: Vector3 = ev.get("pos", Vector3.ZERO)
		var dist := origin.distance_to(ev_pos)
		var reach := maxf(float(ev.get("radius", 1.0)), 0.1)
		if dist > radius and dist > reach:
			continue
		if dist > reach:
			continue
		var atten := clampf(1.0 - (dist / reach), 0.0, 1.0)
		var eff := float(ev.get("intensity", 0.0)) * atten
		if eff <= 0.001:
			continue
		var rec := ev.duplicate()
		rec["distance"] = dist
		rec["effective_intensity"] = eff
		sounds.append(rec)
	sounds.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.get("effective_intensity", 0.0)) > float(b.get("effective_intensity", 0.0))
	)

	var lights: Array[Dictionary] = []
	var ambient_light := 0.0
	for key in _lights.keys():
		var lt: Dictionary = _lights[key]
		if not bool(lt.get("active", true)):
			continue
		var l_pos: Vector3 = lt.get("pos", Vector3.ZERO)
		var l_rad := maxf(float(lt.get("radius", 1.0)), 0.1)
		var dist := origin.distance_to(l_pos)
		if dist > radius and dist > l_rad:
			continue
		var atten := clampf(1.0 - (dist / l_rad), 0.0, 1.0)
		var eff_energy := float(lt.get("energy", 0.0)) * atten
		ambient_light += eff_energy
		var rec := lt.duplicate()
		rec["distance"] = dist
		rec["effective_energy"] = eff_energy
		lights.append(rec)
	lights.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.get("effective_energy", 0.0)) > float(b.get("effective_energy", 0.0))
	)

	var foods: Array[Dictionary] = []
	for key in _foods.keys():
		var fd: Dictionary = _foods[key]
		if bool(fd.get("consumed", false)):
			continue
		var f_pos: Vector3 = fd.get("pos", Vector3.ZERO)
		var dist := origin.distance_to(f_pos)
		if dist > radius:
			continue
		var rec := fd.duplicate()
		rec["distance"] = dist
		foods.append(rec)
	foods.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.get("distance", 0.0)) < float(b.get("distance", 0.0))
	)

	var shelters: Array[Dictionary] = []
	for key in _shelters.keys():
		var sh: Dictionary = _shelters[key]
		var s_pos: Vector3 = sh.get("pos", Vector3.ZERO)
		var dist := origin.distance_to(s_pos)
		if dist > radius * 2.0:
			continue
		var rec := sh.duplicate()
		rec["distance"] = dist
		shelters.append(rec)
	shelters.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.get("distance", 0.0)) < float(b.get("distance", 0.0))
	)

	var creatures: Array[Dictionary] = []
	for key in _creatures.keys():
		var cr: Dictionary = _creatures[key]
		if skip_id != "" and String(cr.get("id", "")) == skip_id:
			continue
		var c_pos: Vector3 = cr.get("pos", Vector3.ZERO)
		var dist := origin.distance_to(c_pos)
		if dist > radius:
			continue
		var rec := cr.duplicate()
		rec["distance"] = dist
		creatures.append(rec)
	creatures.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.get("distance", 0.0)) < float(b.get("distance", 0.0))
	)

	return {
		"sounds": sounds,
		"lights": lights,
		"foods": foods,
		"shelters": shelters,
		"creatures": creatures,
		"ambient_light": ambient_light,
	}


# --- Off-Screen Abstract Migration ---

func register_zone(zone_id: StringName, neighbors: Array = [], props: Dictionary = {}) -> void:
	var open_edges: Dictionary = {}
	var norm_neighbors: Array[StringName] = []
	for nb in neighbors:
		var nb_sn := StringName(str(nb))
		norm_neighbors.append(nb_sn)
		open_edges[nb_sn] = true
	var banned: Array[StringName] = []
	for sp in props.get("banned_species", []):
		banned.append(StringName(str(sp)))
	_zones[zone_id] = {
		"id": zone_id,
		"neighbors": norm_neighbors,
		"open_edges": open_edges,
		"light_level": clampf(float(props.get("light_level", 0.4)), 0.0, 1.0),
		"food_density": clampf(float(props.get("food_density", 0.5)), 0.0, 1.0),
		"banned_species": banned,
	}


func set_zone_edge_passable(zone_a: StringName, zone_b: StringName, passable: bool) -> void:
	if _zones.has(zone_a):
		var za: Dictionary = _zones[zone_a]
		var edges_a: Dictionary = za["open_edges"]
		edges_a[zone_b] = passable
	if _zones.has(zone_b):
		var zb: Dictionary = _zones[zone_b]
		var edges_b: Dictionary = zb["open_edges"]
		edges_b[zone_a] = passable


func register_abstract_entity(
	entity_id: StringName,
	species_id: StringName,
	zone_id: StringName,
	traits: Dictionary = {}
) -> void:
	_abstract_entities[entity_id] = {
		"id": entity_id,
		"species_id": species_id,
		"zone_id": zone_id,
		"home_zone_id": zone_id,
		"hunger": clampf(float(traits.get("hunger", 0.3)), 0.0, 1.0),
		"light_preference": clampf(float(traits.get("light_preference", 0.0)), -1.0, 1.0),
		"predator_species": traits.get("predator_species", []),
		"prey_species": traits.get("prey_species", []),
	}


func get_abstract_entity(entity_id: StringName) -> Dictionary:
	return _abstract_entities.get(entity_id, {})


func tick_abstract_migration(elapsed_sec: float = 2.0) -> Array[Dictionary]:
	var migrations: Array[Dictionary] = []
	if _zones.is_empty() or _abstract_entities.is_empty():
		return migrations

	var dt := maxf(elapsed_sec, 0.0)
	var keys := _abstract_entities.keys()
	keys.sort()

	for entity_id in keys:
		var ent: Dictionary = _abstract_entities[entity_id]
		ent["hunger"] = clampf(float(ent.get("hunger", 0.3)) + 0.01 * dt, 0.0, 1.0)
		var cur_zone_id: StringName = ent.get("zone_id", &"")
		if not _zones.has(cur_zone_id):
			continue
		var cur_zone: Dictionary = _zones[cur_zone_id]
		var cur_score := _score_zone_for_entity(ent, cur_zone_id)

		var best_zone_id := cur_zone_id
		var best_score := cur_score
		var open_edges: Dictionary = cur_zone.get("open_edges", {})
		for nb_id in cur_zone.get("neighbors", []):
			if not bool(open_edges.get(nb_id, true)):
				continue
			if not _zones.has(nb_id):
				continue
			var nb_zone: Dictionary = _zones[nb_id]
			var banned: Array = nb_zone.get("banned_species", [])
			if banned.has(ent.get("species_id", &"")):
				continue
			var score := _score_zone_for_entity(ent, nb_id)
			if score > best_score + migration_utility_margin:
				best_score = score
				best_zone_id = nb_id

		if best_zone_id != cur_zone_id:
			ent["zone_id"] = best_zone_id
			_abstract_entities[entity_id] = ent
			var rec := {
				"entity_id": entity_id,
				"from_zone": cur_zone_id,
				"to_zone": best_zone_id,
			}
			migrations.append(rec)
			abstract_migrated.emit(entity_id, cur_zone_id, best_zone_id)

	return migrations


func _score_zone_for_entity(ent: Dictionary, zone_id: StringName) -> float:
	var zone: Dictionary = _zones[zone_id]
	var light_lvl: float = float(zone.get("light_level", 0.4))
	var food_dens: float = float(zone.get("food_density", 0.5))
	var light_pref: float = float(ent.get("light_preference", 0.0))
	var hunger: float = float(ent.get("hunger", 0.3))
	var predators: Array = ent.get("predator_species", [])
	var preys: Array = ent.get("prey_species", [])
	var self_id: StringName = ent.get("id", &"")
	var self_sp: StringName = ent.get("species_id", &"")

	var predator_count := 0
	var prey_count := 0
	var same_count := 0
	for other_id in _abstract_entities.keys():
		if other_id == self_id:
			continue
		var other: Dictionary = _abstract_entities[other_id]
		if other.get("zone_id", &"") != zone_id:
			continue
		var other_sp: StringName = other.get("species_id", &"")
		if predators.has(other_sp) or predators.has(String(other_sp)):
			predator_count += 1
		if preys.has(other_sp) or preys.has(String(other_sp)):
			prey_count += 1
		if other_sp == self_sp:
			same_count += 1

	var niche_light := 1.0 - absf((light_pref * 0.5 + 0.5) - light_lvl)
	var score := niche_light * 0.5 + food_dens * (0.4 + hunger * 0.6)
	score += float(prey_count) * (0.35 + hunger * 0.4)
	score -= float(predator_count) * 1.25
	score -= float(same_count) * 0.20
	return score


func _alloc_id(prefix: String) -> StringName:
	var out := StringName("%s_%d" % [prefix, _next_id])
	_next_id += 1
	return out


func _resolve_key(source: Variant, prefix: String, create_if_null: bool = true) -> StringName:
	if source == null:
		return _alloc_id(prefix) if create_if_null else &""
	if source is StringName:
		return source
	if source is String:
		return StringName(source)
	if source is Object:
		return StringName("%s_%d" % [prefix, source.get_instance_id()])
	return StringName("%s_%s" % [prefix, str(source)])


static func _to_id_string(v: Variant) -> String:
	if v == null:
		return ""
	if v is Object:
		return str(v.get_instance_id())
	return String(v)
