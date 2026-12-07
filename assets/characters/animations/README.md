# assets/characters/animations/ · 角色控制器白模动作库

面向本项目统一 **52 根 Mixamo 骨架**（以 `assets/characters/heroes/detective.glb` 为标准 Rest 姿态与骨骼命名基准）的可复用 3D 角色控制器基础白模动作库，供白模原型角色与正式主角动作系统直接复用。

## 资产文件

- `whitebox_controller_anims.glb`：轻量无贴图白模动作库（含 52 骨 `whitebox_rig` 骨架、简易无贴图白模人偶 `WhiteboxMannequin` 与 31 条完整动作轨道，约 1.7 MB）。

## 开源来源与协议

- **来源动作库**：
  - [Quaternius Universal Animation Library (UAL1 Standard)](https://quaternius.itch.io/universal-animation-library)
  - [Quaternius Universal Animation Library 2 (UAL2 Standard)](https://quaternius.itch.io/universal-animation-library-2)
- **作者**：Quaternius（协力动画师 Gonzalo Furnier）
- **开源协议**：**CC0 1.0 Universal (Public Domain Dedication)** — https://creativecommons.org/publicdomain/zero/1.0/
- **原地转向衍生动作**：`turn_left` / `turn_right` 基于重定向后的 `idle` 姿态由管线脚本程序化生成（CC0 / 项目内自用）。

## 可复现构建命令

原始下载包不提交至仓库（临时下载至 `/tmp/anim_src/`），使用仓库内 Blender 重定向脚本可一键复现导出：

```bash
/home/spark/tools/blender --background --python-exit-code 1 \
  --python tools/character_pipeline/build_whitebox_locomotion_lib.py -- \
  --ual1 "/tmp/anim_src/Universal Animation Library[Standard]/Unreal-Godot/UAL1_Standard.glb" \
  --ual2 "/tmp/anim_src/Universal Animation Library 2[Standard]/Unreal-Godot/UAL2_Standard.glb" \
  --ref-rig "assets/characters/heroes/detective.glb" \
  --out "assets/characters/animations/whitebox_controller_anims.glb"
```

## 动作列表（31 条，24 FPS）

| 分类 | 导出动作名 | 源动作（pack:clip） | 时长 (s) | 循环建议 |
| --- | --- | --- | ---: | --- |
| 基础移动 | `idle` | `ual1:Idle_Loop` | 2.50 | Loop |
| 基础移动 | `walk` | `ual1:Walk_Loop` | 1.33 | Loop |
| 基础移动 | `walk_formal` | `ual1:Walk_Formal_Loop` | 1.33 | Loop |
| 基础移动 | `walk_carry` | `ual2:Walk_Carry_Loop` | 2.00 | Loop |
| 基础移动 | `run` | `ual1:Jog_Fwd_Loop` | 0.92 | Loop |
| 基础移动 | `sprint` | `ual1:Sprint_Loop` | 0.67 | Loop |
| 原地转向 | `turn_left` | `derived:idle_base (+90°)` | 1.00 | One-shot |
| 原地转向 | `turn_right` | `derived:idle_base (-90°)` | 1.00 | One-shot |
| 蹲伏潜行 | `crouch_idle` | `ual1:Crouch_Idle_Loop` | 2.92 | Loop |
| 蹲伏潜行 | `crouch_walk` | `ual1:Crouch_Fwd_Loop` | 2.00 | Loop |
| 跳跃与翻越 | `jump_start` | `ual1:Jump_Start` | 1.33 | One-shot |
| 跳跃与翻越 | `jump_loop` | `ual1:Jump_Loop` | 2.50 | Loop |
| 跳跃与翻越 | `land` | `ual1:Jump_Land` | 1.25 | One-shot |
| 跳跃与翻越 | `roll` | `ual1:Roll` | 1.46 | One-shot |
| 跳跃与翻越 | `slide_start` | `ual2:Slide_Start` | 0.83 | One-shot |
| 跳跃与翻越 | `slide_loop` | `ual2:Slide_Loop` | 2.00 | Loop |
| 跳跃与翻越 | `slide_exit` | `ual2:Slide_Exit` | 0.50 | One-shot |
| 跳跃与翻越 | `climb_up` | `ual2:ClimbUp_1m` | 0.67 | One-shot |
| 场景交互 | `interact` | `ual1:Interact` | 2.00 | One-shot |
| 场景交互 | `pickup` | `ual1:PickUp_Table` | 0.83 | One-shot |
| 场景交互 | `push` | `ual1:Push_Loop` | 2.67 | Loop |
| 场景交互 | `repair` | `ual1:Fixing_Kneeling` | 5.21 | Loop / One-shot |
| 场景交互 | `chest_open` | `ual2:Chest_Open` | 1.38 | One-shot |
| 场景交互 | `idle_lantern` | `ual2:Idle_Lantern_Loop` | 2.50 | Loop |
| 坐姿与起身 | `sit_enter` | `ual1:Sitting_Enter` | 1.29 | One-shot |
| 坐姿与起身 | `sit` | `ual1:Sitting_Idle_Loop` | 1.67 | Loop |
| 坐姿与起身 | `sit_exit` | `ual1:Sitting_Exit` | 1.04 | One-shot |
| 坐姿与起身 | `stand_up` | `ual2:LayToIdle` | 1.54 | One-shot |
| 对话与受击 | `talk` | `ual1:Idle_Talking_Loop` | 2.92 | Loop |
| 对话与受击 | `hit_react` | `ual1:Hit_Chest` | 0.33 | One-shot |
| 对话与受击 | `death` | `ual1:Death01` | 2.42 | One-shot |
