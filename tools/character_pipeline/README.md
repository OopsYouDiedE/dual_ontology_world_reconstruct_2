# tools/character_pipeline/ · 人物管线

- 放：人物网格检视与离线加工工具：`compare_meshes.py`（GLB 并排比对）、`mpfb_face_fit.py`（MPFB2 脸型拟合）、共享助手 `meshkit.py`。
- 不放：人物资产（`assets/characters/`）。规范见 `docs/production/characters.md`。
- `repair_opening_clothes.py`：按基线 GLB 的哈希选择四位主角的局部贴合配方。侦探和霍铎收内层侧片，雀儿收袖口内层及上段长袜，卢西安收腰带侧片并重新分配下摆腿部权重。流程不放大外套，不改脸部、骨架、动作或贴图。用 `python tools/character_pipeline/repair_opening_clothes.py ORIGINAL.glb OUTPUT.glb` 从修改前的版本重建（输出放 `.runtime/`）。统一贴合依赖 NumPy；复现更早的霍铎袖口修复还需 SciPy。

### Close-up note grips

`bake_note_grips.gd` crops the forearm and fingers from the weighted MPFB wardrobe-base GLB and bakes a thumb-over, fingers-under pose. Run from the project root with Godot .NET:

```powershell
Godot --headless --script tools/character_pipeline/bake_note_grips.gd -- .runtime/mpfb_rig/detective/detective_base_for_clothes.glb res://world/props/desk_kit
```

The production third-person body is simplified at the hands. Use the wardrobe base with per-phalanx weights for this tool; only the two cropped posed meshes are shipped. A local thumb-pad corrective and a 3 mm trim at the paper edge leave clearance for lift and tilt.

### 分区缝合与内层遮挡烘焙（Blender）

`wardrobe_bake.py` 给已打版、试身的服装做导出前缝合与遮挡预检。加厚会改变轮廓；此步骤只合并接缝与标记/删除内层面。适用于完整着装的固定套装，原始 `.blend` 始终保留。

1. **先分片、后绑骨。** 在 Blender 把前身、后身、袖管、里层分开。将身体或可信的相邻部件作为参考，分区用 `Data Transfer → Nearest Face Interpolated` 传权重，再检查骨组：衣身主要跟躯干，袖管主要跟上臂/前臂，肩口留渐变。领口、门襟、袖口保留边环。手工试身并配对接缝，把外套裁片并入同一网格对象，接缝顶点暂不合并，保留各片 UV 和材质。每对接缝边链等长、点序对应；多片交会的公共端点先在 Blender 手工处理。命令只焊指定的边链，封闭合缝后可继续制作肩肘的姿势修形。
2. **标记允许裁掉的内层面。** 在裸体或内衣上建两个 Boolean / Face 属性：`wardrobe_candidate`（允许候选）、`wardrobe_protected`（始终保留）。把领口、门襟、腕口、露出的内搭、可掀开的下摆标成保护面。程序额外保护开放边和非流形边，以及至少一圈邻面。
3. **为固定遮挡区域建随骨架变形的覆盖单元。** 单元是独立、封闭、凸的辅助网格，可以用多个小单元贴合安全区。每个单元必须位于真实封闭的外层覆盖范围内，禁用人为封住袖口或门襟来制造假遮挡；悬空下摆、可能敞开的外套与可脱换层通常不适合作为遮挡依据。覆盖单元仅用于烘焙，别导出到 Godot。
4. **逐姿势预览再裁切。** 在审查用的 Blender 时间轴列出站姿、走路、拾物、伸手、提灯、互动的关键帧和峰值（支持小数帧）。候选面的全部顶点须在每个抽样姿势中都落在同一覆盖单元内；离边界的最小距离须大于 `clearance_m + motion_allowance_m`。后者是从抽样到任意允许姿势的相对运动/间隙变化上界；采样本身无法证明这个上界。用 Godot 的实际动作和 IK 幅度审核外层、代理和间隙。遇到动态换装、未覆盖的姿势或拿不准上界时，保留预览属性，不删面。为不同衣着状态分别导出，不能复用一个已裁切的内层。

配方示例（将编号、对象、帧及距离改为实际资产的数据）：

```json
{
  "stitch": {
    "CoatPanels": {
      "max_gap_m": 0.004,
      "seams": [{"edges": [[1, 2, 3], [21, 22, 23]]}]
    }
  },
  "coverage": {
    "Vest": {
      "cells": ["CoveredVestSideLeft", "CoveredVestSideRight"],
      "frames": [1, 12.5, 24, 40, 56],
      "clearance_m": 0.004,
      "motion_allowance_m": 0.006,
      "guard_rings": 2,
      "reviewed_envelope": false
    }
  }
}
```

```powershell
blender -b .runtime/source.blend --python-exit-code 1 --python tools/character_pipeline/wardrobe_bake.py -- .runtime/wardrobe.json .runtime/wardrobe_preview.blend
blender -b --factory-startup --python-exit-code 1 --python tests/world/wardrobe_bake_test.py
```

默认输出缝合后的副本和 `wardrobe_occluded` 面属性，检查这个属性选中的面在引擎姿势下是否完全藏住。独立验证包络后，才将 `reviewed_envelope` 设为 `true` 并加 `--apply` 写出一个新的 `.blend`。缝合应早于姿势修形；带形态键的内层保持预览，裁切需走单独的形态键保留流程。对正式四人分别审核并记录裁片、保护边界与姿势；既有合批 GLB 不作为可自动猜测裁缝边界的打版源。
