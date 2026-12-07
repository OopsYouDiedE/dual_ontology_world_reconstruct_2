# tools/capture/ · 实机截图

- 放：真实 Forward+ 窗口里的评审截图脚本：`capture_hall_views.gd`（大厅）、`capture_rule_env_testbed.gd`（试验屋与展厅队友）、`capture_desk_calibration.gd`（书桌标定间 16 张）、`record_desk_calibration.gd`（书桌标定间四镜头实机录像，配合 `--write-movie`）、`capture_observation_hold.gd`（观测锚定试验屋与 302 开局剧情 16 张）、`capture_world_rules.gd`（常驻规则 S-02 / S-06 两个测试场景与 302 早晨的换叶前后）。
- 不放：断言测试；输出写到 `.runtime/`。

## opening_15m_shots.gd · 15 分钟开场关卡定点静帧

- 用途：加载 `levels/opening_15m/opening_15m_structure.tscn`，把第三人称玩家依次放到 12 个关键点（302 房、旋转梯脚/中段、中庭、二层画廊、天桥、候车大堂、货梯井、服务隧道、钟楼前台、餐厅地窖、站台闸门），每点只拍 1 张 PNG。
- 约束：只出静帧，不录视频（不用 `--write-movie`）；每张图不超过 1280×720，存盘后复检，超出即退出码 1。
- 运行（窗口模式，headless 无渲染）：
  `.runtime/godot/4.7.2/Godot_v4.7.2-stable_mono_win64_console.exe --path . --rendering-method forward_plus --resolution 1280x720 -s res://tools/capture/opening_15m_shots.gd -- --seed=1001 [--out=res://.runtime/opening_15m_shots]`
- 输出：默认 `.runtime/opening_15m_shots/NN_名字.png`，stdout 每张打印 `SHOT 路径 WxH feet=落点`。
- 坐标：高度取 `Opening15mLayout.Y_UP / Y_DN`；每点放置前从 y+0.9 向下射线求地面再落脚（旋转梯中段实际落在 y≈2.3 的踏步上，找不到地面时打印 `NOFLOOR` 并用原 y）。朝向按“面朝方向”换算 yaw = atan2(-fx, -fz)（yaw 0 看 -Z、π 看 +Z、+π/2 看 -X、-π/2 看 +X）。
