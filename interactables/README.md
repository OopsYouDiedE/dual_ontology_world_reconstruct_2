# Interactables

所有关卡可互动物件按功能种类归类存放，每个物件原型独立一个文件夹（`<Name>.gd` + `<Name>.tscn`），统一继承 `InteractablePropBase.gd`：

- `switches/`：开关与闸门控制（`wall_light_switch`, `breaker_switch`, `delay_switch`, `shelter_latch`, `counterweight_latch`）
- `pickups/`：拾取道具与蓝图（`screwdriver`, `chess_knight`, `newspaper`, `blueprint_plate`, `copper_fuse`, `cold_ration`）
- `mechanisms/`：机械、阀门与光学设备（`stop_valve`, `handwheel_pickup`, `winch_console`, `pipe_release_valve`, `light_shaper`, `capacitor_relay`）
- `lighting/`：可调照明（`work_light`）
- `furniture/`：家具、挡板与容器（`chessboard_endgame`, `bed`, `dresser_drawer`, `movable_crate`, `vent_grille`）
- `portals_and_hubs/`：门禁、沙盘台、回收托盘与终局塔（`exit_door`, `puzzle_console`, `recovery_tray`, `exit_tower`）
