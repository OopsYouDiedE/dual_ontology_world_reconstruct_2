# framework/animation

Godot 4.8 动画插值升级与辅助工具目录。

## 脚本清单

- `MakimaAnimationUpgrader.gd`（`class_name MakimaAnimationUpgrader`）：
  - 将机关、门体、镜头与灯光等稀疏关键帧或三次（Cubic）轨道升级为 Godot 4.8 Modified Akima（`INTERPOLATION_MAKIMA` / `INTERPOLATION_MAKIMA_ANGLE`），消除过冲并保持平滑过渡。
  - 自动跳过 52 骨骼体系与高密度骨骼轨道（`Skeleton3D:` / `Armature` / `mixamorig` 或关键帧数 `> 24`），保留线性插值以避免骨骼形变异常。
  - 提供 `upgrade_animation(anim, include_sparse_linear)` 与 `upgrade_player(player, include_sparse_linear)` 两个静态入口。
