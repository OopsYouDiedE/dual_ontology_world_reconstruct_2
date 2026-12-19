# 换乘层人物工程

入口有[原画与定位](../../docs/design/character_fit/index.html)、[三维模型](../../docs/design/character_fit/studio.html#group)、[图文对照](../../docs/design/character_fit/review.html)和[方法实验](../../docs/design/character_fit/methods.html)。这些页面能直接离线打开。  
日常发版与 52 骨回归完整 SOP 见 [docs/WORKFLOW.md](../../docs/WORKFLOW.md)（SOP-4）；如需全局校验，可运行 `python3 tools/repo/run_all_checks.py`。

## 脚本分层索引（保持原路径以维持零断链）

本目录共包含 **176 个文件**（顶层 141 个脚本/数据 + `atelier/` 35 个子模块）。为保持 Python 顶层 `import`、Node `require('./...')` 以及 `docs/design/character_fit/` 全部外部文档链接 **100% 零断链**，所有历史实验脚本均保留在原路径，不作物理搬迁，而是按职责划分为以下三类（外加支撑主入口的共享核心库与 `atelier/`）：

| 分层类别 | 适用场景 | 代表脚本清单 | 是否纳入日常产线 / CI |
| :--- | :--- | :--- | :---: |
| **Production Entrypoints（生产主入口）** | 日常素体校准、逐件试衣、裁片展开、四款游戏皮肤导出、母版构建与步态烘焙 | `dress_rest.cjs`、`dress_clearance.py`、`check_dressing.cjs`、`check_dressing.py`、`cut_source.cjs`、`cut_chart.py`、`game_export.py`、`player_proof.gd`、`bake_gait.gd`、`gait_proof.gd`、`build.py`、`register.py`、`garment_views.py`、`body_weights.py`、`native_actions.py`、`anatomy_fit.py`、`pack_actions.py` | **是**（日常产线核心入口） |
| **Verification Scripts（专项验收与出图脚本）** | 缝线/母版/交错体检、镜框与脸型校验、动作采样核对、布料量化审计、图文对照打印与数学单测 | `verify_blend.py`、`verify_pattern.py`、`verify_seams.py`、`verify_tailoring.py`、`check_intersections.py`、`check_face.cjs`、`check_face.py`、`check_actions.cjs`、`check_actions.py`、`check_drivers.cjs`、`check_drivers.py`、`check_cloth.cjs`、`cloth_audit.py`、`audit_heads.py`、`measure.py`、`mesh_check.py`、`body_review.cjs`、`body_actions.cjs`、`compare_actions.cjs`、`print_review.cjs`、`turntable.js`、`test_net_spline.py` | **按需 / 修改母版或蒙皮后必跑** |
| **Archived R&D Experiments（历史研究与对照实验）** | 早期方法对比、布料求解器实验、单视角/深度/SfM 重建探索与礼服/衬衫专项试错 | `bs_*`（13 个：`bs_build.ps1`、`bs_motion.py`、`bs_speed.py` 等）、`formal_*`（14 个：`formal_bs.py`、`formal_drive.py`、`formal_trim.py` 等）、`cloth_stark*`、`cloth_vbd.py`、`cloth_trial.py`、`cloth_compare.py`、`cloth_report.py`、`cloth_seams.ps1`、`cloth_views.cjs`、`sfm_check.py`、`depth_fit.py`、`learned_surfaces.py`、`compare_geometry.py`、`prior_check.py`、`video_probe.py`、`visibility.py`、`soma_source.py`、`comparison_fixture.py`、`detective_*`、`tailcoat_net.py`、`trouser_net.py`、`shirt_*`、`check_formal_net.py`、`check_net.py`、`check_quer.py`、`check_shirt_drape.py`、`fastening_*`、`fold_bake.py`、`register_motion.py`、`report.py`、`calibration.cjs`、`snapshot_frames.cjs` | **否**（历史对照归档，仅复现实验时调用） |

> **共享核心库（Shared Libraries）**：`sewing.py`、`clearance.py`、`figure.py`、`human.py`、`wardrobe.py`、`pattern.py`、`tailor.py`、`dressing.py`、`conform.py`、`continuity.py`、`dimensions.py`、`finishing.py`、`gesture.py`、`hair_shell.py`、`coiffure.py`、`pigment.py`、`pinna.py`、`soma_face.py`、`soma_fit.py`、`cameras.py`、`views.py`、`orbit.py`、`action_views.py`、`net_layout.py`、`net_spline.py`、`release.py`、`bake_face.js`、`bake_hair.js`、`proof.js`、`studio_art.js` 与 `atelier/` 目录，供上述入口脚本直接 `import` / `require`，请勿随意改名或移动。

## 校准素体逐件试衣

在仓库根目录使用 Node 和 Blender 5.3 运行。先确保 `artifacts/figure_fit` 已存在。更新主角模型、裁片或校准数据后，依次运行以下命令。

```text
node tools/character_fit/dress_rest.cjs
blender -b --factory-startup --python-exit-code 1 -P tools/character_fit/dress_clearance.py
node tools/character_fit/check_dressing.cjs --proof
blender -b --factory-startup --python-exit-code 1 -P tools/character_fit/check_dressing.py
```

[试衣页](../../docs/design/character_fit/dressing.html)共享素体校准台的中立姿势。先按身材参数调整衣片，再以皮肤最近点和网格邻域平滑修正间隙。根据原始多边形边界移除穿过人体的筒口封面。单穿、扎腰和加外套时的位移独立保存，精度 0.1 毫米。末两步按网页实际输出复核整套衣物和完整皮肤，逐步对照图写入 evidence，去掉 `--proof` 可跳过图片。检查结果写入 `artifacts/figure_fit/look_report.json`，body 记录衣物与皮肤相交的三角面配对数，layers 记录衣物间的配对数。仅前者要求为零。该检查不涵盖自交或动态过程。

## 领片与游戏外观

先完成上面的试衣步骤。使用 Node、Python、NumPy、SciPy、Pillow、Godot 4.8 和 FFmpeg。cut_source.cjs 使用网页试衣数据生成各套网格和领窝尺寸。cut_chart.py 从接缝切开网格并展开主片。game_export.py 会再次调用 cut_source.cjs，再导出四款控制器皮肤。

```text
node tools/character_fit/cut_source.cjs
python tools/character_fit/cut_chart.py
python tools/character_fit/game_export.py
godot --headless --path . --import -- --no-mouse-capture
godot --headless --path . -s res://tests/gameplay/scholar_rig_test.gd -- --no-mouse-capture
godot --headless --path . -s res://tests/gameplay/wardrobe_motion_test.gd -- --no-mouse-capture
godot --minimized --path . -s res://tools/character_fit/player_proof.gd -- --no-mouse-capture
godot --minimized --path . -s res://tools/character_fit/player_proof.gd -- --no-mouse-capture --cast
godot --minimized --path . -s res://tools/character_fit/player_proof.gd -- --no-mouse-capture --cast --cloth-movie
ffmpeg -y -framerate 24 -i artifacts/figure_fit/wardrobe_movie/%04d.png -frames:v 144 -an -c:v libx264 -crf 16 -pix_fmt yuv420p -movflags +faststart docs/design/character_fit/evidence/garment-motion.mp4
```

后三次 Godot 调用需要图形设备。465 次侦探采样检查 52 骨和 31 个片段，四人另有 1800 次动作采样。控制器用四权重蒙皮，手跟随腕骨，长下摆降低腿部权重。UV2 编码材质运动组和可动程度。动作测试检查驱动范围和复位，未检测衣层间动态穿插。领口在 [neckline.js](../../docs/design/character_fit/neckline.js) 定位，在 [collars.js](../../docs/design/character_fit/collars.js) 单独绘出裁片。

## 侦探镜框校验

[脸型对照](../../docs/design/character_fit/detective.html#90)默认仅比较眼镜，脸型是独立的静态试修。原镜框来自提交 `9053f8c1` 的 1.3 毫米镜框模型，已随页面保存。仅重取旧版数据时需运行 `node tools/character_fit/snapshot_frames.cjs`。

```text
node tools/character_fit/check_face.cjs
blender -b --factory-startup --python-exit-code 1 -P tools/character_fit/check_face.py
```

头部摆正时，在两侧各取 49 个截面，按每截面的 7 个顶点求中心。校验线径、共面度、下缘朝向和倾角。同角度比较投影中心线，保留 7° 的佩戴角度，检验线径是否增至 2.6 毫米。Blender 另检验 27 组试修参数下的素体自交，并在 9 组新镜框组合中检查镜架与皮肤相交。另比较调整前后镜桥顶点到皮肤的最近距离。

## 编辑与生成

Blender 5.3.1、带 zlib.crc32 的 Node.js、Python 3.12、NumPy、Pillow、SciPy、scikit-image。工作目录为 artifacts/figure_fit。主工程内嵌 13 张贴图。模型构建和预览不依赖外部视频。

```text
python tools/character_fit/register.py
python tools/character_fit/garment_views.py
blender -b --factory-startup --python-exit-code 1 -P tools/character_fit/build.py -- --export --save --tag Transfer
blender -b --factory-startup --python-exit-code 1 -P tools/character_fit/verify_blend.py
blender -b --factory-startup --python-exit-code 1 -P tools/character_fit/verify_seams.py
blender -b --factory-startup --python-exit-code 1 -P tools/character_fit/check_intersections.py -- --production --frames 13
python tools/character_fit/audit_heads.py --write
python tools/character_fit/measure.py
node tools/character_fit/turntable.js ffmpeg
node tools/character_fit/print_review.cjs
```

打印用 Playwright 和 Chromium，可通过 CHROME_PATH 指定 Chrome。页面按原图区域裁取参考，三维栏独立从网格光栅化。PDF 使用同一页面打印，正文保留可选文字。图像在打印时压缩，原图不变。

## 衣片与视角复核

整体拟合完成后，`sewing.py` 依据同一件衣物的纸样建立共用袖窿环、裤裆和内缝。短袖与领口有折返，马甲、衬衣与肩带各自保留边界。`clearance.py` 依据人体或前一层布面上的近点修正局部间距。`sleeve_side` 顶点属性记录左右袖的动作权重。转台在形变时按原生顶点编号合并 UV 副本的法线，独立衣片不会因为空间接近而焊接。

`verify_seams.py` 重开成品，检查四台正交相机、主衣片的连通性、袖窿边双面邻接和绕向。四名主角各取 13 个动作位置，五名配角各取站姿，放量和受力归零。结果写入 `artifacts/figure_fit/seams.json`。同一衣片的非邻接面自交、马甲与衬衣交叉、与可见皮肤的接触分开记录。这里不检查所有小配件，动作插值也没有布料模拟。皮肤接触计数包括袖口、领口和手掌搭在衣服上的位置。

转台里选择“斜俯 45° × 45°”会同时设置水平角和俯角。Blender 的 Studio 集合下按人物提供同角度正交相机。纸面第 30 页使用 `calibration.cjs` 从历史提交 911dbca4 离线渲染的眼部对照图，仓库只保留该图。动作交并比来自当次导出网格的相机登记，独立方法实验仍保留各自的试验记录。

## 实验复现

### 衣物与素体

[衣物研究](../../docs/design/character_fit/garment_motion.html)中的交叉和形变统计直接读取制作台的量化三角网格。先在仓库根目录执行以下两条指令。

```text
blender -b --factory-startup --python-exit-code 1 -P tools/character_fit/cloth_audit.py
node tools/character_fit/check_cloth.cjs
```

第一条写入 artifacts/figure_fit/cloth_audit.json。加上 `-- --write` 会同步刷新 [CSV](../../docs/design/character_fit/cloth_measurements.csv)。检查所有标为 cloth 的布面和全部体表，另按每套穿搭的露肤面筛选。只比较同套可穿的衣物。记录的三角形相交对数与 verify_seams.py 的原始四边面检查口径不同。第二条核对网页主伸长比与 NumPy 奇异值分解的结果，允许标记面积有 0.05 个百分点的浮点阈值差。切换素体只影响转台显示。本文的统计与预览不修改游戏蒙皮或制作母版。

### 其他重建实验

以下是独立实验。比较表随项目提供。只有重新测量时才需要这些依赖。CUDA 试验使用 RTX 3070、Torch 2.8.0+cu128 与 nvdiffrast 0.4.0。SfM 使用 pycolmap 4.2.1。相对深度用 transformers 和本地 Depth Anything V2 Small 权重。prior_check 读取此前 body_lab/results 中的三套动作样本。soma_source 只在从原始 SOMA-X 研究重新冻结输入时使用，需要本地 body_lab 和 SOMALayer。

```text
python tools/character_fit/sfm_check.py
python tools/character_fit/depth_fit.py --weights artifacts/figure_fit/lab/depth
python tools/character_fit/learned_surfaces.py --steps 540
python tools/character_fit/compare_geometry.py --poses
blender -b --factory-startup --python-exit-code 1 -P tools/character_fit/prior_check.py
blender -b --factory-startup --python-exit-code 1 -P tools/character_fit/check_intersections.py -- --frames 5
blender -b --factory-startup --python-exit-code 1 -P tools/character_fit/check_intersections.py -- --production --frames 13
python tools/character_fit/video_probe.py --frames 25
python tools/character_fit/visibility.py
python tools/character_fit/report.py
```

如修改动作，先导出网格，执行 register_motion.py --write，再导出网格。运行 fold_bake.py 回投衣褶，再重新生成工程、测量及报告。固定底色保留，只有通过深度与服装遮罩检查的区域叠加局部明暗。视频试验分别测量单一动作进度与已知几何下的颜色传递，使用自渲染序列。

六视校形的对照试验使用四角拟合，两角验证。视图有预先登记的相机和人工标记，验证误差用于选参。最终资产使用全部视角。占据场和高斯实验只对剪影监督的几何提面做了小规模测试。完整 RGB NeRF、官方 3DGS 和博主源视频的逐帧求解均不在实测范围。

## 带发型的素体动作

在根目录运行。网页和出图使用发布的完整蒙皮权重、绑定体、关节变换和姿势修正。前 5 条命令用于重新烘焙。运行 native_actions.py 及调用 bake 时使用和 soma_source.py 相同的 body_lab、Torch、SOMALayer 和本地 correctives_model.pt。最后一条可在 movie 后指定 FFmpeg 路径。

```text
blender -b --factory-startup --python-exit-code 1 -P tools/character_fit/body_weights.py
python tools/character_fit/native_actions.py
python tools/character_fit/anatomy_fit.py
python -c "import sys; sys.path.insert(0,'tools/character_fit'); from native_actions import bake; bake(calibrated=True)"
python tools/character_fit/pack_actions.py
node tools/character_fit/check_actions.cjs
blender -b --factory-startup --python-exit-code 1 -P tools/character_fit/check_actions.py
node tools/character_fit/check_actions.cjs --bare
blender -b --factory-startup --python-exit-code 1 -P tools/character_fit/check_actions.py -- --bare
node tools/character_fit/compare_actions.cjs
node tools/character_fit/body_actions.cjs
node tools/character_fit/body_actions.cjs movie
```

[素体转台](../../docs/design/character_fit/studio.html#group/detective/-35/100//4//color//hair/walk)使用四人的拟合 A 姿。打开[骨架透视](../../docs/design/character_fit/studio.html#group/detective/45/100//4//color//hair/brace//rig)可查看驱动当前网格的关节和扭转骨。

1. `body_weights.py` 从 Transfer.blend 提取 18,056 个顶点，核对原生四边面、骨名和权重。每人保留 42,886 个非零影响，单点最多 10 个。
2. `native_actions.py` 用各角色身份参数调用 [SOMALayer.pose](https://nvlabs.github.io/SOMA-X/latest/api/somalayer.html)，取得扭转骨展开后的全部 110 个蒙皮变换。以每个关节附近的 96 个顶点估算拟合后的关节中心，在骨架层级中传递位置修正。对 A 姿逐顶点反解混合后的仿射变换，保留拟合外形。目标姿势使用相对 A 姿的完整绑定空间修正，避免重复施加初始修正。仅对根节点作竖直平移以对齐地面。
3. `pack_actions.py` 保存全部原生权重、每个动作的 16 个目标采样及共用的初始状态。修正按 0.005 毫米步长量化。用实际存储的旋转再次反解初始绑定，避免四元数转换造成的误差。`body_motion.js` 在相邻采样间对旋转做短弧归一化线性插值，再用完整权重执行线性混合蒙皮，最后复制 UV 拆点。关闭“姿势修正”会冻结 A 姿修正，保留相同骨架运动。

四人各四个动作，每条路径检查初始姿势、16 个目标采样和 16 个中点，共 528 个样本。开启修正后，UV 拆点重合，Blender 未检出非相邻四边面自交。关键帧关节位置与离线计算一致，转台顶点相对拟合后 Torch 蒙皮的最大距离小于 0.005 毫米，初始姿势小于 0.001 毫米。此验证衡量实现一致性，未验证连续时间的所有姿势、解剖准确性或毛发与衣物碰撞。

### 原画校准

`anatomy_fit.py` 从三个方向的原画读取各人物基线、头顶和轮廓跨度。对腰、髋、大腿的横向遮挡和膝位使用手工标注，换图时需一起更新。横向和厚度各有五个受限参数，校准时固定手指、头颈和足部，并保留肘窝和膝窝的截面。脚底余量只从素体动作的根平移扣除，头发和眼镜随同下移。

校准参数写入 `studies/anatomy_fit.json`。重新运行构建命令的 `--save` 步骤可同步母版的 `Bare anatomy study` 形态键。打包时核对两次烘焙的姿势修正完全一致，保留一份共享修正。新增的 `models/anatomy_rig.js` 单独保存校准绑定与变换。两套绑定分别检查 528 个样本，原算法对照仍使用未校准绑定。

### 对照简化驱动

[三栏比较](../../docs/design/character_fit/drivers.html)只在本页加载旧版对照数据。重新生成需本地有提交 `cda990f3` 的完整对象，并先按上节导出当前蒙皮数据。生成器从 `native_actions.py` 提取三个共有动作的角度表。左栏默认用旧版简化驱动，关闭旧版修正并输入这张角度表。还原模式保留旧版动作和默认减幅修正。中、右栏始终使用相同的完整蒙皮运动。

```text
python tools/character_fit/comparison_fixture.py
node tools/character_fit/check_drivers.cjs
blender -b --factory-startup --python-exit-code 1 -P tools/character_fit/check_drivers.py
```

检查每个动作的 16 个非初始姿势，四人共 192 个样本。简化驱动、完整蒙皮、完整蒙皮加修正、旧版默认分别有 0、10、0、0 个样本出现非相邻四边面相交。完整蒙皮关闭修正时，8 个出现在举手，2 个出现在屈膝。初始姿势另计一次，旧版进度为零时直接读取精度 0.1 mm 的静态网格，侦探脸部检出 2 对相交面。当前蒙皮使用反算绑定体，初始姿势未检出相交。统计只包含素体。

## 素体和裁片复核

在项目根目录执行 `node tools/character_fit/body_review.cjs`，从当前四人的导出缓冲生成等比例正面、五向转身和雀儿胸线对照。上移试样只改内存中的竖向坐标。对照脚本检查当前版与目标的高度差，修改母版后应重定基准。

用 Blender 后台依次运行 `verify_blend.py`、`verify_pattern.py`、`verify_seams.py`。第二项检查未缝合裁片与成衣的顶点映射、边配对、接缝拉伸与试穿开口，第三项检查衣件自身及特定层间相交。详见[裁片说明](../../docs/design/character_fit/cutting.md)。`cloth_audit.py` 默认只更新本地诊断，随后用 `node tools/character_fit/check_cloth.cjs` 对照网页算法。论文页和 CSV 的旧版基线保留在 f8bf9712。

## 署名与修改

soma_mid.npz、Transfer.blend、网页模型和游戏皮肤包含经修改的 SOMA-X Mid 数据。修改包括体形、五官、局部位移、UV 材质、衣层可见性和控制器权重。制作工程保留 18,056 个顶点、18,054 个四边面和 110 个原生权重组。新增发型、眼球、眼外肌示意、服装和配饰独立建模。

SOMA-X, Copyright (c) 2026 NVIDIA CORPORATION & AFFILIATES. All rights reserved.

Anny, Copyright (C) 2025 NAVER Corporation. All Rights Reserved.

[Apache License 2.0](../../assets/characters/scholar/LICENSE.txt)
