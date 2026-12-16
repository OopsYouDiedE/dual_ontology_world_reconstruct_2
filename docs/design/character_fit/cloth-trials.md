# 侦探衬衫求解对照

[原始统计](evidence/cloth-trials.json) · [原打版与 B 样条试验](bs-cloth.md)

固定 A 姿势，比较套版后 **48 ms** 的短时变化。全部使用 bs07/plain 中的 12 个曲面域、同一套二维纸样、起始衣形和侦探上身碰撞网格。测试独立于游戏，未改角色、动作、服装资产。三种求解器采用各自材料模型，无法把实验读作等价面料的性能排名。

![三种接触测试](evidence/cloth-trials-main.png)

优先继续局部缝边过滤版 BS-Cloth 的离线试穿，先解决初始穿插和门襟起伏。保留 Newton 做快速形变测试。STARK 应先做缝点插值和局部碰撞过滤。三组均未达到制作定稿要求。

| 末帧 | 人体交叉 | 内部交叉 | 边长偏差 P90 | 缝隙 P95 |
|---|---:|---:|---:|---:|
| 局部过滤 BS-Cloth | 0 | 7 | 9.25% | 0.33 mm |
| Newton 固定人体网格 | 28 | 37 | 5.26% | 0.04 mm |
| STARK 人体接触 | 0 | 266 | 5.13% | 7.00 mm |

## 测量口径

在同一张 9,394 顶点、17,408 三角面的接触网格上统计。网格按每片参数域采样，未把缝边焊在一起。用 Blender BVH 检查三角形相交。人体交叉针对输入素体，布片内部交叉只计算两面均不含任何边界顶点的非邻接相交对，可能来自不同片。全部自交另记为 self_pairs，含重合缝边。交叉对数不表示穿透深度，也不能证明连续无碰撞。

沿两条网格轴计算相对二维净样的绝对边长偏差，取 P90。按缝点参数在网格四角做双线性插值，计算配对距离 P95，包括门襟扣位。初始已有 455 对非邻接相交，内部 7 对，人体 0 对。当前阶段只能检查是否引入更多交叉。

## BS-Cloth

![原套版、旧过滤、局部过滤](evidence/cloth-trials-bs.png)

[BS-Cloth](https://simulation-intelligence.github.io/BS-Cloth/) 采用项目已固定版本。修复原代码中未调用的缝合过滤、被忽略的过滤结果、第二片坐标索引、参数域长度、边面对称性，并容纳前襟内部扣位。只有与缝点邻域关联的图元对被局部过滤。6 步各 8 ms，沿用中等弯曲参数。旧版沿用 bs07/plain 已有输出。

局部过滤将末帧内部交叉从 195 对降至 7 对，六个采样步均为 7 对，人体均为 0 对。总自交从 882 降至 441。代价是门襟起伏明显、接触网格边长偏差从 4.94% 上升至 9.25%。末步残差 0.0775，高于阈值 0.025，有大量边边连续碰撞检测迭代上限警告。原生细采样曲面测得的边长偏差为 4.70% 和 8.91%，与本页统一接触网格的采样点不同。

## Newton VBD

![最近点、缝点投影和细步长](evidence/cloth-trials-vbd.png)

[Newton](https://github.com/newton-physics/newton) 1.9.0、Warp 1.20.1，RTX 3070。先用平铺三角网格设置静止度量，再赋予穿着初始位置。面密度 0.18 kg/m²，每步 12 次迭代，开启自接触。最近点弹簧版用 0.7 mm 粒子半径。第二版加入每步后的外部缝点投影及速度同步，粒子半径 3 mm。第三版用 5 mm 半径，步长从 0.5 ms 减至 0.25 ms，弯曲系数从 0.0001 调至 0.001。各组同时更改了多项配置，不能归因到单一参数。投影在 CPU 上，需要与 GPU 交换数据，未验证实时帧率。

![延时复测](evidence/cloth-trials-duration.png)

5 mm 组独立重跑至 240 ms。每隔 48 ms 人体交叉为 28、54、66、70、100 对。短测与复跑的首个样本相差 2 对，未假定 GPU 结果逐位相同。

![固定人体接触网格](evidence/cloth-trials-proxy.png)

另外将人体表面作为固定的第二组顶点，沿用人体三角面并核对坐标未漂移，通过 VBD 自接触机制与衣片交互。0.6 mm 接触距离下人体相交 28 对，内部 37 对。增加到 1.4 mm 后，48 ms 已升至 42 和 65 对，240 ms 为 69 和 92 对。不建议单纯扩大接触距离。

## STARK

[STARK](https://github.com/InteractiveComputerGraphics/stark) 6c1da90，MSVC x64、CMake、Ninja、内置 SymX。平铺衣片为静止形状，Cotton_Fabric 预设，最大步长 4 ms。先固定 980 个缝边和扣位附近的网格点，关闭接触求解，仅检查衣片本身的形变。此对照组能走到 48 ms，但没有身体阻挡，与原始身体相交 3,123 对，不能用于评价接触算法。

接触组用固定刚体上的人体表面，衣片和人体各设 0.3 mm 接触厚度，摩擦 0.1。以最近网格点连接配对缝点，刚度 500，容差 0.01 m。由于初始存在自交，关闭衣物自身碰撞，保留衣物与人体的接触。该组不用于比较自碰撞能力。

![固定缝点和带接触组](evidence/cloth-trials-stark.png)

首次生成的部分运行库不完整，用上一步已编译的完整同名角速度模块恢复后重跑。求解中多次自动提高接触刚度，最终报告时间 0.048 s。对原始人体检测为 0 对。总自交 1,284 对，内部 266 对，领口和前襟缝点间距大。该组关闭自碰撞且使用网格最近点缝合，不能据此判定 STARK 本身无法处理布料自碰撞。

## 两个没有有效输出的候选

- [Intersection-Free Garment Retargeting](https://github.com/Huangzizhou/cloth-fit) 123e244。两次尝试 CMake 配置，修正 CMake 兼容参数后，OpenVDB 仍缺 Boost 1.80 的开发配置，未生成可执行文件。这个工具用于从已穿衣的源角色转到目标体型，需另备源、目标骨架，不能直接给出动态褶皱。
- [LayersNet](https://github.com/ftbabi/LayersNet_ICCV2023) 83daee8。执行测试入口在导入 mmcv 处停止。当前 Python 3.12 环境没有匹配的 mmcv-full 预编译包。检查源码与 GitHub Releases 未取得训练好的权重，未训练或生成推理图。

## 复现记录

在仓库根目录运行。需要 [BS-Cloth 实验](bs-cloth.md) 生成的 lab/bs07/plain 和本地 MSVC 环境。STARK 源码在 lab/stark，使用 Ninja 在 lab/stark-build 以 Release 构建，包括 examples 以便从 build.ninja 读取头文件路径。脚本使用 Python 3.12 项目环境、上述 Newton 与 Warp、NumPy、SciPy、Pillow、Node 和 Blender 5.3。首次编译的代码缓存放在项目实验目录。只用新建试验目录，已有同名目录会拒绝重复求解。

```powershell
$lab=(Resolve-Path artifacts/figure_fit/lab).Path
$env:PYTHONPATH="$lab/clothdeps;tools/character_fit"
$env:WARP_CACHE_PATH="$lab/warpcache"
$env:OPENBLAS_NUM_THREADS='1'
$py="$lab/env/Scripts/python.exe"
$t='tools/character_fit'
& "$t/cloth_seams.ps1"
& $py "$t/cloth_trial.py" local
& $py "$t/cloth_vbd.py" vbd .0001
& $py "$t/cloth_vbd.py" projected .0001 project thick
& $py "$t/cloth_vbd.py" fine .001 project fine
& $py "$t/cloth_vbd.py" long .001 project fine long
& $py "$t/cloth_vbd.py" proxy .001 project fine proxy
& $py "$t/cloth_vbd.py" wide .001 project fine proxy wide long
& $py "$t/cloth_stark_input.py" stark
& "$t/cloth_stark.ps1"
& $py "$t/cloth_stark_input.py" starkBody
& "$t/cloth_stark.ps1" -Contact
$cases='initial old filtered vbd projected fine frame96 frame192 frame288 frame384 frame480 proxy wide wideEnd stark starkBody'.Split(' ')
& $py "$t/cloth_compare.py" @cases
$paths=$cases | ForEach-Object {"clothTrial/$_/trial"}
blender -b --factory-startup --python-exit-code 1 -P "$t/bs_check.py" -- @paths
node "$t/cloth_views.cjs" "$lab/clothTrial" @cases
& $py "$t/cloth_report.py" starkBody
```
