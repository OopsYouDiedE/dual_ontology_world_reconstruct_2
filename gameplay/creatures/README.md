# East of Babel — Playable Ecological Creature Prototypes (`gameplay/creatures/`)

Whitebox 3D ecological creature prototypes built for Godot 4.8 (`CharacterBody3D`), aligned with the Wave 4 Rain World-style ecology contract (`EcologyCreatureBase`).

## Prototypes

| Species | Scene & Script | Mass / Buoyancy | Core Emergent Behavior |
| :--- | :--- | :---: | :--- |
| **PaperMoth** | `paper_moth/PaperMoth.tscn`, `PaperMoth.gd` | `0.35 kg` / `0.20` | Phototactic flying scavenger drawn to active lights and paper bundles; scatters on loud impact sounds (`intensity > 0.6`). |
| **PipeCrawler** | `pipe_crawler/PipeCrawler.tscn`, `PipeCrawler.gd` | `22.0 kg` / `0.65` | Multi-segment procedural quadruped predator; hunts `PaperMoth`, investigates thrown-object sounds, and retreats to shelter under strong direct light or large threats. |
| **LanternSlug** | `lantern_slug/LanternSlug.tscn`, `LanternSlug.gd` | `14.0 kg` / `1.05` | Heavy amphibious grazer; floats/swims in water, approaches calm players out of curiosity, and curls into a `14.0 kg` armored shell on impact for counterweight puzzles. |

## Integration Contract

- `EcologyCreatureBase` accepts an optional duck-typed `ecology_world: Node` implementing `query_stimuli(pos: Vector3, sense_radius: float) -> Dictionary`.
- When `ecology_world` is not injected, each creature automatically falls back to its built-in TTL stimulus queue (`notify_sound`, `notify_light`, `notify_food`, `notify_shelter`, `notify_threat`) and optional scene-group sensing, allowing standalone testing and zero-race parallel execution.
- Physical impacts flow through `apply_physical_impact(impulse_ns, contact_point, source)` using unified SI units (`kg`, `m/s`, `N·s`).

## Headless Verification

```bash
godot --headless --path . --audio-driver Dummy --fixed-fps 60 \
  --script res://tests/gameplay/ecology_creatures_test.gd -- --no-mouse-capture --no-rule-save
```
