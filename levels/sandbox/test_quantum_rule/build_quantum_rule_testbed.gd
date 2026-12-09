extends SceneTree
## Builds levels/sandbox/test_quantum_rule/test_quantum_rule.tscn — the resident quantum rule (S-02) testbed:
## both lifecycles (one-shot lock, cyclic order) and the three anchors (light circuit, mirror
## frustum, snapshot), every piece authored as a scene node. No director is authored: the rule
## wakes on the "quantum" tags and makes its own. Spec: docs/design/world-rules-quantum-spin.md §2.
##   Godot --headless --path . -s levels/sandbox/test_quantum_rule/build_quantum_rule_testbed.gd
##
## Plan (x → east, z → south; walls 0.2 m on the lines; 3 m ceiling):
##   foyer      x 0–9, z 0–8. Work light (glow only) over the south half: the north wall stays dark.
##   vault      north wall, x 4.5: one-shot door-or-wall, starts as wall, drift 4 s. The VAULT
##              CIRCUIT lamp (bracket left of it, switch at 1.15 m) is a light-circuit anchor:
##              lit = held from anywhere. Through it: the gallery (x 3.5–5.5, z -3–0).
##   side door  east wall, z 3.5: cyclic Wall → Door → Grate. Behind it the annex (x 9–13,
##              z 1.5–5.5) with its own way out (SERVICE STAIRS, south).
##   mirror     west wall, z 3.4 (pane centre 1.4 m): stand on the mark (1.7, 3.4) and look in — it
##              shows the side door behind you and holds it (mirror-frustum anchor).
##   chalkboard west wall, z 5.8: cyclic Blank → Half → Code under its own picture light; the
##              photograph to its right (z 7.0) pins it (snapshot anchor). Strongbox at (2.4, 7.4).
##   exits      STAIRS through the west wall at z 1.2 (a landing); SERVICE STAIRS from the annex.
##   start      (5.5, 6.9) facing north. Reset bell on the desk at (7.4, 7.35).

const OUT := "res://levels/sandbox/test_quantum_rule/test_quantum_rule.tscn"
const Kit := preload("res://levels/sandbox/ObservationBuildKit.gd")
const Structure := preload("res://world/structure/LevelStructure3D.gd")
const LevelScript := preload("res://levels/sandbox/test_quantum_rule/QuantumRuleTestbedLevel.gd")
const Player := preload("res://gameplay/player/ShoulderPlayer3D.gd")
const Quantum := preload("res://world/observation/QuantumSubject.gd")
const Anchor := preload("res://world/observation/QuantumAnchor3D.gd")

const FOYER := Vector2(9.0, 8.0)
const DOOR_W := 1.0
const DOOR_H := 2.1
const VAULT_X := 4.5
const SIDE_Z := 3.5
const STAIRS_Z := 1.2
const MIRROR_Z := 3.4
const BOARD_Z := 5.8

var scene: Node3D
var kit: Kit

func _initialize() -> void:
	build()
	if scene != null:
		scene.free()
	quit()

func build() -> void:
	scene = Structure.new()
	scene.name = "QuantumRuleTestbed"
	scene.template_id = "quantum_rule_testbed"
	scene.room_label = "Quantum Rule Testbed"
	scene.lot_size = 16
	kit = Kit.new(scene, 3.0)
	kit.put(scene, LevelScript.new(), "Level")
	var env := WorldEnvironment.new()
	var we := Environment.new()
	we.background_mode = Environment.BG_COLOR
	we.background_color = Color("06080c")
	we.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.ambient_light_color = Color("1a2230")
	we.ambient_light_energy = 0.16
	we.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment = we
	kit.put(scene.get_node("Level"), env, "WorldEnvironment")

	# ── shell ──
	var plaster: Material = Kit.finish("8a8577", 0.9)
	var floor_mat: Material = Kit.finish("4d3a2c", 0.65, true)
	var ceil_mat: Material = Kit.finish("6b675e", 0.95)
	var tile: Material = Kit.finish("5d5f5c", 0.8)
	kit.floor_room("foyer", 0, 0, FOYER.x, FOYER.y, floor_mat, ceil_mat)
	kit.floor_room("gallery", 3.5, -3.0, 5.5, 0.0, floor_mat, ceil_mat)
	kit.floor_room("stairwell", -1.8, 0.3, 0.0, 2.1, tile, ceil_mat)
	kit.floor_room("annex", 9.0, 1.5, 13.0, 5.5, tile, ceil_mat)
	kit.floor_room("service_stair", 10.2, 5.5, 11.8, 7.0, tile, ceil_mat)
	var opening := DOOR_W + 0.1
	kit.wall("N_Foyer", Vector2(0, 0), Vector2(FOYER.x, 0), plaster, [[VAULT_X, opening, 0.0, DOOR_H + 0.05]])
	kit.wall("S_Foyer", Vector2(0, FOYER.y), Vector2(FOYER.x, FOYER.y), plaster)
	var west: Node3D = kit.wall("W_Foyer", Vector2(0, 0), Vector2(0, FOYER.y), plaster, [[STAIRS_Z, opening, 0.0, DOOR_H + 0.05]])
	kit.wall("E_Foyer", Vector2(FOYER.x, 0), Vector2(FOYER.x, FOYER.y), plaster, [[SIDE_Z, opening, 0.0, DOOR_H + 0.05]])
	kit.wall("W_Gallery", Vector2(3.5, -3.0), Vector2(3.5, 0), plaster)
	kit.wall("E_Gallery", Vector2(5.5, -3.0), Vector2(5.5, 0), plaster)
	kit.wall("N_Gallery", Vector2(3.5, -3.0), Vector2(5.5, -3.0), plaster)
	kit.wall("N_Stairwell", Vector2(-1.8, 0.3), Vector2(0, 0.3), plaster)
	kit.wall("S_Stairwell", Vector2(-1.8, 2.1), Vector2(0, 2.1), plaster)
	kit.wall("W_Stairwell", Vector2(-1.8, 0.3), Vector2(-1.8, 2.1), plaster)
	kit.wall("N_Annex", Vector2(9.0, 1.5), Vector2(13.0, 1.5), plaster)
	kit.wall("E_Annex", Vector2(13.0, 1.5), Vector2(13.0, 5.5), plaster)
	kit.wall("S_Annex", Vector2(9.0, 5.5), Vector2(13.0, 5.5), plaster, [[2.0, opening, 0.0, DOOR_H + 0.05]])
	kit.wall("W_Service", Vector2(10.2, 5.5), Vector2(10.2, 7.0), plaster)
	kit.wall("E_Service", Vector2(11.8, 5.5), Vector2(11.8, 7.0), plaster)
	kit.wall("S_Service", Vector2(10.2, 7.0), Vector2(11.8, 7.0), plaster)
	var shell := kit.group("Shell")
	var step_mat := Kit.finish("6e6a62", 0.85)
	for i in 4:
		kit.solid_box(shell, "StairStep%d" % i, Vector3(0.3, 0.17 * (i + 1), 1.6), Vector3(-0.75 - 0.3 * i, 0.085 * (i + 1), 1.2), step_mat)
		kit.solid_box(shell, "ServiceStep%d" % i, Vector3(1.4, 0.17 * (i + 1), 0.3), Vector3(11.0, 0.085 * (i + 1), 5.95 + 0.3 * i), step_mat)
	kit.put(shell, _omni("9fb6d6", 0.55, 3.0), "StairsBulb", Vector3(-0.9, 2.6, 1.2))
	kit.put(shell, _omni("9fb6d6", 0.5, 2.6), "ServiceBulb", Vector3(11.0, 2.6, 6.3))
	kit.put(shell, _omni("b9c6d2", 0.45, 4.2), "AnnexLight", Vector3(11.0, 2.6, 3.5))
	kit.put(shell, _omni("ffd9a0", 0.7, 2.8), "GalleryLight", Vector3(4.5, 2.5, -1.8))

	var rooms := kit.group("Rooms")
	var foyer := kit.group("Foyer", rooms)
	var annex := kit.group("Annex", rooms)
	var gallery := kit.group("Gallery", rooms)

	# ── the vault: one-shot, held by the vault circuit ──
	var vault: Dictionary = kit.door_sector(foyer, "vault_door", Vector3(VAULT_X, 0, 0), 0.0, DOOR_W, DOOR_H, plaster, {"drift": 4.0, "closed": 2.0})
	var sill: Node = vault.sill
	sill.get_parent().remove_child(sill)
	sill.free()
	vault.sector.variant = 1   # authored as a wall
	kit.quantum(vault.sector, Quantum.Lifecycle.ONE_SHOT_LOCK, {"collapse": "Door", "zone": "foyer", "persist": true})
	kit.portal(vault.Door, "gallery_door", Vector3.ZERO, 0.0, "foyer", "gallery", {"opening": Vector2(DOOR_W, DOOR_H)})
	var circuit: Node3D = kit.switch_lamp(foyer, "vault_circuit", Vector3(VAULT_X - 1.25, 2.0, 0.2), ["电闸灯", "Vault circuit"],
		{"lit": false, "hold": 0.0, "glow": 3.2, "energy": 1.5, "range": 3.6, "color": "ffcf8a", "bulb": 0.05,
		"shade": Vector3(0.16, 0.1, 0.16), "shade_y": 0.06})
	(circuit.get_node("Switch") as Node3D).position = Vector3(0, -0.85, 0.02)
	kit.mesh_box(circuit, "KnifeSwitch", Vector3(0.14, 0.22, 0.06), Vector3(0, -0.85, -0.02), Kit.flat("2e2b27"))
	kit.mesh_box(circuit, "Bracket", Vector3(0.04, 0.04, 0.22), Vector3(0, 0.0, -0.09), Kit.flat("4a4038"))
	var hold: Node3D = kit.anchor(foyer, "vault_hold", Vector3(VAULT_X + 1.25, 2.25, 0.15), Anchor.Mode.LIGHT_CIRCUIT, [vault.sector], {"lamp": circuit})
	kit.mesh_box(hold, "JunctionBox", Vector3(0.2, 0.26, 0.08), Vector3.ZERO, Kit.flat("4a4038"))
	kit.mesh_box(foyer, "Conduit", Vector3(2.5, 0.03, 0.03), Vector3(VAULT_X, 2.4, 0.13), Kit.flat("4a4038"), false)
	kit.enamel_sign(foyer, "VaultSign", "VAULT", Vector3(VAULT_X, 2.62, 0.12), 0.0, Vector2(0.7, 0.2))
	kit.enamel_sign(gallery, "Plaque", "YOU CHOSE THIS DOOR", Vector3(VAULT_X, 1.55, -2.88), 0.0, Vector2(1.2, 0.24), "3b2a1e", "e8d3a6")

	# ── the side door: cyclic, held by the mirror ──
	var side: Dictionary = kit.sector(foyer, "side_door", Vector3(FOYER.x, 0, SIDE_Z), PackedStringArray(["Wall", "Door", "Grate"]), {
		"yaw": -PI * 0.5, "drift": 2.0, "closed": 1.5, "sample_size": Vector3(DOOR_W, DOOR_H, 0.2),
		"sample_offset": Vector3(0, DOOR_H * 0.5, 0.11), "clearance_size": Vector3(DOOR_W + 0.1, DOOR_H, 0.5),
		"clearance_offset": Vector3(0, DOOR_H * 0.5, 0), "nudge": Vector3(0, 0, 0.025), "twist": 1.5})
	kit.plaster_fill(side.Wall, DOOR_W, DOOR_H, plaster)
	kit.door_frame(side.Door, DOOR_W, DOOR_H, 75.0)
	kit.portal(side.Door, "annex_door", Vector3.ZERO, 0.0, "foyer", "annex", {"opening": Vector2(DOOR_W, DOOR_H)})
	kit.iron_grate(side.Grate, DOOR_W, DOOR_H)
	kit.quantum(side.sector, Quantum.Lifecycle.CYCLIC_ORDER, {"cycle": 2.0, "zone": "foyer"})
	var mirror: Node3D = kit.relay_mirror(foyer, "side_mirror", Vector3(0.12, 0, MIRROR_Z), PI * 0.5, 1.4, Vector2(0.6, 1.4), [west], false)
	kit.anchor(foyer, "mirror_hold", Vector3(0.16, 2.3, MIRROR_Z), Anchor.Mode.MIRROR_FRUSTUM, [side.sector], {"mirror": mirror, "reach": 3.2})
	kit.mesh_box(foyer, "MirrorMark", Vector3(0.5, 0.004, 0.5), Vector3(1.7, 0.003, MIRROR_Z), Kit.flat("4d5a66"), false)

	# ── the chalkboard: cyclic, held by the photograph ──
	kit.furniture(foyer, "Chalkboard", "chalkboard", Vector3(0.16, 0.9, BOARD_Z), PI * 0.5, {"width": 1.6, "height": 1.0})
	var board: Dictionary = kit.sector(foyer, "chalkboard", Vector3(0.22, 1.4, BOARD_Z), PackedStringArray(["Blank", "Half", "Code"]), {
		"yaw": PI * 0.5, "drift": 2.0, "closed": 1.5, "sample_size": Vector3(1.2, 0.6, 0.05), "sample_offset": Vector3.ZERO,
		"nudge": Vector3.ZERO, "twist": 0.0})
	_chalk(board.Blank, "·   ·   ·", 0.35)
	_chalk(board.Half, "7 - 3 - _", 0.95)
	_chalk(board.Code, "7 - 3 - 1", 0.95)
	kit.quantum(board.sector, Quantum.Lifecycle.CYCLIC_ORDER, {"cycle": 2.0, "zone": "foyer"})
	kit.switch_lamp(foyer, "board_light", Vector3(0.45, 2.25, BOARD_Z), ["黑板灯", "Board light"],
		{"switchable": false, "hold": 0.0, "glow": 2.4, "energy": 0.9, "range": 2.6, "color": "f2e6c8", "bulb": 0.035, "shadow": false})
	var photo: Node3D = kit.anchor(foyer, "board_photo", Vector3(0.14, 1.45, 7.0), Anchor.Mode.STATIC_SNAPSHOT, [board.sector], {
		"yaw": PI * 0.5, "toggleable": true, "engaged": false, "title": ["照片", "Photograph"], "switch_at": Vector3(0, 0.0, 0.08)})
	kit.mesh_box(photo, "Corkboard", Vector3(0.45, 0.36, 0.03), Vector3.ZERO, Kit.finish("a27c52", 0.9, true))
	kit.mesh_box(photo, "Ledge", Vector3(0.42, 0.02, 0.1), Vector3(0, -0.26, 0.05), Kit.finish("5a3b26", 0.6, true))
	var pinned := kit.put(photo, Node3D.new(), "Engaged") as Node3D
	kit.mesh_box(pinned, "Print", Vector3(0.16, 0.11, 0.004), Vector3(0, 0.02, 0.018), Kit.flat("e9e2cf"), false)
	kit.mesh_box(pinned, "Pin", Vector3(0.012, 0.012, 0.02), Vector3(0, 0.07, 0.025), Kit.flat("b8322c"), false)
	var loose := kit.put(photo, Node3D.new(), "Released") as Node3D
	kit.mesh_box(loose, "Print", Vector3(0.16, 0.004, 0.11), Vector3(0.04, -0.247, 0.05), Kit.flat("e9e2cf"), false)
	pinned.visible = false

	# ── the strongbox the code opens ──
	var box := kit.put(foyer, Node3D.new(), "Strongbox", Vector3(2.4, 0, 7.45)) as Node3D
	kit.furniture(box, "Chest", "foot_chest", Vector3.ZERO, PI, {"width": 0.62, "depth": 0.42, "height": 0.4})
	kit.mesh_box(box, "Dial", Vector3(0.09, 0.09, 0.02), Vector3(0, 0.24, -0.22), Kit.flat("b08d57"), false)
	var note := kit.put(box, Node3D.new(), "Note") as Node3D
	kit.mesh_box(note, "Paper", Vector3(0.18, 0.004, 0.13), Vector3(0, 0.405, 0), Kit.flat("e9e2cf"), false)
	note.visible = false
	kit.interactable(box, "strongbox", "保险箱", "Strongbox", "试密码", "Try the combination", "qtb_strongbox", Vector3(0, 0.45, 0))

	# ── lights, desk, bell, exits, badges ──
	kit.switch_lamp(foyer, "work_light", Vector3(5.5, 2.85, 5.6), ["顶灯", "Work light"],
		{"switchable": false, "hold": 0.0, "glow": 5.4, "energy": 0.6, "range": 5.6, "color": "c9d4de", "shadow": false, "bulb": 0.06})
	kit.furniture(foyer, "Desk", "pedestal_desk", Vector3(7.4, 0, 7.35), PI, {"width": 1.2, "depth": 0.6, "height": 0.76}, "walnut_matte", Vector2(1.2, 0.6))
	var bell := kit.mesh_box(foyer, "ResetBell", Vector3(0.08, 0.06, 0.08), Vector3(7.1, 0.8, 7.25), Kit.flat("b08d57")) as Node3D
	kit.interactable(bell, "reset_bell", "复位铃", "Reset bell", "复位全部", "Reset everything", "obs_reset", Vector3(0, 0.05, 0))
	kit.portal(foyer, "stairs_exit", Vector3(0, 0, STAIRS_Z), PI * 0.5, "foyer", "stairwell", {"safe": true, "opening": Vector2(DOOR_W, DOOR_H)})
	kit.enamel_sign(foyer, "StairsSign", "STAIRS", Vector3(0.12, 2.42, STAIRS_Z), PI * 0.5, Vector2(0.7, 0.2), "1f4a2e")
	kit.portal(annex, "service_exit", Vector3(11.0, 0, 5.5), 0.0, "annex", "service_stair", {"safe": true, "opening": Vector2(DOOR_W, DOOR_H)})
	kit.enamel_sign(annex, "ServiceSign", "SERVICE STAIRS", Vector3(11.0, 2.42, 5.38), PI, Vector2(1.0, 0.2), "1f4a2e")
	kit.rule_probe(foyer, "foyer", Vector3(4.5, 0, 4.0))
	kit.rule_probe(annex, "annex", Vector3(11.0, 0, 3.5), 3, Vector3(0, 2.4, 0))

	# ── the player (no director: the quantum rule makes its own) ──
	var player = Player.new()
	kit.put(scene, player, "Player", Vector3(5.5, 0, 6.9))
	Kit.finalize_variants(scene)

	var packed := PackedScene.new()
	var err := packed.pack(scene)
	if err != OK:
		push_error("pack failed: %s" % error_string(err))
		return
	err = ResourceSaver.save(packed, OUT)
	print("saved %s (%d nodes): %s" % [OUT, scene.find_children("*", "", true, false).size(), error_string(err)])

func _chalk(parent: Node3D, text: String, alpha: float) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = 96
	l.pixel_size = 0.0032
	l.modulate = Color(0.93, 0.92, 0.86, alpha)
	l.outline_size = 0
	l.shaded = true
	kit.put(parent, l, "Chalk")

static func _omni(color: String, energy: float, reach: float) -> OmniLight3D:
	var o := OmniLight3D.new()
	o.light_color = Color(color)
	o.light_energy = energy
	o.omni_range = reach
	o.omni_attenuation = 1.3
	o.shadow_enabled = false
	return o
