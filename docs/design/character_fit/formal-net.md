# 侦探西裤与燕尾服平铺净样

依据[历史裁剪图对照](formal-reference.md)选择分片。腰高、裤脚和燕尾底沿参考现有服装的高度，围度从侦探 SOMA-X 素体截面取凸包周长，臂长和膝线取骨骼点。此处腰围统一取离地 1115 mm 的截面。松量与轮廓控制点为初版设计值，未做上身验证。

## 西裤

![西裤](evidence/detective-trouser-net.png)

[OBJ](evidence/detective-trouser-net.obj) · [配边表](evidence/detective-trouser-net.json)

腰围约 627 mm，净样收省后 672 mm。臀围约 810 mm，制图时以 60 mm 的臀围松量确定横向控制点。取矢状面最低皮肤交点以下 26 mm 为前裆基准。采用内腰里、折裁侧袋布和单独袋口贴边。门襟与里襟各接对应前片，互相保持自由。无独立外腰头、扣件或缝份。省量保留在片内，省道边按顺序折合，不能将省内所有面焊成一条线。

## 燕尾服

![燕尾服](evidence/detective-tailcoat-net.png)

[OBJ](evidence/detective-tailcoat-net.obj) · [配边表](evidence/detective-tailcoat-net.json)

A 后中长片腰下连裁，B 侧身与 C 前身下缘分别对应 E 上缘的 12 和 19 边。D 独立驳头。E 长尾与前腰窄条共用顶点。每侧袖窿沿后肩到前肩依次为 10、6、6、7、15 边，对应大袖 31 边和小袖 13 边。上臂围加 64 mm，袖长取臂长减 9 mm。领面和两片领底通过内外缘及端头连接。未制作挂面、里布、口袋、胸衬、袖衩或纽扣。

## 数据及检查

在仓库根目录运行 `node tools/character_fit/cut_source.cjs` 准备素体截面输入，再使用含 NumPy、SciPy、Pillow 的 Python 和微软雅黑字体运行以下命令。

```powershell
python tools/character_fit/trouser_net.py
python tools/character_fit/tailcoat_net.py
python tools/character_fit/check_formal_net.py
```

OBJ 为米，Y 向上。JSON 为毫米，Y 向下，索引从 0 开始。grids 中的 -1 表示 L 形片以外的空格，不能索引为最后一个点。seams 的 a、b 按同一缝合方向排列，edges 为单侧边数，mm 为两条折线各自总长。marks 只标记折线。共用接口可有多层，保留各自的顶点和约束。

检查脚本回读 OBJ 和 JSON，核验平铺包围盒无重叠、四边面凸且朝向一致、路径沿真实网格边、配对边数相等且分段总长差小于 0.05 mm。本轮使用等长配边，尚未加入差量吃势或归拔。局部网格密度有差异。检查范围限于平铺几何。
