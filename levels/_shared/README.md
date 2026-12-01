# levels/_shared/ · 多关卡共用内容

- 放：`structures/`（房间结构 .tscn：墙、楼梯、窗、灯，用 ArchBuilder 搭）与 `stages/`（随种子插入的机关舞台 .tscn，由 `world/structure/StageSocket3D.gd` 按名加载，可 F6 单独预览）。
- 不放：脚本类（放 `world/`）、只属于单个关卡的内容。
