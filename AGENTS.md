# Repository Map

Godot 4.8 (Forward+, GDScript) clean whitebox testing repository.

## Directory Layout
- `levels/sandbox/`: Focused interactive & physics testbeds (`test_controller_showcase`, `test_global_tar_cycle`, `test_tar_physics_showcase`, `test_tar_dynamic_topology`).
- `gameplay/`: Protagonist controller (`player/`), whitebox rig loader (`crossing/`), extracted 9x9 room-puzzle board controller (`room_puzzle/`), and black-tar cycle (`tar_cycle/`).
- `framework/`: Core runtime modules (protagonist radial HUD & spatial inventory `inventory/`, `ui/`, `input/`, `interaction/`, `minigames/`, `level/`, `rules/`, `rendering/`, `audio/`).
- `world/`: Structural pieces & 3D puzzle board (`structure/`, `structure/rogue/`), procedural building recipes (`building/`), recipe catalog wrapper (`furniture/`).
- `addons/`: Editor plugins (`archbuilder`, `editor_layout_manager`, `path_guard`, `room_puzzle_board`).
- `assets/characters/animations/`: Whitebox character rig & locomotion library (`whitebox_controller_anims.glb`).
- `mcp/game/`: Runtime automation bridge.
- `tests/` & `tools/`: Headless verification tests, capture scripts, and repo maintenance hooks.

## Verification Commands
- Broken-link check: `godot --headless --path . -s res://addons/path_guard/check.gd`
- Layout audit: `godot --headless --path . -s res://tools/repo/architecture_audit.gd`
