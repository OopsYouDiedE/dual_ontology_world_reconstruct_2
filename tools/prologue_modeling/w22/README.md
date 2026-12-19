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

## 逐条程序生成记录（离线、可单独使用）

`recipes.jsonl` 是随 Git 提交的完整主表配方，不需要源游戏或 NumPy 即可出图。每行一个归档 ID：`region/group/count/flags` 是区域、初筛、实例数和标记，`first` 为同位置序列的首条 ID，`meters` 为水平长边、高、水平短边中位数，`seed` 来自指纹前七位十六进制，`params` 为构件初值。生成尺寸下限 1 mm，原始零厚度仍在 `meters` 中。大块地表跨度可达数万米，推荐先筛选再开场景。

- `fit` 552 条：仅在普通候选中匹配九类尺寸带；重叠时取各轴相对半区间的中心偏差平方和最小者。对应本作 PeriodPiece 设计参考，默认关闭碰撞，不是对原物品身份的确认。
- `proxy` 28,384 条：18,220 个按类着色的体块、5,784 个自发光体块、4,380 个用本作植株变体适配包围盒的示意件。花瓣按花序示意，非原花瓣粒子；地表、水、玻璃不模拟实际功能。没有复制原网格、贴图或布局。不要将这些记录数当作独立成品数量。

```powershell
$tool = 'tools/prologue_modeling/w22/catalog.py'
$dest = 'levels/prologue_imperial_tower'
python -B $tool --archive W22 --limit 8
python -B $tool --style fit --offset 12 --limit 12 --out "$dest/NextStudies.tscn"
python -B $tool --ids 01:72 01:78 01:198 --out "$dest/ShopStudies.tscn"
```

也可按 `--region`、`--group`、`--style Shelves` 等筛选。默认选前 12 条，单页最多 128 条。输出只写新场景，手调请保存到场景实例，重新编译记录不会改动场景。`--pages` 导出全部匹配项到新目录，不要将所有页实例化进关卡。以下为普查后重建与全量复验，重复执行请指定新的页目录：

```powershell
python -B $tool --build artifacts/hillside/shapes.csv
python -B $tool --pages artifacts/hillside/pages
godot --headless --path . -s res://tests/prologue/test_shape_studies.gd -- --no-mouse-capture --no-rule-save --pages=res://artifacts/hillside/pages
```

## 原创工坊与批量试配

在 Godot 中打开 `levels/prologue_imperial_tower/WorkshopLibrary.tscn` 检查 41 款独立设计样件。选中 WorkshopPiece 可编辑尺寸、分格、色调等，字段作用随款式而异。默认不启用碰撞，静态物件可开启 solid 构建三角网格碰撞。StreetWorkshop 生成主体并将最终包围盒对齐目标尺寸，宽叶曲面移植自上述 MIT 授权的 w22_grove.leaf。WorkshopFinish 仅在最高细节层添加各款专用构件。独立预览有两档简化索引，合入街道静态表面后不保留单件 LOD。样件库和分页均未挂入主关卡。

`--mode production` 为每条普查记录生成可编辑的候选件。使用三角形数、水平与竖直面积占比、高度分布和五段径向统计量推断样式。原始记录可能是一块场景或局部构件，样式和尺寸需要美术复核。生成覆盖率只统计 ID，不能衡量原件相似度。默认模式仍使用旧的 fit / proxy 口径。

```powershell
$tool = 'tools/prologue_modeling/w22/catalog.py'
python -B $tool --mode library --limit 41 --out artifacts/hillside/Library.tscn
python -B $tool --mode production --pages artifacts/hillside/workshop
godot --headless --path . -s res://tests/prologue/test_workshop.gd -- --no-mouse-capture --no-rule-save --workshop=res://artifacts/hillside/workshop
```

输出需指定未占用的路径。全量测试逐页加载 227 页，检查 28,936 个不同 ID、41 种样式、包围盒、三角形和简化索引计数。另在样件库上验证顶点、法线、尺寸手柄、碰撞和场景序列化。复用随库的 `features.tsv` 即可离线出图。重算特征需要 NumPy，每条记录最多采样 4,096 个三角形。仅当更新普查时，用 `python -B tools/prologue_modeling/w22/features.py <本地数据目录>` 重算统计表，该步骤核对记录顺序与签名种子，不输出源网格。

## 建筑构件与续作清单

本批按 35 个 Blender 文件的网格名称提取构件类别。关键词只提供设计线索，同一网格可能命中多个关键词。尺寸按本作设定，独立生成几何，不沿用源网格或场景布局。可在源项目版本 0f4b4c13 下复核。运行以下命令时选择新的输出目录。

```powershell
& .runtime/blender/blender.exe --background --factory-startup --disable-autoexec --python-exit-code 1 --python tools/prologue_modeling/w22/survey_members.py -- ../Gensokyo-3D/Scenes artifacts/hillside/name_check --no-mouse-capture
python -B tools/prologue_modeling/w22/catalog.py --mode members --limit 88 --out artifacts/hillside/MemberCheck.tscn
godot --headless --path . -s res://tests/prologue/test_workshop.gd -- --no-mouse-capture --no-rule-save
```

- `members.tsv` 收录已接入的 88 件，场景为 `levels/prologue_imperial_tower/MemberLibrary.tscn`。通过 `--mode members --group Roofs` 等条件筛选。使用 `workshop_review.gd` 时在 `--` 后加 `--no-mouse-capture --members` 可渲染本批样件。
- `member_evidence.tsv` 汇总本批全部 88 项的关键词命中数和归档编号。这里的 88 项是选题子集，不能代表全部来源构件。
- 31 件柱、梁、屋面与墙体样件已扩展至 88 件。本轮补入正脊、门窗、楼梯、桥廊、灯具、庭园、公用设施与室内陈设。分组名称可在 `members.tsv` 查到。构件库中每个节点均可单独选用，尚未整批部署到序章。
- `pending/members.tsv` 保留待办表头，本批 57 项均已接入。`pending/BayWindow.txt` 留作初稿对照，运行时加载 StreetOpeningsKit 的实现。

### 接续方式

按 pattern 独立领取任务。为每项实现独立 GDScript 构件，沿用 StreetWorkshop 的坐标约定，X 与 Z 为 -0.5 到 0.5，Y 为 0 到 1，正 Z 朝街。外包尺寸取表中米制宽高深。先生成可独立辨认的主体，再加次结构和细节，两层之间各调用一次 `_cut()`。注意 `_turn` 第四项是顶半径，等径分段圆柱使用 `_drum`。检查 bays 为 1 和 10、rows 为 1 和 8 时三层仍有有效几何。

验收后接入对应的 Street 组脚本和 WorkshopPiece 的枚举、生成器分支。将该条从待办表转入构件表，保留原 pattern，重新导出样件库到新文件后核对差异，更新测试数量和预览行数。运行构件测试与渲染检查。原 41 件工坊和 28,936 条试配记录沿用独立口径。
