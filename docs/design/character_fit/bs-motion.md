# 侦探衬衫 · 连续动作测试

沿用[静态试穿](bs-cloth.md)的侦探 SOMA-X 素体、中等抗弯设置和 12 块 B 样条曲面。每次从第 6 步控制点重启，速度清零，增加一步原地求解，再做单程动作。动作取自项目的全蒙皮姿态，使用平滑起停的时间曲线。领口、前襟和袖口保留原有约束。衬衫下的皮肤参与检查，画面不隐藏穿出的部分。裤子只作显示，随邻近皮肤运动，不参与碰撞。

## 三个快速动作

![三组动作](evidence/bs-motion.png)

每个动作 250 ms，10 个位移步。抬臂和前伸在第 4 步首次检测到相交，高抬膝在第 5 步首次相交。前伸最初的 19 对相交都在袖片和袖口。高抬膝的首批 49 对中，领座占 18 对，前后衣身合计 23 对，袖片占 8 对。

[三动作慢放](evidence/bs-motion.mp4) · [背面网格](evidence/bs-motion-wire.png) · [10 步与 30 步](evidence/bs-motion-step.png) · [逐帧数据](evidence/bs-motion.json)

## 相同姿势、不同速度

![速度对照](evidence/bs-speed.png)

[同步视频](evidence/bs-speed.mp4) · [背面网格](evidence/bs-speed-wire.png) · [两种速度逐帧数据](evidence/bs-speed.json)

快速细分版和慢速版都按 120 Hz 计算。30 步完成 250 ms 的抬臂，120 步完成 1 s 的抬臂。逐个比对 31 个相同进度的目标碰撞体 OBJ，要求字节完全相同。速度对照视频以每秒 6 个对应姿态同步回放，左侧放慢 20 倍，右侧放慢 5 倍。只用实际求解帧。

## 如何读数

- 跟踪误差为 BS-Cloth 内部人体碰撞网格与指定 SOMA-X 姿势对应点的最大欧氏距离。内部人体通过刚度 5000 的惩罚项逼近目标，允许偏离。误差不等于穿入深度。
- Blender BVH 逐帧检查三组相交三角形对。ipc_sim 是接触网格对内部人体，display_sim 是加密衣面对内部人体，display_target 是加密衣面对目标素体。图中报告最后一项。相交对数受细分影响，不直接代表穿透面积。离散采样没有覆盖两帧之间的所有时刻。
- cuff_to_skin_center_mm 为举臂侧袖克夫采样点均值与固定一圈腕部皮肤顶点均值的距离。皮肤带取初始 X > 240 mm、Z 在 908 ± 18 mm 内的 189 个碰撞体顶点。对照时追踪相同索引。距离包含袖口的自然松量，不等于穿入深度。
- 边长变化为加密网格两方向相对平铺纸样的绝对变化百分比，取 P90。分区数据按三角形形变梯度的奇异值估计主伸长、压缩，按布面两轴夹角相对 90° 的偏差估计剪切。缝点间距涵盖门襟约束，不代表缝隙处处等宽。
- 每步最多 26 次牛顿迭代，残差目标 0.025。未收敛帧只用于诊断。沿用上一轮不同布片间不碰撞的限制，同片自碰撞与人体接触开启。没有进行实时性能认证，也没有替换游戏资源。

## 复现

使用静态试穿的编译环境和中等材质试验目录。下面的输出目录必须是新的。设置 BS_SEED 为包含 plain 子目录的静态试验名，默认 bs07。Blender 可执行文件与 Python、FFmpeg 的路径分别记作 $blender、$py、$ffmpeg。

```powershell
$env:BS_SEED = 'bs07'
foreach ($pose in 'wave','brace','signature') {
  & $py tools/character_fit/bs_motion.py dyn02 $pose 10 0.25
}
& $py tools/character_fit/bs_motion.py dyn03 wave 30 0.25
& $py tools/character_fit/bs_motion.py dyn04 wave 120 1
& $py tools/character_fit/bs_measure.py dyn02 wave brace signature
& $py tools/character_fit/bs_measure.py dyn03 wave
& $py tools/character_fit/bs_measure.py dyn04 wave
& $blender -b --factory-startup --python-exit-code 1 -P tools/character_fit/bs_hits.py -- dyn02 dyn03 dyn04
foreach ($tag in 'dyn02','dyn03','dyn04') {
  node tools/character_fit/bs_frames.cjs $tag
}
& $py tools/character_fit/bs_motion_report.py dyn02 $ffmpeg dyn03
& $py tools/character_fit/bs_speed.py dyn03 dyn04 $ffmpeg
```
