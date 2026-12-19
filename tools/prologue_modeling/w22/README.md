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
