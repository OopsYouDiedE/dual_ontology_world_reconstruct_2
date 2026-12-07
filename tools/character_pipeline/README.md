# tools/character_pipeline/ · 人物管线

- 放：人物网格检视与离线加工工具：`compare_meshes.py`（GLB 并排比对）、`mpfb_face_fit.py`（MPFB2 脸型拟合）、共享助手 `meshkit.py`。
- 不放：人物资产（`assets/characters/`）。规范见 `docs/production/characters.md`。
- `repair_opening_clothes.py`：按基线 GLB 的哈希选择四位主角的局部贴合配方。侦探和霍铎收内层侧片，雀儿收袖口内层及上段长袜，卢西安收腰带侧片并重新分配下摆腿部权重。流程不放大外套，不改脸部、骨架、动作或贴图。用 `python tools/character_pipeline/repair_opening_clothes.py ORIGINAL.glb OUTPUT.glb` 从修改前的版本重建（输出放 `.runtime/`）。统一贴合依赖 NumPy；复现更早的霍铎袖口修复还需 SciPy。

### 侦探 MPFB2 重建（Blender 扩展层）

`build_detective_mpfb.py` 在 Blender 5.3 + MPFB 2.0.18 里生成侦探，顺序是：

1. MPFB 素体（hm08）加目标混合 `DETAILS`；
2. 动漫脸型拟合，再叠鼻部棱面；
3. 宏参数求解（颅顶到下巴 7.5 头身、裆高比、肩峰宽）；
4. 眼部件、头发、眼镜、衣层、表情键、追加骨；
5. 输出 `assets/characters/heroes/detective_mpfb.glb`，连同 `.recipe.json` 和 `.extra_bones.json`。

需要先装好 MPFB 2 扩展。`install_mpfb_toolkit.py` 把 `mpfb_detective/` 装成本地扩展，MPFB 侧栏会多出一个面板，可以手动逐步执行。扩展层不改 MPFB 本体，许可证同为 GPL-3。

```
blender -b --factory-startup --python tools/character_pipeline/build_detective_mpfb.py -- --stage body
blender -b --factory-startup --python tools/character_pipeline/build_detective_mpfb.py -- --stage full
```

`body` 阶段只出素体和头部验收图，约 40 秒。`full` 阶段出成衣 GLB 和贴图。验收图写到 `.runtime/detective_mpfb/`：

- `body_face_sheet.png`：光头，3 行（灰模 / 线框 / 硬边卡渲）× 3 列（正面 / 3/4 / 正侧面）；
- `full_face_sheet.png`：戴上头发、眉毛、眼镜，3 行（成品材质 / 线框 / 卡渲）× 3 列，列同上。

| 模块（`mpfb_detective/`） | 作用 |
|---|---|
| `anime_face.py` | 动漫脸型拟合，存为形态键 `detective-anime-face`，下颌线带存为顶点组 `detective-jawline`。拟合项：下庭比例（下巴上收、嘴上提）、平脸颊、高下颌角直线 V（侧面下颌底线是紧绷直线，接颈处平滑）、尖鼻、薄唇、窄眼浅眼窝、太阳穴外扩、颅顶压低 |
| `sculpt.py` | 棱面雕刻（法线驱动 ARAP）。侦探只用 `nose` 区 |
| `anime_eyes.py` | 眼睑开口、眼球 / 虹膜 / 高光 / 上睑阴影、头部 toon 法线 |
| `ink.py` | 分区描边权重（`ink` 顶点色），Godot 端由 `CastInkEdge.gdshader` 绘制 |
| `expressions.py` | 用 MPFB 表情单元生成 `FaceExpression` 形态键 |
| `rigging.py` | mixamo 52 骨，加眼骨、颌骨和 `hem_` 下摆链；sidecar JSON |
| `headgear.py` / `tailoring.py` / `wardrobe.py` | 头发、眉毛、睫毛、眼镜 / 大衣剪裁细节 / 由 MPFB 系统服装改裁的衣层 |
| `paint.py` / `meshops.py` / `mpfb_link.py` / `mpfb_patches.py` | 贴图绘制 / 网格工具 / 定位 MPFB 服务 / MPFB 运行时补丁 |
| `ui.py` | MPFB 侧栏面板 |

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

### 开场四人：重拓扑、UV 和 Toon 试衣

四套正式外观载于 `assets/characters/heroes`，通过同一套 `ProductionCast` 加载。整合时保留原有骨架、动画、脸和道具；烘焙工具只替换审核过的旧衣片，不为了盖住内层而全局放大，也不自动删掉可能暴露的身体面。

| 角色 | 重画的衣物结构与 UV |
| --- | --- |
| 侦探 | 石板蓝长大衣：闭合袖窿、上下袖片、翻领、袋盖、袖口和中后衩。袖山和衣身共享缝合边；旧里衫、裤子、背带和挎包仍沿用。 |
| 霍铎 | 工作罩衣、卷袖、胸兜、吊带、工作裤和靴子的裁片各自布线，烘焙车缝线迹。 |
| 雀儿 | 橄榄色外衣、内裙和酒红围巾分层布线，分别展开袖片、裙片和围巾流苏。 |
| 卢西安 | 梅色长外衣加单肩披衣，后背与手臂的活动边分开，保留乐器与腰带；调整了袖窿方向及上臂权重。 |

新衣料图集保留原有色系，使用分片染色、斜纹或微纤维与缝线。`Wardrobe_` 材质走 `WardrobeCloth.gdshader`：关闭镜面高光，使用平滑的二阶 Toon 明暗分面与视角轮廓压暗；物理灯距衰减连续，灯具、眼睛和原配件材质仍由普通人物材质处理。

从项目根目录重烘焙（NumPy；`.runtime/` 不提交）：

```powershell
python tools/character_pipeline/stage_wardrobe_atlas.py baseline .runtime/wardrobe_stage/baseline
$ref = '.runtime/wardrobe_stage/baseline'
python tools/character_pipeline/bake_detective_coat.py "$ref/detective.glb" .runtime/wardrobe_review/detective.glb --mesh-report .runtime/wardrobe_review/detective-mesh.npz --pattern-obj .runtime/wardrobe_review/detective-pattern.obj
python tools/character_pipeline/bake_hale_workwear.py "$ref/hale.glb" .runtime/wardrobe_hale/hale-workwear.glb
python tools/character_pipeline/bake_quer_outfit.py --source "$ref/quer.glb" --output .runtime/wardrobe_quer/quer_wardrobe.glb
python tools/character_pipeline/bake_lucian_outfit.py "$ref/lucian.glb" .runtime/wardrobe_lucian/lucian-armhole-fix.glb
python tests/world/detective_coat_bake_test.py
```

`stage_wardrobe_atlas.py pack ORIGINAL CANDIDATE .runtime/wardrobe_stage` 生成待安装 GLB 并将新图集放入其相对的 `wardrobe/`，让正式资产保持既有目录和加载路径。先用 Forward+ 验证肩、肘、领口、裙摆和披肩的实际动作，再替换正式文件及图集。

```powershell
Godot --path . --rendering-method forward_plus --script res://tools/capture/review_wardrobe.gd -- detective res://assets/characters/heroes/detective.glb --original res://.runtime/wardrobe_stage/baseline/detective.glb
```

试衣窗口的 `Space` 切换原版和重做版，`A / D` 环绕，`1` 站姿、`2` 步行、`3` 互动、`4` 侦探实际提灯姿势，`L` 开关灯光。把角色 ID 和两个 GLB 路径一起替换可查看其他三位。末尾加 `--capture` 批量保存正面、斜侧和背面的关键动作帧。关卡验收入口是 `app/Run.tscn`（开场）和远征正式场景。
