# `framework/puzzle/` — Long Puzzle Flow Core Engine

Decoupled Godot 4.8 core engine for newspaper-driven historical re-enactment puzzles and persistent structural mutations.

## Modules

- **`PuzzleFlowGraph.gd`** (`PuzzleFlowGraph`): Declarative ordered & branching DAG stage graph (`clue`, `reenactment`, `mutation`, `goal`). Supports `add_stage`, `validate_dag`, `can_advance`, `advance_stage`, `get_stage_status`, `reset`, and JSON-safe serialization (`to_dict` / `from_dict`).
- **`ReenactmentValidator.gd`** (`ReenactmentValidator`): Pure static predicate evaluator operating on a merged blackboard `facts: Dictionary`, returning `{ok: bool, matched: int, total: int, missing: PackedStringArray}`. Supports `clue_verified`, `mass_on_plate_range`, `light_beam_active`, `timing_window_sec`, `rule_fact_equals`, and `object_placed_at`.
- **`StructuralMutationBridge.gd`** (`StructuralMutationBridge`): Deterministic, reversible architectural mutation executor (`shift_position`, `set_visible`, `set_collision_enabled`, `set_property`, `call_method`) with `capture(nodes)` snapshotting and `restore()` rollback.

## Headless Verification

```bash
export DOTNET_ROOT="$HOME/.dotnet"
export PATH="$DOTNET_ROOT:$PATH"
godot --headless --path . --audio-driver Dummy --fixed-fps 60 \
  --script res://tests/framework/puzzle_flow_engine_test.gd -- --no-mouse-capture --no-rule-save
```
