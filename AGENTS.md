# Repository Map

Godot 4.8 (Forward+, GDScript) clean whitebox testing repository.

## Directory Layout
- `levels/sandbox/`: Focused interactive & physics testbeds (`test_controller_showcase`, `test_wake_light_anchor`), with shared builders in `levels/_shared/`.
- `gameplay/`: Protagonist controller (`player/`), whitebox rig loader (`crossing/`), and extracted 9x9 room-puzzle board controller (`room_puzzle/`).
- `interactables/`: Reusable interactive props, switches, mechanisms, lighting, furniture, pickups, and portals/hubs (`InteractablePropBase.gd`).
- `framework/`: Core runtime modules (protagonist radial HUD & spatial inventory `inventory/`, `ui/`, `input/`, `interaction/`, `minigames/`, `level/`, `rules/`, `rendering/`, `audio/`, and `documents/`).
- `framework/documents/`: Authoritative 38-press SSOT schema (`EmpireSystemSchema.gd`) and newspaper catalog/issue data (`NewspaperCatalog.gd`, `NewspaperIssueData.gd`).
- `world/`: Structural pieces & 3D puzzle board (`structure/`, `structure/rogue/`), procedural building recipes (`building/`), recipe catalog wrapper (`furniture/`).
- `docs/`: Project documentation (`design/`, `knowledge_base/`, `newspaper/`, `worldbuilding_eastern_empire_v2/`).
- `addons/`: Editor plugins (`archbuilder`, `editor_layout_manager`, `path_guard`, `room_puzzle_board`).
- `assets/characters/animations/`: Whitebox character rig & locomotion library (`whitebox_controller_anims.glb`).
- `mcp/game/`: Runtime automation bridge.
- `tests/` & `tools/`: Headless verification tests, capture scripts, and repo maintenance hooks.

## Verification Commands
- Keep the desktop pointer free during automation. Prefer headless tests. For any graphical test or capture, pass `--no-mouse-capture` after the Godot `--` separator. Manual F6 play captures the cursor by default.
- Broken-link check: `godot --headless --path . -s res://addons/path_guard/check.gd`
- Layout audit: `godot --headless --path . -s res://tools/repo/architecture_audit.gd`
