# framework/camera — Cinemachine 3D 相机管线

本目录实现面向 Godot 4.7 的 Unity Cinemachine 3.x 风格 3D 相机核心管线与 Body 跟随组件（仅依赖 `framework/`）。

## 坐标系约定
- Godot 右手系：相机朝向 `-Z`、`+X` 为右、`+Y` 为上。
- 所有对 `get_global_transform_interpolated()` 的访问均在节点未入树时自动安全回退到 `global_transform`，保障无头单元测试稳定运行。
- `CinemachineBrain3D` 驱动单个 `Camera3D` 时会自动将其 `physics_interpolation_mode` 设为 `Node.PHYSICS_INTERPOLATION_MODE_OFF`，避免物理插值与相机阻尼叠加抖动。

## 四阶段管线
`VirtualCamera3D.update_camera_state(world_up, delta)` 按固定顺序执行：
1. **Pre-Pipeline**：触发已启用的 `CameraExtension3D.pre_pipeline_mutate`
2. **Stage.BODY**：执行 `CameraBodyComponent3D` 与对应扩展回调
3. **Stage.AIM**：执行 `CameraAimComponent3D` 与对应扩展回调
4. **Stage.NOISE**：鸭子类型调用 `noise.mutate_state` 与对应扩展回调
5. **Stage.FINALIZE**：执行最终阶段扩展回调

## 核心文件清单
| 文件 | 职责 |
|---|---|
| `CameraDamper3D.gd` | 指数阻尼 (`damp_alpha`/`damp_float`/`damp_vec3`/`damp_angle`) 与 6 种混合曲线 (`CUT`..`HARD_OUT`) |
| `CameraLens3D.gd` | 镜头参数 (`fov`/`near`/`far`/`dutch`) 复制、插值与 `Camera3D` 应用 |
| `CameraState3D.gd` | 管线中间态、修正量合成、绕局部 `-Z` Dutch 滚转与最短弧四元数 `lerp_state` |
| `CameraBodyComponent3D.gd` | Body 组件基类（含安全插值变换工具） |
| `CameraAimComponent3D.gd` | Aim 组件基类 |
| `CameraExtension3D.gd` | 管线扩展基类（前后阶段钩子） |
| `VirtualCamera3D.gd` | 虚拟相机节点、优先级/`activation_seq`、4 阶段管线、传送通知与强制位姿 |
| `CinemachineBrain3D.gd` | 单相机仲裁器、自定义混合规则、最大深度 4 递归嵌套 `BlendNode` 与回切等比缩时 |
| `ThirdPersonFollow3D.gd` | Origin→Shoulder→Hand→Camera 三枢轴越肩跟随、平滑换肩与球体防穿墙 |
| `OrbitalFollow3D.gd` | 右手系球面轨道跟随、非对称输入加减速阻尼与自动回正 Recenter 状态机 |
| `FollowTransposer3D.gd` | 三种 `BindingMode` 局部空间三轴独立阻尼与参考基旋转阻尼 |
