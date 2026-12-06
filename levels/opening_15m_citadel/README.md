# Opening 15m Citadel (`levels/opening_15m_citadel/`)

Stormveil/Leyndell-grade 1900 Grand Hotel & Metropolitan Transit Citadel procedural architecture pipeline built on a compact `36m × 36m` (`6 × 6` cells, `CELL_SIZE = 6.0m`) multi-story 3D macro envelope.

## Modules
- `CitadelMacroGraph.gd` (`class_name CitadelMacroGraph`, `extends RefCounted`): Stage 1 (vertical spine & headroom reservation) and Stage 2 (interlocking shared-wall room graph, dual-path loop closure, subterranean 5-primitive gas-pipe maze, and multi-story sightlines).

## Vertical Strata & Reserved Spines
- **B1 Sump (`y = -7.5m`, `layer_y = -2`)**: Lower Sump Vault accessed via `H` drop-holes from B1 and exited via a sump drainage ladder.
- **B1 (`y = -4.5m`, `layer_y = -1`)**: Subterranean Boiler Hall & Riveted Gas-Pipe Maze (`I`, `L`, `T`, `S`, `H` primitives with catwalk tops), Lift Shaft Pit `(4,2)`, Pantry Service Stair landing `(0,3)`, and Clocktower Inspection Hatch `(3,4)`.
- **F1 (`y = 0.0m`, `layer_y = 0`) & F1.5 (`y = +1.5m`, `layer_y = 0`)**: Central `2 × 2` double-height Vaulted Foucault Pendulum Atrium `(2,2)..(3,3)`, flanked by Gatehouse Entry (under `Y+4.5m` F2 overhang), Dark Switchback Stairwell Tower `(1,1)`, Circular Wrought-Iron Lift Shaft `(4,2)`, Liftside Safe Room `(4,3)`, Terraced Dining Salon (`F1.5`), Service Pantry `(0,3)`, Reading Room, Sealed Archive Vault (`F1.5`), Clocktower Desk, and Platform Exit Gate.
- **F2 (`y = +4.5m`, `layer_y = 1`)**: Reserved `2 × 2` Atrium `HEADROOM` void, Wake Room 302, Charred Room 304, F2 Overlooking Mezzanine Gallery (with L-Gap One-Way Drop `ΔY = 3.0m` down to F1.5 Dining Terrace), Dark Switchback Stairwell Tower, and Lift Shaft F2.
- **F2.5 (`y = +7.5m`, `layer_y = 2`)**: Atrium & exterior wall-hugging Clerestory Catwalk.

## Dual-Path & Loop Closure Invariants
- **Short-Risky Spine**: Gatehouse Entry (under `Y+4.5m` overhang) → Foucault Pendulum Atrium → B1 Pipe Shortcut → Clocktower Desk → Platform Exit.
- **Long-Safe Route**: Wake Room 302 / Charred Room 304 → Dark Switchback Stairwell → F1.5 Terraced Dining Salon → F1.5 Sealed Archive Vault → F1 Concourse → Clocktower Desk.
- **Topology Guarantees**: Single connected component, `cyclomatic_loops >= 8` (`E - V + 1 >= 8`), `>= 2` one-way shortcuts (`F2 → F1.5` L-gap drop, `Pantry → Atrium` back-latched gate, `B1 → Clocktower` inspection hatch, `B1 → Sump` drop-hole), and strictly `<= 3` rules per room.
