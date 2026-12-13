# 1922 报刊三语开源字体与排版规范

正式报刊的字体使用 SIL OFL 1.1，测试样张另外有 Apache-2.0 的 Special Elite。字体是现行开源字体对历史印刷风格的模拟，不是原报所用铅字的逐字复刻。

从仓库根目录运行 `python docs/newspaper/fonts/fetch_fonts.py` 安装本地字体，再运行 `python docs/newspaper/fonts/fetch_fonts.py --verify-only` 离线验收。Windows 可用 `py -3`。字体二进制按仓库政策不提交；脚本按 `font-inventory.json` 中的官方 URL、版本与 SHA-256 获取原文件，校验 50 个字型文件和 43 份授权，保留 `licenses/`，样张与正式报刊均不再依赖 CDN。若重新分发字体，须随字库附对应授权和版权声明。

## 一、简繁汉字缺字撕裂（Ransom-Note Fallback）的根治方案

中文开源书法/雕版字体普遍存在**字库语系割裂**：
- 大陆简体子集（GB2312）：`MaShanZheng`、`ZhiMangXing` 仅覆盖简体，遇到繁体 `東`、`報`、`鐵`、`覽` 会回退系统字，造成同一行内字形割裂。
- 港台繁体/传承字集：`CactusClassicalSerif` 仅覆盖繁体，遇到简体 `报`、`铁`、`圆` 会回退。
- 日本 JIS 汉字集：`YujiSyuku`、`YujiMai`、`YujiBoku`、`ShipporiMincho` 完美覆盖大量传统正体字（如 `大東申報`、`鐵道與山水遊覽報`），但缺简体字。

### 本项目采用的分语系字体与回退建议
1. **简体中文版（`lang="zh-Hans"`）**：
   - 报头与正文**统一使用简体字**（如 `大东申报`、`铁道与山水游览报`），配合 `MaShanZheng` / `ZhiMangXing`；若报头希望保留民国原味繁体 `大東申報` / `鐵道與山水遊覽報`，则报头单独绑定 **`YujiSyuku` / `YujiBoku` / `YujiMai`**（100% 原生覆盖繁体刊名，绝不混用简体字库！）。
   - 新闻大标题使用 `NotoSerifSC`（800 特粗老宋，大东申报）或 `NotoSansSC`（800 特粗黑体，铁道与山水游览报），广覆盖简繁；罕用字仍须核形；
   - 五号正文使用 **`NotoSerifSC`** 或 **`ZhuqueFangsong`（朱雀仿宋）**（以常用简体字为主）；
   - 电头、按语、副刊署名使用 **`LXGWWenKai` 完整版**（收录约 3 万+ 简繁日通用汉字，用作简繁日汉字补充兜底）。
2. **繁体中文版（`lang="zh-Hant"`，民国原味档案版）**：
   - 报头：`YujiSyuku`（端严楷书）或 `YujiBoku`（枯笔飞白）或 `YujiMai`（行楷）；
   - 标题：`KaiseiTokumin`（特太明朝）或 `NotoSerifSC`；
   - 正文：`CactusClassicalSerif`（仙人掌古典明体·传承旧字形，模拟部分传统字形风格）；
   - 电头与兜底：`LXGWWenKai` 完整版。
3. **英文 1922 租界报刊（`lang="en"`）**：
   - 报头：`UnifrakturMaguntia`（经典哥特）或 `GrenzeGotisch`（周刊现代哥特）；
   - 叠题：`IMFeENsc28P`（牛津 17 世纪手工金属活字）+ `PlayfairDisplay-Italic`；
   - 正文：`OldStandard-Regular` / `LibreBaskerville`；广告花字：`Rye-Regular`。
4. **日文大正十一年邦文版（`lang="ja"`）**：
   - 报头：`YujiSyuku`（配双线围框）/ `YujiMai`；
   - 标题：`KaiseiTokumin`；
   - 正文：`ShipporiMincho`（东京筑地活版五号明朝复刻，配 `<ruby>` 振假名）；电头：`KleeOne`。

## 二、小字部分（正文 / 电讯 / 表格 / 附注 / 版权栏）精微排版规范

1922 年活字印刷绝无现代网页式的粗黑体强调，小字的呼吸感与层级全靠**字号、行距、字距、缩进与铅线留白**精准控制：

| 文本层级 | 字号 | 行距 (`line-height`) | 字距 (`letter-spacing`) | 字重 (`font-weight`) | 缩进与对齐 |
| :--- | :--- | :--- | :--- | :--- | :--- |
| 中文五号正文（日报紧凑） | `14px` | `1.52` | `0.03em` | `400`（严禁加粗） | 首行 `2em`，`text-align: justify` |
| 中文五号正文（周刊舒朗） | `14px` | `1.60` | `0.04em` | `400`（严禁加粗） | 首行 `2em`，`text-align: justify` |
| 中文六号夹注（`.gloss`） | `11.5px` (`0.82em`) | `1.0`（不撑开基线） | `0.01em` | `400` | 行内嵌排 |
| 中文行情/时刻表、附注 | `12px` | `1.45` | `0.02em` | `400`，`tabular-nums` | 无缩进，顶部对齐 |
| 中文报眉 / 版权栏（新六号） | `11px` | `1.55` | `0.05em` | `400` | 无缩进，字距略放宽防糊墨 |
| 英文铅印正文 | `12.5px`–`13px` | `1.48`–`1.52` | `0` | `400` | 首行 `1.5em`，开启 `hyphens: auto` |
| 日文筑地五号正文（含振假名） | `13.5px` | `1.72`（为 `<ruby>` 留空） | `0.04em` | `400` | 首行 `1em`，`ruby rt { font-size: 7.5px }` |

### 为什么小字必须「越小的字、字距略放宽、行距不可过挤」？
- **墨晕与屏显防粘连**：11px–12px 的报眉、版权栏与广告脚注若维持 `0em` 字距，老宋/明朝横细竖粗的细笔会在低分屏或打印时挤成一团；略放 `0.04em–0.05em` 字距 + `1.50–1.55` 行距，视觉立刻清爽挺拔。
- **日文带 `<ruby>` 振假名行距须抬至 `1.72`**：否则上一行底部与下一行 `<rt>` 假名相撞，破坏大正铅印的整齐行气。
- **严禁靠 `font-weight: 500/600/700` 区分小字层级**：改用**字体切换**（正文思源宋/朱雀仿宋 vs. 电头霞鹜文楷）、**阴文反白**（`.yinwen`）、**着重号**（`.em-dot`）与 **1px 点线隔断**（`.rule-item`）。

## 三、目录文件与授权清单（正式报刊使用 SIL OFL 1.1，完整清单见 manifest）

- `zh/MaShanZheng-Regular.ttf` — 马善政毛笔楷书（简体报头）
- `zh/ZhiMangXing-Regular.ttf` — 钟齐志莽行书（简体游览刊报头）
- `zh/NotoSansSC-Variable.ttf` — 思源黑体可变字体（100–900，全量简繁）
- `zh/ZhuqueFangsong-Regular.ttf` — 朱雀仿宋 v0.212（民国商务/中华书局仿宋铅活字）
- `zh/NotoSerifSC-Variable.ttf` — 思源宋体可变字体（200–900，全量简繁）
- `zh/CactusClassicalSerif-Regular.ttf` — 仙人掌古典明体（繁体传承旧字形正文）
- `zh/LXGWWenKai-Regular.ttf` — 霞鹜文楷 v1.530 完整版（简繁日全覆盖电头/署名/兜底）
- `ja/YujiSyuku-Regular.ttf` — 佑字 粛（日文/繁体中文端严毛笔楷书报头）
- `ja/YujiMai-Regular.ttf` — 佑字 舞（日文/繁体中文行楷报头）
- `ja/YujiBoku-Regular.ttf` — 佑字 墨（日文/繁体中文枯笔飞白报头）
- `ja/ShipporiMincho-Regular.ttf` — 东京筑地五号明朝（日文大正正文）
- `ja/KaiseiTokumin-Regular.ttf` — 解星特民（日文/繁体特太明朝大标题）
- `ja/KleeOne-Regular.ttf` — Klee One（日文电头/署名）
- `en/UnifrakturMaguntia-Book.ttf` — 经典租界哥特报头
- `en/GrenzeGotisch.ttf` — 1920s 现代哥特周刊报头
- `en/IMFeENsc28P.ttf` — 牛津 17 世纪金属活字标题/报耳
- `en/OldStandard-Regular.ttf` / `OldStandard-Italic.ttf` — 1920s 古典英文铅印正文
- `en/LibreBaskerville.ttf` / `LibreBaskerville-Italic.ttf` — 传统新闻衬线正文
- `en/PlayfairDisplay-Italic.ttf` — 英文副标题斜体
- `en/Rye-Regular.ttf` — 19 世纪末木刻广告花字
