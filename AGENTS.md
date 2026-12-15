# Repository Map

Godot 4.8 (Forward+, GDScript) clean whitebox testing repository.

## Stage completion
- At the end of every work stage, including documentation and audits, automatically sync with GitHub. Commit only the completed stage's changes after verification. Preserve unrelated or unfinished work, including staged changes.
- Pull the current branch's upstream with `git pull --ff-only`, then push the completed commits to the same branch. For a new branch, fetch `origin`, check for an existing remote branch of the same name, and pull from it if present. Otherwise check the base branch for updates before the first `git push -u origin HEAD`.
- Verify that the remote branch tip matches local `HEAD`. Report the branch, commit and sync status. If histories diverge, reconcile safely and rerun affected checks. Preserve both sides and report any unresolved conflict or permission failure. Never force-push as part of routine sync.

## 宣传视频交付要求
- 按 [视频发布约定](docs/trailer/release.md) 执行。沿用第一期的片尾叠字方式，最后两秒直接在原镜头上淡入两行「东方梦华录」「EAST OF BABEL」。保持原画面到最后一帧，禁止换背景、切片尾卡或添加底板。
- 读报视频按原报比例铺满画面。正文期间不加上下文案、页脚、角标或边框。导出后对照最后两秒前后的帧，确认背景连续。密集报文按发布约定先用半秒半透明遮罩压暗原镜头，再叠米金片名与底部开发状态小字。

## Directory Layout
- `levels/sandbox/`: Focused interactive & physics testbeds (`test_controller_showcase`, `test_wake_light_anchor`), with shared builders in `levels/_shared/`.
- `gameplay/`: Protagonist controller (`player/`), whitebox rig loader (`crossing/`), and extracted 9x9 room-puzzle board controller (`room_puzzle/`).
- `interactables/`: Reusable interactive props, switches, mechanisms, lighting, furniture, pickups, and portals/hubs (`InteractablePropBase.gd`).
- `framework/`: Core runtime modules (protagonist radial HUD & spatial inventory `inventory/`, `ui/`, `input/`, `interaction/`, `minigames/`, `level/`, `rules/`, `rendering/`, `audio/`, and `documents/`).
- `framework/documents/`: Authoritative schema for 53 publications (NP-01 through NP-52 and SP-01) in `EmpireSystemSchema.gd` and newspaper catalog/issue data (`NewspaperCatalog.gd`, `NewspaperIssueData.gd`).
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
