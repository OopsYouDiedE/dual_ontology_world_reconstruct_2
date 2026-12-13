# 帝国报刊复刻校样

[打开选刊页](index.html)　·　[墨迹对照](../../1922_三语铅印字体测试样张.html)　·　[期次底本](../完整期次清单.csv)

每刊一张，按原件选头版、封面或目录。先看整页分区，点「原大」核对笔画和栏线。展开刊名下方的说明可看原型、版位和换图记录。用「旧样刊」切回底稿，用「历史原页」查看所据图版。除历史原页外均可离线使用。字体见[本地字库说明](../../fonts/README.md)。

**19 种据设定原型的原页试排，8 种使用年代差距较大或汇编本的原页，12 种借用其他刊物的版面。** 各组按刊种计数，同一原页可对应多个设定刊。复刻以可见版心和位置为依据，扫描缩图只够估算比例。部分设定有多种原型，目前每刊选一张。没有可核实的铸字厂字模，暂用本地毛笔字、宋体、Old Standard 和哥特体近似。图版选自帝国存本，可能跨刊取图或依原框裁切。商业告白、索引和题签按帝国设定改写。正文是抽段校样，阅读底稿按原文顺序列出，未做全期校订。

## 在 Godot 查阅

在 Godot 4.8 打开[印刷品检视场景](../../../../levels/sandbox/test_print_inspection/test_print_inspection.tscn)，按 F6。左右键循环选刊，空格依次切换适宽、原大和整页，R 切换图版与阅读稿，Esc 放下，E 再看。下拉列表末项保留 1912 年《帝国官报》四页，选中后左右键在四页内翻页。

图版由浏览器离线排印并写入 WebP。Godot 按需读取当前页，使用多级纹理缩放，游戏内无需浏览器或系统字体。缺墨和广告位置固定在图版里。阅读稿由 Godot 用内置宋体重新排字，长文适合切到这个模式。图版中逐字旋转、斜排的题字在阅读稿中按词连读。

游戏目录的六期共用同一款阅读字体。只有《京畿提塘秘钞》第 94 号与这批校样对应，读报浮层在头版提供「看封面」。其余校样只在检视场景选看。没有增加拾取物或改动剧情日期。

命令行可在场景路径之后传入 `-- --no-mouse-capture --press=SP-01` 跳到指定刊，或传 `-- --no-mouse-capture --press=1912` 打开旧样。无界面回归用 `--headless` 启动该场景，分两次在分隔符后传 `--no-mouse-capture --verify-proofs` 和 `--no-mouse-capture --verify-print`。

## 为什么几份报纸像同一张

[《申报》1922 年 4 月 24 日](https://commons.wikimedia.org/wiki/File:Shenbao_1922-04-24.pdf)与[5 月 1 日](https://commons.wikimedia.org/wiki/File:Shenbao_1922-05-01.pdf)都有右上竖题与上下两段版心。右下角却由大块图广告换成密排文字告白。同刊识别靠版心，广告与新闻的重要性仍能改变当天的分区。

当前[排版代码](plates.js)中，以下相似有明确的制作原因。借版标记只说明所据样本，不代表两种设定刊共用报馆或字模。

| 刊号 | 共同的版位 | 判断 |
| --- | --- | --- |
| NP-10、24 至 28 | 同一长幅、左四右六、下方四栏行情表 | 六刊共用 1740 年 Lloyd’s List，连海事本刊也缺同期版。区域商报的业务表格可以相似，长幅比例和分区没有同期证据。 |
| NP-04、06、35、36 | 报耳、六等栏、七成处分线 | 同用 1908 年 Le Temps。04、35 有原型联系，06、36 借版。只换题字仍然雷同。 |
| NP-08、17；12、30；15、22；23、29 | 分别共用读卖、工程、画报、商埠广告版 | 先按表内原型核对，再分别调整主图、报耳、广告合同版位与栏目次序。 |

## 哪些外文该印上去

[报业定名规范](../../../worldbuilding_eastern_empire_v2/10_imperial_press_ecosystem_naming_codex_and_ui_spec.md)区分法令与文艺、商埠与海运、市民宅配。[总典](../../../../framework/documents/EmpireSystemSchema.gd)的外文名可供编目，不能据此推断每刊都印双语。语言和版式分别判断。中文读者的报纸以汉字识别主刊名，NP-04、07、09、35 的外文缩为副题，NP-06、36 删去借版带来的法文。NP-21 英文只占眉端，NP-23、29 留对外商号识别行。NP-18 的外侨私称不印在密件上。学术封面、旅行杂志及广告可以有独立西文排字。个别封面仍有按原件拟写的短题，未全部作正式定名校订。

## 逐刊原页

| 编号 | 刊名 | 校样依据 | 实际对照的原页 |
| --- | --- | --- | --- |
| NP-01 | 帝国官报 | 据原页试排 | [日本《官報》1922.07.25 第2994号 正文首页](https://commons.wikimedia.org/wiki/File:NDL2955112_官報_1922年07月25日.pdf) |
| NP-02 | 内务警保公报 | 据原页试排 | [《内务公报》1922 第107期 封面](https://commons.wikimedia.org/wiki/File:NLC404-01J000620-12428_內務公報_1922年107期.pdf) |
| NP-03 | 帝国邮电航运监理录 | 异年原型 | [Le Moniteur universel 合订索引 扫描第7页](https://commons.wikimedia.org/w/index.php?title=File%3ALe_Moniteur_universel_%28IA_lemoniteuruniver18261831pari%29.pdf&page=7) |
| NP-04 | 帝都时报 | 据原页试排 | [Le Temps 1908.06.20 第一版](https://commons.wikimedia.org/wiki/File:Le_Temps,_20_juin_1908.pdf) |
| NP-05 | 江海公论新报 | 据原页试排 | [《新闻报》第一号 第一版](https://commons.wikimedia.org/wiki/File:上海新聞報第一號.jpg) |
| NP-06 | 北疆电报 | 借版校样 | [Le Temps 1908.06.20 第一版](https://commons.wikimedia.org/wiki/File:Le_Temps,_20_juin_1908.pdf) |
| NP-07 | 岭南卫报 | 异年原型 | [Manchester Guardian 1821.05.05 创刊号 · 卫报档案馆](https://www.theguardian.com/gnm-archive/2005/aug/19/1) |
| NP-08 | 西京每日新闻 | 借版校样 | [《读卖新闻》1874.11.02 创刊号](https://commons.wikimedia.org/wiki/File:Yomiuri_Shimbun_first_issue.jpg) |
| NP-09 | 东洋经济新报 | 异年原型 | [The Economist 创刊号 1843.09.02](https://commons.wikimedia.org/wiki/File:The_Economist_First_Issue.png) |
| NP-10 | 帝国海事与检疫录 | 异年原型 | [Lloyd’s List 第560号 1740.01.02 表页](https://commons.wikimedia.org/wiki/File:Lloyd's_List,_N.°_560.jpg) |
| NP-11 | 帝国理化学士院纪要 | 据原页试排 | [《科学》1915 创刊号封面](https://commons.wikimedia.org/wiki/File:ChineseScienceMagazine1915.JPG) |
| NP-12 | 帝国工部建筑杂志 | 据原页试排 | [《工程》1925 第一卷第二期 扫描第2页](https://commons.wikimedia.org/w/index.php?title=File:NLC404-00J002508-89162_工程_1925年年第一卷第二期.pdf&page=2) |
| NP-13 | 杏林柳叶医报 | 异年原型 | [The Lancet 首期封面](https://commons.wikimedia.org/wiki/File:The_Lancet_first_issue.jpg) |
| NP-14 | 帝国心灵研究会汇报 | 据原页试排 | [Proceedings of the Society for Psychical Research 第三卷索引首页](https://commons.wikimedia.org/wiki/File:Proceedings_of_the_Society_for_Psychical_Research._Vol._3.pdf) |
| NP-15 | 大东画报 | 据原页试排 | [L’Illustration 1922.06.24 封面](https://commons.wikimedia.org/wiki/File:L'ILLUSTRATION_24-6-1922_cover_-_S.M._KHAÏ_DINH,_EMPEREUR_D'ANNAM.jpg) |
| NP-16 | 新潮文艺评论 | 据原页试排 | [《新青年》第九卷第三号 封面](https://commons.wikimedia.org/wiki/File:新青年_第9卷第3號.djvu) |
| NP-17 | 帝都读卖晚报 | 异年原型 | [《读卖新闻》1874.11.02 创刊号](https://commons.wikimedia.org/wiki/File:Yomiuri_Shimbun_first_issue.jpg) |
| NP-18 | 京畿提塘秘钞 | 据原页试排 | [早稻田大学藏《京报》第一册扫描封皮](https://commons.wikimedia.org/wiki/File:WUL-bunko19_f0044_0019_京報.pdf) |
| NP-19 | 铁道与山水游览报 | 据原页试排 | [The Railway Magazine 1901.10 封面](https://commons.wikimedia.org/wiki/File:The_Railway_Magazine_October_1901_cover_688.jpg) |
| NP-20 | 银汇与公债周刊 | 借版校样 | [《银行月刊》1922 第二卷第一期 封面](https://commons.wikimedia.org/wiki/File:NLC404-01J000050-76020_銀行月刊_1922年2卷1期.pdf) |
| NP-21 | 大东申报 | 据原页试排 | [《申报》1922.05.01 第一页](https://commons.wikimedia.org/wiki/File:Shenbao_1922-05-01.pdf) |
| NP-22 | 东方画报 | 据原页试排 | [L’Illustration 1922.06.24 封面](https://commons.wikimedia.org/wiki/File:L'ILLUSTRATION_24-6-1922_cover_-_S.M._KHAÏ_DINH,_EMPEREUR_D'ANNAM.jpg) |
| NP-23 | 南洋侨商早报 | 据原页试排 | [《叻报》1925.01.16 第一版](https://commons.wikimedia.org/wiki/File:Lat_Pau,_16_January_1925.jpg) |
| NP-24 | 渤海航运与关东商报 | 借版校样 | [Lloyd’s List 第560号 1740.01.02 表页](https://commons.wikimedia.org/wiki/File:Lloyd's_List,_N.°_560.jpg) |
| NP-25 | 塞北关东农矿日报 | 借版校样 | [Lloyd’s List 第560号 1740.01.02 表页](https://commons.wikimedia.org/wiki/File:Lloyd's_List,_N.°_560.jpg) |
| NP-26 | 长江上游盐冶周报 | 借版校样 | [Lloyd’s List 第560号 1740.01.02 表页](https://commons.wikimedia.org/wiki/File:Lloyd's_List,_N.°_560.jpg) |
| NP-27 | 三晋票汇与煤铁纪事 | 借版校样 | [Lloyd’s List 第560号 1740.01.02 表页](https://commons.wikimedia.org/wiki/File:Lloyd's_List,_N.°_560.jpg) |
| NP-28 | 西域丝棉与河西商讯 | 借版校样 | [Lloyd’s List 第560号 1740.01.02 表页](https://commons.wikimedia.org/wiki/File:Lloyd's_List,_N.°_560.jpg) |
| NP-29 | 沪江纱布与市井晚报 | 借版校样 | [《叻报》1925.01.16 第一版](https://commons.wikimedia.org/wiki/File:Lat_Pau,_16_January_1925.jpg) |
| NP-30 | 珠江科技与船政月刊 | 借版校样 | [《工程》1925 第一卷第二期 扫描第2页](https://commons.wikimedia.org/w/index.php?title=File:NLC404-00J002508-89162_工程_1925年年第一卷第二期.pdf&page=2) |
| NP-31 | 欧亚陆桥与边疆纪行 | 据原页试排 | [National Geographic 1915.01 封面](https://commons.wikimedia.org/wiki/File:1915NatGeog.jpg) |
| NP-32 | 劳工之声与厂矿互助报 | 据原页试排 | [《劳动界》1920.10.03 第八册 · 上海档案馆图5](https://www.shda.gov.cn/dawh/hsda/202607/t20260702_76599.html) |
| NP-33 | 京津军政与国防评论 | 借版校样 | [《叻报》第一版](https://commons.wikimedia.org/wiki/File:Lat_Pau_%28Chinese_newspaper%29.jpg) |
| NP-34 | 南国女学与家庭画报 | 据原页试排 | [《妇女杂志》1922 第八卷第一号 目录](https://commons.wikimedia.org/wiki/File:NLC404-01J002598-49403_婦女雜誌_1922年8卷1期.pdf) |
| NP-35 | 北洋大公报 | 据原页试排 | [Le Temps 1908.06.20 第一版](https://commons.wikimedia.org/wiki/File:Le_Temps,_20_juin_1908.pdf) |
| NP-36 | 江汉实业新报 | 借版校样 | [Le Temps 1908.06.20 第一版](https://commons.wikimedia.org/wiki/File:Le_Temps,_20_juin_1908.pdf) |
| NP-37 | 本草医政与公卫旬刊 | 异年原型 | [《中医杂志》1926 第一期 封面](https://commons.wikimedia.org/wiki/File:NLC404-01J000454-9788_中醫雜誌_1926年1期.pdf) |
| NP-38 | 鲁班经纬与堪舆秘录 | 异年原型 | [《国粹学报》学篇等 第四册汇编封面](https://commons.wikimedia.org/wiki/File:SSID-12710350_國粹學報_4_學篇_文篇_叢談_撰錄.pdf) |
| SP-01 | 地学与水文专刊 | 据原页试排 | [《地学杂志》1913 第三十八号 封面](https://commons.wikimedia.org/wiki/File:CADAL03021450_地學雜誌.djvu) |

## 仍待更换的版面

- NP-06、08、28、30、33 需要找到《每日电讯报》《大阪每日新闻》《西北杂志》《造船協会会報》或英国海军建筑师学会会报、Army and Navy Gazette 的合适整页。NP-30 暂以 1925 年《工程》试排。
- NP-20、24、25、26、27、29、36 在总纲中没有单一指定印本。当前选用《银行月刊》、Lloyd’s List、《叻报》和 Le Temps 作比较。尤其是 1740 年的表页与 1920 年代相距过远，仅供试验栏目分配。表格摘录首表部分列，完整单位、注释和行情以旧样刊为准。
- NP-14 依世界观第二章另拟索引，NP-18 取游戏中第 94 号内容。这两张均不计为新增存本。NP-02 目前只核过馆藏缩图。SP-01 的圆形地球图改用夔门照片，NP-31 的雕花和地球徽饰仍需专门制版，NP-16 中央圆图改用书街照片。

## 维护与验收

从仓库根目录运行 `python docs/newspaper/审计/复刻/build.py` 重建 [copy.js](copy.js)，仅使用 Python 标准库。生成器读取审计表中距 1922 年 4 月 19 日最近的中文存本，另读总纲、报刊总典和游戏目录。它会检查刊种数、配图路径和行情表。旧版文字或表格改动后需检查按段、按列选取的内容是否仍对应原题。

[制版脚本](plates.js)以版宽 1000 为坐标基准。版面按刊物分别设置比例、书写方向、图框、文字和广告分区。屏幕适宽只缩放外层，字号按原大计算。打印时去掉工具条和缺墨，页面比例仅供校样。旧样刊和期次数不变。

复刻页随库提供改名的字形子集，原始字库仍由 [fetch_fonts.py](../../fonts/fetch_fonts.py) 校验。各段先核字符表，再整段选字，标题缺字时整组改用同一款楷体或宋体。小题按显式标记着墨，细线、点线单独处理。阅读稿和竖排正文不套重缺墨。字体版权及 OFL 条款见[原始许可](../../fonts/licenses/)中的 notoserifsc、yujiboku、lxgwwenkai、notosanssc、zhuque、oldstandardtt、unifrakturmaguntia。

更新文字后按顺序执行 `python build.py`、`python build_fonts.py`（fontTools 4.69.1），然后运行 `node export.cjs --check` 检查真实渲染字体、缺墨、配图与字框。去掉 `--check` 后生成 [Godot 版面与阅读稿](../../../../assets/newspaper/proofs/)。需要 Node、playwright-core 和 Chrome，可设置 CHROME_PATH 指定浏览器。导出使用屏幕模式，宽 1800 像素，每张按原比例排印。重建时浏览器版本可能影响抗锯齿。
