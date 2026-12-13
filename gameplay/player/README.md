# 玩家控制器

`ShoulderPlayer3D.gd` 管理移动、碰撞、姿态、镜头、物品搬运和骑乘。移动、镜头、搬运调参分别使用 PlayerFeelProfile、CameraFeelProfile 和 CarryProfile 资源。

人物输入由 `framework/ui/player/PlayerInputRouter.gd` 分发。使用 `PlayerInterface.gd` 绑定背包和 HUD，详见 `framework/ui/README.md`。手动试玩默认捕获鼠标。Esc 或反引号释放，单击画面或 F1 恢复，自动测试禁用捕获。
