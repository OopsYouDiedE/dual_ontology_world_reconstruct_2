# tools/rendering

项目渲染管线与着色器资源构建工具目录。

## 脚本清单

- `build_visual_shader_groups.gd`（Godot Headless `SceneTree`）：
  - 批量生成并保存 3 个可复用的 Godot 4.8 `VisualShaderGroup`（`.tres`）子图至 `res://framework/rendering/visual_shader_groups/`：
    - `SoftToonLightGroup.tres`：三阶柔和赛璐璐光照衰减子图。
    - `HallInkEdgeGroup.tres`：基于 Fresnel 的墨线描边与色块混合子图。
    - `TarCycleTintGroup.tres`：全局 20 分钟黑泥周期（TarCycle）高度/强度着色子图。
  - 生成并校验实例化上述 3 个子图的示例着色器 `AcademyCelDemo.tres`。
  - 运行方式：`Godot_v4.8-stable_mono_win64_console.exe --headless --path . -s res://tools/rendering/build_visual_shader_groups.gd`
