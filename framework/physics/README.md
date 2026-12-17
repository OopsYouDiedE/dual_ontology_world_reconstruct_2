# Unified Physical Object Property & Physics Calculator (`framework/physics/`)

Single source of truth for object mass, handling eligibility (carry vs. push/roll vs. immovable), throw velocity, Archimedes buoyancy, impact fragility, acoustic alert radius, and counterweight torque.

## Core Design Principle

Every physical object—whether a `0.15 kg` folded newspaper, a `6 kg` paper bundle, a `48 kg` oak desk on flat skids, a `28 kg` wheeled iron handcart (empty or carrying `60 kg` cargo), or a `180 kg` stone block—is evaluated by the **exact same formulas** in `PhysicsCalculator`. Objects differ **only** in their `PhysicalObjectProfile` parameters (`mass_kg`, `dimensions_m`, `density_kg_m3`, `static_friction_mu`, `kinetic_friction_mu`, `rolling_resistance_crr`, `has_wheels`, `buoyancy_factor`, `fragility_impulse_ns`, `acoustic_loudness`) and the interacting actor's `CharacterStrengthProfile`.

## Module Layout

- `PhysicalMaterialPreset.gd`: Canonical material defaults (`paper`, `wood`, `brass`, `iron`, `stone`, `glass`, `cloth`).
- `CharacterStrengthProfile.gd`: Actor lift, push, grip span, and throw strength parameters (`default_detective`, `injured_detective`, `strong_porter`).
- `PhysicalObjectProfile.gd`: Unified per-object physical resource with auto-derived mass (`density * volume`), `RigidBody3D` + `PhysicsMaterial` application (`apply_to_rigid_body`), and legacy `PropPhysicsProfile` conversion (`from_legacy_prop_profile`).
- `PhysicsCalculator.gd`: Pure static math API (`compute_mass`, `evaluate_handling`, `classify_carry_class`, `compute_throw_velocity`, `compute_buoyant_force`, `compute_impact_impulse`, `compute_impact_acoustic_radius`, `compute_counterweight_balance`).
- `BuoyancyAndImpactSolver.gd`: Equilibrium/submerged buoyancy solver, impact fragility check, and optional duck-typed acoustic emission to `EcologyWorldState.emit_sound(...)`.
- `presets/*.tres`: Ready-to-use profiles (`paper_bundle.tres`, `wood_crate.tres`, `oak_desk.tres`, `iron_handcart.tres`, `brass_hardware.tres`, `stone_block.tres`).

## Verification

```bash
export DOTNET_ROOT="$HOME/.dotnet" && export PATH="$DOTNET_ROOT:$PATH"
/home/spark/godot_48/Godot_v4.8-stable_mono_linux_x86_64/Godot_v4.8-stable_mono_linux_x86_64 \
  --headless --path . --audio-driver Dummy --fixed-fps 60 \
  --script res://tests/framework/physics_calculator_test.gd -- --no-mouse-capture --no-rule-save
```
