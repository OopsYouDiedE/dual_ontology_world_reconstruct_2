@tool
class_name CreatureGenome
extends Resource
## Data-driven species profile for the Rain World-style ecological AI core.
## Encodes sensory envelopes, physical mass/speed, metabolic drives, and
## asymmetric inter-species relationships without hardcoding player-only rules.

enum Relation {
	IGNORE = 0,
	HUNT = 1,
	FLEE = 2,
	COMPETE = 3,
	SYMBIOTIC = 4,
	CURIOSITY = 5,
}

@export_group("Identity & Ecological Tags")
@export var species_id: StringName = &"generic_creature"
@export var display_name: String = ""
@export var ecological_guild: StringName = &"scavenger"
@export var predator_tags: PackedStringArray = PackedStringArray()
@export var prey_tags: PackedStringArray = PackedStringArray()
@export var food_tags: PackedStringArray = PackedStringArray(["food", "bait"])

@export_group("Sensory Envelope")
@export_range(0.5, 60.0, 0.5, "suffix:m") var sight_range: float = 14.0
@export_range(10.0, 360.0, 1.0, "suffix:°") var sight_cone_deg: float = 110.0
@export_range(0.0, 15.0, 0.25, "suffix:m") var peripheral_range: float = 3.5
@export_range(0.1, 3.0, 0.05) var motion_sensitivity: float = 1.0
@export_range(0.01, 1.0, 0.01) var hearing_threshold: float = 0.25
@export_range(1.0, 60.0, 0.5, "suffix:m") var hearing_range: float = 22.0
@export_range(0.0, 1.0, 0.05) var light_aversion: float = 0.0
@export_range(0.0, 1.0, 0.05) var light_attraction: float = 0.0
@export_range(0.2, 10.0, 0.1) var light_glare_threshold: float = 2.5

@export_group("Physics & Locomotion")
@export_range(0.2, 300.0, 0.5, "suffix:kg") var mass_kg: float = 14.0
@export_range(0.1, 2.5, 0.05) var buoyancy_factor: float = 0.9
@export_range(0.5, 250.0, 0.5, "suffix:kg") var max_movable_mass_kg: float = 12.0
@export_range(2.0, 400.0, 1.0, "suffix:N·s") var knockdown_impulse_ns: float = 24.0
@export_range(0.2, 16.0, 0.1, "suffix:m/s") var speed: float = 3.2
@export_range(0.2, 12.0, 0.1, "suffix:m/s") var roam_speed: float = 2.0
@export_range(0.2, 12.0, 0.1, "suffix:m/s") var stalk_speed: float = 2.4
@export_range(0.5, 16.0, 0.1, "suffix:m/s") var pursue_speed: float = 4.8
@export_range(0.5, 18.0, 0.1, "suffix:m/s") var flee_speed: float = 5.4
@export var can_fly: bool = false
@export var can_swim: bool = false
@export var can_curl_defense: bool = false
@export_range(0.1, 2.0, 0.05) var curl_impact_threshold: float = 0.55
@export_range(0.5, 15.0, 0.25, "suffix:s") var curl_duration_sec: float = 4.0

@export_group("Drives & Social Memory")
@export_range(0.0, 0.5, 0.005) var hunger_rate: float = 0.015
@export_range(0.0, 1.0, 0.01) var fear_decay: float = 0.08
@export_range(0.0, 1.0, 0.01) var curiosity_decay: float = 0.10
@export_range(0.0, 0.5, 0.005) var affinity_decay: float = 0.02
@export_range(0.05, 0.5, 0.05) var memory_forget_threshold: float = 0.25
@export_range(0.3, 0.95, 0.05) var memory_lock_threshold: float = 0.50
@export_range(0.0, 1.0, 0.05) var base_curiosity: float = 0.35
@export_range(0.0, 1.0, 0.05) var base_bravery: float = 0.45
@export_range(0.05, 0.8, 0.05) var rest_threshold: float = 0.30

@export_group("Inter-Species Relationship Matrix")
## Maps other species_id (StringName or String) to either a Relation enum int
## or a Dictionary { "type": Relation, "intensity": float }.
@export var inter_species_relations: Dictionary = {}


func get_sight_half_angle_rad() -> float:
	return deg_to_rad(clampf(sight_cone_deg, 10.0, 360.0) * 0.5)


func net_light_preference() -> float:
	return clampf(light_attraction - light_aversion, -1.0, 1.0)


func get_relation(other_species: StringName, other_tags: PackedStringArray = PackedStringArray()) -> int:
	var key_sn := other_species
	var key_str := String(other_species)
	var entry: Variant = null
	if inter_species_relations.has(key_sn):
		entry = inter_species_relations[key_sn]
	elif inter_species_relations.has(key_str):
		entry = inter_species_relations[key_str]
	if entry != null:
		if entry is Dictionary:
			return int(entry.get("type", Relation.IGNORE))
		return int(entry)

	if _matches_tag_list(predator_tags, key_str, other_tags):
		return Relation.FLEE
	if _matches_tag_list(prey_tags, key_str, other_tags):
		return Relation.HUNT
	return Relation.IGNORE


func get_relation_intensity(other_species: StringName, other_tags: PackedStringArray = PackedStringArray()) -> float:
	var key_sn := other_species
	var key_str := String(other_species)
	var entry: Variant = null
	if inter_species_relations.has(key_sn):
		entry = inter_species_relations[key_sn]
	elif inter_species_relations.has(key_str):
		entry = inter_species_relations[key_str]
	if entry is Dictionary:
		return clampf(float(entry.get("intensity", 0.75)), 0.0, 1.0)
	if entry != null:
		return 0.0 if int(entry) == Relation.IGNORE else 0.75

	var rel := get_relation(other_species, other_tags)
	return 0.0 if rel == Relation.IGNORE else 0.75


func is_within_sight_cone(origin: Vector3, forward: Vector3, target_pos: Vector3, target_speed: float = 0.0) -> bool:
	if not (origin.is_finite() and forward.is_finite() and target_pos.is_finite()):
		return false
	var to_target := target_pos - origin
	var dist := to_target.length()
	if dist <= maxf(peripheral_range, 0.05):
		return true
	var motion_mult := clampf(0.65 + clampf(target_speed, 0.0, 8.0) * 0.12 * motion_sensitivity, 0.4, 2.0)
	var effective_range := maxf(sight_range, 0.1) * motion_mult
	if dist > effective_range:
		return false
	if sight_cone_deg >= 359.0:
		return true
	var fwd := forward.normalized() if forward.length_squared() > 1e-6 else Vector3.FORWARD
	var dir := to_target / dist
	var cos_half := cos(get_sight_half_angle_rad())
	return fwd.dot(dir) >= cos_half


func validate() -> bool:
	return (
		species_id != &""
		and is_finite(sight_range) and sight_range > 0.0
		and is_finite(sight_cone_deg) and sight_cone_deg > 0.0
		and is_finite(hearing_threshold) and hearing_threshold >= 0.0
		and is_finite(mass_kg) and mass_kg > 0.0
		and is_finite(speed) and speed > 0.0
		and is_finite(hunger_rate) and hunger_rate >= 0.0
		and is_finite(fear_decay) and fear_decay >= 0.0
	)


static func _matches_tag_list(list: PackedStringArray, species_str: String, extra_tags: PackedStringArray) -> bool:
	if list.is_empty():
		return false
	for tag in list:
		if tag == species_str:
			return true
		for extra in extra_tags:
			if tag == extra:
				return true
	return false
