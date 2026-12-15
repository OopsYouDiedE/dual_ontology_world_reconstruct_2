# 侦探西裤与燕尾服静态试穿

按[净样](formal-net.md)的原始顶点顺序输出服装 OBJ，米制，Z 朝上，朝向 −Y。两套均不含角色、鞋、扣件、材质和蒙皮。渲染另用原侦探、头发、眼镜和鞋。未替换游戏资产。

## 试穿结果

[衬衫与西裤 OBJ](evidence/formal-trouser.obj) · [三档比较](evidence/formal-trouser-compare.png) · [西裤指标](evidence/formal-trouser.json)

![西裤](evidence/formal-trouser.png)

[衬衫、西裤与燕尾服 OBJ](evidence/formal-tailcoat.obj) · [三档比较](evidence/formal-tailcoat-compare.png) · [燕尾服指标](evidence/formal-tailcoat.json)

![燕尾服](evidence/formal-tailcoat.png)

## 参数选择

沿用[衬衫实验](bs-cloth.md)中等档衬衫与本地 BS-Cloth 构建。素体静止，每档 6 步，每步 8 ms。厚度 0.6 mm，密度 300 kg/m³，拉伸模量 0.60 MPa，剪拉比 0.07，泊松比 0.243，摩擦系数 0.1。仅改变抗弯等效模量。按修正后的皮肤及衣层相交对数、网格边长绝对相对变化 P90、非相邻自交对数依次取小值。各档起始模型、配边和其他配置经逐字节对照。数值仅用于这组 A 姿短时比较。

| 衣物 | 抗弯 MPa | 与衬衫相交 | 边长变化 P90 | 非相邻自交 |
|---|---:|---:|---:|---:|
| 西裤 | 0.03 | 0 | 8.16% | 337 |
| 西裤 | 0.50 | 0 | 8.20% | 329 |
| 西裤 | 5.00 | 0 | 7.93% | 329 |
| 燕尾服 | 0.03 | 8 | 14.07% | 23 |
| 燕尾服 | 0.50 | 8 | 14.08% | 25 |
| 燕尾服 | 5.00 | 0 | 13.93% | 27 |

## 计算边界

先按截面、关节和折线放置净样，使用边长、对角线、弯曲、皮肤距离和递增缝合约束预拟合。门襟按闭合状态约束，不模拟解扣。侧袋沿折线拆分计算，侧尾片沿前腰窄条下缘分域，分别用 1536、1950 个二次样条控制点。将样条求解的位移场叠加回高密度初始网格，保留原拓扑。BS-Cloth 固定碰撞体只含相关皮肤，异片接触仍关闭。燕尾服日志出现线搜索前相交警告。

独立进行静态分层修正。西裤使用腰臀水平截面分配衬衫下摆、袋布、腰里和面布间距。外套穿着状态将衬衫袖及躯干局部压向皮肤，在保持配边的条件下松弛外套，用局部间距、袖窿分离和领底折转修正。两件都把配边对应点重合，保留各自顶点。最终缝隙为零是这一步的结果。显示图和 Blender BVH 检查用同一网格，完整保留检查范围内的皮肤。未检测鞋、眼镜、头发等配饰。

5 MPa 的西裤在位移回写后与衬衫有 1786 对相交。燕尾服与皮肤有 312 对、与衬衫有 5787 对相交。修正位移 P95 分别为 16.02 和 15.66 mm。最终上述衣层相交为零，衣物自身仍有重叠。非相邻自交统计排除了共用同位置顶点的三角形，仍包括同一件衣物中不同裁片之间的干涉。西裤主要在腰里与袋布，燕尾服主要在领口。边长变化 P99 分别为 27.25% 和 44.60%。当前结果不能证明运动时无穿模或长期稳定。

## 复现

在仓库根目录准备[衬衫实验](bs-cloth.md)中的 garment.exe 和 bs07/plain 第六步的导出结果。使用新的字母数字目录名，Python 环境需含 NumPy、SciPy、trimesh、Pillow，另需 Node、Blender 与微软雅黑。脚本只在本机实验目录运行求解，最后一步写入本页关联的证据文件。

```powershell
$env:OPENBLAS_NUM_THREADS='1'
$trial='formal02'
foreach ($part in 'trouser','tailcoat') {
    python tools/character_fit/formal_fit.py $trial $part
    if ($LASTEXITCODE) { throw 'fit' }
    python tools/character_fit/formal_bs.py $trial $part 6
    if ($LASTEXITCODE) { throw 'solver' }
    python tools/character_fit/formal_layers.py $trial $part light plain stiff
    if ($LASTEXITCODE) { throw 'layers' }
    blender -b --factory-startup --python-exit-code 1 -P tools/character_fit/formal_check.py -- $trial $part light plain stiff
    if ($LASTEXITCODE) { throw 'audit' }
    python tools/character_fit/formal_results.py $trial $part
    if ($LASTEXITCODE) { throw 'publish' }
}
```
