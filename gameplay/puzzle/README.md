# gameplay/puzzle/

Playable Long Puzzle Flow scenarios implementing newspaper-driven historical re-enactment and reversible/persistent structural mutations for *East of Babel (东方梦华录)*.

## Modules

- `NewspaperReenactmentController.gd`: Reusable multi-stage controller coordinating archive clue discovery (`NewspaperCatalog`), Rule I-03 active-light verification, declarative predicate evaluation, and stage progression with duck-typed hooks for `framework/puzzle/` (`PuzzleFlowGraph`, `ReenactmentValidator`) and `WorldRuleHost`.
- `StructuralMutationSequence.gd`: Executes and snapshots architectural mutations (corridor bulkhead shift, sealed passage gate unlock, `LevelMover3D` actuation, lighting shift, and optional `RoomPuzzleBoard3D` / `StructuralMutationBridge` delegation) with exact `capture_initial_state()` / `rollback_sequence()` support.
- `ParityReenactmentScenario.gd`: Self-contained 4-stage playable scenario grounded in canonical `NP-04` (`imperial_times_1922_4812`) and `NP-18` (`delayed_gazette_1922_094`):
  1. **Archive Clues**: Discover `NP-04` (8.5% moisture counterweight discrepancy) and `NP-18` (17-second relay window).
  2. **Lamp Verification (Rule I-03)**: Verify archive clues under an active light source.
  3. **Physical Re-enactment**: Place counterweight mass within `12.0..18.0 kg` and activate the relay within the `17.0 s` window.
  4. **Structural Mutation**: Shift the corridor bulkhead, unlock the next-district passage, publish `puzzle_parity_solved = true`, and support clean `reset_scenario()` rollback.

## Headless Verification

```bash
export DOTNET_ROOT="$HOME/.dotnet" && export PATH="$DOTNET_ROOT:$PATH"
/home/spark/godot_48/Godot_v4.8-stable_mono_linux_x86_64/Godot_v4.8-stable_mono_linux.x86_64 \
  --headless --path . --audio-driver Dummy --fixed-fps 60 \
  --script res://tests/gameplay/long_puzzle_flow_test.gd -- --no-mouse-capture --no-rule-save
```
