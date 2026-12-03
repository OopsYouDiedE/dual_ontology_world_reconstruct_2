# tools/notre_dame_blender/ · 巴黎圣母院 Blender 5.3 程序化建模与渲染脚本

- 放：巴黎圣母院四大建筑模块的 Blender 5.3 (`bpy` + `bmesh`) 程序化建模脚本与总装渲染入口：
  - `module_west_facade.py`：西立面、三道非对称门廊、28 尊国王长廊、9.6 m 西玫瑰窗、大长廊、南北双钟楼（69 m）与西端大管风琴。
  - `module_nave_interior.py`：中殿 8 跨（4 组六分肋拱）、双侧廊、三层室内立面、彩绘玻璃高窗、55° 铅皮屋顶与黑白棋盘格地面。
  - `module_transept_spire.py`：交叉厅复式束柱、青铜主祭坛、南北耳堂 13.1 m 辐射式玫瑰窗立面与维奥莱-勒-杜克 96 m 中央尖塔。
  - `module_choir_apse_buttresses.py`：唱诗班、半圆形后殿、双回廊放射礼拜堂与 15 m 单/双跨飞扶壁系统。
  - `assemble_and_render.py`：总装入口、PBR 材质库、物理天空布光与 5 视角 Cycles 渲染（输出至 `.runtime/notre_dame_blender/`）。
- 不放：运行时 Godot 代码或测试脚本（对应 Godot 拆分构件位于 `world/building/production/rule/CathedralRecipes.gd` 与 `world/building/recipes/Cathedral/`）。
- 运行方式（仓库根目录）：
  ```bash
  blender --background --python tools/notre_dame_blender/assemble_and_render.py
  ```
