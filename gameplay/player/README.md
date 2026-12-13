# 玩家控制器

`ShoulderPlayer3D.gd` 管理移动、碰撞、姿态、镜头、物品搬运和骑乘。移动、镜头、搬运调参分别使用 PlayerFeelProfile、CameraFeelProfile 和 CarryProfile 资源。

人物输入由 `framework/ui/player/PlayerInputRouter.gd` 分发。使用 `PlayerInterface.gd` 绑定背包和 HUD，详见 `framework/ui/README.md`。启动时保持自由鼠标，右键拖动，F1 主动锁定，Esc 释放。
