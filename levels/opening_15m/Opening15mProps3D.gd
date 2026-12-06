extends RefCounted
class_name Opening15mProps3D
## Standalone 1900 Belle Epoque procedural 3D prop builder for the 15-minute opening level.
## Uses AcademyFurnitureCatalog.material(...) presets for cohesive walnut, oak, antique brass,
## wrought iron, linen, baize, oxblood leather, beeswax, and honed slate craftsmanship.

const FurnitureCatalog := preload("res://world/furniture/AcademyFurnitureCatalog.gd")
const DEMON_GLB_PATH := "res://assets/characters/heroes/demon.glb"


# ---------------------------------------------------------------------------
# 1. Foucault Pendulum (T-01 / S-03)
# ---------------------------------------------------------------------------
static func build_foucault_pendulum() -> Node3D:
	var root := Node3D.new()
	root.name = "FoucaultPendulum"

	var mat_brass := FurnitureCatalog.material("brass_antique")
	var mat_iron := FurnitureCatalog.material("iron_wrought")
	var mat_slate := FurnitureCatalog.material("slate_honed")
	var mat_walnut := FurnitureCatalog.material("walnut_varnish")

	# Floor azimuth ring and inlaid compass medallion
	_add_cylinder(root, "AzimuthBase", Vector3(0.0, 0.015, 0.0), 1.52, 1.56, 0.03, mat_slate, 32)
	_add_torus(root, "AzimuthOuterRing", Vector3(0.0, 0.035, 0.0), 1.52, 1.60, mat_brass)
	_add_torus(root, "AzimuthInnerRing", Vector3(0.0, 0.035, 0.0), 0.96, 1.01, mat_brass)
	_add_cylinder(root, "CenterPin", Vector3(0.0, 0.04, 0.0), 0.08, 0.11, 0.05, mat_brass, 16)

	for i in range(12):
		var angle := float(i) * (TAU / 12.0)
		var tick_len := 0.28 if (i % 3 == 0) else 0.14
		var tick_w := 0.035 if (i % 3 == 0) else 0.02
		var r := 1.28
		var tick := _add_box(
			root,
			"AzimuthTick_%d" % i,
			Vector3(sin(angle) * r, 0.036, cos(angle) * r),
			Vector3(tick_w, 0.015, tick_len),
			mat_brass
		)
		tick.rotation.y = angle

	# Ornate ceiling rosette at y = 4.18
	var ceiling_y := 4.18
	_add_cylinder(root, "CeilingRosetteOuter", Vector3(0.0, ceiling_y, 0.0), 0.48, 0.44, 0.08, mat_walnut, 24)
	_add_torus(root, "CeilingRosetteRim", Vector3(0.0, ceiling_y - 0.03, 0.0), 0.40, 0.47, mat_brass)
	_add_cylinder(root, "CeilingRosetteInner", Vector3(0.0, ceiling_y - 0.06, 0.0), 0.26, 0.20, 0.07, mat_brass, 20)
	_add_cylinder(root, "SuspensionCollar", Vector3(0.0, ceiling_y - 0.11, 0.0), 0.09, 0.06, 0.08, mat_iron, 16)

	# Swinging pivot at ceiling suspension point
	var pivot := Node3D.new()
	pivot.name = "BobPivot"
	pivot.position = Vector3(0.0, ceiling_y - 0.12, 0.0)
	root.add_child(pivot)
	root.set_meta("bob_pivot", pivot)

	# 3.8m brass suspension rod hanging from pivot
	var rod_len := 3.8
	_add_cylinder(pivot, "PendulumRod", Vector3(0.0, -rod_len * 0.5, 0.0), 0.022, 0.022, rod_len, mat_brass, 12)
	_add_cylinder(pivot, "RodUpperFerrule", Vector3(0.0, -0.14, 0.0), 0.048, 0.032, 0.12, mat_brass, 16)
	_add_cylinder(pivot, "RodLowerFerrule", Vector3(0.0, -rod_len + 0.30, 0.0), 0.055, 0.085, 0.14, mat_brass, 16)

	# Heavy spherical golden brass bob + equatorial band + bottom stylus
	var bob_y := -rod_len
	_add_sphere(pivot, "BrassBob", Vector3(0.0, bob_y, 0.0), 0.26, mat_brass, 24)
	_add_torus(pivot, "BobEquatorRing", Vector3(0.0, bob_y, 0.0), 0.24, 0.278, mat_brass)
	_add_cylinder(pivot, "BobStylus", Vector3(0.0, bob_y - 0.33, 0.0), 0.035, 0.004, 0.18, mat_brass, 12)

	# Glowing resonance light swinging with the bob
	var light := OmniLight3D.new()
	light.name = "ResonanceLight"
	light.position = Vector3(0.0, bob_y, 0.0)
	light.light_color = Color("#ffd884")
	light.light_energy = 1.4
	light.omni_range = 7.5
	pivot.add_child(light)

	return root


# ---------------------------------------------------------------------------
# 2. Warm Hearth with Brass Border & Outer Frost Strips (P-02)
# ---------------------------------------------------------------------------
static func build_warm_hearth(size_xz: Vector2) -> Node3D:
	var root := Node3D.new()
	root.name = "WarmHearth"

	var sx := maxf(size_xz.x, 1.8)
	var sz := maxf(size_xz.y, 1.8)
	var half_x := sx * 0.5
	var half_z := sz * 0.5

	var mat_slate := FurnitureCatalog.material("slate_honed")
	var mat_brass := FurnitureCatalog.material("brass_antique")
	var mat_iron := FurnitureCatalog.material("iron_wrought")
	var mat_walnut := FurnitureCatalog.material("walnut_varnish")
	var mat_marble := _make_custom_material(Color("#d9d0c1"), 0.05, 0.34, Color.BLACK, 0.0)
	var mat_ember := _make_custom_material(Color("#3a160c"), 0.0, 0.85, Color("#ff6b1a"), 2.4)
	var mat_frost := _make_custom_material(Color("#a8dcf5"), 0.05, 0.22, Color("#6ec5f0"), 0.35, 0.62)

	# Raised honed-slate slab + inner marble hearth inlay
	var slab_h := 0.055
	_add_box(root, "SlateHearthSlab", Vector3(0.0, slab_h * 0.5, 0.0), Vector3(sx, slab_h, sz), mat_slate)
	_add_box(root, "MarbleInlay", Vector3(0.0, slab_h + 0.004, 0.0), Vector3(sx - 0.34, 0.008, sz - 0.34), mat_marble)

	# 4 beveled brass border strips
	var strip_w := 0.11
	var strip_h := 0.032
	var strip_y := slab_h + strip_h * 0.35
	_add_box(root, "BrassBorderNorth", Vector3(0.0, strip_y, -half_z + strip_w * 0.5), Vector3(sx + 0.04, strip_h, strip_w), mat_brass)
	_add_box(root, "BrassBorderSouth", Vector3(0.0, strip_y, half_z - strip_w * 0.5), Vector3(sx + 0.04, strip_h, strip_w), mat_brass)
	_add_box(root, "BrassBorderWest", Vector3(-half_x + strip_w * 0.5, strip_y, 0.0), Vector3(strip_w, strip_h, sz - strip_w * 2.0), mat_brass)
	_add_box(root, "BrassBorderEast", Vector3(half_x - strip_w * 0.5, strip_y, 0.0), Vector3(strip_w, strip_h, sz - strip_w * 2.0), mat_brass)

	# Corner brass rivets
	for cx: float in [-half_x + 0.05, half_x - 0.05]:
		for cz: float in [-half_z + 0.05, half_z - 0.05]:
			_add_cylinder(root, "CornerStud", Vector3(cx, strip_y + 0.018, cz), 0.038, 0.044, 0.014, mat_brass, 12)

	# Subtle pale-blue frost strips right outside the brass border (P-02 visual cue)
	var frost_w := 0.24
	var frost_h := 0.012
	var frost_y := 0.008
	_add_box(root, "FrostStripNorth", Vector3(0.0, frost_y, -half_z - frost_w * 0.5 - 0.02), Vector3(sx + frost_w * 2.0 + 0.04, frost_h, frost_w), mat_frost)
	_add_box(root, "FrostStripSouth", Vector3(0.0, frost_y, half_z + frost_w * 0.5 + 0.02), Vector3(sx + frost_w * 2.0 + 0.04, frost_h, frost_w), mat_frost)
	_add_box(root, "FrostStripWest", Vector3(-half_x - frost_w * 0.5 - 0.02, frost_y, 0.0), Vector3(frost_w, frost_h, sz + 0.04), mat_frost)
	_add_box(root, "FrostStripEast", Vector3(half_x + frost_w * 0.5 + 0.02, frost_y, 0.0), Vector3(frost_w, frost_h, sz + 0.04), mat_frost)

	# Wrought-iron brazier positioned toward rear edge of hearth so players can stand inside warm tiles
	var brazier_pos := Vector3(0.0, slab_h, -half_z * 0.42)
	var brazier := Node3D.new()
	brazier.name = "IronBrazier"
	brazier.position = brazier_pos
	root.add_child(brazier)

	# 4 splayed wrought-iron legs
	for i in range(4):
		var ang := float(i) * (PI * 0.5) + PI * 0.25
		var leg := _add_box(
			brazier,
			"BrazierLeg_%d" % i,
			Vector3(sin(ang) * 0.26, 0.22, cos(ang) * 0.26),
			Vector3(0.045, 0.46, 0.045),
			mat_iron
		)
		leg.rotation.y = ang
		leg.rotation.x = 0.18

	# Iron ash pan, basket bowl, vertical fire grate bars, and brass upper rim
	_add_cylinder(brazier, "AshPan", Vector3(0.0, 0.18, 0.0), 0.26, 0.22, 0.04, mat_iron, 16)
	_add_cylinder(brazier, "BowlBase", Vector3(0.0, 0.46, 0.0), 0.38, 0.24, 0.16, mat_iron, 20)
	_add_torus(brazier, "BrazierTopRing", Vector3(0.0, 0.72, 0.0), 0.37, 0.405, mat_brass)
	_add_torus(brazier, "BrazierMidRing", Vector3(0.0, 0.58, 0.0), 0.33, 0.36, mat_iron)

	for i in range(10):
		var ang := float(i) * (TAU / 10.0)
		var bar := _add_cylinder(
			brazier,
			"GrateBar_%d" % i,
			Vector3(sin(ang) * 0.36, 0.61, cos(ang) * 0.36),
			0.014,
			0.014,
			0.26,
			mat_iron,
			8
		)
		bar.rotation.z = -sin(ang) * 0.12
		bar.rotation.x = cos(ang) * 0.12

	# Glowing ember core + crossed charred logs
	_add_sphere(brazier, "EmberCore", Vector3(0.0, 0.58, 0.0), 0.24, mat_ember, 16)
	_add_sphere(brazier, "EmberCoalA", Vector3(0.11, 0.62, 0.07), 0.10, mat_ember, 10)
	_add_sphere(brazier, "EmberCoalB", Vector3(-0.10, 0.61, -0.08), 0.11, mat_ember, 10)
	var log_a := _add_cylinder(brazier, "CharredLogA", Vector3(0.0, 0.66, 0.0), 0.042, 0.046, 0.48, mat_walnut, 10)
	log_a.rotation = Vector3(0.25, 0.5, PI * 0.46)
	var log_b := _add_cylinder(brazier, "CharredLogB", Vector3(0.0, 0.68, 0.0), 0.04, 0.044, 0.46, mat_walnut, 10)
	log_b.rotation = Vector3(-0.22, -0.7, PI * 0.48)

	# Warm hearth OmniLight3D
	var light := OmniLight3D.new()
	light.name = "HearthLight"
	light.position = brazier_pos + Vector3(0.0, 0.92, 0.0)
	light.light_color = Color("#ffae5c")
	light.light_energy = 1.8
	light.omni_range = 9.0
	root.add_child(light)

	# Layer-1 solid collider for the iron brazier
	_add_collider_box(root, "BrazierCollider", brazier_pos + Vector3(0.0, 0.42, 0.0), Vector3(0.84, 0.84, 0.84))

	return root


# ---------------------------------------------------------------------------
# 3. Cyan-Switchable Caged Gas Lamp (P-04)
# ---------------------------------------------------------------------------
static func build_cyan_gas_lamp() -> Node3D:
	var root := Node3D.new()
	root.name = "CyanGasLamp"

	var mat_brass := FurnitureCatalog.material("brass_antique")
	var mat_iron := FurnitureCatalog.material("iron_wrought")
	# Unique per-instance material so the level can smoothly shift amber (#ffd18a) <-> cyan (#22ffbb)
	var mat_globe := _make_custom_material(Color("#ffd18a"), 0.0, 0.18, Color("#ffd18a"), 1.6, 0.84)

	# Ceiling canopy & suspension pipe
	_add_cylinder(root, "CanopyPlate", Vector3(0.0, 0.46, 0.0), 0.14, 0.11, 0.05, mat_brass, 16)
	_add_cylinder(root, "DropPipe", Vector3(0.0, 0.30, 0.0), 0.02, 0.02, 0.32, mat_brass, 12)
	# Gas cock side valve
	var cock := _add_cylinder(root, "GasCock", Vector3(0.06, 0.24, 0.0), 0.014, 0.014, 0.10, mat_brass, 10)
	cock.rotation.z = PI * 0.5
	_add_box(root, "GasCockKey", Vector3(0.11, 0.24, 0.0), Vector3(0.015, 0.06, 0.025), mat_iron)

	# Stepped upper ventilator hood & lower finial cup
	_add_cylinder(root, "UpperCrown", Vector3(0.0, 0.14, 0.0), 0.08, 0.17, 0.10, mat_brass, 18)
	_add_torus(root, "UpperCageRing", Vector3(0.0, 0.09, 0.0), 0.15, 0.175, mat_brass)
	_add_torus(root, "MidCageRing", Vector3(0.0, -0.05, 0.0), 0.165, 0.185, mat_brass)
	_add_torus(root, "LowerCageRing", Vector3(0.0, -0.18, 0.0), 0.12, 0.142, mat_brass)
	_add_cylinder(root, "LowerCup", Vector3(0.0, -0.22, 0.0), 0.11, 0.05, 0.08, mat_brass, 16)
	_add_sphere(root, "BottomFinial", Vector3(0.0, -0.28, 0.0), 0.032, mat_brass, 12)

	# 4 vertical brass protective cage ribs
	for i in range(4):
		var ang := float(i) * (PI * 0.5)
		_add_cylinder(
			root,
			"CageRib_%d" % i,
			Vector3(sin(ang) * 0.172, -0.045, cos(ang) * 0.172),
			0.009,
			0.009,
			0.29,
			mat_brass,
			8
		)

	# Glass globe mesh ("GlobeMesh") for smooth amber <-> cyan material updates
	var globe := _add_sphere(root, "GlobeMesh", Vector3(0.0, -0.05, 0.0), 0.135, mat_globe, 20)
	globe.scale = Vector3(1.0, 1.18, 1.0)

	# Flame OmniLight3D ("FlameLight")
	var flame := OmniLight3D.new()
	flame.name = "FlameLight"
	flame.position = Vector3(0.0, -0.05, 0.0)
	flame.light_color = Color("#ffd18a")
	flame.light_energy = 1.5
	flame.omni_range = 8.5
	root.add_child(flame)

	return root


# ---------------------------------------------------------------------------
# 4. Vertical Copper Heating Pipe with Valve Wheel (P-04 Grounding)
# ---------------------------------------------------------------------------
static func build_copper_pipe(height: float = 3.2) -> Node3D:
	var root := Node3D.new()
	root.name = "CopperPipe"

	var h := maxf(height, 1.2)
	var mat_brass := FurnitureCatalog.material("brass_antique")
	var mat_iron := FurnitureCatalog.material("iron_wrought")
	var mat_copper := mat_brass.duplicate() as StandardMaterial3D
	mat_copper.albedo_color = Color("#cf7d4e")
	mat_copper.metallic = 0.90
	mat_copper.roughness = 0.24

	# Main vertical copper riser + secondary steam return pipe
	_add_cylinder(root, "MainRiser", Vector3(0.0, h * 0.5, 0.0), 0.055, 0.055, h, mat_copper, 18)
	_add_cylinder(root, "ReturnPipe", Vector3(0.11, h * 0.5, -0.02), 0.024, 0.024, h, mat_copper, 14)

	# Floor and ceiling escutcheon flanges
	_add_cylinder(root, "FloorFlange", Vector3(0.0, 0.025, 0.0), 0.10, 0.12, 0.05, mat_brass, 16)
	_add_cylinder(root, "CeilingFlange", Vector3(0.0, h - 0.025, 0.0), 0.12, 0.10, 0.05, mat_brass, 16)

	# Pipe coupling collars
	for frac: float in [0.32, 0.68]:
		var cy := h * float(frac)
		_add_cylinder(root, "Coupling_%d" % int(frac * 100), Vector3(0.0, cy, 0.0), 0.072, 0.072, 0.08, mat_brass, 16)

	# 3 wrought-iron wall mounting brackets
	for frac: float in [0.18, 0.52, 0.84]:
		var by := h * float(frac)
		_add_torus(root, "ClampRing_%d" % int(frac * 100), Vector3(0.0, by, 0.0), 0.055, 0.072, mat_iron)
		_add_box(root, "BracketArm_%d" % int(frac * 100), Vector3(0.0, by, -0.10), Vector3(0.036, 0.032, 0.18), mat_iron)
		_add_box(root, "WallPlate_%d" % int(frac * 100), Vector3(0.0, by, -0.19), Vector3(0.14, 0.10, 0.024), mat_iron)

	# Chest-height T-junction & spoked hand-wheel valve
	var valve_y := minf(1.25, h * 0.46)
	_add_cylinder(root, "ValveTeeBody", Vector3(0.0, valve_y, 0.0), 0.078, 0.078, 0.16, mat_brass, 16)
	var stem := _add_cylinder(root, "ValveStem", Vector3(0.0, valve_y, 0.11), 0.022, 0.022, 0.18, mat_brass, 12)
	stem.rotation.x = PI * 0.5

	var wheel_root := Node3D.new()
	wheel_root.name = "ValveWheel"
	wheel_root.position = Vector3(0.0, valve_y, 0.21)
	root.add_child(wheel_root)

	var wheel_rim := _add_torus(wheel_root, "WheelRim", Vector3.ZERO, 0.10, 0.122, mat_iron)
	wheel_rim.rotation.x = PI * 0.5
	var wheel_hub := _add_cylinder(wheel_root, "WheelHub", Vector3.ZERO, 0.032, 0.032, 0.036, mat_brass, 12)
	wheel_hub.rotation.x = PI * 0.5
	for i in range(4):
		var spoke := _add_box(wheel_root, "WheelSpoke_%d" % i, Vector3.ZERO, Vector3(0.018, 0.21, 0.016), mat_iron)
		spoke.rotation.z = float(i) * (PI * 0.25)

	# Solid Layer-1 collider
	_add_collider_box(root, "PipeCollider", Vector3(0.04, h * 0.5, 0.0), Vector3(0.32, h, 0.34))

	return root


# ---------------------------------------------------------------------------
# 5. 1900 Hotel Bellhop Brass Luggage Cart (C-03)
# ---------------------------------------------------------------------------
static func build_luggage_cart() -> Node3D:
	var root := Node3D.new()
	root.name = "LuggageCart"

	var mat_walnut := FurnitureCatalog.material("walnut_varnish")
	var mat_brass := FurnitureCatalog.material("brass_antique")
	var mat_iron := FurnitureCatalog.material("iron_wrought")
	var mat_oxblood := FurnitureCatalog.material("leather_oxblood")
	var mat_baize := FurnitureCatalog.material("wool_baize")
	var mat_linen := FurnitureCatalog.material("linen_cream")
	var mat_oak := FurnitureCatalog.material("oak_aged")

	# Wooden deck platform with brass bumper rail & plush deck carpet
	var deck_y := 0.24
	_add_box(root, "DeckWood", Vector3(0.0, deck_y, 0.0), Vector3(1.18, 0.08, 0.68), mat_walnut)
	_add_box(root, "DeckCarpet", Vector3(0.0, deck_y + 0.046, 0.0), Vector3(1.08, 0.016, 0.58), mat_baize)
	_add_box(root, "BumperFront", Vector3(0.60, deck_y, 0.0), Vector3(0.03, 0.06, 0.72), mat_brass)
	_add_box(root, "BumperRear", Vector3(-0.60, deck_y, 0.0), Vector3(0.03, 0.06, 0.72), mat_brass)
	_add_box(root, "BumperLeft", Vector3(0.0, deck_y, -0.35), Vector3(1.22, 0.06, 0.03), mat_brass)
	_add_box(root, "BumperRight", Vector3(0.0, deck_y, 0.35), Vector3(1.22, 0.06, 0.03), mat_brass)

	# 4 spoked wheels with caster forks
	var wheel_coords := [
		Vector3(-0.44, 0.11, -0.26),
		Vector3(0.44, 0.11, -0.26),
		Vector3(-0.44, 0.11, 0.26),
		Vector3(0.44, 0.11, 0.26),
	]
	for idx in range(wheel_coords.size()):
		var wp: Vector3 = wheel_coords[idx]
		var wnode := Node3D.new()
		wnode.name = "Wheel_%d" % idx
		wnode.position = wp
		root.add_child(wnode)

		var rim := _add_torus(wnode, "WheelTire", Vector3.ZERO, 0.082, 0.11, mat_iron)
		rim.rotation.x = PI * 0.5
		var hub := _add_cylinder(wnode, "WheelHub", Vector3.ZERO, 0.026, 0.026, 0.045, mat_brass, 12)
		hub.rotation.x = PI * 0.5
		for s in range(4):
			var sp := _add_box(wnode, "Spoke_%d" % s, Vector3.ZERO, Vector3(0.012, 0.17, 0.012), mat_brass)
			sp.rotation.z = float(s) * (PI * 0.25)
		_add_box(wnode, "CasterFork", Vector3(0.0, 0.07, 0.0), Vector3(0.04, 0.10, 0.06), mat_brass)

	# Arched birdcage brass top frame (4 corner posts + arched ribs + finial + hanging bar)
	var post_h := 1.42
	for px: float in [-0.52, 0.52]:
		for pz: float in [-0.28, 0.28]:
			_add_cylinder(root, "CornerPost", Vector3(px, deck_y + 0.04 + post_h * 0.5, pz), 0.020, 0.020, post_h, mat_brass, 12)

	var top_y := deck_y + 0.04 + post_h
	# Sloped arch ribs meeting at center crown
	for px: float in [-0.52, 0.52]:
		for pz: float in [-0.28, 0.28]:
			var start := Vector3(px, top_y, pz)
			var crown := Vector3(0.0, top_y + 0.24, 0.0)
			_add_strut(root, "ArchRib", start, crown, 0.018, mat_brass)

	_add_sphere(root, "CrownFinial", Vector3(0.0, top_y + 0.27, 0.0), 0.055, mat_brass, 14)
	var hang_bar := _add_cylinder(root, "HangingBar", Vector3(0.0, top_y - 0.02, 0.0), 0.016, 0.016, 1.04, mat_brass, 12)
	hang_bar.rotation.z = PI * 0.5

	# Rear push handle bar
	var push_bar := _add_cylinder(root, "PushHandle", Vector3(-0.56, 1.05, 0.0), 0.018, 0.018, 0.60, mat_brass, 12)
	push_bar.rotation.x = PI * 0.5
	_add_box(root, "PushStandoffL", Vector3(-0.54, 1.05, -0.28), Vector3(0.06, 0.028, 0.028), mat_brass)
	_add_box(root, "PushStandoffR", Vector3(-0.54, 1.05, 0.28), Vector3(0.06, 0.028, 0.028), mat_brass)

	# Stacked 1900 leather steamer trunk + upper valise
	var trunk_y := deck_y + 0.055 + 0.22
	_add_box(root, "SteamerTrunk", Vector3(0.06, trunk_y, 0.0), Vector3(0.76, 0.44, 0.46), mat_oxblood)
	_add_box(root, "TrunkStrapL", Vector3(-0.14, trunk_y, 0.0), Vector3(0.045, 0.455, 0.475), mat_walnut)
	_add_box(root, "TrunkStrapR", Vector3(0.26, trunk_y, 0.0), Vector3(0.045, 0.455, 0.475), mat_walnut)
	_add_box(root, "TrunkClasp", Vector3(0.06, trunk_y + 0.06, 0.238), Vector3(0.07, 0.08, 0.02), mat_brass)
	for tx: float in [-0.31, 0.43]:
		for tz: float in [-0.22, 0.22]:
			_add_box(root, "TrunkCorner", Vector3(tx, trunk_y + 0.20, tz), Vector3(0.06, 0.06, 0.06), mat_brass)

	var valise := Node3D.new()
	valise.name = "UpperValise"
	valise.position = Vector3(0.04, trunk_y + 0.22 + 0.14, 0.0)
	valise.rotation.y = 0.14
	root.add_child(valise)
	_add_box(valise, "ValiseBody", Vector3.ZERO, Vector3(0.54, 0.28, 0.34), mat_oak)
	_add_box(valise, "ValiseStrapA", Vector3(-0.14, 0.0, 0.0), Vector3(0.036, 0.292, 0.352), mat_oxblood)
	_add_box(valise, "ValiseStrapB", Vector3(0.14, 0.0, 0.0), Vector3(0.036, 0.292, 0.352), mat_oxblood)
	_add_box(valise, "ValiseHandle", Vector3(0.0, 0.165, 0.0), Vector3(0.14, 0.035, 0.03), mat_brass)
	_add_box(valise, "LuggageTag", Vector3(0.12, 0.15, 0.10), Vector3(0.09, 0.008, 0.055), mat_linen)

	# Solid Layer-1 collider
	_add_collider_box(root, "LuggageCartCollider", Vector3(0.0, 0.96, 0.0), Vector3(1.24, 1.92, 0.74))

	return root


# ---------------------------------------------------------------------------
# 6. Displaced Muddy Leather Boot with Sickly Aura (U-02)
# ---------------------------------------------------------------------------
static func build_muddy_boot() -> Node3D:
	var root := Node3D.new()
	root.name = "MuddyBoot"

	var mat_leather := FurnitureCatalog.material("leather_oxblood")
	var mat_brass := FurnitureCatalog.material("brass_antique")
	var mat_mud := _make_custom_material(Color("#3a2f22"), 0.0, 0.94, Color.BLACK, 0.0)
	var mat_sole := FurnitureCatalog.material("slate_honed")

	# Mud-caked sole & stacked heel
	_add_box(root, "BootSole", Vector3(0.0, 0.022, 0.03), Vector3(0.135, 0.044, 0.33), mat_sole)
	_add_box(root, "BootHeel", Vector3(0.0, 0.032, -0.095), Vector3(0.125, 0.064, 0.10), mat_sole)

	# Mud crusts clinging around sole and toe
	_add_box(root, "MudRimFront", Vector3(0.0, 0.025, 0.185), Vector3(0.145, 0.048, 0.045), mat_mud)
	_add_sphere(root, "MudClodA", Vector3(0.068, 0.032, 0.08), 0.032, mat_mud, 10)
	_add_sphere(root, "MudClodB", Vector3(-0.064, 0.028, -0.02), 0.036, mat_mud, 10)
	_add_sphere(root, "MudClodC", Vector3(0.042, 0.022, -0.14), 0.028, mat_mud, 10)

	# Sculpted oxblood leather foot vamp, toe cap, and tall ankle shaft
	_add_box(root, "BootVamp", Vector3(0.0, 0.09, 0.04), Vector3(0.122, 0.10, 0.24), mat_leather)
	var toe := _add_sphere(root, "BootToeCap", Vector3(0.0, 0.082, 0.155), 0.062, mat_leather, 14)
	toe.scale = Vector3(1.0, 0.78, 1.15)
	var shaft := _add_cylinder(root, "BootShaft", Vector3(0.0, 0.21, -0.055), 0.068, 0.060, 0.25, mat_leather, 16)
	shaft.rotation.x = -0.08
	_add_torus(root, "BootCuff", Vector3(0.0, 0.33, -0.065), 0.056, 0.072, mat_leather)

	# Brass lace eyelets down front placket
	for i in range(4):
		var ey := 0.15 + float(i) * 0.042
		_add_sphere(root, "EyeletL_%d" % i, Vector3(-0.024, ey, 0.015 - float(i) * 0.008), 0.008, mat_brass, 8)
		_add_sphere(root, "EyeletR_%d" % i, Vector3(0.024, ey, 0.015 - float(i) * 0.008), 0.008, mat_brass, 8)

	# Faint greenish sickly aura light ("BootLight")
	var boot_light := OmniLight3D.new()
	boot_light.name = "BootLight"
	boot_light.position = Vector3(0.0, 0.24, 0.02)
	boot_light.light_color = Color("#7aff8c")
	boot_light.light_energy = 0.65
	boot_light.omni_range = 3.2
	root.add_child(boot_light)

	return root


# ---------------------------------------------------------------------------
# 7. 1900 Brass Morse Telegraph Station (I-02)
# ---------------------------------------------------------------------------
static func build_morse_telegraph() -> Node3D:
	var root := Node3D.new()
	root.name = "MorseTelegraph"

	var mat_walnut := FurnitureCatalog.material("walnut_varnish")
	var mat_brass := FurnitureCatalog.material("brass_antique")
	var mat_iron := FurnitureCatalog.material("iron_wrought")
	var mat_baize := FurnitureCatalog.material("wool_baize")
	var mat_linen := FurnitureCatalog.material("linen_cream")
	var mat_slate := FurnitureCatalog.material("slate_honed")
	var mat_bulb := _make_custom_material(Color("#ffd166"), 0.0, 0.20, Color("#ffb833"), 1.8)

	# Stepped walnut desk plinth + green wool baize work mat
	_add_box(root, "PlinthBase", Vector3(0.0, 0.03, 0.0), Vector3(0.76, 0.06, 0.48), mat_walnut)
	_add_box(root, "PlinthUpper", Vector3(0.0, 0.075, 0.0), Vector3(0.70, 0.03, 0.42), mat_walnut)
	_add_box(root, "BaizePad", Vector3(0.0, 0.094, 0.0), Vector3(0.64, 0.008, 0.36), mat_baize)

	# Brass electromagnetic sounder (left side)
	var snd := Node3D.new()
	snd.name = "BrassSounder"
	snd.position = Vector3(-0.18, 0.098, -0.02)
	root.add_child(snd)
	_add_box(snd, "SounderPlate", Vector3(0.0, 0.01, 0.0), Vector3(0.20, 0.02, 0.16), mat_brass)
	_add_cylinder(snd, "CoilA", Vector3(-0.04, 0.065, -0.02), 0.028, 0.028, 0.09, mat_iron, 14)
	_add_cylinder(snd, "CoilB", Vector3(0.04, 0.065, -0.02), 0.028, 0.028, 0.09, mat_iron, 14)
	_add_box(snd, "SounderArchL", Vector3(-0.08, 0.08, 0.04), Vector3(0.018, 0.14, 0.018), mat_brass)
	_add_box(snd, "SounderArchR", Vector3(0.08, 0.08, 0.04), Vector3(0.018, 0.14, 0.018), mat_brass)
	_add_box(snd, "SounderBridge", Vector3(0.0, 0.145, 0.04), Vector3(0.18, 0.018, 0.024), mat_brass)
	_add_box(snd, "ArmatureLever", Vector3(0.0, 0.122, 0.0), Vector3(0.14, 0.014, 0.022), mat_brass)

	# Morse tapping key (front right)
	var key := Node3D.new()
	key.name = "MorseKey"
	key.position = Vector3(0.14, 0.098, 0.06)
	root.add_child(key)
	_add_box(key, "KeyBase", Vector3(0.0, 0.008, 0.0), Vector3(0.14, 0.016, 0.20), mat_brass)
	_add_box(key, "KeyFulcrum", Vector3(0.0, 0.038, -0.02), Vector3(0.05, 0.048, 0.026), mat_brass)
	var lever := _add_box(key, "KeyLever", Vector3(0.0, 0.055, 0.0), Vector3(0.018, 0.014, 0.16), mat_brass)
	lever.rotation.x = 0.06
	_add_cylinder(key, "KeyKnob", Vector3(0.0, 0.072, 0.07), 0.026, 0.022, 0.022, mat_slate, 14)
	_add_cylinder(key, "TerminalPostL", Vector3(-0.05, 0.032, -0.075), 0.012, 0.012, 0.036, mat_brass, 10)
	_add_cylinder(key, "TerminalPostR", Vector3(0.05, 0.032, -0.075), 0.012, 0.012, 0.036, mat_brass, 10)

	# Paper tape reel & cream ticker strip (rear right)
	var reel := Node3D.new()
	reel.name = "PaperTapeReel"
	reel.position = Vector3(0.20, 0.098, -0.09)
	root.add_child(reel)
	_add_box(reel, "ReelStand", Vector3(0.0, 0.08, 0.0), Vector3(0.024, 0.16, 0.032), mat_brass)
	var spool_back := _add_cylinder(reel, "ReelFlangeBack", Vector3(0.0, 0.14, -0.018), 0.082, 0.082, 0.008, mat_brass, 20)
	spool_back.rotation.x = PI * 0.5
	var spool_paper := _add_cylinder(reel, "PaperRoll", Vector3(0.0, 0.14, 0.0), 0.072, 0.072, 0.026, mat_linen, 20)
	spool_paper.rotation.x = PI * 0.5
	var spool_front := _add_cylinder(reel, "ReelFlangeFront", Vector3(0.0, 0.14, 0.018), 0.082, 0.082, 0.008, mat_brass, 20)
	spool_front.rotation.x = PI * 0.5
	_add_box(root, "PaperTapeTrail", Vector3(0.05, 0.10, -0.09), Vector3(0.28, 0.004, 0.024), mat_linen)

	# Blinking signal lamp + OmniLight3D ("SignalLight")
	_add_cylinder(root, "SignalBezel", Vector3(-0.02, 0.115, -0.12), 0.026, 0.032, 0.034, mat_brass, 12)
	_add_sphere(root, "SignalBulb", Vector3(-0.02, 0.142, -0.12), 0.022, mat_bulb, 12)
	var sig_light := OmniLight3D.new()
	sig_light.name = "SignalLight"
	sig_light.position = Vector3(-0.02, 0.18, -0.12)
	sig_light.light_color = Color("#ffd166")
	sig_light.light_energy = 1.0
	sig_light.omni_range = 4.0
	root.add_child(sig_light)

	# Solid Layer-1 collider
	_add_collider_box(root, "TelegraphCollider", Vector3(0.0, 0.14, 0.0), Vector3(0.76, 0.28, 0.48))

	return root


# ---------------------------------------------------------------------------
# 8. Ornate Brass Two-Pan Causal Balance Scale (B-01)
# ---------------------------------------------------------------------------
static func build_causal_scale() -> Node3D:
	var root := Node3D.new()
	root.name = "CausalScale"

	var mat_walnut := FurnitureCatalog.material("walnut_varnish")
	var mat_brass := FurnitureCatalog.material("brass_antique")
	var mat_slate := FurnitureCatalog.material("slate_honed")

	# Weighted stepped base & fluted central brass pillar
	_add_box(root, "ScaleBaseWood", Vector3(0.0, 0.03, 0.0), Vector3(0.42, 0.06, 0.26), mat_walnut)
	_add_box(root, "ScaleBaseSlate", Vector3(0.0, 0.072, 0.0), Vector3(0.36, 0.024, 0.20), mat_slate)
	_add_cylinder(root, "PillarFoot", Vector3(0.0, 0.11, 0.0), 0.055, 0.08, 0.055, mat_brass, 16)
	_add_cylinder(root, "PillarShaft", Vector3(0.0, 0.42, 0.0), 0.026, 0.036, 0.58, mat_brass, 16)
	_add_torus(root, "PillarCollarMid", Vector3(0.0, 0.38, 0.0), 0.028, 0.044, mat_brass)
	_add_cylinder(root, "FulcrumCrown", Vector3(0.0, 0.74, 0.0), 0.045, 0.028, 0.07, mat_brass, 14)
	_add_cylinder(root, "TopSpire", Vector3(0.0, 0.83, 0.0), 0.005, 0.022, 0.12, mat_brass, 12)

	# Tilting BeamPivot Node3D (level tilts BeamPivot.rotation.z with B-01 causal deficit)
	var beam_pivot := Node3D.new()
	beam_pivot.name = "BeamPivot"
	beam_pivot.position = Vector3(0.0, 0.72, 0.0)
	root.add_child(beam_pivot)

	# Crossbeam bar & center pointer needle
	_add_box(beam_pivot, "CrossBeam", Vector3(0.0, 0.0, 0.0), Vector3(0.80, 0.026, 0.022), mat_brass)
	_add_cylinder(beam_pivot, "CenterPointer", Vector3(0.0, -0.075, 0.018), 0.008, 0.003, 0.13, mat_brass, 8)
	_add_sphere(beam_pivot, "LeftHook", Vector3(-0.39, -0.012, 0.0), 0.020, mat_brass, 10)
	_add_sphere(beam_pivot, "RightHook", Vector3(0.39, -0.012, 0.0), 0.020, mat_brass, 10)

	# Left and right hanging pans (3 suspension rods each)
	for side_idx in range(2):
		var sx := -0.39 if side_idx == 0 else 0.39
		var pan_root := Node3D.new()
		pan_root.name = "LeftPan" if side_idx == 0 else "RightPan"
		pan_root.position = Vector3(sx, 0.0, 0.0)
		beam_pivot.add_child(pan_root)

		var pan_y := -0.44
		_add_cylinder(pan_root, "PanDish", Vector3(0.0, pan_y, 0.0), 0.145, 0.115, 0.024, mat_brass, 20)
		_add_torus(pan_root, "PanRim", Vector3(0.0, pan_y + 0.012, 0.0), 0.132, 0.148, mat_brass)

		for c in range(3):
			var ang := float(c) * (TAU / 3.0)
			var top_pt := Vector3(0.0, -0.015, 0.0)
			var bot_pt := Vector3(sin(ang) * 0.132, pan_y + 0.012, cos(ang) * 0.132)
			_add_strut(pan_root, "Chain_%d" % c, top_pt, bot_pt, 0.005, mat_brass)

		# Small brass calibration weight on left, slate counterweight on right
		if side_idx == 0:
			_add_cylinder(pan_root, "BrassWeight", Vector3(0.0, pan_y + 0.042, 0.0), 0.032, 0.036, 0.06, mat_brass, 12)
		else:
			_add_cylinder(pan_root, "SlateWeight", Vector3(0.0, pan_y + 0.038, 0.0), 0.034, 0.038, 0.052, mat_slate, 12)

	# Solid Layer-1 collider
	_add_collider_box(root, "ScaleCollider", Vector3(0.0, 0.44, 0.0), Vector3(0.96, 0.88, 0.36))

	return root


# ---------------------------------------------------------------------------
# 9. Wrought-Iron Phase Gate with Signal Lantern (T-01)
# ---------------------------------------------------------------------------
static func build_iron_phase_gate(width: float = 3.8) -> Node3D:
	var root := Node3D.new()
	root.name = "IronPhaseGate"

	var w := maxf(width, 2.2)
	var half_w := w * 0.5
	var gate_h := 3.35
	var side_panel_w := 0.48

	var mat_iron := FurnitureCatalog.material("iron_wrought")
	var mat_brass := FurnitureCatalog.material("brass_antique")
	var mat_slate := FurnitureCatalog.material("slate_honed")
	# Unique per-instance bulb material for phase color updates
	var mat_bulb := _make_custom_material(Color("#ffcf70"), 0.0, 0.18, Color("#ffcf70"), 2.0)

	# Left and right wrought-iron jamb frames with decorative vertical spearhead bars
	for side_sign: float in [-1.0, 1.0]:
		var side_name := "Left" if side_sign < 0.0 else "Right"
		var outer_x := side_sign * (half_w + side_panel_w)
		var inner_x := side_sign * half_w

		# Slate plinth base
		_add_box(
			root,
			"Plinth_%s" % side_name,
			Vector3((outer_x + inner_x) * 0.5, 0.14, 0.0),
			Vector3(side_panel_w + 0.16, 0.28, 0.34),
			mat_slate
		)

		# Heavy outer and inner vertical iron piers
		_add_box(root, "OuterPier_%s" % side_name, Vector3(outer_x, gate_h * 0.5, 0.0), Vector3(0.11, gate_h, 0.14), mat_iron)
		_add_box(root, "InnerPier_%s" % side_name, Vector3(inner_x, gate_h * 0.5, 0.0), Vector3(0.11, gate_h, 0.14), mat_iron)

		# Horizontal tie rails inside side jamb panel
		for ry: float in [0.45, 1.65, gate_h - 0.18]:
			_add_box(
				root,
				"Rail_%s_%d" % [side_name, int(ry * 10)],
				Vector3((outer_x + inner_x) * 0.5, ry, 0.0),
				Vector3(side_panel_w, 0.06, 0.06),
				mat_iron
			)

		# 3 decorative vertical bars with brass spearhead finials
		for b in range(1, 4):
			var t := float(b) / 4.0
			var bx := lerpf(inner_x, outer_x, t)
			_add_cylinder(root, "Bar_%s_%d" % [side_name, b], Vector3(bx, gate_h * 0.5 + 0.10, 0.0), 0.016, 0.016, gate_h - 0.30, mat_iron, 8)
			_add_cylinder(root, "Finial_%s_%d" % [side_name, b], Vector3(bx, gate_h + 0.08, 0.0), 0.004, 0.026, 0.14, mat_brass, 8)

		# Solid Layer-1 collider on each jamb pier (keeps center opening clear)
		_add_collider_box(
			root,
			"JambCollider_%s" % side_name,
			Vector3((outer_x + inner_x) * 0.5, gate_h * 0.5, 0.0),
			Vector3(side_panel_w + 0.16, gate_h, 0.34)
		)

	# Overhead transom bar + decorative truss bars
	var span_w := w + side_panel_w * 2.0 + 0.16
	_add_box(root, "TransomLower", Vector3(0.0, gate_h - 0.08, 0.0), Vector3(span_w, 0.12, 0.16), mat_iron)
	_add_box(root, "TransomUpper", Vector3(0.0, gate_h + 0.36, 0.0), Vector3(span_w, 0.10, 0.14), mat_iron)

	var transom_bars := maxi(6, int(round(w / 0.34)))
	for i in range(transom_bars):
		var frac := float(i + 1) / float(transom_bars + 1)
		var tx := lerpf(-half_w, half_w, frac)
		_add_cylinder(root, "TransomPicket_%d" % i, Vector3(tx, gate_h + 0.14, 0.0), 0.014, 0.014, 0.42, mat_iron, 8)
	_add_torus(root, "TransomMedallion", Vector3(0.0, gate_h + 0.14, 0.0), 0.16, 0.19, mat_brass)

	# Phase signal lantern centered on the overhead transom
	var lantern_y := gate_h - 0.30
	_add_cylinder(root, "LanternMount", Vector3(0.0, gate_h - 0.16, 0.0), 0.04, 0.04, 0.12, mat_iron, 10)
	_add_cylinder(root, "LanternCap", Vector3(0.0, lantern_y + 0.12, 0.0), 0.08, 0.16, 0.08, mat_iron, 14)
	_add_torus(root, "LanternRing", Vector3(0.0, lantern_y, 0.0), 0.13, 0.155, mat_brass)
	_add_sphere(root, "GateBulb", Vector3(0.0, lantern_y, 0.0), 0.115, mat_bulb, 18)

	var gate_light := OmniLight3D.new()
	gate_light.name = "GateLight"
	gate_light.position = Vector3(0.0, lantern_y - 0.06, 0.0)
	gate_light.light_color = Color("#ffcf70")
	gate_light.light_energy = 1.6
	gate_light.omni_range = 7.5
	root.add_child(gate_light)

	return root


# ---------------------------------------------------------------------------
# 10. Eerie 1900 Corner Stranger Silhouette (I-04)
# ---------------------------------------------------------------------------
static func build_corner_stranger() -> Node3D:
	var root := Node3D.new()
	root.name = "CornerStranger"

	var loaded_glb := false
	if ResourceLoader.exists(DEMON_GLB_PATH):
		var res: Resource = load(DEMON_GLB_PATH)
		if res is PackedScene:
			var inst := (res as PackedScene).instantiate()
			if inst is Node3D:
				inst.name = "StrangerModel"
				root.add_child(inst)
				loaded_glb = true

	if not loaded_glb:
		_build_stranger_fallback_mesh(root)

	# Subtle violet rim OmniLight3D ("AuraLight")
	var aura := OmniLight3D.new()
	aura.name = "AuraLight"
	aura.position = Vector3(0.0, 1.55, -0.35)
	aura.light_color = Color("#8f5cff")
	aura.light_energy = 0.85
	aura.omni_range = 4.2
	root.add_child(aura)

	# Solid Layer-1 collider
	_add_collider_box(root, "StrangerCollider", Vector3(0.0, 0.95, 0.0), Vector3(0.62, 1.90, 0.52))

	return root


static func _build_stranger_fallback_mesh(root: Node3D) -> void:
	var mat_coat := FurnitureCatalog.material("slate_honed")
	var mat_hat := _make_custom_material(Color("#15181f"), 0.04, 0.82, Color.BLACK, 0.0)
	var mat_boot := FurnitureCatalog.material("leather_oxblood")
	var mat_brass := FurnitureCatalog.material("brass_antique")
	var mat_shadow := _make_custom_material(Color("#0c0d12"), 0.0, 0.96, Color.BLACK, 0.0)

	var fig := Node3D.new()
	fig.name = "StrangerFallbackMesh"
	root.add_child(fig)

	# Boots and dark trouser legs
	_add_box(fig, "BootL", Vector3(-0.11, 0.06, 0.04), Vector3(0.11, 0.12, 0.24), mat_boot)
	_add_box(fig, "BootR", Vector3(0.11, 0.06, 0.04), Vector3(0.11, 0.12, 0.24), mat_boot)
	_add_cylinder(fig, "LegL", Vector3(-0.11, 0.34, 0.0), 0.072, 0.064, 0.48, mat_hat, 12)
	_add_cylinder(fig, "LegR", Vector3(0.11, 0.34, 0.0), 0.072, 0.064, 0.48, mat_hat, 12)

	# Long flared 1900 greatcoat
	_add_cylinder(fig, "CoatSkirt", Vector3(0.0, 0.72, -0.01), 0.22, 0.32, 0.76, mat_coat, 16)
	var torso := _add_cylinder(fig, "CoatTorso", Vector3(0.0, 1.26, 0.02), 0.24, 0.20, 0.54, mat_coat, 16)
	torso.rotation.x = 0.14  # Subtle eerie hunched posture

	# Broad draped shoulders, upturned collar, and hanging sleeves
	var shoulders := _add_box(fig, "Shoulders", Vector3(0.0, 1.48, 0.05), Vector3(0.56, 0.16, 0.26), mat_coat)
	shoulders.rotation.x = 0.16
	_add_cylinder(fig, "UpturnedCollar", Vector3(0.0, 1.58, 0.06), 0.135, 0.15, 0.14, mat_hat, 14)

	var arm_l := _add_cylinder(fig, "ArmL", Vector3(-0.27, 1.18, 0.07), 0.062, 0.052, 0.64, mat_coat, 12)
	arm_l.rotation = Vector3(0.12, 0.0, 0.06)
	var arm_r := _add_cylinder(fig, "ArmR", Vector3(0.27, 1.18, 0.07), 0.062, 0.052, 0.64, mat_coat, 12)
	arm_r.rotation = Vector3(0.12, 0.0, -0.06)

	# Shadowed head tilted downward + wide-brimmed 1900 hat
	var head_pivot := Node3D.new()
	head_pivot.name = "HeadPivot"
	head_pivot.position = Vector3(0.0, 1.70, 0.09)
	head_pivot.rotation.x = 0.20
	fig.add_child(head_pivot)

	_add_sphere(head_pivot, "ShadowedHead", Vector3.ZERO, 0.115, mat_shadow, 14)
	_add_cylinder(head_pivot, "HatBrim", Vector3(0.0, 0.075, 0.0), 0.25, 0.26, 0.018, mat_hat, 20)
	_add_cylinder(head_pivot, "HatCrown", Vector3(0.0, 0.145, 0.0), 0.122, 0.135, 0.135, mat_hat, 18)
	_add_cylinder(head_pivot, "HatBand", Vector3(0.0, 0.095, 0.0), 0.138, 0.138, 0.024, mat_brass, 18)


# ---------------------------------------------------------------------------
# Internal Mesh, Material, and Collision Helpers
# ---------------------------------------------------------------------------
static func _add_box(parent: Node3D, node_name: String, pos: Vector3, sz: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.position = pos
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	parent.add_child(mi)
	return mi


static func _add_cylinder(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	top_r: float,
	bot_r: float,
	h: float,
	mat: Material,
	segs: int = 16
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.position = pos
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = h
	cm.radial_segments = segs
	mi.mesh = cm
	mi.material_override = mat
	parent.add_child(mi)
	return mi


static func _add_sphere(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	r: float,
	mat: Material,
	segs: int = 16
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.position = pos
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = segs
	sm.rings = maxi(8, segs / 2)
	mi.mesh = sm
	mi.material_override = mat
	parent.add_child(mi)
	return mi


static func _add_torus(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	inner_r: float,
	outer_r: float,
	mat: Material
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.position = pos
	var tm := TorusMesh.new()
	tm.inner_radius = inner_r
	tm.outer_radius = outer_r
	tm.rings = 24
	tm.ring_segments = 12
	mi.mesh = tm
	mi.material_override = mat
	parent.add_child(mi)
	return mi


static func _add_strut(
	parent: Node3D,
	node_name: String,
	a: Vector3,
	b: Vector3,
	radius: float,
	mat: Material
) -> MeshInstance3D:
	var diff := b - a
	var dist := diff.length()
	var mid := (a + b) * 0.5
	var mi := _add_cylinder(parent, node_name, mid, radius, radius, dist, mat, 10)
	if dist > 0.0001:
		var dir := diff / dist
		var up := Vector3.UP
		if absf(dir.dot(up)) < 0.9999:
			var axis := up.cross(dir).normalized()
			var angle := acos(clampf(up.dot(dir), -1.0, 1.0))
			mi.basis = Basis(axis, angle)
		elif dir.y < 0.0:
			mi.basis = Basis(Vector3.RIGHT, PI)
	return mi


static func _add_collider_box(parent: Node3D, node_name: String, center: Vector3, sz: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = center
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = sz
	cs.shape = sh
	body.add_child(cs)
	parent.add_child(body)
	return body


static func _make_custom_material(
	albedo: Color,
	metallic: float,
	roughness: float,
	emission_col: Color,
	emission_energy: float,
	alpha: float = 1.0
) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(albedo.r, albedo.g, albedo.b, alpha)
	m.metallic = metallic
	m.roughness = roughness
	if alpha < 0.999:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emission_energy > 0.0:
		m.emission_enabled = true
		m.emission = emission_col
		m.emission_energy_multiplier = emission_energy
	return m
