# gameplay/player/ · 玩家

- 放：第一人称玩家角色 `RoguePlayer.gd` / `RoguePlayer.tscn`（脚底原点，挂在房间 SubViewport 下）；肩后相机侦探 `ShoulderPlayer3D.gd`（探索 / 桌面聚焦 / 检视三态单相机缓动，书桌标定间使用）。
- 不放：输入键位权威（`framework/level/AcademyUnifiedInput.gd`）、手感参数（`framework/level/FeelProfile.gd`）。
