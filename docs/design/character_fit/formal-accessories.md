# 侦探的燕尾服配饰

[三维套装 GLB](evidence/detective-accessorized.glb) · [配饰前后对比](evidence/formal-details.png) · [试穿参数及限制](formal-fitting.md)

![内搭、燕尾服正面、斜侧及背面](evidence/formal-accessories.png)

沿用[人物设定图](plates/detective.png)里的长领带、深色纽扣与方扣皮带。酒红色、黄铜领带夹、浅色胸巾、双排六扣与右侧表链为本版造型选择。表链和表袋口仅表现外露部分。领尖和领带结是独立装饰面，未模拟打结过程。纽扣、表链、领带等没有焊入衣片。

GLB 以米为单位、Y 向上，含衣物与配件，不含人物、鞋、骨骼或动画。按节点前缀选择配件。领带为 `tie_`，领尖为 `collar_`，皮带为 `belt`、`keeper_` 与 `buckle_`，胸巾及袋口为 `square_`、`breast_welt` 与 `welt_edge`，表链组件为 `watch_`，纽扣为 `coat_`、`sleeve_` 与 `tail_`。GLB 使用普通双面 PBR 材质，图中光影来自项目的 Ink 渲染器。

从仓库根目录依次运行以下命令。Python 需 NumPy、SciPy、trimesh。生成脚本读取已提交的试穿 OBJ 与纸样索引，回读 GLB 核对所有几何体的顶点和三角面。Blender 对相同的静态几何检查新配件与旧衣片之间的相交，未检查配件相互接触、与人体接触及运动穿模。原始服装内部的自交仍见试穿报告。

```powershell
python tools/character_fit/formal_trim.py
blender -b --factory-startup --python-exit-code 1 -P tools/character_fit/formal_trim_check.py
node tools/character_fit/formal_trim.cjs
```
