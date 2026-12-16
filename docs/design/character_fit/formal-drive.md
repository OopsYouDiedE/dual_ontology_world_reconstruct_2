# 侦探套装的动作驱动与原画核对

[四动作往返预览](evidence/formal-drive.mp4) · [逐帧交叉与形变](evidence/formal-drive.json) · [穿着底版](formal-fitting.md) · [配件](formal-accessories.md)

**结论**　选择带残差校正的局部刚性驱动作为试穿预览。当前模型可用于查版，暂缓作为动态成衣交付。保留现有 SOMA-X 素体与原始静态版片。演示没有替换游戏资产。

![上排原画，下排模型](evidence/formal-drive-angles.png)

首列比较衬衫，后三列比较外套。原画源为 [正面](plates/detective.png) 与 [转面](plates/turn_detective.png)。参考为长大衣，模型按后续要求改成燕尾服。前后衣长、扣位、色彩、配件均有设计变更。各视图按画幅等比排版，姿态和相机未经逐点配准。

- 正面腰带与裤长大致匹配，肩峰比原画圆，翻领较窄且偏竖，袖口外张、露出衬衫偏多。两侧裤袋下方有波浪形凸起，裤脚偏宽。
- 侧面后领挑起、前领离胸，胸前轮廓凸出。先检查领座倾角、翻折线与驳头贴合，保留独立前襟。背面后摆呈两片平板，缺少垂坠变化。
- 衬衫的肘弯、腋下和腰口缺少受压折线。材质也简化了原画的明暗与织物笔触，不能仅据渲染断定裁片尺寸。

![上排动作参考，下排同一模型四个方向](evidence/formal-drive-knee.png)

[抬膝参考](studies/detective_pose.png) 比模型更前倾、前臂抬得更高，重心更靠前。先调动作再精比轮廓。原画盖住大腿的前摆不能作为燕尾前片的接触目标。模型屈膝处缺堆褶，尾片缺惯性。

## 驱动实测

![最近点、局部旋转、校正与独立后摆](evidence/formal-drive-test.png)

从左至右，直接拷贝位移产生锯齿。局部刚性拟合消除了大部分锯齿，但大腿卷走尾片。右图把尾片释放到腰部悬挂，后伸腿控制向后避让，鞋独立跟随脚部。

用 [权重补全研究](https://www.dgp.toronto.edu/~rinat/projects/RobustSkinWeightsTransfer/) 了解直接转移的局限，用 [LayersNet](https://openaccess.thecvf.com/content/ICCV2023/papers/Shao_Towards_Multi-Layered_3D_Garments_Animation_ICCV_2023_paper.pdf) 对照分层接触思路。下表是本项目实现的六种配置，未运行上述论文模型。

SOMA-X 完整蒙皮含姿态修正。在 18 mm 网格上对最近 96 个皮肤点做加权刚性配准，三线性插值给各层。整形项让相邻网格节点间的向量接近局部旋转后的原向量。混合版按距皮肤采样点 8–34 mm 渐变。最终版额外以稀疏最小二乘拟合皮肤位置残差，并使用全身最大位移控制尾片侧向余量，上限 28 mm。此经验项可能让举手带动后摆，后续应以局部裤面接触替换。纽扣、链条随场形变，尚未施加刚体约束。

四动作各取中点与终点，累计八次三角形相交对数。末列是逐帧三角形边长绝对相对变化 P95 的均值，含对角线和重复边，以穿好后的静态网格作分母。

| 配置 | 皮肤与其余 | 三件衣物之间 | 衣物与配件 | 变化 |
|---|---:|---:|---:|---:|
| 最近点位移 |30271|23721|2420|42.51%|
| 局部旋转 16 mm |818|362|0|18.51%|
| 局部旋转 36 mm |5393|202|0|19.53%|
| 整形与腰部悬挂 |961|508|0|14.25%|
| 距离混合与避让 |549|60|0|14.98%|
| 残差校正与侧向余量 |0|0|0|16.68%|

![迈步、举手、前倾、抬膝](evidence/formal-drive-poses.png)

每个动作从 A 姿势到目标取 13 帧，包含各自起点。视频按每秒 8 个样本正放再倒放。末帧 P95 依次为 14.76%、18.36%、30.70%、22.95%。52 帧的跨组检测均为零。Blender BVH 检查皮肤（头颈、手、四肢、躯干）、衬衫、西裤、燕尾服、配件五组，未检查鞋脚、头发、配件内部、完全包埋或帧间连续碰撞。样本用于调参，不能推断未见动作。

| 同件非相邻相交对 | A 姿势 | 采样峰值 |
|---|---:|---:|
| 衬衫 |1939|1973|
| 西裤 |329|420|
| 燕尾服 |27|78|

按静态重合点排除共顶点的相邻面。相交对是筛查信号，包含接缝附近重合或接触，不等价于可见破洞数量。JSON 高度分组按每对第一面静态中心分为 0–0.85、0.85–1.12、1.12–1.36、1.36–2 m。静态西裤全部集中于腰胯高度，衬衫后三档分别为 739、605、595 对。举手时燕尾服在 1.12–1.36 m 一档从 0 增至 49 对。优先检查衬衫折叠与缝边、袋布及袖窿，再用带接触和面内应变限制的布料解算处理活动区。当前测试为离线几何驱动，未重跑 B-spline FEM 动力学，没有重力或惯性解算。

## 复现

在仓库根目录先运行 [配件生成器](../../../tools/character_fit/formal_trim.py) 生成 scene.json。使用项目 Python 环境、Node、Blender 5.3 与 FFmpeg。按顺序执行。

```powershell
$env:OPENBLAS_NUM_THREADS='1'
node tools/character_fit/formal_drive.cjs sample
python tools/character_fit/formal_drive.py
blender -b --factory-startup --python-exit-code 1 -P tools/character_fit/formal_drive_check.py
node tools/character_fit/formal_drive.cjs correct movie
ffmpeg -loglevel error -y -framerate 8 -i artifacts/figure_fit/formal-trim/take%d.png -filter_complex "[0:v]split[a][b];[b]reverse[c];[a][c]concat=n=2:v=1:a=0,fps=24,format=yuv420p" -c:v libx264 -crf 16 -movflags +faststart docs/design/character_fit/evidence/formal-drive.mp4
python tools/character_fit/formal_drive_plate.py
```
