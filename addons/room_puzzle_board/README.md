# Room Puzzle Board Addon

- **Purpose**: Godot EditorPlugin (`房间拼图` dock in `DOCK_SLOT_RIGHT_UL`) for editing `RoomPuzzleBoard3D` N×N polyomino & composite room boards directly inside the 3D viewport.
- **Entry points**:
  - `puzzle_board_plugin.gd`: EditorPlugin registration, selection latching, and `--puzzle-board-capture` automated editor verification.
  - `puzzle_board_dock.gd`: Interactive grid canvas, piece palette, preset layouts, unplaced temporary staging, and UndoRedo integration.
- **Does not belong here**: Runtime level controllers (see `levels/`) or shared terrain board runtime classes (see `world/structure/RoomPuzzleBoard3D.gd`).
