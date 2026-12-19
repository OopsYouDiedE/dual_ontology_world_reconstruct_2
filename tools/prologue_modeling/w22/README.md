# 山城配件生成器

在仓库根目录使用 Python 3 和项目 Godot 4.8：

```powershell
python tools/prologue_modeling/w22/build.py --seed 190012 --godot .runtime/godot/4.8/Godot_v4.8-stable_mono_win64_console.exe
```

也可以设置 `GODOT_BIN` 或使用 PATH 上的 `godot`。无需安装 Python 第三方库、Blender 或 Gensokyo-3D。命令将覆盖 `assets/architecture/hillside/` 中的 33 个同名 ArrayMesh，不会改写手编场景。换种子会改变植物和小树，不会改变固定尺寸的街具。调整种类或数量时同步更新 `bake.gd` 的输入校验、`HillsideLibrary.tscn` 和 `tests/prologue/test_city_space.gd`。

## 生成路径

1. `w22_mesh.py`：米制 Z 向上；保留顶点、面、材质、硬软边标记。三次插值保持端点；扫管沿切向投影前一截面轴，减少突然扭转，可变半径、纵槽与扁率。另有倒角盒、梁、圆台、环、椭球和原型容器。
2. `w22_grove.py`：曲面叶片、叶脉、分枝、插值树干。按种子批量产生 5 组冠枝、4 丛巢蕨状叶、3 丛羽蕨、3 丛芦草、3 组花序、3 组藤叶。调整尺寸、角度分布和种子，非原景的实例坐标。
3. `build.py`：本作新增配方，长椅、釉盆、绑带木箱、组合小树各 3 型。材质表在 `PALETTE`。将坐标转换成 `(x,z,-y)`，只在临时目录写中间 JSON。
4. `bake.gd`：对凸盖面和条带单元三角化，反转绕序，按软边标记生成面积加权法线，写入线性顶点色及金属度/粗糙度 UV2，去重后压缩保存。不是任意凹多边形的导入器。街景使用 `StreetAlloys` 合批，展示库使用双面标准材质。

来源：Chaotic-Pendulum/Gensokyo-3D `0f4b4c13c4bd850d8136ff0e98b4234c78c7b6a1` 的 `Generators/torifune/w22_mesh.py` 和 `w22_grove.py` 通用算法子集，MIT 许可全文见同目录 LICENSE。没有引入原版世界数据、剧情角色、贴图、音乐、场景坐标或 D3D11 客户端。地形、神社建筑、完整林地分布与实时流送不属于该批处理器。

## 世界普查与木作尺寸试样

本次普查基线：本地 Skywalk-1.1.1。只读工具使用 Python 3.10+、NumPy，按 `Engine/src/world.hpp` 和 `regions.cpp` 的 SKYWLD07 主表布局读取，Z 为上。与上面的烘焙器独立。原项目内容不纳入本仓库。

```powershell
python -B tools/prologue_modeling/w22/inventory.py ../Gensokyo-3D/Engine/bin/Skywalk-1.1.1/data
python -B tools/prologue_modeling/w22/size_studies.py artifacts/hillside/review.csv artifacts/hillside/SizeStudies.tscn
```

- `artifacts/hillside/inventory.md`：分区域和互斥初筛统计。36 个主表共 28,936 条 Shape、2,868,113 条 Item；不含运行时额外植被。`shapes.csv` 存档号、实例数、标志、五级三角形数、尺寸与首见 ID。检查五级分页与索引段边界，只读取最高精度索引引用的顶点位置计算指纹，不写出顶点、贴图或世界摆放坐标。28,142 种有序位置指纹，794 条重复；相同位置可以有不同材质，改变顺序或平移也会改变指纹，不能把它当作独立物品数量。
- `review.csv`：其余普通几何中最长边中位数不超过 12 m 的 3,573 条，保留重复项便于追溯，按实例数排序。有 3,320 种位置指纹。水、植被、地表、玻璃、发光等标记单列，不代表这些分组没有可用题材。没有逐物品名称、时代或版权结论。
- `size_studies.py` 用本作设定的 9 个长、高、短边范围分别筛选，以指纹去重，按每轴独立的含端点四分位数取尺寸，舍入至厘米。各范围可以重叠，样本数不能相加。世界轴向包围盒会受旋转影响。只能说明尺寸与目标相容，不能推断来源模型是什么。每个范围至少需 6 个样本。只向不存在的 `.tscn` 写入可编辑参数，不覆盖手编场景；上例输出仅用于比较，仓库可编辑版本在 `levels/prologue_imperial_tower/SizeStudies.tscn`。
- `world/structure/PeriodJoinery.gd` 参考同一 MIT 项目 `w22_shrine.py` 通用格扇分格、对开叶片和屋面立缝方法，重新设计米制 Y 向上木作、柜架、箱凳、碰撞及接头。不是原建筑或世界文件的复制。使用方法见序章 README。
