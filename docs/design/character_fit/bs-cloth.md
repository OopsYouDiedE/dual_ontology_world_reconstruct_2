# 侦探衬衫的 BS-Cloth 离线实验

本实验使用 [BS-Cloth 官方仓库](https://github.com/Simulation-Intelligence/BS-Cloth/tree/9ae0eddbea82fbf8a8be5405f0d9623deb871714) 的 C++ 求解器。上游为 Apache-2.0，源码、依赖和编译产物保存在本机实验目录，不随本项目分发。论文和算法说明见[作者项目页](https://simulation-intelligence.github.io/BS-Cloth/)。

[试穿与灰模](evidence/bs-cloth.png) · [背肩与前臂网格](evidence/bs-cloth-wire.png) · [逐项数据](evidence/bs-cloth-results.json)

## 试验条件

- 固定侦探 A 姿，取原素体中与 780–1550 mm 高度范围相交的皮肤三角面，合并完全重合的顶点。导入固定 OBJ，重力沿负 Z。裤装只参与展示。
- 原净样有 10 片、8312 个四边面。先复用静态注册结果做初始摆放，每只袖沿袖衩方向拆为两个样条域，袖衩上方重新接合。进入官方求解器的是 12 个二次样条域、2527 个控制点。纸样和初始位置独立输入。裁片上的原始边数、长度仍由 net_layout.py 校验。重采样之后按共同缝点约束，不要求相邻域的控制点数相同。
- 门襟用 7 对扣位约束，未加实体纽扣、衬布或手绘褶皱。先对齐样条缝点并检查皮肤间距，随后交给上游求解器。缝点约束会保留初始偏差。
- 以本机 MSVC 编译上游无渲染、无 MKL 路径。仅在生成的 meshGarment.cpp 中启用上游 AnimFilter 内注释的服装过滤条件。相异布片之间不计算 IPC 接触，同片自碰撞与布片对固定人体的接触保留。否则缝边零距离会使障碍能产生 NaN。最终构建使用上游原始 BSSurface.cpp，局部三阶求积。
- 三组都采用 0.6 mm 厚度、300 kg/m³ 密度、0.60 MPa 拉伸模量、0.07 剪拉比、0.243 泊松比和 0.1 摩擦系数。仅抗弯模型的等效模量变化，依次为 0.03、0.50、5.00 MPa。参数用于敏感性试验，未用具体面料试样标定。
- 每步 8 ms，共 6 步。短时结果只能比较初始响应。求解容差 0.025，最多 26 次牛顿迭代。各步残差详见数据文件。不能据此判断长期垂坠或运动稳定性。

## 读图与验证

bs_plate.py 从每步 YAML 控制点重建二次 B 样条，先逐点对照官方接触 OBJ，再以每个样条区间三等分采样成 17598 点的展示网格。渲染不做额外贴身修正。图中袖片转角指沿袖长相邻线段的夹角，取所有袖片样本的第 90 百分位，数值受采样间距和肘部曲率影响，不能直接读成褶数。边长变化是展示网格横纵边对同样采样的平面净样的绝对相对误差。缝隙是配对约束点的欧氏距离。

Blender BVH 分别检测求解器接触网格和展示网格与固定素体的三角形交叉。self_pairs 计接触网格中不共享顶点的相交三角形对，包含缝边、领座、翻领和前襟的交叠，非独立破洞数量。interior_pairs 只计双方都不含网格边界顶点的交叉。same_patch 为同一样条域内的交叉。离散检查无法证明连续曲面在所有时刻无穿插。

## 本次结果

| 抗弯档位 | 袖片转角 P90 | 边长变化 P90 | 末步残差 | 片内 / 跨片相交三角形对 |
| --- | ---: | ---: | ---: | ---: |
| 柔软 | 13.78° | 4.70% | 0.0340 | 21 / 865 |
| 中等 | 13.20° | 4.70% | 0.0237 | 21 / 861 |
| 硬挺 | 8.96° | 4.45% | 0.0575 | 21 / 877 |

末帧三组的 9394 点接触网格和 17598 点展示网格均未检出皮肤交叉。最大缝点间距 0.73 mm。只有中等组末步残差低于阈值，各组早期均有未达标步骤。门襟、领座、翻领及腋下仍有内部交叉。优先把中等组作为下一轮参照，暂不将数据用于实际面料选型或运行时替换。

## 本地复现

从仓库根目录运行。将上游指定提交放在 artifacts/figure_fit/lab/bscloth，至少检出 B-Spline-IPC 的 src、ext、lib、dll。需要 x64 MSVC、Windows SDK、Node、本项目角色拟合 Python 环境和带 Python 的 Blender。原版程序会在工作目录重建步骤文件夹，适配器只允许新建试验目录。重跑时改用新标签。

```powershell
$py="artifacts/figure_fit/lab/env/Scripts/python.exe"
$env:OPENBLAS_NUM_THREADS="1"
& ./tools/character_fit/bs_build.ps1
node tools/character_fit/cut_source.cjs
& $py tools/character_fit/detective_sew.py
& $py tools/character_fit/bs_detective.py trial01 6 2 plain light stiff
& $py tools/character_fit/bs_plate.py trial01 6
blender -b --factory-startup --python-exit-code 1 -P tools/character_fit/bs_check.py -- trial01/light/surf_6 trial01/plain/surf_6 trial01/stiff/surf_6
& $py tools/character_fit/bs_collect.py trial01
```

最后一步核对三组初始 OBJ、纸样、缝点和除抗弯模量外的配置是否一致，然后发布对照图和统计。试验子目录保存原始日志、网格、参数与 detective-bs-cloth.zip。此实验未修改 Godot 的角色资产。
