# Ecological Creature Core Engine (`framework/ecology/`)

Rain World-inspired ecological simulation core for **《东方梦华录》 (*East of Babel*)**.
Provides pure, deterministic, Inspector-friendly building blocks so creatures live by their own habits, react to physical sound/light/food stimuli, and animate procedurally without scripted patrol rails.

## Modules

| File | Base Class | Responsibility |
| :--- | :--- | :--- |
| `EcologyWorldState.gd` | `Node` | Spatial stimulus blackboard for decaying sound impulses (`emit_sound`), light sources (`register_light`), food/bait (`register_food`), shelters (`register_shelter`), `query_stimuli(pos, sense_radius)`, and off-screen zone-graph abstract migration (`tick_abstract_migration`). |
| `CreatureGenome.gd` | `Resource` | Data-driven species profile: sight range/cone, hearing threshold, light aversion/attraction, `mass_kg`, movement speeds, metabolic drives (`hunger_rate`, `fear_decay`), predator/prey tags, and asymmetric `inter_species_relations` matrix. |
| `CreatureBrain.gd` | `RefCounted` | Pure deterministic 9-state utility AI (`step_brain(delta, genome, perception, memory)`) outputting `{state, target_pos, urgency, target_id}` across `ROAM`, `FORAGE`, `PERCH_REST`, `INVESTIGATE_SOUND`, `STALK_PREY`, `PURSUE`, `FLEE_THREAT`, `SHELTER`, and `CURLED_DEFENSE`, with Rain World-style bistable social memory. |
| `ProceduralLimbLocomotion.gd` | `RefCounted` | Verlet/spring multi-segment spine with grounded-limb gravity scaling and alternating-gait foot-target solver, guaranteeing finite `Transform3D` outputs (zero NaNs). |

## Verification

Run the headless core test suite:

```bash
godot --headless --path . --audio-driver Dummy --fixed-fps 60 \
  --script res://tests/framework/ecology_core_test.gd -- --no-mouse-capture --no-rule-save
```
