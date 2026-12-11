# framework/vfx

Godot 4.8 场景特效节点与预制体目录，面向 1-1 光锚流迹与 1-3 停电追逐警戒演出。

## 组件清单

- `AnomalyAnimatedDecal3D.gd` / `AnomalyAnimatedDecal3D.tscn`（`class_name AnomalyAnimatedDecal3D`，继承 `Decal`）：
  - 支持精灵表逐帧翻页（`sprite_sheet`、`hframes`、`vframes`、`fps`），未配置贴图时自动生成 4 帧程序化规则怪谈墨环贴花作为回退。
  - 提供 `set_alert_state(active)` 切换警戒态发光脉冲（`emission_energy`）与压暗色调。
- `LightAnchorTrail3D.gd` / `LightAnchorTrail3D.tscn`（`class_name LightAnchorTrail3D`，继承 `Trail3D`）：
  - 基于 Godot 4.8 原生 `Trail3D` 的三阶赛璐璐加法混合光带，配置琥珀金渐变与宽度衰减曲线。
  - 提供 `set_flow_active(active, clear_existing)` 控制发射开关并在光锚瞬移时清理残余尾迹。
